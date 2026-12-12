import 'package:flutter/material.dart';

import '../state/vesper_controller.dart';
import '../theme/vesper_theme.dart';
import 'library_page.dart';
import 'player_page.dart';
import 'playlists_page.dart';
import 'widgets/mini_player.dart';

/// 极简双栏主壳：曲库 + 列表 + 悬浮实时台词迷你播放条
class HomeShell extends StatefulWidget {
  const HomeShell({super.key, required this.controller});

  final VesperController controller;

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _tabIndex = 0;

  void _openPlayer() {
    Navigator.of(context).push(
      PageRouteBuilder<void>(
        pageBuilder: (_, _, _) => PlayerPage(controller: widget.controller),
        transitionsBuilder: (_, animation, _, child) {
          final curved = CurvedAnimation(
            parent: animation,
            curve: Curves.easeOutCubic,
            reverseCurve: Curves.easeInCubic,
          );
          return SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0, 1),
              end: Offset.zero,
            ).animate(curved),
            child: child,
          );
        },
        transitionDuration: const Duration(milliseconds: 300),
        reverseTransitionDuration: const Duration(milliseconds: 240),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final c = context.vesper;

        return Scaffold(
          body: Stack(
            children: [
              IndexedStack(
                index: _tabIndex,
                children: [
                  LibraryPage(
                    controller: widget.controller,
                    onOpenPlayer: _openPlayer,
                  ),
                  PlaylistsPage(
                    controller: widget.controller,
                    onOpenPlayer: _openPlayer,
                  ),
                ],
              ),
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: MiniPlayer(
                  controller: widget.controller,
                  onTap: _openPlayer,
                ),
              ),
            ],
          ),
          bottomNavigationBar: Container(
            decoration: BoxDecoration(
              color: c.background,
              border: Border(top: BorderSide(color: c.border, width: 0.8)),
            ),
            child: SafeArea(
              top: false,
              child: SizedBox(
                height: 58,
                child: Row(
                  children: [
                    _NavTabItem(
                      icon: Icons.library_music_outlined,
                      activeIcon: Icons.library_music_rounded,
                      label: '曲库',
                      selected: _tabIndex == 0,
                      onTap: () => setState(() => _tabIndex = 0),
                    ),
                    _NavTabItem(
                      icon: Icons.queue_music_outlined,
                      activeIcon: Icons.queue_music_rounded,
                      label: '列表',
                      selected: _tabIndex == 1,
                      onTap: () => setState(() => _tabIndex = 1),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _NavTabItem extends StatelessWidget {
  const _NavTabItem({
    required this.icon,
    required this.activeIcon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final IconData activeIcon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.vesper;
    final color = selected ? c.accent : c.textMuted;

    return Expanded(
      child: InkWell(
        onTap: onTap,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(selected ? activeIcon : icon, color: color, size: 22),
            const SizedBox(height: 3),
            Text(
              label,
              style: TextStyle(
                color: color,
                fontSize: 11.5,
                fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
