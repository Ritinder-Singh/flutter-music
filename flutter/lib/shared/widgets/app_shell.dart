import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../features/player/widgets/mini_player.dart';

class AppShell extends ConsumerWidget {
  final StatefulNavigationShell navigationShell;

  const AppShell({super.key, required this.navigationShell});

  static const _destinations = [
    (icon: Icons.library_music_outlined,  activeIcon: Icons.library_music,  label: 'Library'),
    (icon: Icons.search_outlined,         activeIcon: Icons.search,          label: 'Search'),
    (icon: Icons.queue_music_outlined,    activeIcon: Icons.queue_music,     label: 'Playlists'),
    (icon: Icons.sync_outlined,           activeIcon: Icons.sync,            label: 'Sync'),
    (icon: Icons.settings_outlined,       activeIcon: Icons.settings,        label: 'Settings'),
  ];

  void _onTap(int index) => navigationShell.goBranch(
        index,
        initialLocation: index == navigationShell.currentIndex,
      );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final width = MediaQuery.sizeOf(context).width;
    final isWide = width >= 600;

    return isWide ? _WideLayout(shell: navigationShell, onTap: _onTap) : _NarrowLayout(shell: navigationShell, onTap: _onTap);
  }
}

// ── Narrow layout (mobile) — bottom nav bar ───────────────────────────────────

class _NarrowLayout extends StatelessWidget {
  final StatefulNavigationShell shell;
  final void Function(int) onTap;

  const _NarrowLayout({required this.shell, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Column(
        children: [
          Expanded(child: shell),
          const MiniPlayer(),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        backgroundColor: const Color(0xFF1C1C1E),
        indicatorColor: const Color(0x33FF9500),
        selectedIndex: shell.currentIndex,
        onDestinationSelected: onTap,
        labelBehavior: NavigationDestinationLabelBehavior.onlyShowSelected,
        destinations: AppShell._destinations
            .map((d) => NavigationDestination(
                  icon: Icon(d.icon),
                  selectedIcon: Icon(d.activeIcon),
                  label: d.label,
                ))
            .toList(),
      ),
    );
  }
}

// ── Wide layout (desktop/tablet) — navigation rail sidebar ───────────────────

class _WideLayout extends StatelessWidget {
  final StatefulNavigationShell shell;
  final void Function(int) onTap;

  const _WideLayout({required this.shell, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Row(
        children: [
          NavigationRail(
            backgroundColor: const Color(0xFF1C1C1E),
            selectedIndex: shell.currentIndex,
            onDestinationSelected: onTap,
            indicatorColor: const Color(0x33FF9500),
            selectedIconTheme: const IconThemeData(color: Color(0xFFFF9500)),
            unselectedIconTheme: const IconThemeData(color: Colors.grey),
            selectedLabelTextStyle: const TextStyle(color: Color(0xFFFF9500), fontSize: 12),
            unselectedLabelTextStyle: const TextStyle(color: Colors.grey, fontSize: 12),
            labelType: NavigationRailLabelType.all,
            leading: const Padding(
              padding: EdgeInsets.symmetric(vertical: 16),
              child: _PixelPodLogo(),
            ),
            destinations: AppShell._destinations
                .map((d) => NavigationRailDestination(
                      icon: Icon(d.icon),
                      selectedIcon: Icon(d.activeIcon),
                      label: Text(d.label),
                    ))
                .toList(),
          ),
          const VerticalDivider(width: 1),
          Expanded(
            child: Column(
              children: [
                Expanded(child: shell),
                const MiniPlayer(),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PixelPodLogo extends StatelessWidget {
  const _PixelPodLogo();

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: const Color(0xFFFF9500),
            borderRadius: BorderRadius.circular(10),
          ),
          child: const Icon(Icons.album, color: Colors.black, size: 24),
        ),
        const SizedBox(height: 4),
        const Text(
          'PixelPod',
          style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: Colors.white),
        ),
      ],
    );
  }
}
