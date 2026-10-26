import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart' show ThemeMode;
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/auth_service.dart';
import '../data/content_repository.dart';
import '../data/models.dart';
import '../data/rules.dart';
import '../data/user_repository.dart';

final authServiceProvider = Provider((ref) => AuthService(FirebaseAuth.instance));

final authStateProvider = StreamProvider<User?>((ref) => ref.watch(authServiceProvider).authChanges());

final contentProvider = Provider((ref) => ContentRepository(FirebaseFirestore.instance));

/// The signed-in learner's repository, or null when signed out.
final userRepoProvider = Provider<UserRepository?>((ref) {
  final uid = ref.watch(authStateProvider).value?.uid;
  return uid == null ? null : UserRepository(FirebaseFirestore.instance, uid);
});

final profileProvider = StreamProvider<UserProfile?>((ref) {
  final repo = ref.watch(userRepoProvider);
  return repo == null ? const Stream.empty() : repo.profile();
});

final progressProvider = StreamProvider<UserProgress>((ref) {
  final repo = ref.watch(userRepoProvider);
  return repo == null ? const Stream.empty() : repo.progress();
});

class TopicCourse {
  const TopicCourse(this.topic, this.exercises);
  final Topic topic;
  final List<Exercise> exercises;
}

/// Every topic with its exercises, in course order.
final courseProvider = FutureProvider<List<TopicCourse>>((ref) async {
  final content = ref.watch(contentProvider);
  final topics = await content.topics();
  return [for (final t in topics) TopicCourse(t, await content.exercisesFor(t.id))];
});

final lessonsProvider = FutureProvider.family<List<Lesson>, String>(
  (ref, topicId) => ref.watch(contentProvider).lessonsFor(topicId),
);

final leaderboardProvider = FutureProvider.autoDispose<List<LeaderboardEntry>>((ref) async {
  final repo = ref.watch(userRepoProvider);
  return repo == null ? const [] : repo.leaderboard();
});

final _prefsProvider = FutureProvider((ref) => SharedPreferences.getInstance());

/// Achievements currently unlocked, from profile level and passed quizzes.
final unlockedAchievementsProvider = Provider<Set<String>>((ref) {
  final level = ref.watch(profileProvider).value?.level ?? 1;
  final passed = ref.watch(progressProvider).value?.completedQuizzes ?? const <int>[];
  return {
    for (final a in achievements)
      if (a.isUnlocked(level: level, passedTopics: passed)) a.id,
  };
});

/// Achievements the learner has already seen on the achievements page.
class SeenAchievements extends Notifier<Set<String>?> {
  String get _key => 'seen_achievements_${ref.read(authStateProvider).value?.uid}';

  @override
  Set<String>? build() {
    ref.watch(authStateProvider);
    final prefs = ref.watch(_prefsProvider).value;
    if (prefs == null) return null;
    return prefs.getStringList(_key)?.toSet() ?? {};
  }

  Future<void> markSeen(Set<String> ids) async {
    final prefs = await ref.read(_prefsProvider.future);
    final next = {...?state, ...ids};
    await prefs.setStringList(_key, next.toList());
    state = next;
  }
}

final seenAchievementsProvider = NotifierProvider<SeenAchievements, Set<String>?>(SeenAchievements.new);

/// Unlocked achievements not yet viewed, for the badge on the profile tab.
final newAchievementsProvider = Provider<Set<String>>((ref) {
  final seen = ref.watch(seenAchievementsProvider);
  if (seen == null) return const {};
  return ref.watch(unlockedAchievementsProvider).difference(seen);
});

/// Creates the profile if needed and updates the daily streak, once per
/// signed-in session. Covers sign-ins that skip the sign-in screen, such as
/// a web redirect or a session restored from an earlier visit.
final streakTouchProvider = FutureProvider<void>((ref) async {
  final repo = ref.watch(userRepoProvider);
  final user = ref.read(authStateProvider).value;
  if (repo == null || user == null) return;
  await repo.onSignIn(email: user.email, displayName: user.displayName, photoUrl: user.photoURL);
});

/// Light, dark or follow the system; remembered on this device.
class ThemeModeSetting extends Notifier<ThemeMode> {
  static const _key = 'theme_mode';

  @override
  ThemeMode build() {
    final saved = ref.watch(_prefsProvider).value?.getString(_key);
    return ThemeMode.values.where((m) => m.name == saved).firstOrNull ?? ThemeMode.system;
  }

  Future<void> set(ThemeMode mode) async {
    state = mode;
    await (await ref.read(_prefsProvider.future)).setString(_key, mode.name);
  }
}

final themeModeProvider = NotifierProvider<ThemeModeSetting, ThemeMode>(ThemeModeSetting.new);
