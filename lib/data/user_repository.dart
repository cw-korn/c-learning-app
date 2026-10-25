import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import 'models.dart';
import 'rules.dart';

class LeaderboardEntry {
  const LeaderboardEntry({
    required this.uid,
    required this.username,
    required this.level,
    required this.xp,
    this.photoUrl,
  });

  final String uid;
  final String username;
  final int level;
  final int xp;
  final String? photoUrl;
}

/// Outcome of finishing an exercise session, for the results screen.
class ExerciseOutcome {
  const ExerciseOutcome({
    required this.xpEarned,
    required this.scoreBefore,
    required this.scoreAfter,
    required this.advanced,
    required this.levelBefore,
    required this.levelAfter,
  });

  final int xpEarned;
  final int scoreBefore;
  final int scoreAfter;

  /// Whether the learner mastered the exercise and moved to the next one.
  final bool advanced;
  final int levelBefore;
  final int levelAfter;
}

/// A signed-in learner's profile (`users/{uid}`) and course progress
/// (`userProgress/{uid}`).
class UserRepository {
  UserRepository(this._db, this.uid);

  final FirebaseFirestore _db;
  final String uid;

  DocumentReference<Map<String, dynamic>> get _userDoc => _db.collection('users').doc(uid);
  DocumentReference<Map<String, dynamic>> get _progressDoc => _db.collection('userProgress').doc(uid);

  Stream<UserProfile?> profile() =>
      _userDoc.snapshots().map((s) => s.exists ? UserProfile.fromFirestore(uid, s.data()!) : null);

  /// Live course progress. Waits until the progress document exists, so a
  /// failed migration never shows (or saves over) a blank slate. Metadata
  /// changes are needed to hear the server confirm a document is missing.
  Stream<UserProgress> progress() => _progressDoc
      .snapshots(includeMetadataChanges: true)
      .distinct(
        (a, b) =>
            a.exists == b.exists && a.metadata.isFromCache == b.metadata.isFromCache && mapEquals(a.data(), b.data()),
      )
      .asyncExpand((s) async* {
        if (s.exists) {
          yield UserProgress.fromFirestore(s.data()!);
        } else if (!s.metadata.isFromCache) {
          // The new snapshot after migrating yields the progress.
          for (var attempt = 1; ; attempt++) {
            try {
              await _ensureProgress();
              break;
            } catch (_) {
              if (attempt == 5) rethrow;
              await Future<void>.delayed(Duration(seconds: attempt * 2));
            }
          }
        }
      });

  /// Creates or refreshes the profile after sign-in.
  Future<void> onSignIn({String? email, String? displayName, String? photoUrl}) async {
    final snap = await _userDoc.get();
    final now = DateTime.now();
    if (!snap.exists) {
      await _userDoc.set({
        'username': _defaultUsername(email, displayName),
        'email': email,
        'photoUrl': photoUrl,
        'currentLevel': 1,
        'totalXP': 0,
        'streak': 1,
        'lastSignIn': Timestamp.fromDate(now),
        'createdAt': Timestamp.fromDate(now),
      });
      return;
    }
    await _userDoc.update({'photoUrl': ?photoUrl, ..._streakUpdate(snap.data()!, now)});
  }

  /// Bumps the daily streak when the app is opened.
  Future<void> touchStreak() async {
    final snap = await _userDoc.get();
    if (!snap.exists) return;
    await _userDoc.update(_streakUpdate(snap.data()!, DateTime.now()));
  }

  Future<void> setUsername(String username) => _userDoc.update({'username': username.trim()});

