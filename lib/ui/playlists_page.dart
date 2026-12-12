import 'package:flutter/material.dart';

import '../models/playlist.dart';
import '../state/vesper_controller.dart';
import '../theme/vesper_theme.dart';
import 'widgets/player_sheets.dart';
import 'widgets/track_tile.dart';

/// 自定义播放列表页：跨目录收藏、新建/重命名/删除、拖拽排序
class PlaylistsPage extends StatelessWidget {
  const PlaylistsPage({
    super.key,
    required this.controller,
    required this.onOpenPlayer,
  });

  final VesperController controller;
  final VoidCallback onOpenPlayer;

  Future<void> _createPlaylist(BuildContext context) async {
    final name = await showCreatePlaylistDialog(context);
    if (name != null && name.trim().isNotEmpty) {
      await controller.createPlaylist(name);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.vesper;
    final playlists = controller.playlists;

    return Scaffold(
      appBar: AppBar(
        title: const Text('列表'),
        actions: [
          IconButton(
            onPressed: () => _createPlaylist(context),
            icon: Icon(Icons.add_rounded, color: c.accent, size: 24),
            tooltip: '新建列表',
          ),
          const SizedBox(width: 6),
        ],
      ),
      body: playlists.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 36),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.queue_music_rounded,
                      size: 38,
                      color: c.textMuted.withValues(alpha: 0.65),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      '还没有自定义列表',
                      style: TextStyle(
                        color: c.textSecondary,
                        fontSize: 15,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '可以跨目录整理助眠音声或听力合集，支持长按拖拽调整顺序。',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: c.textMuted,
                        fontSize: 13,
                        height: 1.55,
                      ),
                    ),
                    const SizedBox(height: 20),
                    OutlinedButton.icon(
                      onPressed: () => _createPlaylist(context),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: c.accent,
                        side: BorderSide(color: c.accent.withValues(alpha: 0.5)),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(22),
                        ),
                      ),
                      icon: const Icon(Icons.add_rounded, size: 18),
                      label: const Text('新建列表'),
                    ),
                  ],
                ),
              ),
            )
          : ListView.separated(
              padding: const EdgeInsets.fromLTRB(14, 8, 14, 110),
              itemCount: playlists.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (context, index) {
                final pl = playlists[index];
                final resolvedCount =
                    controller.resolvePlaylistTracks(pl).length;

                return Material(
                  color: c.surface,
                  borderRadius: BorderRadius.circular(16),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(16),
                    onTap: () {
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => PlaylistDetailPage(
                            controller: controller,
                            playlistId: pl.id,
                            onOpenPlayer: onOpenPlayer,
                          ),
                        ),
                      );
                    },
                    child: Container(
                      padding: const EdgeInsets.fromLTRB(16, 14, 8, 14),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: c.border, width: 0.85),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 42,
                            height: 42,
                            decoration: BoxDecoration(
                              color: c.accentSoft,
                              borderRadius: BorderRadius.circular(11),
                            ),
                            child: Icon(
                              Icons.queue_music_rounded,
                              color: c.accent,
                              size: 20,
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  pl.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: c.textPrimary,
                                    fontSize: 15.5,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  '$resolvedCount 首音频',
                                  style: TextStyle(
                                    color: c.textMuted,
                                    fontSize: 12.5,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          PopupMenuButton<String>(
                            icon: Icon(
                              Icons.more_horiz_rounded,
                              color: c.textMuted,
                              size: 20,
                            ),
                            color: c.surfaceElevated,
                            onSelected: (action) async {
                              if (action == 'rename') {
                                final newName = await showCreatePlaylistDialog(
                                  context,
                                  initialName: pl.name,
                                  title: '重命名列表',
                                );
                                if (newName != null) {
                                  await controller.renamePlaylist(
                                    pl.id,
                                    newName,
                                  );
                                }
                              } else if (action == 'delete') {
                                await controller.deletePlaylist(pl.id);
                              }
                            },
                            itemBuilder: (_) => [
                              PopupMenuItem(
                                value: 'rename',
                                child: Text(
                                  '重命名',
                                  style: TextStyle(color: c.textPrimary),
                                ),
                              ),
                              PopupMenuItem(
                                value: 'delete',
                                child: Text(
                                  '删除列表',
                                  style: TextStyle(
                                    color: Theme.of(context).colorScheme.error,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
    );
  }
}

class PlaylistDetailPage extends StatelessWidget {
  const PlaylistDetailPage({
    super.key,
    required this.controller,
    required this.playlistId,
    required this.onOpenPlayer,
  });

  final VesperController controller;
  final String playlistId;
  final VoidCallback onOpenPlayer;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final c = context.vesper;
        final playlist = controller.playlists.cast<UserPlaylist?>().firstWhere(
          (p) => p?.id == playlistId,
          orElse: () => null,
        );
        if (playlist == null) {
          return Scaffold(
            appBar: AppBar(),
            body: Center(
              child: Text('列表已删除', style: TextStyle(color: c.textMuted)),
            ),
          );
        }

        final tracks = controller.resolvePlaylistTracks(playlist);

        return Scaffold(
          appBar: AppBar(
            title: Text(playlist.name),
            actions: [
              if (tracks.isNotEmpty)
                TextButton.icon(
                  onPressed: () async {
                    await controller.playTrack(
                      tracks.first,
                      fromQueue: tracks,
                      resumeSavedPosition: false,
                    );
                    onOpenPlayer();
                  },
                  icon: Icon(Icons.play_arrow_rounded,
                      size: 19, color: c.accent),
                  label: Text('全部播放', style: TextStyle(color: c.accent)),
                ),
              const SizedBox(width: 6),
            ],
          ),
          body: tracks.isEmpty
              ? Center(
                  child: Text(
                    '列表为空，可在曲库中点击音频右侧「···」加入',
                    style: TextStyle(color: c.textMuted, fontSize: 13.5),
                  ),
                )
              : ReorderableListView.builder(
                  padding: const EdgeInsets.fromLTRB(6, 4, 6, 40),
                  itemCount: tracks.length,
                  onReorder: (oldIndex, newIndex) =>
                      controller.reorderPlaylistTracks(
                        playlist.id,
                        oldIndex,
                        newIndex,
                      ),
                  itemBuilder: (context, index) {
                    final track = tracks[index];
                    final isCurrent =
                        controller.currentTrack?.path == track.path;

                    return Dismissible(
                      key: ValueKey('${playlist.id}_${track.path}'),
                      direction: DismissDirection.endToStart,
                      background: Container(
                        alignment: Alignment.centerRight,
                        padding: const EdgeInsets.only(right: 22),
                        color: Theme.of(context)
                            .colorScheme
                            .error
                            .withValues(alpha: 0.18),
                        child: Icon(
                          Icons.delete_outline_rounded,
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                      onDismissed: (_) => controller.removeTrackFromPlaylist(
                        playlist.id,
                        track.path,
                      ),
                      child: TrackTile(
                        track: track,
                        isCurrent: isCurrent,
                        isPlaying: isCurrent && controller.isPlaying,
                        onTap: () async {
                          await controller.playTrack(track, fromQueue: tracks);
                          onOpenPlayer();
                        },
                        trailing: ReorderableDragStartListener(
                          index: index,
                          child: Padding(
                            padding: const EdgeInsets.all(8),
                            child: Icon(
                              Icons.drag_handle_rounded,
                              color: c.textMuted,
                              size: 20,
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
        );
      },
    );
  }
}
