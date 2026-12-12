import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/playback_settings.dart';
import '../state/vesper_controller.dart';
import '../theme/vesper_theme.dart';
import 'widgets/album_photo_backdrop.dart';
import 'widgets/format_helpers.dart';
import 'widgets/player_sheets.dart';
import 'widgets/spectral_artwork.dart';
import 'widgets/subtitle_view.dart';

/// 沉浸式音乐相册 & 台词播放页：
/// - 同目录存在多张图片时，自动作为背景轮流播放
/// - 按图片宽高比自动横屏/竖屏自适应（横屏分栏相册 + 竖屏满铺/双层画框）
class PlayerPage extends StatefulWidget {
  const PlayerPage({super.key, required this.controller});

  final VesperController controller;

  @override
  State<PlayerPage> createState() => _PlayerPageState();
}

class _PlayerPageState extends State<PlayerPage> {
  double? _draggingSeconds;
  PhotoOrientation? _appliedScreenMode;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onControllerChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _syncOrientationWithCurrentPhoto();
    });
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onControllerChanged);
    _restoreFreeOrientation();
    super.dispose();
  }

  void _onControllerChanged() {
    final ctrl = widget.controller;
    if (!ctrl.albumSettings.enabled ||
        !ctrl.albumSettings.autoRotateByAspect ||
        ctrl.currentAlbumImagePath == null) {
      if (_appliedScreenMode != null) {
        _appliedScreenMode = null;
        _restoreFreeOrientation();
      }
      return;
    }

    final cachedRatio =
        ImageAspectResolver.peekCached(ctrl.currentAlbumImagePath!);
    if (cachedRatio != null) {
      _applyOrientationForAspect(cachedRatio);
    }
  }

  Future<void> _syncOrientationWithCurrentPhoto() async {
    final ctrl = widget.controller;
    final imgPath = ctrl.currentAlbumImagePath;
    if (!ctrl.albumSettings.enabled ||
        !ctrl.albumSettings.autoRotateByAspect ||
        imgPath == null) {
      _appliedScreenMode = null;
      _restoreFreeOrientation();
      return;
    }

    final ratio = await ImageAspectResolver.resolve(imgPath);
    if (!mounted || ratio == null) return;
    _applyOrientationForAspect(ratio);
  }

  void _applyOrientationForAspect(double aspectRatio) {
    final ctrl = widget.controller;
    if (!ctrl.albumSettings.enabled || !ctrl.albumSettings.autoRotateByAspect) {
      if (_appliedScreenMode != null) {
        _appliedScreenMode = null;
        _restoreFreeOrientation();
      }
      return;
    }

    final target = ImageAspectResolver.classify(aspectRatio);
    final normalizedTarget = target == PhotoOrientation.landscape
        ? PhotoOrientation.landscape
        : PhotoOrientation.portrait;
    if (_appliedScreenMode == normalizedTarget) return;
    _appliedScreenMode = normalizedTarget;

    if (normalizedTarget == PhotoOrientation.landscape) {
      SystemChrome.setPreferredOrientations([
        DeviceOrientation.landscapeLeft,
        DeviceOrientation.landscapeRight,
      ]);
    } else {
      SystemChrome.setPreferredOrientations([
        DeviceOrientation.portraitUp,
      ]);
    }
  }

  void _restoreFreeOrientation() {
    SystemChrome.setPreferredOrientations([
      DeviceOrientation.portraitUp,
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final ctrl = widget.controller;
        final activePhoto =
            ctrl.albumSettings.enabled ? ctrl.currentAlbumImagePath : null;
        final hasPhotoBackdrop = activePhoto != null;

        // 启用音乐相册深色压暗底图时，前景文字强制保持暗夜高对比配色，避免浅色模式下看不清
        final content = LayoutBuilder(
          builder: (context, constraints) {
            final isLandscape = constraints.maxWidth > constraints.maxHeight;
            return _buildScaffold(
              context,
              ctrl: ctrl,
              activePhoto: activePhoto,
              isLandscape: isLandscape,
            );
          },
        );

        if (hasPhotoBackdrop &&
            Theme.of(context).brightness != Brightness.dark) {
          return Theme(
            data: VesperTheme.build(Brightness.dark),
            child: content,
          );
        }
        return content;
      },
    );
  }

  Widget _buildScaffold(
    BuildContext context, {
    required VesperController ctrl,
    required String? activePhoto,
    required bool isLandscape,
  }) {
    final c = context.vesper;
    final hasPhoto = activePhoto != null;
    final useLandscapeAlbumSplit = isLandscape && hasPhoto;

    return Scaffold(
      backgroundColor: c.background,
      body: Stack(
        children: [
          // 背景层：同目录相册轮播背景 或 Nucleo 光谱氛围底
          Positioned.fill(
            child: hasPhoto
                ? AlbumPhotoBackdrop(
                    imagePath: activePhoto,
                    scrimOpacity: ctrl.albumSettings.scrimOpacity,
                    isPlaying: ctrl.isPlaying,
                    ambientOnly: useLandscapeAlbumSplit,
                    onAspectResolved: _applyOrientationForAspect,
                  )
                : SpectralAmbientBackdrop(isPlaying: ctrl.isPlaying),
          ),

          SafeArea(
            child: useLandscapeAlbumSplit
                ? _buildLandscapeAlbumBody(
                    context,
                    ctrl: ctrl,
                    activePhoto: activePhoto,
                  )
                : _buildPortraitBody(
                    context,
                    ctrl: ctrl,
                    hasPhoto: hasPhoto,
                  ),
          ),
        ],
      ),
    );
  }

  /// 竖屏布局（支持竖图满铺 / 横图双层相框）
  Widget _buildPortraitBody(
    BuildContext context, {
    required VesperController ctrl,
    required bool hasPhoto,
  }) {
    return Column(
      children: [
        _buildTopBar(context, ctrl: ctrl, compact: false),
        if (ctrl.hasSleepTimer) _buildSleepBadge(context, ctrl),
        if (ctrl.lastError != null) _buildErrorBanner(context, ctrl),
        Expanded(
          child: GestureDetector(
            behavior: HitTestBehavior.translucent,
            onHorizontalDragEnd: hasPhoto && ctrl.currentAlbumImages.length > 1
                ? (details) {
                    final v = details.primaryVelocity ?? 0;
                    if (v < -220) {
                      ctrl.nextAlbumImage();
                    } else if (v > 220) {
                      ctrl.previousAlbumImage();
                    }
                  }
                : null,
            child: SubtitleView(
              document: ctrl.subtitleDoc,
              activeIndex: ctrl.activeCueIndex,
              anchorIndex: ctrl.anchorCueIndex,
              style: ctrl.subtitleStyle,
              onCueTap: (idx) => ctrl.seekToCue(idx, autoPlay: true),
              onPickSubtitle: ctrl.pickExternalSubtitleForCurrentTrack,
            ),
          ),
        ),
        _buildControlDeck(context, ctrl: ctrl, compact: false),
      ],
    );
  }

  /// 横屏音乐相册分栏布局：左半屏高清展示横图画框，右半屏同步台词与播放控制
  Widget _buildLandscapeAlbumBody(
    BuildContext context, {
    required VesperController ctrl,
    required String activePhoto,
  }) {
    return Row(
      children: [
        Expanded(
          flex: 11,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 12, 10, 14),
            child: LandscapeAlbumShowcase(
              imagePath: activePhoto,
              currentIndex: ctrl.albumImageIndex,
              totalCount: ctrl.currentAlbumImages.length,
              onNext: ctrl.nextAlbumImage,
              onPrevious: ctrl.previousAlbumImage,
              onOpenSettings: () => showAlbumBackdropSheet(context, ctrl),
            ),
          ),
        ),
        Expanded(
          flex: 10,
          child: Column(
            children: [
              _buildTopBar(context, ctrl: ctrl, compact: true),
              if (ctrl.hasSleepTimer) _buildSleepBadge(context, ctrl),
              if (ctrl.lastError != null) _buildErrorBanner(context, ctrl),
              Expanded(
                child: SubtitleView(
                  document: ctrl.subtitleDoc,
                  activeIndex: ctrl.activeCueIndex,
                  anchorIndex: ctrl.anchorCueIndex,
                  style: ctrl.subtitleStyle,
                  onCueTap: (idx) => ctrl.seekToCue(idx, autoPlay: true),
                  onPickSubtitle: ctrl.pickExternalSubtitleForCurrentTrack,
                ),
              ),
              _buildControlDeck(context, ctrl: ctrl, compact: true),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildTopBar(
    BuildContext context, {
    required VesperController ctrl,
    required bool compact,
  }) {
    final c = context.vesper;
    final track = ctrl.currentTrack;
    final imgCount = ctrl.currentAlbumImages.length;

    return Padding(
      padding: EdgeInsets.fromLTRB(8, compact ? 2 : 6, 10, compact ? 0 : 4),
      child: Row(
        children: [
          IconButton(
            onPressed: () => Navigator.of(context).pop(),
            icon: Icon(
              Icons.keyboard_arrow_down_rounded,
              color: c.textSecondary,
              size: compact ? 24 : 28,
            ),
            visualDensity: compact ? VisualDensity.compact : null,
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
                    fontSize: compact ? 14 : 15,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.25,
                  ),
                ),
                const SizedBox(height: 2),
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
                    if (ctrl.activeSubtitleCandidate != null) ...[
                      Text(
                        ' · ${ctrl.activeSubtitleCandidate!.format.label}',
                        style: TextStyle(
                          color: c.spectrumCyan,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 0.6,
                        ),
                      ),
                      if (ctrl.subtitleStyle.convertTraditionalToSimplified)
                        Text(
                          ' · 简',
                          style: TextStyle(
                            color: c.spectrumGold.withValues(alpha: 0.85),
                            fontSize: 11,
                          ),
                        ),
                    ],
                    if (ctrl.currentSubtitleOffsetMs != 0)
                      Text(
                        ' (${formatOffsetLabel(ctrl.currentSubtitleOffsetMs)})',
                        style: TextStyle(color: c.textMuted, fontSize: 10.5),
                      ),
                  ],
                ),
              ],
            ),
          ),
          if (imgCount > 0)
            GestureDetector(
              onTap: () => showAlbumBackdropSheet(context, ctrl),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                margin: const EdgeInsets.only(right: 2),
                decoration: BoxDecoration(
                  color: ctrl.albumSettings.enabled
                      ? c.surfaceElevated.withValues(alpha: 0.72)
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: ctrl.albumSettings.enabled
                        ? c.spectrumGold.withValues(alpha: 0.35)
                        : c.border,
                    width: 0.75,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.photo_library_outlined,
                      size: 13,
                      color: ctrl.albumSettings.enabled
                          ? c.spectrumGold
                          : c.textMuted,
                    ),
                    if (imgCount > 1) ...[
                      const SizedBox(width: 4),
                      Text(
                        '${ctrl.albumImageIndex + 1}/$imgCount',
                        style: TextStyle(
                          color: ctrl.albumSettings.enabled
                              ? c.textPrimary
                              : c.textMuted,
                          fontSize: 10.5,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          IconButton(
            onPressed: track == null
                ? null
                : () => showAddToPlaylistSheet(context, ctrl, track),
            icon: Icon(
              Icons.playlist_add_rounded,
              color: c.textSecondary,
              size: compact ? 20 : 22,
            ),
            visualDensity: compact ? VisualDensity.compact : null,
            tooltip: '加入列表',
          ),
        ],
      ),
    );
  }

  Widget _buildSleepBadge(BuildContext context, VesperController ctrl) {
    final c = context.vesper;
    return Padding(
      padding: const EdgeInsets.only(top: 2, bottom: 2),
      child: GestureDetector(
        onTap: () => showSleepTimerSheet(context, ctrl),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 3.5),
          decoration: BoxDecoration(
            color: c.surfaceElevated.withValues(alpha: 0.82),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: c.spectrumCyan.withValues(alpha: 0.35),
              width: 0.8,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.bedtime_outlined, size: 12.5, color: c.spectrumCyan),
              const SizedBox(width: 5),
              Text(
                ctrl.sleepTimerType == SleepTimerType.endOfTrack
                    ? '播完本曲停止'
                    : formatDuration(ctrl.sleepRemaining),
                style: TextStyle(
                  color: c.spectrumCyan,
                  fontSize: 11,
                  fontWeight: FontWeight.w500,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildErrorBanner(BuildContext context, VesperController ctrl) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
      child: Text(
        ctrl.lastError!,
        style: TextStyle(
          color: Theme.of(context).colorScheme.error,
          fontSize: 12,
        ),
      ),
    );
  }

  Widget _buildControlDeck(
    BuildContext context, {
    required VesperController ctrl,
    required bool compact,
  }) {
    final c = context.vesper;
    final durationSecs = ctrl.duration.inMilliseconds / 1000.0;
    final safeMax = durationSecs > 0 ? durationSecs : 1.0;
    final currentSecs = _draggingSeconds ??
        (ctrl.position.inMilliseconds / 1000.0).clamp(0.0, safeMax);

    return Padding(
      padding: EdgeInsets.fromLTRB(
        compact ? 14 : 22,
        compact ? 0 : 4,
        compact ? 14 : 22,
        compact ? 8 : 16,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SliderTheme(
            data: Theme.of(context).sliderTheme.copyWith(
              overlayShape: RoundSliderOverlayShape(
                overlayRadius: compact ? 10 : 13,
              ),
            ),
            child: Slider(
              value: currentSecs,
              min: 0,
              max: safeMax,
              onChanged: (v) => setState(() => _draggingSeconds = v),
              onChangeEnd: (v) {
                setState(() => _draggingSeconds = null);
                ctrl.seek(Duration(milliseconds: (v * 1000).round()));
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  formatDuration(
                    Duration(milliseconds: (currentSecs * 1000).round()),
                  ),
                  style: TextStyle(
                    color: c.textMuted,
                    fontSize: 10.5,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                Text(
                  formatDuration(ctrl.duration),
                  style: TextStyle(
                    color: c.textMuted,
                    fontSize: 10.5,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ),
          SizedBox(height: compact ? 6 : 14),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              IconButton(
                onPressed: ctrl.skipPrevious,
                icon: Icon(
                  Icons.skip_previous_rounded,
                  color: c.textSecondary,
                  size: compact ? 22 : 25,
                ),
                visualDensity: compact ? VisualDensity.compact : null,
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
                  size: compact ? 20 : 23,
                ),
                visualDensity: compact ? VisualDensity.compact : null,
                tooltip: ctrl.subtitleDoc.isNotEmpty ? '上一句 / 句首' : '后退 5 秒',
              ),
              GestureDetector(
                onTap: () {
                  HapticFeedback.lightImpact();
                  ctrl.togglePlayPause();
                },
                child: Container(
                  width: compact ? 48 : 62,
                  height: compact ? 48 : 62,
                  decoration: BoxDecoration(
                    gradient: c.spectrumVertical,
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: c.spectrumCoral.withValues(alpha: 0.28),
                        blurRadius: compact ? 14 : 20,
                        spreadRadius: 1,
                      ),
                    ],
                  ),
                  child: Icon(
                    ctrl.isPlaying
                        ? Icons.pause_rounded
                        : Icons.play_arrow_rounded,
                    color: const Color(0xFF0D0E15),
                    size: compact ? 26 : 32,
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
                  size: compact ? 20 : 23,
                ),
                visualDensity: compact ? VisualDensity.compact : null,
                tooltip: ctrl.subtitleDoc.isNotEmpty ? '下一句' : '前进 5 秒',
              ),
              IconButton(
                onPressed: () => ctrl.skipNext(userInitiated: true),
                icon: Icon(
                  Icons.skip_next_rounded,
                  color: c.textSecondary,
                  size: compact ? 22 : 25,
                ),
                visualDensity: compact ? VisualDensity.compact : null,
                tooltip: '下一首',
              ),
            ],
          ),
          SizedBox(height: compact ? 6 : 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _QuietToolButton(
                icon: Icons.repeat_one_on_rounded,
                label: '复读',
                active: ctrl.loopCurrentCue,
                enabled: ctrl.subtitleDoc.isNotEmpty,
                compact: compact,
                onTap: ctrl.toggleLoopCurrentCue,
              ),
              _QuietToolButton(
                icon: Icons.speed_rounded,
                label: '${ctrl.speed}x',
                active: (ctrl.speed - 1.0).abs() > 0.01,
                compact: compact,
                onTap: () => showSpeedAndModeSheet(context, ctrl),
              ),
              _QuietToolButton(
                icon: switch (ctrl.playbackMode) {
                  PlaybackMode.sequential => Icons.arrow_right_alt_rounded,
                  PlaybackMode.repeatAll => Icons.repeat_rounded,
                  PlaybackMode.repeatOne => Icons.repeat_one_rounded,
                },
                label: ctrl.playbackMode.label,
                active: ctrl.playbackMode != PlaybackMode.sequential,
                compact: compact,
                onTap: ctrl.cyclePlaybackMode,
              ),
              _QuietToolButton(
                icon: Icons.bedtime_outlined,
                label: '定时',
                active: ctrl.hasSleepTimer,
                compact: compact,
                onTap: () => showSleepTimerSheet(context, ctrl),
              ),
              _QuietToolButton(
                icon: Icons.tune_rounded,
                label: '台词',
                active: ctrl.currentSubtitleOffsetMs != 0,
                compact: compact,
                onTap: () => showSubtitleSettingsSheet(context, ctrl),
              ),
            ],
          ),
        ],
      ),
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
    this.compact = false,
  });

  final IconData icon;
  final String label;
  final bool active;
  final bool enabled;
  final bool compact;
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
        padding: EdgeInsets.symmetric(
          horizontal: compact ? 6 : 8,
          vertical: compact ? 3 : 6,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: compact ? 17 : 19, color: color),
            if (!compact) ...[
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
          ],
        ),
      ),
    );
  }
}
