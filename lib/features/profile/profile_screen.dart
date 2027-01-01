import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../data/models.dart';
import '../../data/rules.dart';
import '../../widgets/avatar.dart';
import '../../widgets/chunky.dart';
import '../../widgets/status.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(profileProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Profile')),
      body: profile.when(
        loading: () => const LoadingState(),
        error: (e, _) =>
            ErrorState(message: 'Could not load your profile.\n$e', onRetry: () => ref.invalidate(profileProvider)),
        data: (p) => p == null
            ? const LoadingState(message: 'Setting up your profile…')
            : ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
                children: [
                  PageWidth(child: _Header(profile: p)),
                  const SizedBox(height: 16),
                  PageWidth(child: _LevelCard(profile: p)),
                  const SizedBox(height: 16),
                  const PageWidth(child: _AchievementsPreview()),
                  const SizedBox(height: 24),
                  const PageWidth(child: _Settings()),
                ],
              ),
      ),
    );
  }
}

class _Header extends ConsumerWidget {
  const _Header({required this.profile});
  final UserProfile profile;

  Future<void> _rename(BuildContext context, WidgetRef ref) async {
    final controller = TextEditingController(text: profile.username);
    final name = await showDialog<String>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('Change username'),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLength: 24,
          decoration: const InputDecoration(hintText: 'At least 3 characters'),
          onSubmitted: (v) => Navigator.pop(d, v),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(d, controller.text), child: const Text('Save')),
        ],
      ),
    );
    controller.dispose();
    if (name == null) return;
    if (name.trim().length < 3) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Usernames need at least 3 characters.')));
      }
      return;
    }
    await ref.read(userRepoProvider)?.setUsername(name);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final t = Theme.of(context).textTheme;
    final joined = profile.createdAt;
    // Your own address, from sign-in. It is not stored in the database.
    final email = ref.watch(authStateProvider).value?.email;
    return Row(
      children: [
        Avatar(url: profile.photoUrl, name: profile.username, radius: 40),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Flexible(
                    child: Text(profile.username, style: t.headlineSmall, overflow: TextOverflow.ellipsis),
                  ),
                  IconButton(
                    tooltip: 'Change username',
                    onPressed: () => _rename(context, ref),
                    icon: Icon(Icons.edit_rounded, size: 20, color: c.muted),
                  ),
                ],
              ),
              if (email != null) Text(email, style: t.bodyMedium?.copyWith(color: c.muted)),
              if (joined != null)
                Text('Joined ${_month(joined.month)} ${joined.year}', style: t.bodySmall?.copyWith(color: c.muted)),
            ],
          ),
        ),
      ],
    );
  }

  static String _month(int m) =>
      const ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'][m - 1];
}

class _LevelCard extends StatelessWidget {
  const _LevelCard({required this.profile});
  final UserProfile profile;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = Theme.of(context).textTheme;
    final level = profile.level;
    final intoLevel = profile.totalXp % xpPerLevel;
    return ChunkyCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.shield_rounded, color: c.brand, size: 40),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Level $level', style: t.titleLarge),
                    Text(
                      '${xpPerLevel - intoLevel} XP to level ${level + 1}',
                      style: t.bodyMedium?.copyWith(color: c.muted),
                    ),
                  ],
                ),
              ),
              StatPill(
                icon: Icons.local_fire_department_rounded,
                value: '${profile.streak}',
                color: c.streak,
                tooltip: 'Day streak',
              ),
            ],
          ),
          const SizedBox(height: 14),
          ChunkyProgressBar(value: levelFraction(profile.totalXp), color: c.xp),
          const SizedBox(height: 6),
          Text('$intoLevel / $xpPerLevel XP', style: t.labelLarge?.copyWith(color: c.xp)),
        ],
      ),
    );
  }
}

class _AchievementsPreview extends ConsumerWidget {
  const _AchievementsPreview();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final t = Theme.of(context).textTheme;
    final unlocked = ref.watch(unlockedAchievementsProvider);
    final fresh = ref.watch(newAchievementsProvider);
    final shown = achievements.where((a) => unlocked.contains(a.id)).toList().reversed.take(3).toList();
    return ChunkyCard(
      onTap: () => context.go('/profile/achievements'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text('Achievements', style: t.titleLarge),
              if (fresh.isNotEmpty) ...[
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(color: c.danger, borderRadius: BorderRadius.circular(10)),
                  child: Text(
                    '${fresh.length} new',
                    style: t.labelMedium?.copyWith(color: Colors.white, fontWeight: FontWeight.w800),
                  ),
                ),
              ],
              const Spacer(),
              Text('${unlocked.length}/${achievements.length}', style: t.titleMedium?.copyWith(color: c.muted)),
              Icon(Icons.chevron_right_rounded, color: c.muted),
            ],
          ),
          const SizedBox(height: 12),
          if (shown.isEmpty)
            Text(
              'Reach level 5 or pass a unit quiz to collect your first cat.',
              style: t.bodyMedium?.copyWith(color: c.muted),
            )
          else
            Row(
              children: [
                for (final a in shown)
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: Column(
                        children: [
                          Image.asset(a.image, height: 64),
                          const SizedBox(height: 4),
                          Text(a.title, textAlign: TextAlign.center, maxLines: 2, style: t.labelMedium),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}

class _Settings extends ConsumerWidget {
  const _Settings();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context).textTheme;
    final mode = ref.watch(themeModeProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Appearance', style: t.titleLarge),
        const SizedBox(height: 12),
        SegmentedButton<ThemeMode>(
          segments: const [
            ButtonSegment(value: ThemeMode.system, label: Text('System'), icon: Icon(Icons.brightness_auto_rounded)),
            ButtonSegment(value: ThemeMode.light, label: Text('Light'), icon: Icon(Icons.light_mode_rounded)),
            ButtonSegment(value: ThemeMode.dark, label: Text('Dark'), icon: Icon(Icons.dark_mode_rounded)),
          ],
          selected: {mode},
          onSelectionChanged: (s) => ref.read(themeModeProvider.notifier).set(s.first),
        ),
        const SizedBox(height: 28),
        ChunkyButton(
          label: 'Sign out',
          icon: Icons.logout_rounded,
          style: ChunkyStyle.neutral,
          onPressed: () => ref.read(authServiceProvider).signOut(),
        ),
      ],
    );
  }
}
