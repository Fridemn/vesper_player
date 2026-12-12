import 'dart:io';
import 'package:flutter/material.dart';

import '../../state/vesper_controller.dart';
import '../../theme/vesper_theme.dart';
import 'spectral_artwork.dart';

/// 底部悬浮胶囊播放条：展示曲名、实时同步台词与光谱渐变进度细线
class MiniPlayer extends StatelessWidget {
  const MiniPlayer({
    super.key,
    required this.controller,
    required this.onTap,
  });

  final VesperController controller;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final track = controller.currentTrack;
    if (track == null) return const SizedBox.shrink();

    final c = context.vesper;
    final durMs = controller.duration.inMilliseconds;
    final posMs = controller.position.inMilliseconds;
    final progress = durMs > 0 ? (posMs / durMs).clamp(0.0, 1.0) : 0.0;
    final previewLine = controller.previewCue?.singleLinePreview;

    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
      child: Material(
        color: c.surfaceElevated.withValues(alpha: 0.96),
        borderRadius: BorderRadius.circular(18),
        clipBehavior: Clip.antiAlias,
        elevation: 0,
        child: InkWell(
          onTap: onTap,
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: c.border, width: 0.9),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(11, 9, 8, 9),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 40,
                        height: 40,
                        child: Builder(
                          builder: (_) {
                            final thumbPath = controller.albumSettings.enabled
                                ? (controller.currentAlbumImagePath ??
                                    track.coverPath)
                                : track.coverPath;
                            if (thumbPath == null) {
                              return SpectralArtwork(
                                seed: track.folderPath,
                                borderRadius: 10,
                              );
                            }
                            return ClipRRect(
                              borderRadius: BorderRadius.circular(10),
                              child: AnimatedSwitcher(
                                duration: const Duration(milliseconds: 600),
                                child: Image.file(
                                  File(thumbPath),
                                  key: ValueKey(thumbPath),
                                  fit: BoxFit.cover,
                                  width: 40,
                                  height: 40,
                                  cacheWidth: 100,
                                  gaplessPlayback: true,
                                  errorBuilder: (_, _, _) => SpectralArtwork(
                                    seed: track.folderPath,
                                    borderRadius: 10,
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              track.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: c.textPrimary,
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 2),
                            AnimatedSwitcher(
                              duration: const Duration(milliseconds: 220),
                              layoutBuilder: (currentChild, previousChildren) =>
                                  Align(
                                alignment: Alignment.centerLeft,
                                child: currentChild ?? const SizedBox.shrink(),
                              ),
                              child: Text(
                                previewLine ?? track.folderName,
                                key: ValueKey(previewLine ?? track.folderName),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: previewLine != null
                                      ? c.spectrumCyan.withValues(alpha: 0.92)
                                      : c.textMuted,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        onPressed: controller.togglePlayPause,
                        icon: Icon(
                          controller.isPlaying
                              ? Icons.pause_rounded
                              : Icons.play_arrow_rounded,
                          color: c.textPrimary,
                          size: 26,
                        ),
                        tooltip: controller.isPlaying ? '暂停' : '播放',
                      ),
                    ],
                  ),
                ),
                SpectralHairlineProgress(value: progress, height: 2.2),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
