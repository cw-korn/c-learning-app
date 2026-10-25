import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/providers.dart';
import '../app/theme.dart';
import 'chunky.dart';

/// Streak, XP and level counters for app bars.
class StatsBar extends ConsumerWidget {
  const StatsBar({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = ref.watch(profileProvider).value;
    if (p == null) return const SizedBox.shrink();
    final c = context.colors;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        StatPill(
          icon: Icons.local_fire_department_rounded,
          value: '${p.streak}',
          color: p.streak > 0 ? c.streak : c.muted,
          tooltip: '${p.streak}-day streak',
        ),
        const SizedBox(width: 14),
        StatPill(icon: Icons.bolt_rounded, value: '${p.totalXp}', color: c.xp, tooltip: '${p.totalXp} XP'),
        const SizedBox(width: 14),
        StatPill(icon: Icons.shield_rounded, value: '${p.level}', color: c.brand, tooltip: 'Level ${p.level}'),
      ],
    );
  }
}

class LoadingState extends StatelessWidget {
  const LoadingState({super.key, this.message});

  final String? message;

  @override
  Widget build(BuildContext context) => Center(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          width: 44,
          height: 44,
          child: CircularProgressIndicator(strokeWidth: 5, strokeCap: StrokeCap.round, color: context.colors.brand),
        ),
        if (message != null) ...[
          const SizedBox(height: 16),
          Text(message!, style: Theme.of(context).textTheme.titleMedium?.copyWith(color: context.colors.muted)),
        ],
      ],
    ),
  );
}

class ErrorState extends StatelessWidget {
  const ErrorState({super.key, required this.message, this.onRetry});

  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) => Center(
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(32),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 400),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.cloud_off_rounded, size: 56, color: context.colors.muted),
            const SizedBox(height: 16),
            Text(message, textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodyLarge),
            if (onRetry != null) ...[
              const SizedBox(height: 20),
              ChunkyButton(label: 'Try again', onPressed: onRetry, expand: false, style: ChunkyStyle.neutral),
            ],
          ],
        ),
      ),
    ),
  );
}
