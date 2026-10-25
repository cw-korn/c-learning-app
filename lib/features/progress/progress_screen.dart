import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../data/models.dart';
import '../../widgets/chunky.dart';
import '../../widgets/status.dart';
import '../learn/learn_screen.dart' show unitColors;

class ProgressScreen extends ConsumerWidget {
  const ProgressScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final course = ref.watch(courseProvider);
    final progress = ref.watch(progressProvider);
    final profile = ref.watch(profileProvider).value;

    return Scaffold(
      appBar: AppBar(title: const Text('Progress')),
      body: switch ((course, progress)) {
        (AsyncData(value: final units), AsyncData(value: final p)) => ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
          children: [
            PageWidth(
              child: _Overview(units: units, progress: p),
            ),
            const SizedBox(height: 16),
            PageWidth(
              child: _CurrentExercise(units: units, progress: p),
            ),
            const SizedBox(height: 16),
            if (profile != null)
              PageWidth(
                child: _StatsGrid(profile: profile, progress: p),
              ),
            const SizedBox(height: 24),
            PageWidth(child: Text('Units', style: Theme.of(context).textTheme.titleLarge)),
            const SizedBox(height: 12),
            for (final u in units)
              PageWidth(
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: _UnitRow(unit: u, progress: p),
                ),
              ),
          ],
        ),
        (AsyncError(:final error), _) || (_, AsyncError(:final error)) => ErrorState(
          message: 'Could not load progress.\n$error',
          onRetry: () => ref.invalidate(courseProvider),
        ),
        _ => const LoadingState(),
      },
    );
  }
}

double courseFraction(List<TopicCourse> units, UserProgress p) {
  if (units.isEmpty) return 0;
  final sum = units.fold(0.0, (s, u) => s + p.topicFraction(u.topic.number, u.exercises.length));
  return sum / units.length;
}

class _Overview extends StatelessWidget {
  const _Overview({required this.units, required this.progress});

  final List<TopicCourse> units;
  final UserProgress progress;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = Theme.of(context).textTheme;
    final fraction = courseFraction(units, progress);
    final passed = progress.completedQuizzes.length;
    return ChunkyCard(
      padding: const EdgeInsets.all(20),
      child: Row(
        children: [
          SizedBox(
            width: 108,
            height: 108,
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: fraction),
              duration: const Duration(milliseconds: 1000),
              curve: Curves.easeOutCubic,
              builder: (_, v, _) => Stack(
                fit: StackFit.expand,
                children: [
                  CircularProgressIndicator(
                    value: v,
                    strokeWidth: 12,
                    strokeCap: StrokeCap.round,
                    color: c.brand,
                    backgroundColor: c.locked,
                  ),
                  Center(child: Text('${(v * 100).round()}%', style: t.headlineSmall)),
                ],
              ),
            ),
          ),
          const SizedBox(width: 20),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Course progress', style: t.titleLarge),
                const SizedBox(height: 4),
                Text('$passed of ${units.length} units passed', style: t.bodyLarge?.copyWith(color: c.muted)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CurrentExercise extends StatelessWidget {
  const _CurrentExercise({required this.units, required this.progress});

  final List<TopicCourse> units;
  final UserProgress progress;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = Theme.of(context).textTheme;
    final unit = units.where((u) => u.topic.number == progress.topicIndex).firstOrNull;
    final exercise = unit != null && progress.exerciseIndex < unit.exercises.length
        ? unit.exercises[progress.exerciseIndex]
        : null;

    if (unit == null) {
      return ChunkyCard(
        child: Row(
          children: [
            Icon(Icons.celebration_rounded, color: c.xp, size: 36),
            const SizedBox(width: 14),
            Expanded(child: Text('You finished every unit. Amazing work!', style: t.titleMedium)),
          ],
        ),
      );
    }

    final (face, _) = unitColors(unit.topic.number);
    final score = progress.score;
    return ChunkyCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('UP NEXT · UNIT ${unit.topic.number}', style: t.labelLarge?.copyWith(color: face, letterSpacing: 1.2)),
          const SizedBox(height: 4),
          Text(exercise?.title ?? 'Unit ${unit.topic.number} quiz', style: t.headlineSmall),
          const SizedBox(height: 16),
          if (exercise != null) ...[
            Row(
              children: [
                Text('Mastery', style: t.titleSmall),
                const Spacer(),
                Text('$score/${UserProgress.masteryTarget}', style: t.titleSmall?.copyWith(color: c.xp)),
              ],
            ),
            const SizedBox(height: 8),
            _DifficultyLadder(score: score),
            const SizedBox(height: 16),
          ] else
            Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: Text(
                'All exercises mastered. Pass the quiz to unlock the next unit.',
                style: t.bodyLarge?.copyWith(color: c.muted),
              ),
            ),
          ChunkyButton(
            label: exercise == null ? 'Take the quiz' : (score > 0 ? 'Continue' : 'Start'),
            icon: Icons.play_arrow_rounded,
            onPressed: () => context.push(
              exercise == null
                  ? '/quiz/${unit.topic.number}'
                  : '/exercise/${unit.topic.number}/${progress.exerciseIndex}',
            ),
          ),
        ],
      ),
    );
  }
}

