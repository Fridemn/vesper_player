import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;

import '../state/vesper_controller.dart';
import '../theme/vesper_theme.dart';
import 'widgets/player_sheets.dart';
import 'widgets/track_tile.dart';

/// 本地曲库页：目录筛选 + 自动匹配 VTT/LRC 台词标识 + 极简列表
class LibraryPage extends StatefulWidget {
  const LibraryPage({
    super.key,
    required this.controller,
    required this.onOpenPlayer,
  });

  final VesperController controller;
  final VoidCallback onOpenPlayer;

  @override
  State<LibraryPage> createState() => _LibraryPageState();
}

class _LibraryPageState extends State<LibraryPage> {
  bool _searching = false;
  final TextEditingController _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _handleAddDirectory() async {
    final dir = await widget.controller.addDirectory();
    if (!mounted || dir == null) return;
    final count = widget.controller.libraryTracks.length;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('已添加目录「${p.basename(dir)}」，当前共 $count 首本地音频')),
    );
  }

  Future<void> _handleImportFiles() async {
    final added = await widget.controller.importAudioFiles();
    if (!mounted || added == 0) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('已导入 $added 个音频文件')),
    );
  }

  Future<void> _confirmRemoveDirectory(String dirPath) async {
    final c = context.vesper;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          '移除目录',
          style: TextStyle(color: c.textPrimary, fontSize: 17),
        ),
        content: Text(
          '仅从暮音曲库中移除「${p.basename(dirPath)}」，不会删除手机里的本地文件。',
          style: TextStyle(color: c.textSecondary, fontSize: 14, height: 1.5),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text('取消', style: TextStyle(color: c.textMuted)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text('移除', style: TextStyle(color: c.accent)),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await widget.controller.removeDirectory(dirPath);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = widget.controller;
    final c = context.vesper;
    final tracks = ctrl.filteredLibraryTracks;

    return Scaffold(
      appBar: AppBar(
        title: _searching
            ? TextField(
                controller: _searchController,
                autofocus: true,
                style: TextStyle(color: c.textPrimary, fontSize: 16),
                decoration: InputDecoration(
                  hintText: '搜索本地音频或目录…',
                  hintStyle: TextStyle(color: c.textMuted, fontSize: 15),
                  border: InputBorder.none,
                ),
                onChanged: ctrl.setSearchQuery,
              )
            : Row(
                children: [
                  const Text('暮音'),
                  const SizedBox(width: 8),
                  Text(
                    'VESPER',
                    style: TextStyle(
                      color: c.textMuted,
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                      letterSpacing: 2.2,
                    ),
                  ),
                ],
              ),
        actions: [
          IconButton(
            onPressed: () {
              setState(() {
                _searching = !_searching;
                if (!_searching) {
                  _searchController.clear();
                  ctrl.setSearchQuery('');
                }
              });
            },
            icon: Icon(
              _searching ? Icons.close_rounded : Icons.search_rounded,
              color: c.textSecondary,
              size: 22,
            ),
            tooltip: _searching ? '关闭搜索' : '搜索',
          ),
          PopupMenuButton<String>(
            icon: Icon(
              Icons.create_new_folder_outlined,
              color: c.textSecondary,
              size: 21,
            ),
            color: c.surfaceElevated,
            tooltip: '添加本地音频',
            onSelected: (value) {
              if (value == 'dir') {
                _handleAddDirectory();
              } else if (value == 'file') {
                _handleImportFiles();
              } else if (value == 'rescan') {
                ctrl.rescanLibrary();
              }
            },
            itemBuilder: (_) => [
              PopupMenuItem(
                value: 'dir',
                child: Text('添加本地目录', style: TextStyle(color: c.textPrimary)),
              ),
              PopupMenuItem(
                value: 'file',
                child: Text('导入音频文件', style: TextStyle(color: c.textPrimary)),
              ),
              PopupMenuItem(
                value: 'rescan',
                child: Text('重新扫描', style: TextStyle(color: c.textPrimary)),
              ),
            ],
          ),
          IconButton(
            onPressed: ctrl.toggleThemeMode,
            icon: Icon(
              ctrl.themeMode == ThemeMode.dark
                  ? Icons.light_mode_outlined
                  : Icons.dark_mode_outlined,
              color: c.textSecondary,
              size: 20,
            ),
            tooltip: '切换日/夜模式',
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: Column(
        children: [
          // 已选目录筛选条
          if (ctrl.folders.isNotEmpty)
            SizedBox(
              height: 44,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                children: [
                  _FolderChip(
                    label: '全部 (${ctrl.libraryTracks.length})',
                    selected: ctrl.selectedFolderFilter == null,
                    onTap: () => ctrl.setFolderFilter(null),
                  ),
                  for (final dir in ctrl.folders) ...[
                    const SizedBox(width: 8),
                    _FolderChip(
                      label: p.basename(dir),
                      selected: ctrl.selectedFolderFilter == dir,
                      onTap: () => ctrl.setFolderFilter(dir),
                      onLongPress: () => _confirmRemoveDirectory(dir),
                    ),
                  ],
                ],
              ),
            ),

          if (ctrl.isScanning)
            LinearProgressIndicator(
              minHeight: 1.5,
              backgroundColor: Colors.transparent,
              valueColor: AlwaysStoppedAnimation<Color>(c.accent),
            ),

          Expanded(
            child: ctrl.libraryTracks.isEmpty && !ctrl.isScanning
                ? _EmptyLibraryState(
                    onAddDirectory: _handleAddDirectory,
                    onImportFiles: _handleImportFiles,
                  )
                : tracks.isEmpty
                    ? Center(
                        child: Text(
                          '没有匹配的本地音频',
                          style: TextStyle(color: c.textMuted, fontSize: 14),
                        ),
                      )
                    : RefreshIndicator(
                        color: c.accent,
                        backgroundColor: c.surfaceElevated,
                        onRefresh: ctrl.rescanLibrary,
                        child: ListView.builder(
                          padding: const EdgeInsets.fromLTRB(6, 4, 6, 110),
                          itemCount: tracks.length,
                          itemBuilder: (context, index) {
                            final track = tracks[index];
                            final isCurrent =
                                ctrl.currentTrack?.path == track.path;
                            return TrackTile(
                              track: track,
                              isCurrent: isCurrent,
                              isPlaying: isCurrent && ctrl.isPlaying,
                              onTap: () async {
                                await ctrl.playTrack(
                                  track,
                                  fromQueue: tracks,
                                );
                                widget.onOpenPlayer();
                              },
                              onMoreTap: () => showAddToPlaylistSheet(
                                context,
                                ctrl,
                                track,
                              ),
                            );
                          },
                        ),
                      ),
          ),
        ],
      ),
    );
  }
}

class _FolderChip extends StatelessWidget {
  const _FolderChip({
    required this.label,
    required this.selected,
    required this.onTap,
    this.onLongPress,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    final c = context.vesper;
    return GestureDetector(
      onTap: onTap,
      onLongPress: onLongPress,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 5),
        decoration: BoxDecoration(
          color: selected ? c.accentSoft : c.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: selected ? c.accent.withValues(alpha: 0.6) : c.border,
            width: 0.85,
          ),
        ),
        alignment: Alignment.center,
        child: Text(
          label,
          style: TextStyle(
            color: selected ? c.accent : c.textSecondary,
            fontSize: 12.5,
            fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
          ),
        ),
      ),
    );
  }
}