  /// Records a finished exercise session. [scoreDelta] is the net mastery
  /// points from this session; it only counts toward the learner's current
  /// exercise ([isCurrent]).
  Future<ExerciseOutcome> finishExercise({required bool isCurrent, required int scoreDelta}) async {
    var before = 0, after = 0, advanced = false;
    if (isCurrent) {
      await _ensureProgress();
      await _db.runTransaction((tx) async {
        final snap = await tx.get(_progressDoc);
        final p = snap.exists ? UserProgress.fromFirestore(snap.data()!) : const UserProgress();
        before = p.score;
        after = (p.score + scoreDelta).clamp(0, UserProgress.masteryTarget);
        advanced = after >= UserProgress.masteryTarget;
        tx.set(_progressDoc, {
          'currentExerciseIndex': advanced ? p.exerciseIndex + 1 : p.exerciseIndex,
          'currentScore': advanced ? 0 : after,
          'lastUpdated': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
      });
    }
    final xp = isCurrent ? xpExerciseFirstClear : xpExerciseReplay;
    final (levelBefore, levelAfter) = await _addXp(xp);
    return ExerciseOutcome(
      xpEarned: xp,
      scoreBefore: before,
      scoreAfter: after,
      advanced: advanced,
      levelBefore: levelBefore,
      levelAfter: levelAfter,
    );
  }

  /// Marks a topic's quiz as passed, unlocking the next topic. Returns the
  /// XP earned, which is only awarded the first time.
  Future<int> passQuiz(int topic) async {
    var firstTime = false;
    await _ensureProgress();
    await _db.runTransaction((tx) async {
      final snap = await tx.get(_progressDoc);
      final p = snap.exists ? UserProgress.fromFirestore(snap.data()!) : const UserProgress();
      if (p.isQuizPassed(topic)) return;
      firstTime = true;
      tx.set(_progressDoc, {
        'completedTopicsWithQuiz': FieldValue.arrayUnion([topic]),
        if (topic == p.topicIndex) ...{'currentTopicIndex': topic + 1, 'currentExerciseIndex': 0, 'currentScore': 0},
        'lastUpdated': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    });
    if (!firstTime) return 0;
    await _addXp(xpQuizPass);
    return xpQuizPass;
  }

  Future<List<LeaderboardEntry>> leaderboard({int limit = 50}) async {
    final snap = await _db
        .collection('users')
        .orderBy('currentLevel', descending: true)
        .orderBy('totalXP', descending: true)
        .limit(limit)
        .get();
    return [
      for (final d in snap.docs)
        LeaderboardEntry(
          uid: d.id,
          username: d.data()['username'] as String? ?? 'Learner',
          level: (d.data()['currentLevel'] as num?)?.toInt() ?? 1,
          xp: (d.data()['totalXP'] as num?)?.toInt() ?? 0,
          photoUrl: d.data()['photoUrl'] as String?,
        ),
    ];
  }

  Future<(int, int)> _addXp(int amount) async {
    var before = 1, after = 1;
    await _db.runTransaction((tx) async {
      final snap = await tx.get(_userDoc);
      final xp = (snap.data()?['totalXP'] as num?)?.toInt() ?? 0;
      before = (snap.data()?['currentLevel'] as num?)?.toInt() ?? levelForXp(xp);
      after = levelForXp(xp + amount);
      tx.update(_userDoc, {'totalXP': xp + amount, if (after > before) 'currentLevel': after});
    });
    return (before, after < before ? before : after);
  }

  /// Progress used to live in a document named from a hash of the uid,
  /// shared by up to 100 users. Copy it to `userProgress/{uid}` the first
  /// time, if it belongs to this user.
  Future<void> _ensureProgress() => _migration ??= _migrate().whenComplete(() => _migration = null);

  Future<void>? _migration;

  Future<void> _migrate() async {
    try {
      if ((await _progressDoc.get(const GetOptions(source: Source.server))).exists) return;
      final legacy = await _db
          .collection('userProgress')
          .doc(legacyProgressDocId(uid))
          .get(const GetOptions(source: Source.server));
      final owner = legacy.data()?['userId'];
      final data = owner is DocumentReference && owner.id == uid
          ? legacy.data()!
          : <String, dynamic>{
              'currentTopicIndex': 1,
              'currentExerciseIndex': 0,
              'currentScore': 0,
              'completedTopicsWithQuiz': <int>[],
            };
      await _progressDoc.set({...data, 'userId': _userDoc, 'lastUpdated': FieldValue.serverTimestamp()});
    } catch (e) {
      debugPrint('Could not prepare progress document: $e');
      rethrow;
    }
  }

  static Map<String, dynamic> _streakUpdate(Map<String, dynamic> data, DateTime now) => {
    'streak': nextStreak(
      current: (data['streak'] as num?)?.toInt() ?? 0,
      lastSignIn: (data['lastSignIn'] as Timestamp?)?.toDate(),
      now: now,
    ),
    'lastSignIn': Timestamp.fromDate(now),
  };

  static String _defaultUsername(String? email, String? displayName) {
    if (displayName != null && displayName.trim().isNotEmpty) return displayName.trim();
    if (email != null && email.contains('@')) return email.split('@').first;
    return 'learner';
  }
}
