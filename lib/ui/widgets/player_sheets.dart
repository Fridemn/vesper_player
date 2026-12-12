import 'dart:io';
import 'package:flutter/material.dart';

import '../../models/audio_track.dart';
import '../../models/playback_settings.dart';
import '../../state/vesper_controller.dart';
import '../../theme/vesper_theme.dart';
import 'format_helpers.dart';

/// 睡眠定时设置面板
Future<void> showSleepTimerSheet(
  BuildContext context,
  VesperController controller,
) {
  return showModalBottomSheet<void>(
    context: context,
    builder: (ctx) => ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final c = context.vesper;
        final presets = [15, 30, 45, 60, 90];

        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(22, 16, 22, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _SheetHandle(color: c.border),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Text(
                      '睡眠定时',
                      style: TextStyle(
                        color: c.textPrimary,
                        fontSize: 17,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const Spacer(),
                    if (controller.hasSleepTimer)
                      TextButton(
                        onPressed: () {
                          controller.cancelSleepTimer();
                          Navigator.pop(context);
                        },
                        child: Text('取消定时', style: TextStyle(color: c.accent)),
                      ),
                  ],
                ),
                if (controller.sleepTimerType == SleepTimerType.countdown) ...[
                  const SizedBox(height: 4),
                  Text(
                    '剩余 ${formatDuration(controller.sleepRemaining)} 后自动暂停',
                    style: TextStyle(
                      color: c.accent,
                      fontSize: 13,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ] else if (controller.sleepTimerType ==
                    SleepTimerType.endOfTrack) ...[
                  const SizedBox(height: 4),
                  Text(
                    '当前音频播放结束后自动暂停',
                    style: TextStyle(color: c.accent, fontSize: 13),
                  ),
                ],
                const SizedBox(height: 16),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    for (final mins in presets)
                      _ChoicePill(
                        label: '$mins 分钟',
                        selected: false,
                        onTap: () {
                          controller.setSleepCountdown(Duration(minutes: mins));
                          Navigator.pop(context);
                        },
                      ),
                    _ChoicePill(
                      label: '播完本曲停止',
                      selected:
                          controller.sleepTimerType == SleepTimerType.endOfTrack,
                      onTap: () {
                        controller.setSleepEndOfTrack();
                        Navigator.pop(context);
                      },
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    ),
  );
}

/// 倍速与播放模式面板
Future<void> showSpeedAndModeSheet(
  BuildContext context,
  VesperController controller,
) {
  return showModalBottomSheet<void>(
    context: context,
    builder: (ctx) => ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final c = context.vesper;
        const speeds = [0.75, 0.9, 1.0, 1.15, 1.25, 1.5, 2.0];

        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(22, 16, 22, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _SheetHandle(color: c.border),
                const SizedBox(height: 14),
                Text(
                  '播放速度',
                  style: TextStyle(
                    color: c.textPrimary,
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final s in speeds)
                      _ChoicePill(
                        label: '${s}x',
                        selected: (controller.speed - s).abs() < 0.01,
                        onTap: () => controller.setSpeed(s),
                      ),
                  ],
                ),
                const SizedBox(height: 22),
                Text(
                  '播放模式',
                  style: TextStyle(
                    color: c.textPrimary,
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final mode in PlaybackMode.values)
                      _ChoicePill(
                        label: mode.label,
                        selected: controller.playbackMode == mode,
                        onTap: () => controller.setPlaybackMode(mode),
                      ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    ),
  );
}

/// 台词设置与时间轴微调面板
Future<void> showSubtitleSettingsSheet(
  BuildContext context,
  VesperController controller,
) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (ctx) => ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final c = context.vesper;
        final track = controller.currentTrack;
        final style = controller.subtitleStyle;
        final offsetMs = controller.currentSubtitleOffsetMs;

        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(22, 16, 22, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _SheetHandle(color: c.border),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Text(
                      '台词与排版',
                      style: TextStyle(
                        color: c.textPrimary,
                        fontSize: 17,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const Spacer(),
                    TextButton.icon(
                      onPressed: () async {
                        final ok =
                            await controller.pickExternalSubtitleForCurrentTrack();
                        if (ok && context.mounted) {
                          Navigator.pop(context);
                        }
                      },
                      icon: Icon(Icons.folder_open_rounded,
                          size: 16, color: c.accent),
                      label: Text('选择文件', style: TextStyle(color: c.accent)),
                    ),
                  ],
                ),
                if (track != null && track.subtitles.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final candidate in track.subtitles)
                        _ChoicePill(
                          label:
                              '${candidate.format.label} · ${candidate.fileName}',
                          selected:
                              controller.activeSubtitleCandidate == candidate,
                          onTap: () =>
                              controller.selectSubtitleCandidate(candidate),
                        ),
                    ],
                  ),
                ],
                const SizedBox(height: 20),
                Row(
                  children: [
                    Text(
                      '时间轴偏移',
                      style: TextStyle(color: c.textSecondary, fontSize: 14),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      formatOffsetLabel(offsetMs),
                      style: TextStyle(
                        color: c.accent,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    const Spacer(),
                    if (offsetMs != 0)
                      GestureDetector(
                        onTap: controller.resetSubtitleOffset,
                        child: Text(
                          '归零',
                          style: TextStyle(color: c.textMuted, fontSize: 13),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    _OffsetStepButton(
                      label: '-0.5s',
                      onTap: () => controller.adjustSubtitleOffsetMs(-500),
                    ),
                    const SizedBox(width: 8),
                    _OffsetStepButton(
                      label: '-0.1s',
                      onTap: () => controller.adjustSubtitleOffsetMs(-100),
                    ),
                    const SizedBox(width: 8),
                    _OffsetStepButton(
                      label: '+0.1s',
                      onTap: () => controller.adjustSubtitleOffsetMs(100),
                    ),
                    const SizedBox(width: 8),
                    _OffsetStepButton(
                      label: '+0.5s',
                      onTap: () => controller.adjustSubtitleOffsetMs(500),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                Row(
                  children: [
                    Text(
                      '字号',
                      style: TextStyle(color: c.textSecondary, fontSize: 14),
                    ),
                    Expanded(
                      child: Slider(
                        value: style.fontSize,
                        min: 14,
                        max: 26,
                        divisions: 12,
                        onChanged: (v) => controller.updateSubtitleStyle(
                          style.copyWith(fontSize: v),
                        ),
                      ),
                    ),
                    SizedBox(
                      width: 30,
                      child: Text(
                        style.fontSize.round().toString(),
                        textAlign: TextAlign.end,
                        style: TextStyle(
                          color: c.textMuted,
                          fontSize: 13,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _ChoicePill(
                      label: '繁转简',
                      selected: style.convertTraditionalToSimplified,
                      onTap: () => controller.updateSubtitleStyle(
                        style.copyWith(
                          convertTraditionalToSimplified:
                              !style.convertTraditionalToSimplified,
                        ),
                      ),
                    ),
                    _ChoicePill(
                      label: '居中排版',
                      selected: style.textAlign == TextAlign.center,
                      onTap: () => controller.updateSubtitleStyle(
                        style.copyWith(textAlign: TextAlign.center),
                      ),
                    ),
                    _ChoicePill(
                      label: '左对齐',
                      selected: style.textAlign == TextAlign.left,
                      onTap: () => controller.updateSubtitleStyle(
                        style.copyWith(textAlign: TextAlign.left),
                      ),
                    ),
                    _ChoicePill(
                      label: '时间标记',
                      selected: style.showTimestamps,
                      onTap: () => controller.updateSubtitleStyle(
                        style.copyWith(showTimestamps: !style.showTimestamps),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    ),
  );
}

Future<void> showAlbumBackdropSheet(
  BuildContext context,
  VesperController controller,
) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (ctx) => ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final c = context.vesper;
        final settings = controller.albumSettings;
        final images = controller.currentAlbumImages;
        final activeIdx = controller.albumImageIndex;
        const intervals = [
          (sec: 6, label: '6 秒'),
          (sec: 10, label: '10 秒'),
          (sec: 15, label: '15 秒'),
          (sec: 30, label: '30 秒'),
          (sec: 0, label: '固定当前'),
        ];

        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(22, 16, 22, 22),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _SheetHandle(color: c.border),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Text(
                      '音乐相册背景',
                      style: TextStyle(
                        color: c.textPrimary,
                        fontSize: 17,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (images.isNotEmpty) ...[
                      const SizedBox(width: 8),
                      Text(
                        '${activeIdx + 1} / ${images.length}',
                        style: TextStyle(
                          color: c.spectrumCyan,
                          fontSize: 12.5,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                    const Spacer(),
                    if (images.length > 1) ...[
                      IconButton(
                        onPressed: controller.previousAlbumImage,
                        icon: Icon(
                          Icons.chevron_left_rounded,
                          color: c.textSecondary,
                        ),
                        visualDensity: VisualDensity.compact,
                        tooltip: '上一张',
                      ),
                      IconButton(
                        onPressed: controller.nextAlbumImage,
                        icon: Icon(
                          Icons.chevron_right_rounded,
                          color: c.textSecondary,
                        ),
                        visualDensity: VisualDensity.compact,
                        tooltip: '下一张',
                      ),
                    ],
                  ],
                ),
                if (images.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  SizedBox(
                    height: 64,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: images.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 8),
                      itemBuilder: (_, idx) {
                        final selected = idx == activeIdx;
                        return GestureDetector(
                          onTap: () => controller.selectAlbumImage(idx),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 180),
                            width: 64,
                            height: 64,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: selected ? c.spectrumGold : c.border,
                                width: selected ? 2.0 : 0.8,
                              ),
                            ),
                            clipBehavior: Clip.antiAlias,
                            child: Image.file(
                              File(images[idx]),
                              fit: BoxFit.cover,
                              cacheWidth: 160,
                              errorBuilder: (_, _, _) => Icon(
                                Icons.broken_image_outlined,
                                color: c.textMuted,
                                size: 20,
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ],
                const SizedBox(height: 18),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _ChoicePill(
                      label: settings.enabled ? '相册背景：开' : '相册背景：关',
                      selected: settings.enabled,
                      onTap: () => controller.updateAlbumSettings(
                        settings.copyWith(enabled: !settings.enabled),
                      ),
                    ),
                    _ChoicePill(
                      label: '按图比例自动横竖屏',
                      selected: settings.autoRotateByAspect,
                      onTap: () => controller.updateAlbumSettings(
                        settings.copyWith(
                          autoRotateByAspect: !settings.autoRotateByAspect,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Text(
                  '轮播间隔',
                  style: TextStyle(color: c.textSecondary, fontSize: 13.5),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final item in intervals)
                      _ChoicePill(
                        label: item.label,
                        selected: settings.intervalSeconds == item.sec,
                        onTap: () => controller.updateAlbumSettings(
                          settings.copyWith(intervalSeconds: item.sec),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Text(
                      '背景压暗',
                      style: TextStyle(color: c.textSecondary, fontSize: 13.5),
                    ),
                    Expanded(
                      child: Slider(
                        value: settings.scrimOpacity,
                        min: 0.25,
                        max: 0.82,
                        onChanged: (v) => controller.updateAlbumSettings(
                          settings.copyWith(scrimOpacity: v),
                        ),
                      ),
                    ),
                    SizedBox(
                      width: 38,
                      child: Text(
                        '${(settings.scrimOpacity * 100).round()}%',
                        textAlign: TextAlign.end,
                        style: TextStyle(
                          color: c.textMuted,
                          fontSize: 12,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    ),
  );
}

/// 添加到自定义播放列表弹窗
Future<void> showAddToPlaylistSheet(
  BuildContext context,
  VesperController controller,
  AudioTrack track,
) {
  return showModalBottomSheet<void>(
    context: context,
    builder: (ctx) => ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final c = context.vesper;
        final playlists = controller.playlists;

        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _SheetHandle(color: c.border),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        '加入播放列表',
                        style: TextStyle(
                          color: c.textPrimary,
                          fontSize: 17,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    TextButton.icon(
                      onPressed: () async {
                        final name = await showCreatePlaylistDialog(context);
                        if (name != null) {
                          final created = await controller.createPlaylist(name);
                          await controller.addTrackToPlaylist(created.id, track);
                          if (context.mounted) {
                            Navigator.pop(context);
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text('已加入「${created.name}」')),
                            );
                          }
                        }
                      },
                      icon: Icon(Icons.add_rounded, size: 18, color: c.accent),
                      label: Text('新建', style: TextStyle(color: c.accent)),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                if (playlists.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 20),
                    child: Center(
                      child: Text(
                        '暂无列表，点击右上角「新建」即可创建',
                        style: TextStyle(color: c.textMuted, fontSize: 13.5),
                      ),
                    ),
                  )
                else
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 280),
                    child: ListView.builder(
                      shrinkWrap: true,
                      itemCount: playlists.length,
                      itemBuilder: (_, idx) {
                        final pl = playlists[idx];
                        final alreadyIn = pl.trackPaths.contains(track.path);
                        return ListTile(
                          contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                          leading: Icon(
                            Icons.queue_music_rounded,
                            color: alreadyIn ? c.accent : c.textMuted,
                          ),
                          title: Text(
                            pl.name,
                            style: TextStyle(color: c.textPrimary, fontSize: 15),
                          ),
                          subtitle: Text(
                            '${pl.trackPaths.length} 首',
                            style: TextStyle(color: c.textMuted, fontSize: 12),
                          ),
                          trailing: alreadyIn
                              ? Icon(Icons.check_rounded,
                                  color: c.accent, size: 18)
                              : null,
                          onTap: () async {
                            final added =
                                await controller.addTrackToPlaylist(pl.id, track);
                            if (context.mounted) {
                              Navigator.pop(context);
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    added
                                        ? '已加入「${pl.name}」'
                                        : '已在「${pl.name}」中',
                                  ),
                                ),
                              );
                            }
                          },
                        );
                      },
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    ),
  );
}

Future<String?> showCreatePlaylistDialog(
  BuildContext context, {
  String initialName = '',
  String title = '新建播放列表',
}) {
  final textController = TextEditingController(text: initialName);
  return showDialog<String>(
    context: context,
    builder: (ctx) {
      final c = ctx.vesper;
      return AlertDialog(
        title: Text(
          title,
          style: TextStyle(
            color: c.textPrimary,
            fontSize: 17,
            fontWeight: FontWeight.w600,
          ),
        ),
        content: TextField(
          controller: textController,
          autofocus: true,
          style: TextStyle(color: c.textPrimary),
          decoration: InputDecoration(
            hintText: '例如：雨夜助眠、日语精听',
            hintStyle: TextStyle(color: c.textMuted),
            enabledBorder: UnderlineInputBorder(
              borderSide: BorderSide(color: c.border),
            ),
            focusedBorder: UnderlineInputBorder(
              borderSide: BorderSide(color: c.accent),
            ),
          ),
          onSubmitted: (val) => Navigator.pop(ctx, val),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text('取消', style: TextStyle(color: c.textMuted)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, textController.text),
            child: Text('保存', style: TextStyle(color: c.accent)),
          ),
        ],
      );
    },
  );
}

class _SheetHandle extends StatelessWidget {
  const _SheetHandle({required this.color});
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        width: 36,
        height: 4,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(2),
        ),
      ),
    );
  }
}

class _ChoicePill extends StatelessWidget {
  const _ChoicePill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.vesper;
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? c.accentSoft : c.surfaceElevated,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: selected ? c.accent : c.border,
            width: 0.9,
          ),
        ),
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: selected ? c.accent : c.textSecondary,
            fontSize: 13,
            fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
          ),
        ),
      ),
    );
  }
}

class _OffsetStepButton extends StatelessWidget {
  const _OffsetStepButton({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.vesper;
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: c.surfaceElevated,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: c.border, width: 0.8),
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            style: TextStyle(
              color: c.textPrimary,
              fontSize: 13,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
      ),
    );
  }
}
