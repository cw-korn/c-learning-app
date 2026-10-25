import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import 'models.dart';
import 'rules.dart';

/// Read-only access to course content: topics, exercises, lesson videos
/// and questions. Results are cached for the life of the app.
class ContentRepository {
  ContentRepository(this._db);

  final FirebaseFirestore _db;
  final _random = Random();

  Future<List<Topic>>? _topics;
  Future<List<Exercise>>? _exercises;
  Future<List<_LessonDoc>>? _lessons;
  final _questionsByExercise = <String, Future<List<_QuestionDoc>>>{};
  final _questionDetails = <String, Future<Question?>>{};

  Future<List<Topic>> topics() => _topics ??= _loadTopics();

  Future<List<Exercise>> exercisesFor(String topicId) async {
    final all = await (_exercises ??= _loadExercises());
    return all.where((e) => e.topicId == topicId).toList()..sort((a, b) => a.sequence.compareTo(b.sequence));
  }

  Future<List<Lesson>> lessonsFor(String topicId) async {
    final all = await (_lessons ??= _loadLessons());
    return [
      for (final l in all)
        if (l.topicId == topicId) l.lesson,
    ];
  }

  /// Picks a session of questions for an exercise. For the learner's current
  /// exercise the mix follows their [difficulty]; replays draw from all.
  Future<List<Question>> exerciseSession(
    String exerciseId, {
    Difficulty? difficulty,
    int count = questionsPerExercise,
  }) async {
    final pool = (await _questionsFor(exerciseId)).where((q) => !q.isQuiz).toList()..shuffle(_random);
    final picked = <_QuestionDoc>[];

    if (difficulty == null) {
      picked.addAll(pool.take(count));
    } else {
      final mix = difficultyMix(difficulty.name, count);
      for (final entry in mix.entries) {
        picked.addAll(pool.where((q) => q.difficulty == entry.key).take(entry.value));
      }
      for (final level in difficultyFallback(difficulty.name)) {
        if (picked.length >= count) break;
        picked.addAll(pool.where((q) => q.difficulty == level && !picked.contains(q)).take(count - picked.length));
      }
    }
    return _resolve(picked, shuffleOptions: true);
  }

  /// Every quiz question across the exercises of a topic.
  Future<List<Question>> quiz(String topicId) async {
    final exercises = await exercisesFor(topicId);
    final docs = [for (final e in exercises) ...(await _questionsFor(e.id)).where((q) => q.isQuiz)]..shuffle(_random);
    return _resolve(docs, shuffleOptions: false);
  }

  Future<List<Question>> _resolve(List<_QuestionDoc> docs, {required bool shuffleOptions}) async {
    final details = await Future.wait(docs.map(_detail));
    return [
      for (final q in details)
        if (q != null) shuffleOptions ? q.shuffled() : q,
    ];
  }

  Future<List<Topic>> _loadTopics() async {
    final snap = await _db.collection('topics').get();
    return [
      for (final d in snap.docs)
        Topic(
          id: d.id,
          number: _trailingNumber(d.id) ?? 0,
          title: d.data()['title'] as String? ?? d.id,
          description: d.data()['description'] as String? ?? '',
        ),
    ]..sort((a, b) => a.number.compareTo(b.number));
  }

  Future<List<Exercise>> _loadExercises() async {
    final snap = await _db.collection('exercises').get();
    return [
      for (final d in snap.docs)
        Exercise(
          id: d.id,
          title: d.data()['title'] as String? ?? 'Untitled',
          order: (d.data()['order'] as num?)?.toInt() ?? 0,
          topicId: _refId(d.data()['topicId']) ?? '',
        ),
    ];
  }

  Future<List<_LessonDoc>> _loadLessons() async {
    final snap = await _db.collection('lessons').get();
    return [
      for (final d in snap.docs)
        _LessonDoc(
          _refId(d.data()['topicId']) ?? '',
          Lesson(title: d.data()['title'] as String? ?? '', videoUrl: d.data()['content'] as String? ?? ''),
        ),
    ];
  }

