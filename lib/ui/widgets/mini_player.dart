import 'dart:io';
import 'package:flutter/material.dart';

import '../../state/vesper_controller.dart';
import '../../theme/vesper_theme.dart';

/// 底部极简悬浮播放条：展示曲名与实时同步台词预览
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
        color: c.surfaceElevated,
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
                  padding: const EdgeInsets.fromLTRB(12, 10, 8, 9),
                  child: Row(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: c.accentSoft,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: track.coverPath != null
                            ? Image.file(
                                File(track.coverPath!),
                                fit: BoxFit.cover,
                                cacheWidth: 100,
                                errorBuilder: (_, _, _) => Icon(
                                  Icons.graphic_eq_rounded,
                                  color: c.accent,
                                  size: 20,
                                ),
                              )
                            : Icon(
                                Icons.graphic_eq_rounded,
                                color: c.accent,
                                size: 20,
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
                                      ? c.accent.withValues(alpha: 0.9)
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
                LinearProgressIndicator(
                  value: progress,
                  minHeight: 2,
                  backgroundColor: Colors.transparent,
                  valueColor: AlwaysStoppedAnimation<Color>(c.accent),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
