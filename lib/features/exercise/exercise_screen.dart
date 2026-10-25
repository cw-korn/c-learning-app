import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../data/models.dart';
import '../../data/rules.dart';
import '../../widgets/chunky.dart';
import '../../widgets/status.dart';
import 'question_views.dart';
import 'results_view.dart';

/// Runs one exercise session or a unit quiz.
///
/// Exercises give feedback after every answer and move the learner toward
/// 30 mastery points. Quizzes stay silent until the end and need every
/// answer right to pass.
class ExerciseScreen extends ConsumerStatefulWidget {
  const ExerciseScreen.exercise({super.key, required this.topicNumber, required int this.index}) : isQuiz = false;
  const ExerciseScreen.quiz({super.key, required this.topicNumber}) : isQuiz = true, index = null;

  final int topicNumber;
  final int? index;
  final bool isQuiz;

  @override
  ConsumerState<ExerciseScreen> createState() => _ExerciseScreenState();
}

class _Answer {
  _Answer(this.question);
  final Question question;
  int? choice;
  String text = '';
  Map<int, int> placed = {};
  bool? correct;

  bool get ready => switch (question) {
    MultipleChoiceQuestion() => choice != null,
    FillInBlankQuestion() => text.trim().isNotEmpty,
    DragDropQuestion q => placed.length >= q.correctAnswers.length,
  };

  bool evaluate() => correct = switch (question) {
    MultipleChoiceQuestion q => choice == q.correctIndex,
    FillInBlankQuestion q => q.check(text),
    DragDropQuestion q => q.check(placed),
  };

  /// The right answer, as shown after a mistake.
  String get solution => switch (question) {
    MultipleChoiceQuestion q => q.correctChoice,
    FillInBlankQuestion q => q.answers.isEmpty ? '' : q.answers.join('  or  '),
    DragDropQuestion q => [
      for (final k in q.correctAnswers.keys.toList()..sort()) q.options[q.correctAnswers[k]!],
    ].join(', '),
  };

  String get given => switch (question) {
    MultipleChoiceQuestion q => choice == null ? '—' : q.choices[choice!],
    FillInBlankQuestion() => text.trim().isEmpty ? '—' : text.trim(),
    DragDropQuestion q => [for (final k in placed.keys.toList()..sort()) q.options[placed[k]!]].join(', '),
  };
}

enum _Phase { loading, answering, feedback, saving, done, error }

