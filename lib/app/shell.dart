import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'providers.dart';
import 'theme.dart';

/// Bottom navigation on phones; a side rail on tablets, desktop and web.
class AppShell extends ConsumerWidget {
  const AppShell({super.key, required this.shell});

  final StatefulNavigationShell shell;

  static const _tabs = [
    (Icons.route_rounded, Icons.route_outlined, 'Learn'),
    (Icons.insights_rounded, Icons.insights_outlined, 'Progress'),
    (Icons.emoji_events_rounded, Icons.emoji_events_outlined, 'Leaderboard'),
    (Icons.person_rounded, Icons.person_outline_rounded, 'Profile'),
  ];

  void _go(int i) => shell.goBranch(i, initialLocation: i == shell.currentIndex);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(streakTouchProvider);
    final hasNew = ref.watch(newAchievementsProvider).isNotEmpty;
    final wide = MediaQuery.sizeOf(context).width >= 840;

    Widget icon(int i, {required bool selected}) {
      final (on, off, _) = _tabs[i];
      final glyph = Icon(selected ? on : off);
      return i == 3 && hasNew ? Badge(smallSize: 10, child: glyph) : glyph;
    }

    if (wide) {
      return Scaffold(
        body: Row(
          children: [
            // Scrolls when the window is too short for every destination.
            LayoutBuilder(
              builder: (context, box) => SingleChildScrollView(
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: box.maxHeight),
                  child: IntrinsicHeight(
                    child: NavigationRail(
                      selectedIndex: shell.currentIndex,
                      onDestinationSelected: _go,
                      labelType: NavigationRailLabelType.all,
                      leading: Padding(padding: const EdgeInsets.symmetric(vertical: 20), child: _Logo()),
                      destinations: [
                        for (var i = 0; i < _tabs.length; i++)
                          NavigationRailDestination(
                            icon: icon(i, selected: false),
                            selectedIcon: icon(i, selected: true),
                            label: Text(_tabs[i].$3),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            VerticalDivider(width: 2, color: context.colors.border),
            Expanded(child: shell),
          ],
        ),
      );
    }

    return Scaffold(
      body: shell,
      bottomNavigationBar: NavigationBar(
        selectedIndex: shell.currentIndex,
        onDestinationSelected: _go,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        destinations: [
          for (var i = 0; i < _tabs.length; i++)
            NavigationDestination(
              icon: icon(i, selected: false),
              selectedIcon: icon(i, selected: true),
              label: _tabs[i].$3,
            ),
        ],
      ),
    );
  }
}

class _Logo extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      width: 48,
      height: 48,
      decoration: BoxDecoration(
        color: c.brand,
        borderRadius: BorderRadius.circular(14),
        boxShadow: [BoxShadow(color: c.brandShade, offset: const Offset(0, 4))],
      ),
      alignment: Alignment.center,
      child: Text(
        'C',
        style: codeStyle(size: 26, color: Colors.white).copyWith(fontWeight: FontWeight.w800),
      ),
    );
  }
}
