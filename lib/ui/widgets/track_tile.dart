import 'dart:io';
import 'package:flutter/material.dart';

import '../../models/audio_track.dart';
import '../../theme/vesper_theme.dart';

class TrackTile extends StatelessWidget {
  const TrackTile({
    super.key,
    required this.track,
    required this.isCurrent,
    required this.isPlaying,
    required this.onTap,
    this.onMoreTap,
    this.trailing,
  });

  final AudioTrack track;
  final bool isCurrent;
  final bool isPlaying;
  final VoidCallback onTap;
  final VoidCallback? onMoreTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final c = context.vesper;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Row(
          children: [
            _TrackCover(
              coverPath: track.coverPath,
              isCurrent: isCurrent,
              isPlaying: isPlaying,
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    track.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: isCurrent ? c.accent : c.textPrimary,
                      fontSize: 15,
                      fontWeight: isCurrent ? FontWeight.w600 : FontWeight.w500,
                      letterSpacing: 0.1,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          '${track.folderName} · ${track.extension}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: c.textMuted,
                            fontSize: 12,
                          ),
                        ),
                      ),
                      if (track.hasSubtitles) ...[
                        const SizedBox(width: 8),
                        _SubtitleFormatBadge(
                          format: track.primarySubtitle!.format,
                          count: track.subtitles.length,
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
            if (trailing != null)
              trailing!
            else if (onMoreTap != null)
              IconButton(
                onPressed: onMoreTap,
                icon: Icon(Icons.more_horiz_rounded, color: c.textMuted, size: 20),
                visualDensity: VisualDensity.compact,
                tooltip: '更多操作',
              ),
          ],
        ),
      ),
    );
  }
}

class _TrackCover extends StatelessWidget {
  const _TrackCover({
    required this.coverPath,
    required this.isCurrent,
    required this.isPlaying,
  });

  final String? coverPath;
  final bool isCurrent;
  final bool isPlaying;

  @override
  Widget build(BuildContext context) {
    final c = context.vesper;

    return Container(
      width: 44,
      height: 44,
      decoration: BoxDecoration(
        color: isCurrent ? c.accentSoft : c.surfaceElevated,
        borderRadius: BorderRadius.circular(11),
        border: Border.all(
          color: isCurrent ? c.accent.withValues(alpha: 0.45) : c.border,
          width: 0.9,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (coverPath != null)
            Image.file(
              File(coverPath!),
              fit: BoxFit.cover,
              cacheWidth: 120,
              errorBuilder: (_, _, _) => _fallbackIcon(c),
            )
          else
            _fallbackIcon(c),
          if (isCurrent)
            Container(
              color: Colors.black.withValues(alpha: coverPath != null ? 0.42 : 0),
              alignment: Alignment.center,
              child: Icon(
                isPlaying
                    ? Icons.graphic_eq_rounded
                    : Icons.pause_rounded,
                color: c.accent,
                size: 20,
              ),
            ),
        ],
      ),
    );
  }

  Widget _fallbackIcon(VesperColors c) {
    return Center(
      child: Icon(
        Icons.music_note_rounded,
        size: 19,
        color: isCurrent ? Colors.transparent : c.textMuted,
      ),
    );
  }
}

class _SubtitleFormatBadge extends StatelessWidget {
  const _SubtitleFormatBadge({
    required this.format,
    required this.count,
  });

  final SubtitleFormat format;
  final int count;

  @override
  Widget build(BuildContext context) {
    final c = context.vesper;
    final tint = format == SubtitleFormat.vtt ? c.vttBadge : c.lrcBadge;
    final label = count > 1 ? '${format.label} +${count - 1}' : format.label;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
      decoration: BoxDecoration(
        color: tint.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(5),
        border: Border.all(color: tint.withValues(alpha: 0.3), width: 0.7),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: tint,
          fontSize: 10,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.5,
        ),
      ),
    );
  }
}