class _ExerciseScreenState extends ConsumerState<ExerciseScreen> {
  _Phase _phase = _Phase.loading;
  String? _error;
  String _title = '';
  bool _isCurrent = false;
  int _startScore = 0;
  List<_Answer> _answers = [];
  int _i = 0;
  SessionResult? _result;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _phase = _Phase.loading;
      _error = null;
      _i = 0;
    });
    try {
      final content = ref.read(contentProvider);
      final course = await ref.read(courseProvider.future);
      final unit = course.firstWhere((c) => c.topic.number == widget.topicNumber);
      final progress = await ref.read(progressProvider.future);
      final List<Question> questions;
      if (widget.isQuiz) {
        _title = 'Unit ${widget.topicNumber} quiz';
        questions = await content.quiz(unit.topic.id);
      } else {
        final exercise = unit.exercises[widget.index!];
        _title = exercise.title;
        _isCurrent = progress.isCurrentExercise(widget.topicNumber, widget.index!);
        _startScore = _isCurrent ? progress.score : 0;
        questions = await content.exerciseSession(exercise.id, difficulty: _isCurrent ? progress.difficulty : null);
      }
      if (questions.isEmpty) throw StateError('No questions found here yet.');
      if (!mounted) return;
      setState(() {
        _answers = [for (final q in questions) _Answer(q)];
        _phase = _Phase.answering;
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _phase = _Phase.error;
          _error = '$e';
        });
      }
    }
  }

  _Answer get _current => _answers[_i];

  void _check() {
    if (!_current.ready || _phase != _Phase.answering) return;
    final right = _current.evaluate();
    if (widget.isQuiz) {
      _next();
      return;
    }
    right ? HapticFeedback.mediumImpact() : HapticFeedback.heavyImpact();
    setState(() => _phase = _Phase.feedback);
  }

  void _next() {
    if (_i < _answers.length - 1) {
      setState(() {
        _i++;
        _phase = _Phase.answering;
      });
    } else {
      _finish();
    }
  }

  Future<void> _finish() async {
    setState(() => _phase = _Phase.saving);
    final repo = ref.read(userRepoProvider);
    final correct = _answers.where((a) => a.correct == true).length;
    try {
      if (widget.isQuiz) {
        final passed = correct == _answers.length;
        final levelBefore = ref.read(profileProvider).value?.level ?? 1;
        final xp = passed && repo != null ? await repo.passQuiz(widget.topicNumber) : 0;
        _result = SessionResult.quiz(
          correct: correct,
          total: _answers.length,
          passed: passed,
          xp: xp,
          levelBefore: levelBefore,
          levelAfter: levelForXp((ref.read(profileProvider).value?.totalXp ?? 0) + xp),
          topicNumber: widget.topicNumber,
        );
      } else {
        final delta = _answers.fold(0, (sum, a) => sum + (a.correct == true ? pointsPerAnswer : -pointsPerAnswer));
        final outcome = await repo!.finishExercise(isCurrent: _isCurrent, scoreDelta: delta);
        _result = SessionResult.exercise(
          correct: correct,
          total: _answers.length,
          outcome: outcome,
          isCurrent: _isCurrent,
        );
      }
      if (mounted) setState(() => _phase = _Phase.done);
    } catch (e) {
      if (mounted) {
        setState(() {
          _phase = _Phase.error;
          _error = 'Could not save your progress: $e';
        });
      }
    }
  }

  Future<void> _close() async {
    final inProgress = _phase == _Phase.answering || _phase == _Phase.feedback;
    if (inProgress && _i + (_phase == _Phase.feedback ? 1 : 0) > 0) {
      final quit = await showDialog<bool>(
        context: context,
        builder: (d) => AlertDialog(
          title: const Text('Quit this session?'),
          content: const Text("You'll lose the answers from this session."),
          actions: [
            TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Keep going')),
            TextButton(onPressed: () => Navigator.pop(d, true), child: const Text('Quit')),
          ],
        ),
      );
      if (quit != true) return;
    }
    if (mounted) context.pop();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: _phase == _Phase.done || _phase == _Phase.error || _phase == _Phase.loading,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _close();
      },
      child: CallbackShortcuts(
        bindings: {
          const SingleActivator(LogicalKeyboardKey.enter): () {
            if (_phase == _Phase.answering) _check();
            if (_phase == _Phase.feedback) _next();
          },
        },
        child: Focus(
          autofocus: true,
          child: Scaffold(
            body: SafeArea(
              child: switch (_phase) {
                _Phase.loading => const LoadingState(message: 'Picking your questions…'),
                _Phase.saving => const LoadingState(message: 'Saving your progress…'),
                _Phase.error => Column(
                  children: [
                    _TopBar(onClose: () => context.pop(), fraction: 0),
                    Expanded(
                      child: ErrorState(message: _error ?? 'Something went wrong.', onRetry: _load),
                    ),
                  ],
                ),
                _Phase.done => ResultsView(
                  result: _result!,
                  review: [
                    for (final a in _answers)
                      ReviewItem(
                        prompt: a.question.text,
                        given: a.given,
                        solution: a.solution,
                        correct: a.correct == true,
                      ),
                  ],
                  onRetry: _load,
                  onDone: () => context.pop(),
                ),
                _ => _buildQuestion(context),
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildQuestion(BuildContext context) {
    final a = _current;
    final feedback = _phase == _Phase.feedback;
    final verdict = feedback ? a.correct : null;
    final answered = _i + (feedback ? 1 : 0);

    final view = switch (a.question) {
      MultipleChoiceQuestion q => MultipleChoiceView(
        question: q,
        selected: a.choice,
        verdict: verdict,
        onSelect: (i) => setState(() => a.choice = i),
      ),
      FillInBlankQuestion q => FillInBlankView(
        question: q,
        verdict: verdict,
        onChanged: (s) => setState(() => a.text = s),
        onSubmit: _check,
      ),
      DragDropQuestion q => DragDropView(
        question: q,
        placed: a.placed,
        verdict: verdict,
        onChanged: (m) => setState(() => a.placed = m),
      ),
    };

    return Column(
      children: [
        _TopBar(
          onClose: _close,
          fraction: answered / _answers.length,
          trailing: widget.isQuiz
              ? Text('${_i + 1}/${_answers.length}', style: Theme.of(context).textTheme.titleMedium)
              : (_isCurrent ? _MasteryChip(score: _startScore) : null),
        ),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
            child: PageWidth(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _Eyebrow(title: _title, question: a.question, isQuiz: widget.isQuiz),
                  const SizedBox(height: 16),
                  KeyedSubtree(key: ValueKey(_i), child: view),
                ],
              ),
            ),
          ),
        ),
        _Footer(
          answer: a,
          feedback: feedback,
          isQuiz: widget.isQuiz,
          isLast: _i == _answers.length - 1,
          onCheck: _check,
          onNext: _next,
        ),
      ],
    );
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar({required this.onClose, required this.fraction, this.trailing});

  final VoidCallback onClose;
  final double fraction;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => PageWidth(
    maxWidth: 760,
    child: Padding(
      padding: const EdgeInsets.fromLTRB(8, 8, 20, 8),
      child: Row(
        children: [
          IconButton(
            tooltip: 'Close',
            onPressed: onClose,
            icon: Icon(Icons.close_rounded, size: 28, color: context.colors.muted),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: ChunkyProgressBar(value: fraction, color: context.colors.success),
          ),
          if (trailing != null) ...[const SizedBox(width: 14), trailing!],
        ],
      ),
    ),
  );
}

class _MasteryChip extends StatelessWidget {
  const _MasteryChip({required this.score});
  final int score;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: 'Mastery points on this exercise',
    child: StatPill(icon: Icons.star_rounded, value: '$score/${UserProgress.masteryTarget}', color: context.colors.xp),
  );
}

