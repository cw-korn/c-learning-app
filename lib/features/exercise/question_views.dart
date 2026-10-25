import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../../app/theme.dart';
import '../../data/models.dart';
import '../../widgets/code.dart';

/// Whether an answered question was right, for coloring; null while unanswered.
typedef Verdict = bool?;

/// Renders question text: a prose prompt, then any code as an editor window.
/// Blanks in either part are drawn by [blank].
class QuestionBody extends StatelessWidget {
  const QuestionBody({super.key, required this.text, this.blank});

  final String text;
  final Widget Function(int position)? blank;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final (:prompt, :code) = splitPrompt(text);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (prompt.isNotEmpty)
          Text.rich(
            TextSpan(
              children: [
                for (final p in blank == null ? [LiteralPart(prompt)] : parseBlanks(prompt))
                  switch (p) {
                    LiteralPart(:final text) => TextSpan(children: inlineCode(text, t.titleLarge!)),
                    BlankPart(:final position) => WidgetSpan(
                      alignment: PlaceholderAlignment.middle,
                      child: Padding(padding: const EdgeInsets.symmetric(horizontal: 3), child: blank!(position)),
                    ),
                  },
              ],
            ),
            style: t.titleLarge?.copyWith(height: 1.45),
          ),
        if (prompt.isNotEmpty && code != null) const SizedBox(height: 16),
        if (code != null) CodeWindow(code: code, blankBuilder: blank),
      ],
    );
  }

  /// Shows identifiers like `main()` or `#include` in monospace within prose.
  static List<InlineSpan> inlineCode(String text, TextStyle base) {
    final spans = <InlineSpan>[];
    var last = 0;
    final pattern = RegExp(r'`([^`]+)`|(#\w+|\b\w+\(\)|\(\)|\{\}|\[\]|<\w+\.h>|%[a-z]+|\\n)');
    for (final m in pattern.allMatches(text)) {
      if (m.start > last) spans.add(TextSpan(text: text.substring(last, m.start)));
      spans.add(
        TextSpan(
          text: m.group(1) ?? m.group(2),
          style: codeStyle(
            size: (base.fontSize ?? 20) * 0.9,
            color: const Color(0xFF8B5CF6),
          ).copyWith(fontWeight: FontWeight.w700),
        ),
      );
      last = m.end;
    }
    if (last < text.length) spans.add(TextSpan(text: text.substring(last)));
    return spans;
  }
}

// ---------------------------------------------------------------------------
// Multiple choice

class MultipleChoiceView extends StatelessWidget {
  const MultipleChoiceView({
    super.key,
    required this.question,
    required this.selected,
    required this.onSelect,
    required this.verdict,
    this.revealAnswer = true,
  });

  final MultipleChoiceQuestion question;
  final int? selected;
  final ValueChanged<int> onSelect;
  final Verdict verdict;
  final bool revealAnswer;

  @override
  Widget build(BuildContext context) {
    final answered = verdict != null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        QuestionBody(text: question.text),
        const SizedBox(height: 24),
        for (var i = 0; i < question.choices.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: _ChoiceTile(
              index: i,
              text: question.choices[i],
              selected: selected == i,
              state: !answered || !revealAnswer
                  ? null
                  : i == question.correctIndex
                  ? true
                  : (selected == i ? false : null),
              onTap: answered ? null : () => onSelect(i),
            ).animate(delay: (40 * i).ms).fadeIn().slideX(begin: 0.05, end: 0),
          ),
      ],
    );
  }
}

class _ChoiceTile extends StatelessWidget {
  const _ChoiceTile({
    required this.index,
    required this.text,
    required this.selected,
    required this.state,
    required this.onTap,
  });

