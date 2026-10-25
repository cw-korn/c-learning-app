/// Game rules carried over from the original Android app.
library;

const xpPerLevel = 100;
const xpExerciseFirstClear = 30;
const xpExerciseReplay = 15;
const xpQuizPass = 200;

/// Points per correct answer, and lost per wrong answer, toward the
/// 30-point mastery target of the current exercise.
const pointsPerAnswer = 3;
const questionsPerExercise = 4;

int levelForXp(int xp) => xp ~/ xpPerLevel + 1;

/// XP progress within the current level, 0.0–1.0.
double levelFraction(int xp) => (xp % xpPerLevel) / xpPerLevel;

/// New streak value after signing in at [now], given the previous sign-in.
int nextStreak({required int current, DateTime? lastSignIn, required DateTime now}) {
  if (lastSignIn == null) return 1;
  final last = DateTime(lastSignIn.year, lastSignIn.month, lastSignIn.day);
  final today = DateTime(now.year, now.month, now.day);
  final days = today.difference(last).inHours ~/ 24;
  if (days <= 0) return current < 1 ? 1 : current;
  if (days == 1) return current + 1;
  return 1;
}

/// Questions to draw from each difficulty for an exercise session,
/// mixing in some easier questions as the learner levels up.
Map<String, int> difficultyMix(String difficulty, int total) {
  final quarter = (total * 0.25).toInt();
  return switch (difficulty) {
    'hard' => {'hard': total - quarter, 'medium': quarter},
    'medium' => {'medium': total - quarter, 'easy': quarter},
    _ => {'easy': total},
  };
}

/// Fallback order when the ideal mix doesn't have enough questions.
List<String> difficultyFallback(String difficulty) => switch (difficulty) {
  'hard' => ['hard', 'medium', 'easy'],
  'medium' => ['medium', 'easy', 'hard'],
  _ => ['easy', 'medium', 'hard'],
};

/// Java's `String.hashCode`, which the original app used to name progress
/// documents. Needed to find progress saved by the Android app.
int javaStringHash(String s) {
  var h = 0;
  for (final unit in s.codeUnits) {
    h = (31 * h + unit) & 0xFFFFFFFF;
  }
  return h >= 0x80000000 ? h - 0x100000000 : h;
}

/// Document id the original app used in `userProgress` for this user.
String legacyProgressDocId(String uid) {
  final h = javaStringHash(uid);
  // Kotlin's absoluteValue leaves Int.MIN_VALUE negative.
  final abs = h == -0x80000000 ? h : h.abs();
  return 'progress_${abs.remainder(100)}';
}

enum AchievementKind { level, topic }

class Achievement {
  const Achievement(this.id, this.title, this.kind, this.threshold, this.xpReward);

  final String id;
  final String title;
  final AchievementKind kind;
  final int threshold;
  final int xpReward;

  String get description => switch (kind) {
    AchievementKind.level => 'Reach level $threshold',
    AchievementKind.topic => 'Pass the Topic $threshold quiz',
  };

  String get image => switch (kind) {
    AchievementKind.level => 'assets/cats/cat_level_$threshold.png',
    AchievementKind.topic => 'assets/cats/cat_topic_$threshold.png',
  };

  bool isUnlocked({required int level, required List<int> passedTopics}) => switch (kind) {
    AchievementKind.level => level >= threshold,
    AchievementKind.topic => passedTopics.contains(threshold),
  };
}

const achievements = [
  Achievement('level_5', 'Beginner Coder', AchievementKind.level, 5, 50),
  Achievement('level_10', 'C Apprentice', AchievementKind.level, 10, 100),
  Achievement('level_15', 'Code Scholar', AchievementKind.level, 15, 150),
  Achievement('level_20', 'Digital Companion', AchievementKind.level, 20, 200),
  Achievement('level_25', 'Tech Tinkerer', AchievementKind.level, 25, 250),
  Achievement('level_30', 'Programming Pro', AchievementKind.level, 30, 300),
  Achievement('level_35', 'Virtual Visionary', AchievementKind.level, 35, 350),
  Achievement('level_40', 'Coding Master', AchievementKind.level, 40, 400),
  Achievement('topic_1', 'Fundamentals Finished', AchievementKind.topic, 1, 100),
  Achievement('topic_2', 'Double Knowledge', AchievementKind.topic, 2, 200),
  Achievement('topic_3', 'Triple Threat', AchievementKind.topic, 3, 300),
  Achievement('topic_4', 'Learning Legend', AchievementKind.topic, 4, 400),
];
