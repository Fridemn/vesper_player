import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:path/path.dart' as p;

import '../models/directory_playlist.dart';
import '../state/vesper_controller.dart';
import '../theme/vesper_theme.dart';
import 'widgets/player_sheets.dart';
import 'widgets/spectral_artwork.dart';
import 'widgets/track_tile.dart';

/// 本地目录库：严格保持实际目录划分，按文件夹自动生成独立目录列表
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
    final dirCount = widget.controller.directoryPlaylists.length;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          '已添加根目录「${p.basename(dir)}」，已按目录划分 $dirCount 个列表',
        ),
      ),
    );
  }

  Future<void> _handleImportFiles() async {
    final added = await widget.controller.importAudioFiles();
    if (!mounted || added == 0) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('已按所在目录导入 $added 个音频文件')),
    );
  }

  Future<void> _confirmRemoveDirectory(String dirPath) async {
    final c = context.vesper;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          '移除根目录',
          style: TextStyle(color: c.textPrimary, fontSize: 17),
        ),
        content: Text(
          '仅从暮音中移除「${p.basename(dirPath)}」，不会删除手机里的本地文件。',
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

  void _openDirectoryDetail(DirectoryPlaylist dirPlaylist) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => DirectoryDetailPage(
          controller: widget.controller,
          directoryPath: dirPlaylist.directoryPath,
          onOpenPlayer: widget.onOpenPlayer,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = widget.controller;
    final c = context.vesper;
    final dirLists = ctrl.filteredDirectoryPlaylists;

    return Scaffold(
      appBar: AppBar(
        title: _searching
            ? TextField(
                controller: _searchController,
                autofocus: true,
                style: TextStyle(color: c.textPrimary, fontSize: 15.5),
                decoration: InputDecoration(
                  hintText: '搜索目录或音频名称…',
                  hintStyle: TextStyle(color: c.textMuted, fontSize: 14.5),
                  border: InputBorder.none,
                ),
                onChanged: ctrl.setSearchQuery,
              )
            : Row(
                children: [
                  SvgPicture.asset(
                    'assets/icon/vesper_mark.svg',
                    width: 24,
                    height: 24,
                  ),
                  const SizedBox(width: 9),
                  const Text('暮音'),
                  const SizedBox(width: 8),
                  Text(
                    'VESPER',
                    style: TextStyle(
                      color: c.textMuted,
                      fontSize: 10,
                      fontWeight: FontWeight.w500,
                      letterSpacing: 2.8,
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
              size: 21,
            ),
            tooltip: _searching ? '关闭搜索' : '搜索',
          ),
          PopupMenuButton<String>(
            icon: Icon(
              Icons.create_new_folder_outlined,
              color: c.textSecondary,
              size: 20,
            ),
            color: c.surfaceElevated,
            tooltip: '添加本地目录',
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
                child: Text('添加本地根目录', style: TextStyle(color: c.textPrimary)),
              ),
              PopupMenuItem(
                value: 'file',
                child: Text('导入单个音频', style: TextStyle(color: c.textPrimary)),
              ),
              PopupMenuItem(
                value: 'rescan',
                child: Text('重新扫描目录', style: TextStyle(color: c.textPrimary)),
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
              size: 19,
            ),
            tooltip: '切换日/夜模式',
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: Column(
        children: [
          // 多个根目录时显示根目录筛选胶囊（长按移除根目录）
          if (ctrl.folders.length > 1)
            SizedBox(
              height: 44,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                children: [
                  _RootChip(
                    label: '全部目录 (${ctrl.directoryPlaylists.length})',
                    selected: ctrl.selectedRootFilter == null,
                    onTap: () => ctrl.setRootFilter(null),
                  ),
                  for (final root in ctrl.folders) ...[
                    const SizedBox(width: 8),
                    _RootChip(
                      label: p.basename(root),
                      selected: ctrl.selectedRootFilter == root,
                      onTap: () => ctrl.setRootFilter(root),
                      onLongPress: () => _confirmRemoveDirectory(root),
                    ),
                  ],
                ],
              ),
            )
          else if (ctrl.folders.length == 1)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 2, 16, 6),
              child: Row(
                children: [
                  Text(
                    '${dirLists.length} 个目录 · ${ctrl.totalTrackCount} 首音频',
                    style: TextStyle(
                      color: c.textMuted,
                      fontSize: 11.5,
                      letterSpacing: 0.6,
                    ),
                  ),
                  const Spacer(),
                  GestureDetector(
                    onLongPress: () =>
                        _confirmRemoveDirectory(ctrl.folders.first),
                    onTap: () => _confirmRemoveDirectory(ctrl.folders.first),
                    child: Text(
                      p.basename(ctrl.folders.first),
                      style: TextStyle(
                        color: c.textMuted,
                        fontSize: 11.5,
                      ),
                    ),
                  ),
                ],
              ),
            ),

          if (ctrl.isScanning)
            LinearProgressIndicator(
              minHeight: 1.5,
              backgroundColor: Colors.transparent,
              valueColor: AlwaysStoppedAnimation<Color>(c.spectrumCyan),
            ),

          Expanded(
            child: ctrl.directoryPlaylists.isEmpty && !ctrl.isScanning
                ? _EmptyLibraryState(
                    onAddDirectory: _handleAddDirectory,
                    onImportFiles: _handleImportFiles,
                  )
                : dirLists.isEmpty
                    ? Center(
                        child: Text(
                          '没有匹配的目录或音频',
                          style: TextStyle(color: c.textMuted, fontSize: 14),
                        ),
                      )
                    : RefreshIndicator(
                        color: c.spectrumGold,
                        backgroundColor: c.surfaceElevated,
                        onRefresh: ctrl.rescanLibrary,
                        child: GridView.builder(
                          padding: const EdgeInsets.fromLTRB(14, 8, 14, 118),
                          gridDelegate:
                              SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount:
                                MediaQuery.sizeOf(context).width >= 640 ? 4 : 2,
                            crossAxisSpacing: 12,
                            mainAxisSpacing: 14,
                            childAspectRatio: 0.78,
                          ),
                          itemCount: dirLists.length,
                          itemBuilder: (context, index) {
                            final dp = dirLists[index];
                            final isCurrentDir =
                                ctrl.currentTrack?.folderPath ==
                                dp.directoryPath;
                            return _DirectoryGalleryCard(
                              dirPlaylist: dp,
                              isCurrentDir: isCurrentDir,
                              isPlaying: isCurrentDir && ctrl.isPlaying,
                              onTap: () => _openDirectoryDetail(dp),
                              onQuickPlay: () async {
                                await ctrl.playDirectoryPlaylist(dp);
                                widget.onOpenPlayer();
                              },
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

class _DirectoryGalleryCard extends StatelessWidget {
  const _DirectoryGalleryCard({
    required this.dirPlaylist,
    required this.isCurrentDir,
    required this.isPlaying,
    required this.onTap,
    required this.onQuickPlay,
  });

  final DirectoryPlaylist dirPlaylist;
  final bool isCurrentDir;
  final bool isPlaying;
  final VoidCallback onTap;
  final VoidCallback onQuickPlay;

  @override
  Widget build(BuildContext context) {
    final c = context.vesper;

    return Material(
      color: c.surface,
      borderRadius: BorderRadius.circular(18),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: isCurrentDir
                  ? c.spectrumCoral.withValues(alpha: 0.5)
                  : c.border,
              width: 0.9,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 顶部正方形画廊视觉区
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      if (dirPlaylist.coverPath != null)
                        ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: Image.file(
                            File(dirPlaylist.coverPath!),
                            fit: BoxFit.cover,
                            cacheWidth: 360,
                            errorBuilder: (_, _, _) => SpectralArtwork(
                              seed: dirPlaylist.directoryPath,
                              borderRadius: 12,
                            ),
                          ),
                        )
                      else
                        SpectralArtwork(
                          seed: dirPlaylist.directoryPath,
                          borderRadius: 12,
                        ),

                      // 右下角极简快速播放圆钮
                      Positioned(
                        right: 8,
                        bottom: 8,
                        child: GestureDetector(
                          onTap: onQuickPlay,
                          child: Container(
                            width: 34,
                            height: 34,
                            decoration: BoxDecoration(
                              color: const Color(0xCC0D0E15),
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.18),
                                width: 0.8,
                              ),
                            ),
                            child: Icon(
                              isPlaying
                                  ? Icons.graphic_eq_rounded
                                  : Icons.play_arrow_rounded,
                              color: isCurrentDir
                                  ? c.spectrumGold
                                  : Colors.white,
                              size: 18,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // 底部精简文字信息
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 11),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      dirPlaylist.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: isCurrentDir ? c.spectrumGold : c.textPrimary,
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Text(
                          dirPlaylist.imageCount > 1
                              ? '${dirPlaylist.trackCount} 首 · ${dirPlaylist.imageCount} 图'
                              : '${dirPlaylist.trackCount} 首',
                          style: TextStyle(
                            color: c.textMuted,
                            fontSize: 11.5,
                          ),
                        ),
                        const Spacer(),
                        if (dirPlaylist.hasVtt)
                          _MicroFormatDot(
                            label: 'VTT',
                            color: c.vttBadge,
                          ),
                        if (dirPlaylist.hasVtt && dirPlaylist.hasLrc)
                          const SizedBox(width: 5),
                        if (dirPlaylist.hasLrc)
                          _MicroFormatDot(
                            label: 'LRC',
                            color: c.lrcBadge,
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MicroFormatDot extends StatelessWidget {
  const _MicroFormatDot({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Text(
      label,
      style: TextStyle(
        color: color.withValues(alpha: 0.9),
        fontSize: 9.5,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.8,
      ),
    );
  }
}

/// 单个目录专属列表页：只展示并顺序播放该目录下的音频
class DirectoryDetailPage extends StatelessWidget {
  const DirectoryDetailPage({
    super.key,
    required this.controller,
    required this.directoryPath,
    required this.onOpenPlayer,
  });

  final VesperController controller;
  final String directoryPath;
  final VoidCallback onOpenPlayer;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final c = context.vesper;
        final dp = controller.findDirectoryPlaylist(directoryPath);
        if (dp == null) {
          return Scaffold(
            appBar: AppBar(),
            body: Center(
              child: Text('目录已移除', style: TextStyle(color: c.textMuted)),
            ),
          );
        }

        return Scaffold(
          appBar: AppBar(
            title: Text(
              dp.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          body: CustomScrollView(
            slivers: [
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(18, 8, 18, 16),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 84,
                        height: 84,
                        child: dp.coverPath != null
                            ? ClipRRect(
                                borderRadius: BorderRadius.circular(16),
                                child: Image.file(
                                  File(dp.coverPath!),
                                  fit: BoxFit.cover,
                                  cacheWidth: 220,
                                  errorBuilder: (_, _, _) => SpectralArtwork(
                                    seed: dp.directoryPath,
                                    borderRadius: 16,
                                  ),
                                ),
                              )
                            : SpectralArtwork(
                                seed: dp.directoryPath,
                                borderRadius: 16,
                              ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              dp.relativePath,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: c.textMuted,
                                fontSize: 11.5,
                                height: 1.4,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              dp.imageCount > 0
                                  ? '${dp.trackCount} 首音频 · ${dp.subtitledTrackCount} 首台词 · ${dp.imageCount} 张相册图'
                                  : '${dp.trackCount} 首音频 · ${dp.subtitledTrackCount} 首含台词',
                              style: TextStyle(
                                color: c.textSecondary,
                                fontSize: 12.5,
                              ),
                            ),
                            const SizedBox(height: 10),
                            GestureDetector(
                              onTap: () async {
                                await controller.playDirectoryPlaylist(
                                  dp,
                                  resumeSavedPosition: false,
                                );
                                onOpenPlayer();
                              },
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 15,
                                  vertical: 7,
                                ),
                                decoration: BoxDecoration(
                                  gradient: c.spectrumLinear,
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: const Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.play_arrow_rounded,
                                      size: 16,
                                      color: Color(0xFF0D0E15),
                                    ),
                                    SizedBox(width: 4),
                                    Text(
                                      '顺序播放',
                                      style: TextStyle(
                                        color: Color(0xFF0D0E15),
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: Divider(
                  indent: 18,
                  endIndent: 18,
                  color: c.border,
                ),
              ),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(6, 6, 6, 48),
                sliver: SliverList.builder(
                  itemCount: dp.tracks.length,
                  itemBuilder: (context, index) {
                    final track = dp.tracks[index];
                    final isCurrent = controller.currentTrack?.path == track.path;
                    return TrackTile(
                      track: track,
                      indexNumber: index + 1,
                      isCurrent: isCurrent,
                      isPlaying: isCurrent && controller.isPlaying,
                      onTap: () async {
                        await controller.playTrack(
                          track,
                          fromQueue: dp.tracks,
                        );
                        onOpenPlayer();
                      },
                      onMoreTap: () => showAddToPlaylistSheet(
                        context,
                        controller,
                        track,
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _RootChip extends StatelessWidget {
  const _RootChip({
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
          color: selected ? c.surfaceElevated : c.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: selected ? c.spectrumCyan.withValues(alpha: 0.6) : c.border,
            width: 0.85,
          ),
        ),
        alignment: Alignment.center,
        child: Text(
          label,
          style: TextStyle(
            color: selected ? c.spectrumCyan : c.textSecondary,
            fontSize: 12,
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
            SvgPicture.asset(
              'assets/icon/vesper_mark.svg',
              width: 96,
              height: 96,
            ),
            const SizedBox(height: 18),
            Text(
              'OFFLINE · VTT & LRC',
              style: TextStyle(
                color: c.textMuted,
                fontSize: 10.5,
                fontWeight: FontWeight.w600,
                letterSpacing: 3.2,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              '选择本地音频根目录，暮音将保留原有子目录划分自动生成独立列表，并匹配 .vtt / .lrc 台词（支持繁转简）。',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: c.textSecondary,
                fontSize: 13.5,
                height: 1.65,
              ),
            ),
            const SizedBox(height: 28),
            GestureDetector(
              onTap: onAddDirectory,
              child: Container(
                width: 204,
                padding: const EdgeInsets.symmetric(vertical: 13),
                decoration: BoxDecoration(
                  gradient: c.spectrumLinear,
                  borderRadius: BorderRadius.circular(24),
                ),
                alignment: Alignment.center,
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.folder_open_rounded,
                      size: 18,
                      color: Color(0xFF0D0E15),
                    ),
                    SizedBox(width: 8),
                    Text(
                      '选择本地目录',
                      style: TextStyle(
                        color: Color(0xFF0D0E15),
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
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
