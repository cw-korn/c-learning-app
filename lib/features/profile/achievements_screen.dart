import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../data/rules.dart';
import '../../widgets/chunky.dart';

class AchievementsScreen extends ConsumerStatefulWidget {
  const AchievementsScreen({super.key});

  @override
  ConsumerState<AchievementsScreen> createState() => _AchievementsScreenState();
}

class _AchievementsScreenState extends ConsumerState<AchievementsScreen> {
  late final Set<String> _fresh = ref.read(newAchievementsProvider);

  @override
  void initState() {
    super.initState();
    // Clear the badge once the learner has seen the page.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(seenAchievementsProvider.notifier).markSeen(ref.read(unlockedAchievementsProvider));
    });
  }

  @override
  Widget build(BuildContext context) {
    final unlocked = ref.watch(unlockedAchievementsProvider);
    final t = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: Text('Achievements · ${unlocked.length}/${achievements.length}')),
      body: LayoutBuilder(
        builder: (context, box) {
          final columns = box.maxWidth > 900 ? 4 : (box.maxWidth > 560 ? 3 : 2);
          return CustomScrollView(
            slivers: [
              for (final kind in AchievementKind.values) ...[
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
                  sliver: SliverToBoxAdapter(
                    child: Text(
                      kind == AchievementKind.level ? 'Level milestones' : 'Unit badges',
                      style: t.titleLarge,
                    ),
                  ),
                ),
                SliverPadding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  sliver: SliverGrid.count(
                    crossAxisCount: columns,
                    mainAxisSpacing: 14,
                    crossAxisSpacing: 14,
                    childAspectRatio: 0.78,
                    children: [
                      for (final (i, a) in achievements.where((a) => a.kind == kind).indexed)
                        _Badge(
                          achievement: a,
                          unlocked: unlocked.contains(a.id),
                          fresh: _fresh.contains(a.id),
                        ).animate(delay: (40 * i).ms).fadeIn().scale(begin: const Offset(0.9, 0.9)),
                    ],
                  ),
                ),
              ],
              const SliverToBoxAdapter(child: SizedBox(height: 40)),
            ],
          );
        },
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge({required this.achievement, required this.unlocked, required this.fresh});

  final Achievement achievement;
  final bool unlocked;
  final bool fresh;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = Theme.of(context).textTheme;
    final image = Image.asset(achievement.image, fit: BoxFit.contain);
    return ChunkyCard(
      padding: const EdgeInsets.all(12),
      borderColor: fresh ? c.xp : null,
      child: Column(
        children: [
          Expanded(
            child: Container(
              width: double.infinity,
              decoration: BoxDecoration(
                color: unlocked ? const Color(0xFFFFF7E6) : c.locked,
                borderRadius: BorderRadius.circular(14),
              ),
              padding: const EdgeInsets.all(8),
              child: unlocked
                  ? image
                  : Stack(
                      alignment: Alignment.center,
                      children: [
                        Opacity(
                          opacity: 0.25,
                          child: ColorFiltered(
                            colorFilter: const ColorFilter.matrix([
                              0.33, 0.33, 0.33, 0, 0, //
                              0.33, 0.33, 0.33, 0, 0, //
                              0.33, 0.33, 0.33, 0, 0, //
                              0, 0, 0, 1, 0,
                            ]),
                            child: image,
                          ),
                        ),
                        Icon(Icons.lock_rounded, color: c.muted, size: 32),
                      ],
                    ),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            achievement.title,
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: t.titleSmall?.copyWith(fontWeight: FontWeight.w800, color: unlocked ? null : c.muted),
          ),
          Text(
            fresh ? 'New!' : achievement.description,
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: t.bodySmall?.copyWith(color: fresh ? c.xp : c.muted, fontWeight: fresh ? FontWeight.w800 : null),
          ),
        ],
      ),
    );
  }
}
