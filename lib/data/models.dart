import 'package:cloud_firestore/cloud_firestore.dart';

enum Difficulty {
  easy,
  medium,
  hard;

  static Difficulty parse(String? value) => switch (value?.toLowerCase()) {
    'medium' => Difficulty.medium,
    'hard' => Difficulty.hard,
    _ => Difficulty.easy,
  };

  /// Difficulty unlocked by the mastery score (0–30) of the current exercise.
  static Difficulty forScore(int score) {
    if (score >= 21) return Difficulty.hard;
    if (score >= 11) return Difficulty.medium;
    return Difficulty.easy;
  }

  String get label => name[0].toUpperCase() + name.substring(1);
}

/// Firestore ids of the documents in the `questionTypes` collection.
enum QuestionType {
  multipleChoice('qtype_01'),
  dragDrop('qtype_02'),
  fillInBlank('qtype_03');

  const QuestionType(this.id);
  final String id;

  static QuestionType? fromId(String id) {
    for (final t in values) {
      if (t.id == id) return t;
    }
    return null;
  }
}

class Topic {
  const Topic({required this.id, required this.number, required this.title, required this.description});

  /// Document id, e.g. `topic_01`.
  final String id;
  final int number;
  final String title;
  final String description;
}

class Exercise {
  const Exercise({required this.id, required this.title, required this.order, required this.topicId});

  /// Document id, e.g. `ex_03`.
  final String id;
  final String title;
  final int order;

  /// Document id of the topic, e.g. `topic_01`.
  final String topicId;

  /// Numeric suffix of the id; exercises are ordered by it within a topic.
  int get sequence => int.tryParse(id.split('_').last) ?? 1 << 30;
}

class Lesson {
  const Lesson({required this.title, required this.videoUrl});

  final String title;
  final String videoUrl;

  String? get youtubeId => extractYoutubeId(videoUrl);
}

String? extractYoutubeId(String url) {
  final trimmed = url.trim();
  final patterns = [
    RegExp(r'[?&]v=([\w-]{11})'),
    RegExp(r'youtu\.be/([\w-]{11})'),
    RegExp(r'youtube\.com/(?:embed|shorts|live)/([\w-]{11})'),
  ];
  for (final p in patterns) {
    final m = p.firstMatch(trimmed);
    if (m != null) return m.group(1);
  }
  if (RegExp(r'^[\w-]{11}$').hasMatch(trimmed)) return trimmed;
  return null;
}

sealed class Question {
  const Question({required this.id, required this.difficulty, required this.text, this.explanation});

  final String id;
  final Difficulty difficulty;
  final String text;
  final String? explanation;

  /// Returns a copy with answer options in a random order.
  Question shuffled();
}

class MultipleChoiceQuestion extends Question {
  const MultipleChoiceQuestion({
    required super.id,
    required super.difficulty,
    required super.text,
    super.explanation,
    required this.choices,
    required this.correctIndex,
  });

  final List<String> choices;
  final int correctIndex;

  String get correctChoice => choices[correctIndex];

  @override
  MultipleChoiceQuestion shuffled() {
    final correct = correctChoice;
    final next = [...choices]..shuffle();
    return MultipleChoiceQuestion(
      id: id,
      difficulty: difficulty,
      text: text,
      explanation: explanation,
      choices: next,
      correctIndex: next.indexOf(correct),
    );
  }
}

class FillInBlankQuestion extends Question {
  const FillInBlankQuestion({
    required super.id,
    required super.difficulty,
    required super.text,
    super.explanation,
    required this.answers,
    this.caseSensitive = false,
  });

  final List<String> answers;
  final bool caseSensitive;

  bool check(String input) {
    String norm(String s) => caseSensitive ? s.trim() : s.trim().toLowerCase();
    final given = norm(input);
    return answers.any((a) => norm(a) == given);
  }

  @override
  FillInBlankQuestion shuffled() => this;
}

class DragDropQuestion extends Question {
  const DragDropQuestion({
    required super.id,
    required super.difficulty,
    required super.text,
    super.explanation,
    required this.options,
    required this.correctAnswers,
  });

  final List<String> options;

  /// Blank position -> index into [options].
  final Map<int, int> correctAnswers;

  bool check(Map<int, int> placed) =>
      placed.length == correctAnswers.length && correctAnswers.entries.every((e) => placed[e.key] == e.value);

  @override
  DragDropQuestion shuffled() {
    final next = [...options]..shuffle();
    return DragDropQuestion(
      id: id,
      difficulty: difficulty,
      text: text,
      explanation: explanation,
      options: next,
      correctAnswers: {for (final e in correctAnswers.entries) e.key: next.indexOf(options[e.value])},
    );
  }

