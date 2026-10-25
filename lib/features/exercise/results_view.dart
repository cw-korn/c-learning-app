import 'package:confetti/confetti.dart';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../../app/theme.dart';
import '../../data/models.dart';
import '../../data/rules.dart';
import '../../data/user_repository.dart';
import '../../widgets/chunky.dart';
import '../../widgets/code.dart';

class SessionResult {
  SessionResult.exercise({
    required this.correct,
    required this.total,
    required ExerciseOutcome outcome,
    required bool isCurrent,
  }) : isQuiz = false,
       passed = true,
       xp = outcome.xpEarned,
       scoreBefore = isCurrent ? outcome.scoreBefore : null,
       scoreAfter = isCurrent ? outcome.scoreAfter : null,
       mastered = outcome.advanced,
       levelBefore = outcome.levelBefore,
       levelAfter = outcome.levelAfter,
       topicNumber = null;

  SessionResult.quiz({
    required this.correct,
    required this.total,
    required this.passed,
    required this.xp,
    required this.levelBefore,
    required this.levelAfter,
    required int this.topicNumber,
  }) : isQuiz = true,
       scoreBefore = null,
       scoreAfter = null,
       mastered = false;

  final bool isQuiz;
  final int correct;
  final int total;
  final bool passed;
  final int xp;
  final int? scoreBefore;
  final int? scoreAfter;
  final bool mastered;
  final int levelBefore;
  final int levelAfter;
  final int? topicNumber;

  bool get leveledUp => levelAfter > levelBefore;
  bool get celebrate => mastered || leveledUp || (isQuiz && passed) || (!isQuiz && correct == total);
}

class ReviewItem {
  const ReviewItem({required this.prompt, required this.given, required this.solution, required this.correct});
  final String prompt;
  final String given;
  final String solution;
  final bool correct;
}

class ResultsView extends StatefulWidget {
  const ResultsView({
    super.key,
    required this.result,
    required this.review,
    required this.onRetry,
    required this.onDone,
  });

  final SessionResult result;
  final List<ReviewItem> review;
  final VoidCallback onRetry;
  final VoidCallback onDone;

  @override
  State<ResultsView> createState() => _ResultsViewState();
}

class _ResultsViewState extends State<ResultsView> {
  final _confetti = ConfettiController(duration: const Duration(seconds: 2));

  @override
  void initState() {
    super.initState();
    if (widget.result.celebrate) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _confetti.play());
    }
  }

  @override
  void dispose() {
    _confetti.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final r = widget.result;
    final c = context.colors;
    final t = Theme.of(context).textTheme;
    final failedQuiz = r.isQuiz && !r.passed;

    final (headline, sub, image) = switch (r) {
      _ when failedQuiz => (
        'So close!',
        'You need every answer right to pass. Review below and try again.',
        'assets/cats/cat_level_5.png',
      ),
      _ when r.isQuiz => (
        'Unit ${r.topicNumber} complete!',
        r.xp > 0 ? 'The next unit is unlocked.' : 'Still sharp. Nice retake!',
        'assets/cats/cat_topic_${r.topicNumber!.clamp(1, 4)}.png',
      ),
      _ when r.mastered => ('Exercise mastered!', 'On to the next one.', 'assets/cats/cat_level_10.png'),
      _ when r.correct == r.total => ('Perfect session!', 'Every answer right.', 'assets/cats/cat_level_15.png'),
      _ => ('Session complete', 'Every session counts. Keep it up!', 'assets/cats/cat_level_5.png'),
    };

    return Stack(
      children: [
        SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 24, 20, 24),
          child: PageWidth(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Image.asset(image, height: 180).animate().scale(curve: Curves.elasticOut, duration: 900.ms),
                const SizedBox(height: 12),
                Text(
                  headline,
                  textAlign: TextAlign.center,
                  style: t.headlineMedium?.copyWith(color: failedQuiz ? c.danger : c.xp),
                ),
                const SizedBox(height: 6),
                Text(
                  sub,
                  textAlign: TextAlign.center,
                  style: t.bodyLarge?.copyWith(color: c.muted),
                ),
                const SizedBox(height: 24),
                Row(
                  children: [
                    Expanded(
                      child: _StatTile(label: 'XP', value: '+${r.xp}', icon: Icons.bolt_rounded, color: c.xp, delay: 0),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _StatTile(
                        label: r.isQuiz ? 'Score' : 'Accuracy',
                        value: r.isQuiz ? '${r.correct}/${r.total}' : '${(100 * r.correct / r.total).round()}%',
                        icon: Icons.track_changes_rounded,
                        color: failedQuiz ? c.danger : c.success,
                        delay: 1,
                      ),
                    ),
                  ],
                ),
                if (r.scoreBefore != null) ...[
                  const SizedBox(height: 12),
                  _MasteryTile(before: r.scoreBefore!, after: r.scoreAfter!, mastered: r.mastered),
                ],
                if (r.leveledUp) ...[
                  const SizedBox(height: 12),
                  ChunkyCard(
                    color: c.brand,
                    borderColor: c.brandShade,
                    child: Row(
                      children: [
                        const Icon(Icons.shield_rounded, color: Colors.white, size: 36),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Text(
                            'Level up! You reached level ${r.levelAfter}.',
                            style: t.titleMedium?.copyWith(color: Colors.white),
                          ),
                        ),
                      ],
                    ),
                  ).animate(delay: 500.ms).fadeIn().shake(hz: 3, rotation: 0.02),
                ],
                const SizedBox(height: 28),
                if (widget.review.any((i) => !i.correct)) ...[
                  Text('Review', style: t.titleLarge),
                  const SizedBox(height: 12),
                  for (final item in widget.review) _ReviewTile(item: item),
                  const SizedBox(height: 16),
                ],
                ChunkyButton(label: 'Continue', style: ChunkyStyle.success, onPressed: widget.onDone),
                const SizedBox(height: 12),
                ChunkyButton(
                  label: failedQuiz ? 'Try the quiz again' : 'Practice again',
                  style: ChunkyStyle.neutral,
                  onPressed: widget.onRetry,
                ),
              ],
            ),
          ),
        ),
        Align(
          alignment: Alignment.topCenter,
          child: ConfettiWidget(
            confettiController: _confetti,
            blastDirectionality: BlastDirectionality.explosive,
            numberOfParticles: 30,
            maxBlastForce: 30,
            minBlastForce: 10,
            gravity: 0.25,
            colors: [c.brand, c.xp, c.success, c.streak, const Color(0xFFE056A0)],
          ),
        ),
      ],
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
    required this.delay,
  });

  final String label;
  final String value;
  final IconData icon;
  final Color color;
  final int delay;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return ChunkyCard(
      borderColor: color,
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          Container(
            width: double.infinity,
            color: color,
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Text(
              label.toUpperCase(),
              textAlign: TextAlign.center,
              style: t.labelLarge?.copyWith(color: Colors.white),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 14),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, color: color),
                const SizedBox(width: 6),
                Text(value, style: t.headlineSmall?.copyWith(color: color)),
              ],
            ),
          ),
        ],
      ),
    ).animate(delay: (250 + 150 * delay).ms).fadeIn().slideY(begin: 0.3, end: 0);
  }
}

