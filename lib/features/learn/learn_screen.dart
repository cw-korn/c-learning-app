import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../data/models.dart';
import '../../widgets/chunky.dart';
import '../../widgets/status.dart';

/// Face and ledge colors for each unit, cycling through the course.
const unitPalette = [
  (Color(0xFF6C5CE7), Color(0xFF5242C9)),
  (Color(0xFF14B8A6), Color(0xFF0E8F82)),
  (Color(0xFFFF7A59), Color(0xFFDB5A3A)),
  (Color(0xFFE056A0), Color(0xFFB83C80)),
  (Color(0xFF3B82F6), Color(0xFF2563D0)),
];

(Color, Color) unitColors(int topicNumber) => unitPalette[(topicNumber - 1) % unitPalette.length];

class LearnScreen extends ConsumerStatefulWidget {
  const LearnScreen({super.key});

  @override
  ConsumerState<LearnScreen> createState() => _LearnScreenState();
}

class _LearnScreenState extends ConsumerState<LearnScreen> {
  final _currentKey = GlobalKey();
  bool _scrolled = false;

  void _scrollToCurrent() {
    if (_scrolled) return;
    _scrolled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final ctx = _currentKey.currentContext;
      if (ctx != null) {
        Scrollable.ensureVisible(
          ctx,
          alignment: 0.4,
          duration: const Duration(milliseconds: 500),
          curve: Curves.easeOutCubic,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final course = ref.watch(courseProvider);
    final progress = ref.watch(progressProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Learn'), actions: const [StatsBar(), SizedBox(width: 12)]),
      body: switch ((course, progress)) {
        (AsyncData(value: final topics), AsyncData(value: final p)) => () {
          _scrollToCurrent();
          return RefreshIndicator(
            onRefresh: () => ref.refresh(courseProvider.future),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 48),
              children: [
                for (final t in topics)
                  PageWidth(
                    child: _Unit(course: t, progress: p, currentKey: _currentKey),
                  ),
              ],
            ),
          );
        }(),
        (AsyncError(:final error), _) || (_, AsyncError(:final error)) => ErrorState(
          message: 'Could not load the course.\n$error',
          onRetry: () => ref.invalidate(courseProvider),
        ),
        _ => const LoadingState(message: 'Loading your learning path…'),
      },
    );
  }
}

class _Unit extends StatelessWidget {
  const _Unit({required this.course, required this.progress, required this.currentKey});

  final TopicCourse course;
  final UserProgress progress;
  final GlobalKey currentKey;

  @override
  Widget build(BuildContext context) {
    final topic = course.topic;
    final unlocked = progress.isTopicUnlocked(topic.number);
    final (face, shade) = unitColors(topic.number);
    final exercises = course.exercises;

    return Padding(
      padding: const EdgeInsets.only(bottom: 24),
      child: Column(
        children: [
          _UnitBanner(
            topic: topic,
            face: unlocked ? face : context.colors.locked,
            shade: unlocked ? shade : context.colors.lockedShade,
            unlocked: unlocked,
            fraction: progress.topicFraction(topic.number, exercises.length),
          ),
          const SizedBox(height: 28),
          for (var i = 0; i < exercises.length; i++)
            _PathRow(
              index: i,
              child: _ExerciseNode(
                key: progress.isCurrentExercise(topic.number, i) ? currentKey : null,
                topic: topic,
                exercise: exercises[i],
                index: i,
                count: exercises.length,
                progress: progress,
              ),
            ),
          _PathRow(
            index: exercises.length,
            child: _QuizNode(topic: topic, progress: progress),
          ),
        ],
      ),
    );
  }
}

/// Offsets path nodes left and right so the path winds down the page.
class _PathRow extends StatelessWidget {
  const _PathRow({required this.index, required this.child});

  final int index;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final dx = math.sin(index * math.pi / 3) * 70;
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Transform.translate(offset: Offset(dx, 0), child: child),
    );
  }
}

class _UnitBanner extends StatelessWidget {
  const _UnitBanner({
    required this.topic,
    required this.face,
    required this.shade,
    required this.unlocked,
    required this.fraction,
  });