class _EmptyLibraryState extends StatelessWidget {
  const _EmptyLibraryState({
    required this.onAddDirectory,
    required this.onImportFiles,
  });

  final VoidCallback onAddDirectory;
  final VoidCallback onImportFiles;

  @override
  Widget build(BuildContext context) {
    final c = context.vesper;

    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 36),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                color: c.accentSoft,
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.nights_stay_outlined,
                color: c.accent,
                size: 30,
              ),
            ),
            const SizedBox(height: 20),
            Text(
              '静谧离线 · 声画同频',
              style: TextStyle(
                color: c.textPrimary,
                fontSize: 18,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.5,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              '选择一个存放音频的本地目录，暮音会自动匹配同名的 .vtt 与 .lrc 台词文件。全程离线，不联网。',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: c.textSecondary,
                fontSize: 13.5,
                height: 1.65,
              ),
            ),
            const SizedBox(height: 28),
            SizedBox(
              width: 210,
              child: FilledButton.icon(
                onPressed: onAddDirectory,
                style: FilledButton.styleFrom(
                  backgroundColor: c.accent,
                  foregroundColor: Theme.of(context).colorScheme.onPrimary,
                  padding: const EdgeInsets.symmetric(vertical: 13),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(24),
                  ),
                ),
                icon: const Icon(Icons.folder_open_rounded, size: 19),
                label: const Text(
                  '选择本地目录',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
            ),
            const SizedBox(height: 10),
            TextButton(
              onPressed: onImportFiles,
              child: Text(
                '或导入单个音频文件',
                style: TextStyle(color: c.textMuted, fontSize: 13),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
