import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app/theme.dart';

enum ChunkyStyle { primary, success, danger, neutral }

/// A raised, tactile button with a solid "ledge" underneath that sinks
/// when pressed.
class ChunkyButton extends StatefulWidget {
  const ChunkyButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.style = ChunkyStyle.primary,
    this.icon,
    this.expand = true,
  });

  final String label;
  final VoidCallback? onPressed;
  final ChunkyStyle style;
  final IconData? icon;
  final bool expand;

  @override
  State<ChunkyButton> createState() => _ChunkyButtonState();
}

class _ChunkyButtonState extends State<ChunkyButton> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final enabled = widget.onPressed != null;
    final (face, ledge, ink) = !enabled
        ? (c.locked, c.lockedShade, c.muted)
        : switch (widget.style) {
            ChunkyStyle.primary => (c.brand, c.brandShade, Colors.white),
            ChunkyStyle.success => (c.success, c.successShade, Colors.white),
            ChunkyStyle.danger => (c.danger, c.dangerShade, Colors.white),
            ChunkyStyle.neutral => (c.card, c.border, Theme.of(context).colorScheme.onSurface),
          };
    const depth = 4.0;
    final pressed = _down && enabled;

    final label = Row(
      mainAxisSize: widget.expand ? MainAxisSize.max : MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (widget.icon != null) ...[Icon(widget.icon, color: ink, size: 20), const SizedBox(width: 8)],
        Flexible(
          child: Text(
            widget.label.toUpperCase(),
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.labelLarge?.copyWith(color: ink, fontSize: 15),
          ),
        ),
      ],
    );

    return Semantics(
      button: true,
      enabled: enabled,
      label: widget.label,
      excludeSemantics: true,
      child: MouseRegion(
        cursor: enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
        child: GestureDetector(
          onTapDown: enabled ? (_) => setState(() => _down = true) : null,
          onTapCancel: () => setState(() => _down = false),
          onTapUp: enabled
              ? (_) {
                  setState(() => _down = false);
                  HapticFeedback.lightImpact();
                  widget.onPressed!();
                }
              : null,
          child: Focus(
            canRequestFocus: enabled,
            onKeyEvent: (node, event) {
              if (event is KeyDownEvent &&
                  (event.logicalKey == LogicalKeyboardKey.enter || event.logicalKey == LogicalKeyboardKey.space)) {
                widget.onPressed?.call();
                return KeyEventResult.handled;
              }
              return KeyEventResult.ignored;
            },
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 70),
              margin: EdgeInsets.only(top: pressed ? depth : 0, bottom: pressed ? 0 : depth),
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
              decoration: BoxDecoration(
                color: face,
                borderRadius: BorderRadius.circular(16),
                border: widget.style == ChunkyStyle.neutral && enabled ? Border.all(color: c.border, width: 2) : null,
                boxShadow: pressed ? null : [BoxShadow(color: ledge, offset: const Offset(0, depth))],
              ),
              child: label,
            ),
          ),
        ),
      ),
    );
  }
}

/// A rounded card with a soft ledge, used for most surfaces.
class ChunkyCard extends StatelessWidget {
  const ChunkyCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.color,
    this.borderColor,
    this.onTap,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color? color;
  final Color? borderColor;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final card = Container(
      padding: padding,
      decoration: BoxDecoration(
        color: color ?? c.card,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: borderColor ?? c.border, width: 2),
        boxShadow: [BoxShadow(color: borderColor ?? c.border, offset: const Offset(0, 4))],
      ),
      child: child,
    );
    if (onTap == null) return card;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(onTap: onTap, child: card),
    );
  }
}

/// A thick, rounded progress bar with a highlight stripe.
class ChunkyProgressBar extends StatelessWidget {
  const ChunkyProgressBar({super.key, required this.value, this.color, this.height = 16});

  final double value;
  final Color? color;
  final double height;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final fill = color ?? c.brand;
    return Semantics(
      value: '${(value * 100).round()}%',
      child: Container(
        height: height,
        decoration: BoxDecoration(color: c.locked, borderRadius: BorderRadius.circular(height)),
        alignment: Alignment.centerLeft,
        child: TweenAnimationBuilder<double>(
          tween: Tween(end: value.clamp(0, 1)),
          duration: const Duration(milliseconds: 600),
          curve: Curves.easeOutCubic,
          builder: (context, v, _) => FractionallySizedBox(
            widthFactor: v,
            child: v <= 0
                ? const SizedBox.shrink()
                : Container(
                    decoration: BoxDecoration(color: fill, borderRadius: BorderRadius.circular(height)),
                    alignment: Alignment.topCenter,
                    padding: EdgeInsets.fromLTRB(height / 2, height * 0.22, height / 2, 0),
                    child: Container(
                      height: height * 0.22,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.35),
                        borderRadius: BorderRadius.circular(height),
                      ),
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}

/// Icon + number, for streak, XP and level counters.
class StatPill extends StatelessWidget {
  const StatPill({super.key, required this.icon, required this.value, required this.color, this.tooltip});

  final IconData icon;
  final String value;
  final Color color;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    final pill = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, color: color, size: 22),
        const SizedBox(width: 4),
        Text(
          value,
          style: Theme.of(context).textTheme.titleMedium?.copyWith(color: color, fontWeight: FontWeight.w900),
        ),
      ],
    );
    return tooltip == null ? pill : Tooltip(message: tooltip!, child: pill);
  }
}

/// Constrains page content to a readable width on large screens.
class PageWidth extends StatelessWidget {
  const PageWidth({super.key, required this.child, this.maxWidth = 680});

  final Widget child;
  final double maxWidth;

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.topCenter,
    child: ConstrainedBox(
      constraints: BoxConstraints(maxWidth: maxWidth),
      child: SizedBox(width: double.infinity, child: child),
    ),
  );
}