  final int index;
  final String text;
  final bool selected;
  final bool? state;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final (border, fill, ink) = switch (state) {
      true => (c.success, c.successSoft, c.successShade),
      false => (c.danger, c.dangerSoft, c.dangerShade),
      null when selected => (c.brand, c.brand.withValues(alpha: 0.10), c.brand),
      null => (c.border, c.card, Theme.of(context).colorScheme.onSurface),
    };
    final t = text.trim();
    // Whole-code answers (e.g. `int x = 5;`, `%d`, `{}`) go in monospace;
    // prose answers keep inline code such as `main()` highlighted.
    final isCode = RegExp(r'[;=#]').hasMatch(t) || !RegExp(r'(^|\s)[A-Za-z]{2,}(\s|$)').hasMatch(t);
    final prose = Theme.of(context).textTheme.titleMedium?.copyWith(color: ink, fontWeight: FontWeight.w700);
    return Semantics(
      selected: selected,
      button: true,
      child: MouseRegion(
        cursor: onTap == null ? SystemMouseCursors.basic : SystemMouseCursors.click,
        child: GestureDetector(
          onTap: onTap == null
              ? null
              : () {
                  HapticFeedback.selectionClick();
                  onTap!();
                },
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
            decoration: BoxDecoration(
              color: fill,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: border, width: 2),
              boxShadow: [BoxShadow(color: border, offset: const Offset(0, 4))],
            ),
            child: Row(
              children: [
                Container(
                  width: 30,
                  height: 30,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: border, width: 2),
                  ),
                  child: state == null
                      ? Text('${index + 1}', style: Theme.of(context).textTheme.labelLarge?.copyWith(color: ink))
                      : Icon(state! ? Icons.check_rounded : Icons.close_rounded, size: 18, color: ink),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: isCode
                      ? Text(
                          text,
                          style: codeStyle(size: 16, color: ink).copyWith(fontWeight: FontWeight.w600),
                        )
                      : Text.rich(TextSpan(children: QuestionBody.inlineCode(text, prose!)), style: prose),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Fill in the blank

class FillInBlankView extends StatefulWidget {
  const FillInBlankView({
    super.key,
    required this.question,
    required this.onChanged,
    required this.onSubmit,
    required this.verdict,
  });

  final FillInBlankQuestion question;
  final ValueChanged<String> onChanged;
  final VoidCallback onSubmit;
  final Verdict verdict;

  @override
  State<FillInBlankView> createState() => _FillInBlankViewState();
}

class _FillInBlankViewState extends State<FillInBlankView> {
  final _controller = TextEditingController();
  final _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    _controller.addListener(() {
      widget.onChanged(_controller.text);
      setState(() {});
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => _focus.requestFocus());
  }

  @override
  void dispose() {
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final hasBlank = widget.question.text.contains('[BLANK');
    final accent = switch (widget.verdict) {
      true => c.success,
      false => c.danger,
      null => c.brand,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        QuestionBody(
          text: widget.question.text,
          blank: hasBlank
              ? (_) => _Slot(text: _controller.text, color: accent, minWidth: 64, onTap: () => _focus.requestFocus())
              : null,
        ),
        const SizedBox(height: 24),
        TextField(
          controller: _controller,
          focusNode: _focus,
          enabled: widget.verdict == null,
          autocorrect: false,
          enableSuggestions: false,
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => widget.onSubmit(),
          style: codeStyle(
            size: 18,
            color: Theme.of(context).colorScheme.onSurface,
          ).copyWith(fontWeight: FontWeight.w600),
          decoration: InputDecoration(
            hintText: 'Type your answer',
            prefixIcon: Icon(Icons.keyboard_rounded, color: accent),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: BorderSide(color: accent, width: 2),
            ),
            disabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: BorderSide(color: accent, width: 2),
            ),
          ),
        ),
      ],
    );
  }
}

/// An inline slot inside question text or code.
class _Slot extends StatelessWidget {
  const _Slot({required this.text, required this.color, this.minWidth = 56, this.onTap});

