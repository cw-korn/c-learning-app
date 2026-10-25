import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../data/user_repository.dart';
import '../../widgets/avatar.dart';
import '../../widgets/chunky.dart';
import '../../widgets/status.dart';

class LeaderboardScreen extends ConsumerWidget {
  const LeaderboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final board = ref.watch(leaderboardProvider);
    final me = ref.watch(authStateProvider).value?.uid;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Leaderboard'),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            onPressed: () => ref.invalidate(leaderboardProvider),
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: board.when(
        loading: () => const LoadingState(message: 'Ranking learners…'),
        error: (e, _) => ErrorState(
          message: 'Could not load the leaderboard.\n$e',
          onRetry: () => ref.invalidate(leaderboardProvider),
        ),
        data: (entries) {
          if (entries.isEmpty) return const ErrorState(message: 'No learners yet. Be the first!');
          final myRank = entries.indexWhere((e) => e.uid == me);
          return Column(
            children: [
              Expanded(
                child: RefreshIndicator(
                  onRefresh: () => ref.refresh(leaderboardProvider.future),
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                    children: [
                      const SizedBox(height: 24),
                      PageWidth(
                        child: _Podium(top: entries.take(3).toList(), me: me),
                      ),
                      const SizedBox(height: 20),
                      for (final (i, e) in entries.indexed.skip(3))
                        PageWidth(
                          child: Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: _RankRow(rank: i + 1, entry: e, isMe: e.uid == me),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              if (myRank >= 0)
                Container(
                  decoration: BoxDecoration(
                    color: context.colors.card,
                    border: Border(top: BorderSide(color: context.colors.border, width: 2)),
                  ),
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                  child: PageWidth(
                    child: Text(
                      myRank == 0
                          ? "You're #1. Keep the crown!"
                          : "You're #${myRank + 1}. ${_gapText(entries[myRank - 1], entries[myRank])}",
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  static String _gapText(LeaderboardEntry above, LeaderboardEntry me) {
    final gap = above.xp - me.xp;
    return gap > 0 ? '$gap XP to pass ${above.username}.' : 'Neck and neck with ${above.username}!';
  }
}

class _Podium extends StatelessWidget {
  const _Podium({required this.top, required this.me});

  final List<LeaderboardEntry> top;
  final String? me;

  @override
  Widget build(BuildContext context) {
    const medals = [Color(0xFFFFC43D), Color(0xFFB8C2CC), Color(0xFFDA8A4E)];
    const heights = [120.0, 88.0, 64.0];
    final order = [1, 0, 2].where((i) => i < top.length);
    final t = Theme.of(context).textTheme;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        for (final i in order)
          Expanded(
            child: Column(
              children: [
                Stack(
                  clipBehavior: Clip.none,
                  alignment: Alignment.topCenter,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(3),
                      decoration: BoxDecoration(color: medals[i], shape: BoxShape.circle),
                      child: Avatar(url: top[i].photoUrl, name: top[i].username, radius: i == 0 ? 38 : 30),
                    ),
                    if (i == 0)
                      const Positioned(
                        top: -26,
                        child: Icon(Icons.workspace_premium_rounded, color: Color(0xFFFFC43D), size: 30),
                      ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  top[i].uid == me ? 'You' : top[i].username,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: t.titleSmall?.copyWith(fontWeight: FontWeight.w800),
                ),
                Text('Lv ${top[i].level} · ${top[i].xp} XP', style: t.bodySmall?.copyWith(color: context.colors.muted)),
                const SizedBox(height: 8),
                Container(
                  height: heights[i],
                  margin: const EdgeInsets.symmetric(horizontal: 6),
                  decoration: BoxDecoration(
                    color: medals[i],
                    borderRadius: const BorderRadius.vertical(top: Radius.circular(14)),
                  ),
                  alignment: Alignment.topCenter,
                  padding: const EdgeInsets.only(top: 10),
                  child: Text('${i + 1}', style: t.headlineMedium?.copyWith(color: Colors.white)),
                ).animate(delay: (150 * (2 - i)).ms).slideY(begin: 1, end: 0, curve: Curves.easeOutBack).fadeIn(),
              ],
            ),
          ),
      ],
    );
  }
}

class _RankRow extends StatelessWidget {
  const _RankRow({required this.rank, required this.entry, required this.isMe});

  final int rank;
  final LeaderboardEntry entry;
  final bool isMe;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = Theme.of(context).textTheme;
    return ChunkyCard(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      color: isMe ? c.brand.withValues(alpha: 0.10) : null,
      borderColor: isMe ? c.brand : null,
      child: Row(
        children: [
          SizedBox(
            width: 32,
            child: Text('$rank', style: t.titleMedium?.copyWith(color: c.muted)),
          ),
          Avatar(url: entry.photoUrl, name: entry.username, radius: 20),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              isMe ? '${entry.username} (you)' : entry.username,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: t.titleMedium,
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text('Lv ${entry.level}', style: t.titleSmall?.copyWith(color: c.brand)),
              Text('${entry.xp} XP', style: t.bodySmall?.copyWith(color: c.muted)),
            ],
          ),
        ],
      ),
    );
  }
}
