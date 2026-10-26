import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../features/auth/sign_in_screen.dart';
import '../features/exercise/exercise_screen.dart';
import '../features/learn/learn_screen.dart';
import '../features/learn/videos_screen.dart';
import '../features/leaderboard/leaderboard_screen.dart';
import '../features/profile/achievements_screen.dart';
import '../features/profile/profile_screen.dart';
import '../features/progress/progress_screen.dart';
import 'providers.dart';
import 'shell.dart';

final routerProvider = Provider<GoRouter>((ref) {
  final auth = ValueNotifier<bool?>(null);
  // null while Firebase restores the session, so signing out (false) is a change.
  ref.listen(
    authStateProvider,
    (_, next) => auth.value = next.isLoading ? null : next.value != null,
    fireImmediately: true,
  );
  ref.onDispose(auth.dispose);

  return GoRouter(
    initialLocation: '/learn',
    refreshListenable: auth,
    redirect: (context, state) {
      final signedIn = ref.read(authStateProvider);
      if (signedIn.isLoading) return null;
      final atSignIn = state.matchedLocation == '/sign-in';
      if (signedIn.value == null) return atSignIn ? null : '/sign-in';
      return atSignIn ? '/learn' : null;
    },
    routes: [
      GoRoute(path: '/sign-in', builder: (_, _) => const SignInScreen()),
      StatefulShellRoute.indexedStack(
        builder: (context, state, shell) => AppShell(shell: shell),
        branches: [
          StatefulShellBranch(
            routes: [GoRoute(path: '/learn', builder: (_, _) => const LearnScreen())],
          ),
          StatefulShellBranch(
            routes: [GoRoute(path: '/progress', builder: (_, _) => const ProgressScreen())],
          ),
          StatefulShellBranch(
            routes: [GoRoute(path: '/leaderboard', builder: (_, _) => const LeaderboardScreen())],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/profile',
                builder: (_, _) => const ProfileScreen(),
                routes: [GoRoute(path: 'achievements', builder: (_, _) => const AchievementsScreen())],
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        path: '/topic/:topicId/videos',
        builder: (_, state) => VideosScreen(topicId: state.pathParameters['topicId']!),
      ),
      GoRoute(
        path: '/exercise/:topic/:index',
        pageBuilder: (_, state) => _fullscreen(
          ExerciseScreen.exercise(
            topicNumber: int.parse(state.pathParameters['topic']!),
            index: int.parse(state.pathParameters['index']!),
          ),
        ),
      ),
      GoRoute(
        path: '/quiz/:topic',
        pageBuilder: (_, state) =>
            _fullscreen(ExerciseScreen.quiz(topicNumber: int.parse(state.pathParameters['topic']!))),
      ),
    ],
  );
});

/// Lessons slide up over the app, like a modal.
Page<void> _fullscreen(Widget child) => CustomTransitionPage(
  child: child,
  fullscreenDialog: true,
  transitionsBuilder: (context, animation, _, child) => SlideTransition(
    position: Tween(
      begin: const Offset(0, 1),
      end: Offset.zero,
    ).chain(CurveTween(curve: Curves.easeOutCubic)).animate(animation),
    child: child,
  ),
);