  final Topic topic;
  final Color face;
  final Color shade;
  final bool unlocked;
  final double fraction;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final ink = unlocked ? Colors.white : context.colors.muted;
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 18, 16, 18),
      decoration: BoxDecoration(
        color: face,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [BoxShadow(color: shade, offset: const Offset(0, 5))],
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'UNIT ${topic.number}',
                  style: t.labelLarge?.copyWith(color: ink.withValues(alpha: 0.8), letterSpacing: 1.4),
                ),
                const SizedBox(height: 2),
                Text(topic.title, style: t.titleLarge?.copyWith(color: ink)),
                if (topic.description.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(topic.description, style: t.bodyMedium?.copyWith(color: ink.withValues(alpha: 0.9))),
                ],
                const SizedBox(height: 12),
                if (unlocked)
                  Row(
                    children: [
                      Expanded(
                        child: ChunkyProgressBar(value: fraction, color: Colors.white, height: 12),
                      ),
                      const SizedBox(width: 10),
                      Text('${(fraction * 100).round()}%', style: t.labelLarge?.copyWith(color: ink)),
                    ],
                  )
                else
                  Row(
                    children: [
                      Icon(Icons.lock_rounded, size: 16, color: ink),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          'Pass the Unit ${topic.number - 1} quiz to unlock',
                          style: t.labelLarge?.copyWith(color: ink),
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Tooltip(
            message: 'Intro videos',
            child: Material(
              color: Colors.white.withValues(alpha: unlocked ? 0.22 : 0.5),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              child: InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: () => context.push('/topic/${topic.id}/videos'),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Icon(Icons.smart_display_rounded, color: ink, size: 28),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

enum _NodeState { locked, current, done }

/// A round, raised path button.
class _PathButton extends StatefulWidget {
  const _PathButton({
    required this.state,
    required this.face,
    required this.shade,
    required this.icon,
    required this.label,
    required this.onTap,
    this.ring,
    this.size = 76,
  });

  final _NodeState state;
  final Color face;
  final Color shade;
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final double? ring;
  final double size;

  @override
  State<_PathButton> createState() => _PathButtonState();
}

class _PathButtonState extends State<_PathButton> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final (face, shade, ink) = switch (widget.state) {
      _NodeState.locked => (c.locked, c.lockedShade, c.muted),
      _NodeState.done => (c.xp, const Color(0xFFDB8E00), Colors.white),
      _NodeState.current => (widget.face, widget.shade, Colors.white),
    };
    final s = widget.size;
    Widget button = AnimatedContainer(
      duration: const Duration(milliseconds: 70),
      width: s,
      height: s - 6,
      margin: EdgeInsets.only(top: _down ? 6 : 0, bottom: _down ? 0 : 6),
      decoration: BoxDecoration(
        color: face,
        borderRadius: BorderRadius.all(Radius.elliptical(s, s - 6)),
        boxShadow: _down ? null : [BoxShadow(color: shade, offset: const Offset(0, 6))],
      ),
      alignment: Alignment.center,
      child: Icon(widget.icon, color: ink, size: s * 0.42),
    );
    if (widget.ring != null) {
      button = Stack(
        alignment: Alignment.center,
        children: [
          SizedBox(
            width: s + 22,
            height: s + 22,
            child: CircularProgressIndicator(
              value: widget.ring,
              strokeWidth: 7,
              strokeCap: StrokeCap.round,
              color: widget.face,
              backgroundColor: c.locked,
            ),
          ),
          button,
        ],
      );
    }
    return Semantics(
      button: true,
      label: widget.label,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: GestureDetector(
          onTapDown: (_) => setState(() => _down = true),
          onTapCancel: () => setState(() => _down = false),
          onTapUp: (_) {
            setState(() => _down = false);
            widget.onTap();
          },
          child: button,
        ),
      ),
    );
  }
}

class _ExerciseNode extends StatelessWidget {
  const _ExerciseNode({
    super.key,
    required this.topic,
    required this.exercise,
    required this.index,
    required this.count,
    required this.progress,
  });

  final Topic topic;
  final Exercise exercise;
  final int index;
  final int count;
  final UserProgress progress;

  @override
  Widget build(BuildContext context) {
    final current = progress.isCurrentExercise(topic.number, index);
    final done = progress.isExerciseCompleted(topic.number, index);
    final unlocked = progress.isExerciseUnlocked(topic.number, index);
    final state = done ? _NodeState.done : (unlocked ? _NodeState.current : _NodeState.locked);
    final (face, shade) = unitColors(topic.number);

    final node = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (current) _StartBubble(color: face, label: progress.score > 0 ? 'CONTINUE' : 'START'),
        _PathButton(
          state: state,
          face: face,
          shade: shade,
          icon: done ? Icons.check_rounded : (unlocked ? Icons.code_rounded : Icons.lock_rounded),
          label:
              '${exercise.title}, ${done
                  ? 'completed'
                  : unlocked
                  ? 'available'
                  : 'locked'}',
          ring: current ? progress.score / UserProgress.masteryTarget : null,
          onTap: () => _showDetails(context, state, current),
        ),
        const SizedBox(height: 6),
        SizedBox(
          width: 150,
          child: Text(
            exercise.title,
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.labelLarge
                ?.copyWith(color: state == _NodeState.locked ? context.colors.muted : null),
          ),
        ),
      ],
    );
    return node;
  }

  void _showDetails(BuildContext context, _NodeState state, bool current) {
    final (face, _) = unitColors(topic.number);
    showNodeSheet(
      context,
      color: state == _NodeState.locked ? context.colors.muted : face,
      eyebrow: 'Unit ${topic.number} · Exercise ${index + 1} of $count',
      title: exercise.title,
      body: switch (state) {
        _NodeState.locked => const Text('Master the exercises before this one to unlock it.'),
        _NodeState.done => const Text('Mastered! Practice again any time for +15 XP.'),
        _NodeState.current => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: ChunkyProgressBar(value: progress.score / UserProgress.masteryTarget, color: face),
                ),
                const SizedBox(width: 12),
                Text('${progress.score}/${UserProgress.masteryTarget}', style: Theme.of(context).textTheme.labelLarge),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              'Earn ${UserProgress.masteryTarget} mastery points to move on. '
              'Questions get harder as you go — now at ${progress.difficulty.label}.',
            ),
          ],
        ),
      },
      action: state == _NodeState.locked
          ? null
          : current
          ? '${progress.score > 0 ? 'Continue' : 'Start'} · +30 XP'
          : 'Practice · +15 XP',
      onAction: () => context.push('/exercise/${topic.number}/$index'),
    );
  }
}

