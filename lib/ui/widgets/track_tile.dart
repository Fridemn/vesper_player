import 'dart:io';
import 'package:flutter/material.dart';

import '../../models/audio_track.dart';
import '../../theme/vesper_theme.dart';
import 'spectral_artwork.dart';

class TrackTile extends StatelessWidget {
  const TrackTile({
    super.key,
    required this.track,
    required this.isCurrent,
    required this.isPlaying,
    required this.onTap,
    this.indexNumber,
    this.onMoreTap,
    this.trailing,
  });

  final AudioTrack track;
  final bool isCurrent;
  final bool isPlaying;
  final VoidCallback onTap;
  final int? indexNumber;
  final VoidCallback? onMoreTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final c = context.vesper;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: isCurrent
            ? BoxDecoration(
                color: c.surfaceElevated.withValues(alpha: 0.72),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: c.spectrumCoral.withValues(alpha: 0.26),
                  width: 0.8,
                ),
              )
            : null,
        child: Row(
          children: [
            if (indexNumber != null)
              SizedBox(
                width: 30,
                child: isCurrent
                    ? Icon(
                        isPlaying
                            ? Icons.graphic_eq_rounded
                            : Icons.pause_rounded,
                        color: c.spectrumGold,
                        size: 18,
                      )
                    : Text(
                        indexNumber!.toString().padLeft(2, '0'),
                        style: TextStyle(
                          color: c.textMuted,
                          fontSize: 12,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
              )
            else ...[
              _TrackThumb(
                coverPath: track.coverPath,
                seed: track.folderPath,
                isCurrent: isCurrent,
                isPlaying: isPlaying,
              ),
              const SizedBox(width: 13),
            ],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    track.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: isCurrent ? c.spectrumGold : c.textPrimary,
                      fontSize: 14.5,
                      fontWeight: isCurrent ? FontWeight.w600 : FontWeight.w400,
                      letterSpacing: 0.1,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          indexNumber != null
                              ? track.extension
                              : '${track.folderName} · ${track.extension}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: c.textMuted,
                            fontSize: 11.5,
                            letterSpacing: 0.3,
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
                icon: Icon(
                  Icons.more_horiz_rounded,
                  color: c.textMuted,
                  size: 19,
                ),
                visualDensity: VisualDensity.compact,
                tooltip: '更多操作',
              ),
          ],
        ),
      ),
    );
  }
}

class _TrackThumb extends StatelessWidget {
  const _TrackThumb({
    required this.coverPath,
    required this.seed,
    required this.isCurrent,
    required this.isPlaying,
  });

  final String? coverPath;
  final String seed;
  final bool isCurrent;
  final bool isPlaying;

  @override
  Widget build(BuildContext context) {
    final c = context.vesper;

    return SizedBox(
      width: 42,
      height: 42,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (coverPath != null)
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: Image.file(
                File(coverPath!),
                fit: BoxFit.cover,
                cacheWidth: 110,
                errorBuilder: (_, _, _) =>
                    SpectralArtwork(seed: seed, borderRadius: 10),
              ),
            )
          else
            SpectralArtwork(seed: seed, borderRadius: 10),
          if (isCurrent)
            Container(
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.48),
                borderRadius: BorderRadius.circular(10),
              ),
              alignment: Alignment.center,
              child: Icon(
                isPlaying ? Icons.graphic_eq_rounded : Icons.pause_rounded,
                color: c.spectrumGold,
                size: 19,
              ),
            ),
        ],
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
        color: tint.withValues(alpha: 0.13),
        borderRadius: BorderRadius.circular(5),
        border: Border.all(color: tint.withValues(alpha: 0.32), width: 0.7),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: tint,
          fontSize: 9.5,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.7,
        ),
      ),
    );
  }
}