/// The mastery bar split into the three difficulty bands.
class _DifficultyLadder extends StatelessWidget {
  const _DifficultyLadder({required this.score});
  final int score;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = Theme.of(context).textTheme;
    final bands = [('Easy', 0, 10, c.success), ('Medium', 11, 20, c.xp), ('Hard', 21, 30, c.danger)];
    return Row(
      children: [
        for (final (i, (name, lo, hi, color)) in bands.indexed) ...[
          if (i > 0) const SizedBox(width: 6),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ChunkyProgressBar(
                  value: ((score - lo + (i == 0 ? 0 : 1)) / (hi - lo + (i == 0 ? 0 : 1))).clamp(0, 1),
                  color: color,
                  height: 12,
                ),
                const SizedBox(height: 4),
                Text(
                  name,
                  style: t.labelMedium?.copyWith(
                    color: Difficulty.forScore(score).label == name ? color : c.muted,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _StatsGrid extends StatelessWidget {
  const _StatsGrid({required this.profile, required this.progress});

  final UserProfile profile;
  final UserProgress progress;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final tiles = [
      (Icons.local_fire_department_rounded, '${profile.streak}', 'Day streak', c.streak),
      (Icons.bolt_rounded, '${profile.totalXp}', 'Total XP', c.xp),
      (Icons.shield_rounded, '${profile.level}', 'Level', c.brand),
      (Icons.emoji_events_rounded, '${progress.completedQuizzes.length}', 'Quizzes passed', c.success),
    ];
    return LayoutBuilder(
      builder: (context, box) {
        final columns = box.maxWidth > 520 ? 4 : 2;
        final width = (box.maxWidth - 12 * (columns - 1)) / columns;
        return Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            for (final (i, (icon, value, label, color)) in tiles.indexed)
              SizedBox(
                width: width,
                child: ChunkyCard(
                  child: Row(
                    children: [
                      Icon(icon, color: color, size: 30),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(value, style: Theme.of(context).textTheme.titleLarge),
                            Text(
                              label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context).textTheme.bodySmall?.copyWith(color: c.muted),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ).animate(delay: (60 * i).ms).fadeIn().slideY(begin: 0.2, end: 0),
              ),
          ],
        );
      },
    );
  }
}

class _UnitRow extends StatelessWidget {
  const _UnitRow({required this.unit, required this.progress});

  final TopicCourse unit;
  final UserProgress progress;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = Theme.of(context).textTheme;
    final n = unit.topic.number;
    final unlocked = progress.isTopicUnlocked(n);
    final passed = progress.isQuizPassed(n);
    final fraction = progress.topicFraction(n, unit.exercises.length);
    final (face, _) = unitColors(n);
    final status = passed
        ? ('Passed', c.success)
        : unlocked
        ? ('In progress', face)
        : ('Locked', c.muted);
    return ChunkyCard(
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: unlocked ? face : c.locked, borderRadius: BorderRadius.circular(12)),
            child: passed
                ? const Icon(Icons.check_rounded, color: Colors.white)
                : Text('$n', style: t.titleLarge?.copyWith(color: unlocked ? Colors.white : c.muted)),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(unit.topic.title, style: t.titleMedium, maxLines: 1, overflow: TextOverflow.ellipsis),
                    ),
                    Text(
                      status.$1,
                      style: t.labelMedium?.copyWith(color: status.$2, fontWeight: FontWeight.w800),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                ChunkyProgressBar(value: fraction, color: passed ? c.success : face, height: 10),
                const SizedBox(height: 4),
                Text('${unit.exercises.length} exercises · quiz', style: t.bodySmall?.copyWith(color: c.muted)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