  Future<List<_QuestionDoc>> _questionsFor(String exerciseId) => _questionsByExercise[exerciseId] ??= () async {
    final snap = await _db
        .collection('questions')
        .where('exerciseId', isEqualTo: _db.collection('exercises').doc(exerciseId))
        .get();
    return [
      for (final d in snap.docs)
        if (QuestionType.fromId(_refId(d.data()['questionTypeId']) ?? '') case final type?)
          _QuestionDoc(
            id: d.id,
            type: type,
            difficulty: (d.data()['difficultyLevel'] as String? ?? 'easy').toLowerCase(),
            isQuiz: d.data()['isQuiz'] as bool? ?? false,
          ),
    ];
  }();

  Future<Question?> _detail(_QuestionDoc q) => _questionDetails[q.id] ??= () async {
    final (collection, prefix) = switch (q.type) {
      QuestionType.multipleChoice => ('mcqQuestions', 'mcq'),
      QuestionType.fillInBlank => ('fibQuestions', 'fib'),
      QuestionType.dragDrop => ('ddQuestions', 'drag'),
    };
    final data = await _findDetail(collection, _candidateIds(q.id, prefix));
    if (data == null) {
      debugPrint('No $collection document for question ${q.id}');
      return null;
    }
    final difficulty = Difficulty.parse(q.difficulty);
    final text = data['questionText'] as String? ?? '';
    final explanation = data['explanation'] as String?;
    switch (q.type) {
      case QuestionType.multipleChoice:
        final choices = [for (final c in data['choices'] as List? ?? const []) '$c'];
        final correct = (data['correctAnswer'] as num?)?.toInt() ?? 0;
        if (choices.isEmpty || correct >= choices.length) return null;
        return MultipleChoiceQuestion(
          id: q.id,
          difficulty: difficulty,
          text: text,
          explanation: explanation,
          choices: choices,
          correctIndex: correct,
        );
      case QuestionType.fillInBlank:
        return FillInBlankQuestion(
          id: q.id,
          difficulty: difficulty,
          text: text,
          explanation: explanation,
          answers: [for (final a in data['correctAnswers'] as List? ?? const []) '$a'],
          caseSensitive: data['caseSensitive'] as bool? ?? false,
        );
      case QuestionType.dragDrop:
        final options = [for (final o in data['options'] as List? ?? const []) '$o'];
        final answers = DragDropQuestion.parseCorrectAnswers(data['correctAnswers'], options);
        if (answers.isEmpty) return null;
        return DragDropQuestion(
          id: q.id,
          difficulty: difficulty,
          text: text,
          explanation: explanation,
          options: options,
          correctAnswers: answers,
        );
    }
  }();

  Future<Map<String, dynamic>?> _findDetail(String collection, List<String> ids) async {
    for (final id in ids) {
      final doc = await _db.collection(collection).doc(id).get();
      if (doc.exists) return doc.data();
    }
    return null;
  }

  /// Detail documents share the question's id, or use `<prefix>_NN`.
  static List<String> _candidateIds(String questionId, String prefix) {
    final n = _trailingNumber(questionId);
    return {
      questionId,
      if (n != null) ...[
        '${prefix}_${n.toString().padLeft(2, '0')}',
        '${prefix}_$n',
        if (RegExp(r'_(\d+)$').firstMatch(questionId)?.group(1) case final raw?) '${prefix}_$raw',
      ],
    }.toList();
  }

  static int? _trailingNumber(String id) => int.tryParse(RegExp(r'(\d+)$').firstMatch(id)?.group(1) ?? '');

  /// Last path segment of a reference field, stored as a DocumentReference
  /// or as a path string.
  static String? _refId(Object? value) => switch (value) {
    DocumentReference r => r.id,
    String s when s.isNotEmpty => s.split('/').where((p) => p.isNotEmpty).last,
    _ => null,
  };
}

class _LessonDoc {
  const _LessonDoc(this.topicId, this.lesson);
  final String topicId;
  final Lesson lesson;
}

class _QuestionDoc {
  const _QuestionDoc({required this.id, required this.type, required this.difficulty, required this.isQuiz});

  final String id;
  final QuestionType type;
  final String difficulty;
  final bool isQuiz;
}