  /// Accepts the shapes the original data uses: a map of position -> option
  /// (text or index), a list of option texts in blank order, or one string.
  static Map<int, int> parseCorrectAnswers(Object? raw, List<String> options) {
    final result = <int, int>{};
    int indexOf(Object? v) => switch (v) {
      num n => n.toInt(),
      String s => options.indexOf(s),
      _ => -1,
    };
    switch (raw) {
      case Map m:
        for (final e in m.entries) {
          final pos = switch (e.key) {
            num n => n.toInt(),
            String s => int.tryParse(s),
            _ => null,
          };
          final idx = indexOf(e.value);
          if (pos != null && idx >= 0) result[pos] = idx;
        }
      case List l:
        for (var i = 0; i < l.length; i++) {
          final idx = options.indexOf('${l[i]}');
          if (idx >= 0) result[i] = idx;
        }
      case String s:
        final idx = options.indexOf(s);
        if (idx >= 0) result[0] = idx;
    }
    return result;
  }
}

/// A piece of question text: either literal text or a blank to fill.
sealed class TextPart {
  const TextPart();
}

class LiteralPart extends TextPart {
  const LiteralPart(this.text);
  final String text;
}

class BlankPart extends TextPart {
  const BlankPart(this.position);
  final int position;
}

/// Splits text on `[BLANK]` (numbered 0, 1, …) or `[BLANK_n]` markers.
List<TextPart> parseBlanks(String text) {
  if (text.contains('[BLANK]')) {
    final pieces = text.split('[BLANK]');
    return [
      for (var i = 0; i < pieces.length; i++) ...[
        if (pieces[i].isNotEmpty) LiteralPart(pieces[i]),
        if (i < pieces.length - 1) BlankPart(i),
      ],
    ];
  }
  final parts = <TextPart>[];
  var last = 0;
  for (final m in RegExp(r'\[BLANK_(\d+)\]').allMatches(text)) {
    if (m.start > last) parts.add(LiteralPart(text.substring(last, m.start)));
    parts.add(BlankPart(int.parse(m.group(1)!)));
    last = m.end;
  }
  if (last < text.length) parts.add(LiteralPart(text.substring(last)));
  return parts;
}

class UserProfile {
  const UserProfile({
    required this.uid,
    required this.username,
    this.email,
    this.photoUrl,
    this.level = 1,
    this.totalXp = 0,
    this.streak = 0,
    this.lastSignIn,
    this.createdAt,
  });

  final String uid;
  final String username;
  final String? email;
  final String? photoUrl;
  final int level;
  final int totalXp;
  final int streak;
  final DateTime? lastSignIn;
  final DateTime? createdAt;

  factory UserProfile.fromFirestore(String uid, Map<String, dynamic> d) => UserProfile(
    uid: uid,
    username: d['username'] as String? ?? 'Learner',
    email: d['email'] as String?,
    photoUrl: d['photoUrl'] as String?,
    level: (d['currentLevel'] as num?)?.toInt() ?? 1,
    totalXp: (d['totalXP'] as num?)?.toInt() ?? 0,
    streak: (d['streak'] as num?)?.toInt() ?? 0,
    lastSignIn: (d['lastSignIn'] as Timestamp?)?.toDate(),
    createdAt: (d['createdAt'] as Timestamp?)?.toDate(),
  );
}

class UserProgress {
  const UserProgress({this.topicIndex = 1, this.exerciseIndex = 0, this.score = 0, this.completedQuizzes = const []});

  /// 1-based number of the topic the learner is working through.
  final int topicIndex;

  /// 0-based position of the current exercise within that topic.
  final int exerciseIndex;

  /// Mastery points (0–30) earned on the current exercise.
  final int score;

  /// Topic numbers whose quiz has been passed.
  final List<int> completedQuizzes;

  factory UserProgress.fromFirestore(Map<String, dynamic> d) => UserProgress(
    topicIndex: (d['currentTopicIndex'] as num?)?.toInt() ?? 1,
    exerciseIndex: (d['currentExerciseIndex'] as num?)?.toInt() ?? 0,
    score: (d['currentScore'] as num?)?.toInt() ?? 0,
    completedQuizzes: [
      for (final v in (d['completedTopicsWithQuiz'] as List? ?? const []))
        if (v is num) v.toInt(),
    ],
  );

  bool isTopicUnlocked(int topic) => topic == 1 || topic <= topicIndex;

  bool isExerciseUnlocked(int topic, int index) =>
      topic < topicIndex || (topic == topicIndex && index <= exerciseIndex);

  bool isExerciseCompleted(int topic, int index) =>
      topic < topicIndex || (topic == topicIndex && index < exerciseIndex);

  bool isCurrentExercise(int topic, int index) => topic == topicIndex && index == exerciseIndex;

  bool isQuizPassed(int topic) => completedQuizzes.contains(topic);

  Difficulty get difficulty => Difficulty.forScore(score);

  /// Fraction of a topic done, given how many exercises it has.
  double topicFraction(int topic, int exerciseCount) {
    if (isQuizPassed(topic) || topic < topicIndex) return 1;
    if (topic > topicIndex || exerciseCount == 0) return 0;
    final f = (exerciseIndex + score / masteryTarget) / exerciseCount;
    return f.clamp(0, 1).toDouble();
  }

  static const masteryTarget = 30;
}