class _QuizNode extends StatelessWidget {
  const _QuizNode({required this.topic, required this.progress});

  final Topic topic;
  final UserProgress progress;

  @override
  Widget build(BuildContext context) {
    final unlocked = progress.isTopicUnlocked(topic.number);
    final passed = progress.isQuizPassed(topic.number);
    final state = passed ? _NodeState.done : (unlocked ? _NodeState.current : _NodeState.locked);
    final (face, shade) = unitColors(topic.number);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _PathButton(
          state: state,
          face: face,
          shade: shade,
          size: 92,
          icon: passed ? Icons.emoji_events_rounded : (unlocked ? Icons.workspace_premium_rounded : Icons.lock_rounded),
          label:
              'Unit ${topic.number} quiz, ${passed
                  ? 'passed'
                  : unlocked
                  ? 'available'
                  : 'locked'}',
          onTap: () => showNodeSheet(
            context,
            color: unlocked ? face : context.colors.muted,
            eyebrow: 'Unit ${topic.number} · Final quiz',
            title: passed ? 'Quiz passed' : 'Unit ${topic.number} quiz',
            body: Text(switch (state) {
              _NodeState.locked => 'Pass the previous unit to unlock this quiz.',
              _NodeState.done => 'You passed this quiz. Retake it any time to stay sharp.',
              _NodeState.current => 'Answer every question correctly to pass and unlock the next unit. No hints until the end — you can take it any time.',
            }),
            action: unlocked ? (passed ? 'Retake quiz' : 'Take quiz · +200 XP') : null,
            onAction: () => context.push('/quiz/${topic.number}'),
          ),
        ),
        const SizedBox(height: 6),
        Text('Unit quiz', style: Theme.of(context).textTheme.labelLarge),
      ],
    );
  }
}

class _StartBubble extends StatelessWidget {
  const _StartBubble({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child:
          Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: BoxDecoration(
                  color: context.colors.card,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: context.colors.border, width: 2),
                ),
                child: Text(label, style: Theme.of(context).textTheme.labelLarge?.copyWith(color: color)),
              )
              .animate(onPlay: (a) => a.repeat(reverse: true))
              .moveY(begin: 0, end: -6, duration: 700.ms, curve: Curves.easeInOut),
    );
  }
}

Future<void> showNodeSheet(
  BuildContext context, {
  required Color color,
  required String eyebrow,
  required String title,
  required Widget body,
  String? action,
  VoidCallback? onAction,
}) {
  final t = Theme.of(context).textTheme;
  return showModalBottomSheet(
    context: context,
    showDragHandle: true,
    useRootNavigator: true,
    backgroundColor: context.colors.card,
    constraints: const BoxConstraints(maxWidth: 560),
    builder: (sheet) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(eyebrow.toUpperCase(), style: t.labelLarge?.copyWith(color: color, letterSpacing: 1.2)),
            const SizedBox(height: 4),
            Text(title, style: t.headlineSmall),
            const SizedBox(height: 12),
            DefaultTextStyle.merge(style: t.bodyLarge, child: body),
            const SizedBox(height: 20),
            if (action != null)
              ChunkyButton(
                label: action,
                onPressed: () {
                  Navigator.of(sheet).pop();
                  onAction?.call();
                },
              ),
          ],
        ),
      ),
    ),
  );
}