class _Eyebrow extends StatelessWidget {
  const _Eyebrow({required this.title, required this.question, required this.isQuiz});

  final String title;
  final Question question;
  final bool isQuiz;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = Theme.of(context).textTheme;
    final kind = switch (question) {
      MultipleChoiceQuestion() => ('Pick the answer', Icons.radio_button_checked_rounded),
      FillInBlankQuestion() => ('Fill in the blank', Icons.edit_rounded),
      DragDropQuestion() => ('Complete the code', Icons.extension_rounded),
    };
    final diffColor = switch (question.difficulty) {
      Difficulty.easy => c.success,
      Difficulty.medium => c.xp,
      Difficulty.hard => c.danger,
    };
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Icon(kind.$2, size: 18, color: c.brand),
        Text(kind.$1.toUpperCase(), style: t.labelLarge?.copyWith(color: c.brand, letterSpacing: 1.1)),
        if (!isQuiz)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(color: diffColor.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(8)),
            child: Text(
              question.difficulty.label,
              style: t.labelMedium?.copyWith(color: diffColor, fontWeight: FontWeight.w800),
            ),
          ),
        Text('· $title', style: t.labelLarge?.copyWith(color: c.muted)),
      ],
    );
  }
}

/// Check button, then a colored banner with feedback and Continue.
class _Footer extends StatelessWidget {
  const _Footer({
    required this.answer,
    required this.feedback,
    required this.isQuiz,
    required this.isLast,
    required this.onCheck,
    required this.onNext,
  });

  final _Answer answer;
  final bool feedback;
  final bool isQuiz;
  final bool isLast;
  final VoidCallback onCheck;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = Theme.of(context).textTheme;
    final right = answer.correct == true;

    final banner = !feedback
        ? null
        : Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(color: right ? c.success : c.danger, shape: BoxShape.circle),
                    child: Icon(right ? Icons.check_rounded : Icons.close_rounded, color: Colors.white),
                  ).animate().scale(begin: const Offset(0.4, 0.4), curve: Curves.elasticOut, duration: 500.ms),
                  const SizedBox(width: 12),
                  Text(
                    right ? _praise(answer.question.id) : 'Not quite',
                    style: t.titleLarge?.copyWith(color: right ? c.successShade : c.dangerShade),
                  ),
                  const Spacer(),
                  Text(
                    right ? '+$pointsPerAnswer' : '−$pointsPerAnswer',
                    style: t.titleMedium?.copyWith(color: right ? c.successShade : c.dangerShade),
                  ),
                ],
              ),
              if (!right) ...[
                const SizedBox(height: 10),
                Text('Correct answer:', style: t.labelLarge?.copyWith(color: c.dangerShade)),
                const SizedBox(height: 2),
                Text(
                  answer.solution,
                  style: codeStyle(size: 15, color: c.dangerShade).copyWith(fontWeight: FontWeight.w700),
                ),
              ],
              if (answer.question.explanation?.trim().isNotEmpty ?? false) ...[
                const SizedBox(height: 8),
                Text(
                  answer.question.explanation!,
                  style: t.bodyMedium?.copyWith(color: right ? c.successShade : c.dangerShade),
                ),
              ],
              const SizedBox(height: 14),
            ],
          );

    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      decoration: BoxDecoration(
        color: !feedback ? null : (right ? c.successSoft : c.dangerSoft),
        border: Border(
          top: BorderSide(color: c.border, width: feedback ? 0 : 2),
        ),
      ),
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
      child: PageWidth(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (banner != null) banner.animate().fadeIn(duration: 150.ms).slideY(begin: 0.2, end: 0),
            ChunkyButton(
              label: feedback
                  ? (isLast ? 'Finish' : 'Continue')
                  : (isQuiz ? (isLast ? 'Submit quiz' : 'Next') : 'Check'),
              style: feedback ? (right ? ChunkyStyle.success : ChunkyStyle.danger) : ChunkyStyle.success,
              onPressed: feedback ? onNext : (answer.ready ? onCheck : null),
            ),
          ],
        ),
      ),
    );
  }

  static const _praises = ['Nice!', 'Great job!', 'Correct!', 'You got it!', 'Excellent!', 'Spot on!'];
  static String _praise(String seed) => _praises[seed.hashCode.abs() % _praises.length];
}
