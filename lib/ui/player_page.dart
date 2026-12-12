import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/playback_settings.dart';
import '../state/vesper_controller.dart';
import '../theme/vesper_theme.dart';
import 'widgets/format_helpers.dart';
import 'widgets/player_sheets.dart';
import 'widgets/spectral_artwork.dart';
import 'widgets/subtitle_view.dart';

/// 沉浸式台词播放页：Nucleo 极简光谱氛围 + 居中台词阅读视口 + 克制操控区
class PlayerPage extends StatefulWidget {
  const PlayerPage({super.key, required this.controller});

  final VesperController controller;

  @override
  State<PlayerPage> createState() => _PlayerPageState();
}

class _PlayerPageState extends State<PlayerPage> {
  double? _draggingSeconds;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final ctrl = widget.controller;
        final track = ctrl.currentTrack;
        final c = context.vesper;

        final durationSecs = ctrl.duration.inMilliseconds / 1000.0;
        final safeMax = durationSecs > 0 ? durationSecs : 1.0;
        final currentSecs = _draggingSeconds ??
            (ctrl.position.inMilliseconds / 1000.0).clamp(0.0, safeMax);

        return Scaffold(
          backgroundColor: c.background,
          body: Stack(
            children: [
              // 极轻光谱透光背景（暗夜护眼、不抢台词视线）
              Positioned.fill(
                child: SpectralAmbientBackdrop(isPlaying: ctrl.isPlaying),
              ),

              SafeArea(
                child: Column(
                  children: [
                    // 顶部极简导航栏
                    Padding(
                      padding: const EdgeInsets.fromLTRB(8, 6, 12, 4),
                      child: Row(
                        children: [
                          IconButton(
                            onPressed: () => Navigator.of(context).pop(),
                            icon: Icon(
                              Icons.keyboard_arrow_down_rounded,
                              color: c.textSecondary,
                              size: 28,
                            ),
                            tooltip: '收起',
                          ),
                          Expanded(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  track?.title ?? '暮音',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: c.textPrimary,
                                    fontSize: 15,
                                    fontWeight: FontWeight.w600,
                                    letterSpacing: 0.25,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Flexible(
                                      child: Text(
                                        track?.folderName ?? '',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          color: c.textMuted,
                                          fontSize: 11,
                                          letterSpacing: 0.4,
                                        ),
                                      ),
                                    ),
                                    if (ctrl.activeSubtitleCandidate !=
                                        null) ...[
                                      Text(
                                        ' · ${ctrl.activeSubtitleCandidate!.format.label}',
                                        style: TextStyle(
                                          color: c.spectrumCyan,
                                          fontSize: 11,
                                          fontWeight: FontWeight.w600,
                                          letterSpacing: 0.6,
                                        ),
                                      ),
                                      if (ctrl
                                          .subtitleStyle
                                          .convertTraditionalToSimplified)
                                        Text(
                                          ' · 简',
                                          style: TextStyle(
                                            color: c.spectrumGold
                                                .withValues(alpha: 0.85),
                                            fontSize: 11,
                                          ),
                                        ),
                                    ],
                                    if (ctrl.currentSubtitleOffsetMs != 0)
                                      Text(
                                        ' (${formatOffsetLabel(ctrl.currentSubtitleOffsetMs)})',
                                        style: TextStyle(
                                          color: c.textMuted,
                                          fontSize: 10.5,
                                        ),
                                      ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            onPressed: track == null
                                ? null
                                : () =>
                                    showAddToPlaylistSheet(context, ctrl, track),
                            icon: Icon(
                              Icons.playlist_add_rounded,
                              color: c.textSecondary,
                              size: 22,
                            ),
                            tooltip: '加入列表',
                          ),
                        ],
                      ),
                    ),

                    if (ctrl.hasSleepTimer)
                      Padding(
                        padding: const EdgeInsets.only(top: 2, bottom: 2),
                        child: GestureDetector(
                          onTap: () => showSleepTimerSheet(context, ctrl),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 11,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: c.surfaceElevated.withValues(alpha: 0.85),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: c.spectrumCyan.withValues(alpha: 0.35),
                                width: 0.8,
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.bedtime_outlined,
                                  size: 13,
                                  color: c.spectrumCyan,
                                ),
                                const SizedBox(width: 5),
                                Text(
                                  ctrl.sleepTimerType ==
                                          SleepTimerType.endOfTrack
                                      ? '播完本曲停止'
                                      : formatDuration(ctrl.sleepRemaining),
                                  style: TextStyle(
                                    color: c.spectrumCyan,
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w500,
                                    fontFeatures: const [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),

                    if (ctrl.lastError != null)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
                        child: Text(
                          ctrl.lastError!,
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.error,
                            fontSize: 12.5,
                          ),
                        ),
                      ),

                    // 核心台词阅读区
                    Expanded(
                      child: SubtitleView(
                        document: ctrl.subtitleDoc,
                        activeIndex: ctrl.activeCueIndex,
                        anchorIndex: ctrl.anchorCueIndex,
                        style: ctrl.subtitleStyle,
                        onCueTap: (idx) => ctrl.seekToCue(idx, autoPlay: true),
                        onPickSubtitle:
                            ctrl.pickExternalSubtitleForCurrentTrack,
                      ),
                    ),

                    // 底部紧凑控制区
                    Padding(
                      padding: const EdgeInsets.fromLTRB(22, 4, 22, 16),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Slider(
                            value: currentSecs,
                            min: 0,
                            max: safeMax,
                            onChanged: (v) =>
                                setState(() => _draggingSeconds = v),
                            onChangeEnd: (v) {
                              setState(() => _draggingSeconds = null);
                              ctrl.seek(
                                Duration(milliseconds: (v * 1000).round()),
                              );
                            },
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 6),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  formatDuration(
                                    Duration(
                                      milliseconds:
                                          (currentSecs * 1000).round(),
                                    ),
                                  ),
                                  style: TextStyle(
                                    color: c.textMuted,
                                    fontSize: 11,
                                    fontFeatures: const [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                                Text(
                                  formatDuration(ctrl.duration),
                                  style: TextStyle(
                                    color: c.textMuted,
                                    fontSize: 11,
                                    fontFeatures: const [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 14),

                          // 主控行：切曲 + 句级定位 + 光谱渐层播放球
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              IconButton(
                                onPressed: ctrl.skipPrevious,
                                icon: Icon(
                                  Icons.skip_previous_rounded,
                                  color: c.textSecondary,
                                  size: 25,
                                ),
                                tooltip: '上一首',
                              ),
                              IconButton(
                                onPressed: () {
                                  HapticFeedback.selectionClick();
                                  ctrl.seekPreviousCue();
                                },
                                icon: Icon(
                                  Icons.replay_5_rounded,
                                  color: c.textPrimary,
                                  size: 23,
                                ),
                                tooltip: ctrl.subtitleDoc.isNotEmpty
                                    ? '上一句 / 句首'
                                    : '后退 5 秒',
                              ),
                              GestureDetector(
                                onTap: () {
                                  HapticFeedback.lightImpact();
                                  ctrl.togglePlayPause();
                                },
                                child: Container(
                                  width: 62,
                                  height: 62,
                                  decoration: BoxDecoration(
                                    gradient: c.spectrumVertical,
                                    shape: BoxShape.circle,
                                    boxShadow: [
                                      BoxShadow(
                                        color: c.spectrumCoral
                                            .withValues(alpha: 0.28),
                                        blurRadius: 20,
                                        spreadRadius: 1,
                                      ),
                                    ],
                                  ),
                                  child: Icon(
                                    ctrl.isPlaying
                                        ? Icons.pause_rounded
                                        : Icons.play_arrow_rounded,
                                    color: const Color(0xFF0D0E15),
                                    size: 32,
                                  ),
                                ),
                              ),
                              IconButton(
                                onPressed: () {
                                  HapticFeedback.selectionClick();
                                  ctrl.seekNextCue();
                                },
                                icon: Icon(
                                  Icons.forward_5_rounded,
                                  color: c.textPrimary,
                                  size: 23,
                                ),
                                tooltip: ctrl.subtitleDoc.isNotEmpty
                                    ? '下一句'
                                    : '前进 5 秒',
                              ),
                              IconButton(
                                onPressed: () =>
                                    ctrl.skipNext(userInitiated: true),
                                icon: Icon(
                                  Icons.skip_next_rounded,
                                  color: c.textSecondary,
                                  size: 25,
                                ),
                                tooltip: '下一首',
                              ),
                            ],
                          ),

                          const SizedBox(height: 16),

                          // 底部工具行
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceAround,
                            children: [
                              _QuietToolButton(
                                icon: Icons.repeat_one_on_rounded,
                                label: '复读本句',
                                active: ctrl.loopCurrentCue,
                                enabled: ctrl.subtitleDoc.isNotEmpty,
                                onTap: ctrl.toggleLoopCurrentCue,
                              ),
                              _QuietToolButton(
                                icon: Icons.speed_rounded,
                                label: '${ctrl.speed}x',
                                active: (ctrl.speed - 1.0).abs() > 0.01,
                                onTap: () =>
                                    showSpeedAndModeSheet(context, ctrl),
                              ),
                              _QuietToolButton(
                                icon: switch (ctrl.playbackMode) {
                                  PlaybackMode.sequential =>
                                    Icons.arrow_right_alt_rounded,
                                  PlaybackMode.repeatAll =>
                                    Icons.repeat_rounded,
                                  PlaybackMode.repeatOne =>
                                    Icons.repeat_one_rounded,
                                },
                                label: ctrl.playbackMode.label,
                                active:
                                    ctrl.playbackMode != PlaybackMode.sequential,
                                onTap: ctrl.cyclePlaybackMode,
                              ),
                              _QuietToolButton(
                                icon: Icons.bedtime_outlined,
                                label: '定时',
                                active: ctrl.hasSleepTimer,
                                onTap: () =>
                                    showSleepTimerSheet(context, ctrl),
                              ),
                              _QuietToolButton(
                                icon: Icons.tune_rounded,
                                label: '台词',
                                active: ctrl.currentSubtitleOffsetMs != 0,
                                onTap: () =>
                                    showSubtitleSettingsSheet(context, ctrl),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _QuietToolButton extends StatelessWidget {
  const _QuietToolButton({
    required this.icon,
    required this.label,
    required this.active,
    required this.onTap,
    this.enabled = true,
  });

  final IconData icon;
  final String label;
  final bool active;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.vesper;
    final color = !enabled
        ? c.textMuted.withValues(alpha: 0.35)
        : active
            ? c.spectrumGold
            : c.textSecondary;

    return InkWell(
      onTap: enabled ? onTap : null,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 19, color: color),
            const SizedBox(height: 4),
            Text(
              label,
              style: TextStyle(
                color: color,
                fontSize: 11,
                fontWeight: active ? FontWeight.w600 : FontWeight.w400,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