class _MasteryTile extends StatelessWidget {
  const _MasteryTile({required this.before, required this.after, required this.mastered});

  final int before;
  final int after;
  final bool mastered;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = Theme.of(context).textTheme;
    const target = UserProgress.masteryTarget;
    final delta = after - before;
    return ChunkyCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.star_rounded, color: c.xp),
              const SizedBox(width: 6),
              Text('Mastery', style: t.titleMedium),
              const Spacer(),
              Text(
                '${delta >= 0 ? '+' : ''}$delta  ·  $after/$target',
                style: t.titleMedium?.copyWith(color: delta >= 0 ? c.successShade : c.dangerShade),
              ),
            ],
          ),
          const SizedBox(height: 10),
          TweenAnimationBuilder<double>(
            tween: Tween(begin: before / target, end: after / target),
            duration: const Duration(milliseconds: 1200),
            curve: Curves.easeOutCubic,
            builder: (_, v, _) => ChunkyProgressBar(value: v, color: c.xp),
          ),
          if (!mastered) ...[
            const SizedBox(height: 8),
            Text(
              '${target - after} more points to master this exercise '
              '(about ${((target - after) / pointsPerAnswer).ceil()} correct answers).',
              style: t.bodyMedium?.copyWith(color: c.muted),
            ),
          ],
        ],
      ),
    ).animate(delay: 550.ms).fadeIn().slideY(begin: 0.3, end: 0);
  }
}

class _ReviewTile extends StatelessWidget {
  const _ReviewTile({required this.item});
  final ReviewItem item;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = Theme.of(context).textTheme;
    final prompt = splitPrompt(item.prompt.replaceAll(RegExp(r'\[BLANK(_\d+)?\]'), '____'));
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: ChunkyCard(
        borderColor: item.correct ? c.success.withValues(alpha: 0.5) : c.danger.withValues(alpha: 0.5),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  item.correct ? Icons.check_circle_rounded : Icons.cancel_rounded,
                  color: item.correct ? c.success : c.danger,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(prompt.prompt.isEmpty ? 'Complete the code' : prompt.prompt, style: t.titleMedium),
                ),
              ],
            ),
            if (prompt.code != null) ...[const SizedBox(height: 10), CodeWindow(code: prompt.code!, fontSize: 13)],
            const SizedBox(height: 10),
            if (!item.correct)
              Text.rich(
                TextSpan(
                  children: [
                    TextSpan(
                      text: 'You: ',
                      style: t.labelLarge?.copyWith(color: c.muted),
                    ),
                    TextSpan(
                      text: item.given,
                      style: codeStyle(size: 14, color: c.dangerShade),
                    ),
                  ],
                ),
              ),
            Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: 'Answer: ',
                    style: t.labelLarge?.copyWith(color: c.muted),
                  ),
                  TextSpan(
                    text: item.solution,
                    style: codeStyle(size: 14, color: c.successShade),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