  final String text;
  final Color color;
  final double minWidth;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final empty = text.isEmpty;
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        constraints: BoxConstraints(minWidth: minWidth, minHeight: 30),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: empty ? color.withValues(alpha: 0.12) : color.withValues(alpha: 0.22),
          borderRadius: BorderRadius.circular(8),
          border: Border(bottom: BorderSide(color: color, width: 3)),
        ),
        child: Text(
          empty ? ' ' : text,
          textAlign: TextAlign.center,
          style: codeStyle(size: 15, color: color).copyWith(fontWeight: FontWeight.w700),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Drag and drop

class DragDropView extends StatelessWidget {
  const DragDropView({
    super.key,
    required this.question,
    required this.placed,
    required this.onChanged,
    required this.verdict,
    this.revealAnswer = true,
  });

  final DragDropQuestion question;

  /// Blank position -> option index.
  final Map<int, int> placed;
  final ValueChanged<Map<int, int>> onChanged;
  final Verdict verdict;
  final bool revealAnswer;

  List<int> get _positions {
    final found = parseBlanks(question.text).whereType<BlankPart>().map((b) => b.position).toList();
    return found.isEmpty ? (question.correctAnswers.keys.toList()..sort()) : found;
  }

  void _place(int option, [int? position]) {
    final target = position ?? _positions.firstWhere((p) => !placed.containsKey(p), orElse: () => -1);
    if (target < 0) return;
    HapticFeedback.selectionClick();
    final next = {...placed}..removeWhere((_, v) => v == option);
    next[target] = option;
    onChanged(next);
  }

  void _remove(int position) {
    HapticFeedback.selectionClick();
    onChanged({...placed}..remove(position));
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final answered = verdict != null;
    final t = Theme.of(context).textTheme;

    Widget slot(int position) {
      final option = placed[position];
      final right = option != null && question.correctAnswers[position] == option;
      final color = !answered || !revealAnswer ? c.brand : (right ? c.success : c.danger);
      return DragTarget<int>(
        onWillAcceptWithDetails: (_) => !answered,
        onAcceptWithDetails: (d) => _place(d.data, position),
        builder: (context, candidates, _) => _Slot(
          text: option == null ? '' : question.options[option],
          color: candidates.isNotEmpty ? c.xp : color,
          minWidth: 72,
          onTap: answered || option == null ? null : () => _remove(position),
        ),
      );
    }

    final usedOptions = placed.values.toSet();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Tap or drag the pieces into the blanks', style: t.titleSmall?.copyWith(color: c.muted)),
        const SizedBox(height: 12),
        if (question.text.contains('[BLANK'))
          QuestionBody(text: question.text, blank: slot)
        else ...[
          QuestionBody(text: question.text),
          const SizedBox(height: 12),
          Wrap(spacing: 8, runSpacing: 8, children: [for (final p in _positions) slot(p)]),
        ],
        const SizedBox(height: 28),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 10,
          runSpacing: 12,
          children: [
            for (var i = 0; i < question.options.length; i++)
              _OptionChip(
                text: question.options[i],
                used: usedOptions.contains(i),
                enabled: !answered,
                data: i,
                onTap: () => _place(i),
              ),
          ],
        ),
      ],
    );
  }
}

class _OptionChip extends StatelessWidget {
  const _OptionChip({
    required this.text,
    required this.used,
    required this.enabled,
    required this.data,
    required this.onTap,
  });

  final String text;
  final bool used;
  final bool enabled;
  final int data;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    Widget chip({bool lifted = false}) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: used ? c.locked : c.card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: used ? c.locked : c.border, width: 2),
        boxShadow: used ? null : [BoxShadow(color: lifted ? c.brand : c.border, offset: const Offset(0, 4))],
      ),
      child: Text(
        text,
        style: codeStyle(
          size: 16,
          color: used ? Colors.transparent : Theme.of(context).colorScheme.onSurface,
        ).copyWith(fontWeight: FontWeight.w700),
      ),
    );

    if (used || !enabled) return chip();
    return Draggable<int>(
      data: data,
      feedback: Material(color: Colors.transparent, child: chip(lifted: true)),
      childWhenDragging: Opacity(opacity: 0.3, child: chip()),
      child: MouseRegion(
        cursor: SystemMouseCursors.grab,
        child: GestureDetector(onTap: onTap, child: chip()),
      ),
    );
  }
}
