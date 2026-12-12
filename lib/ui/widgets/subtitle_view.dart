import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';

import '../../models/playback_settings.dart';
import '../../models/subtitle_cue.dart';
import '../../theme/vesper_theme.dart';
import 'format_helpers.dart';

/// 沉浸式台词同步视口：
/// - 平滑自动居中跟随当前句
/// - 手动滑动时暂缓自动滚屏并浮现“回到当前”轻胶囊
/// - 点击任意一句立即精准跳转句首
class SubtitleView extends StatefulWidget {
  const SubtitleView({
    super.key,
    required this.document,
    required this.activeIndex,
    required this.anchorIndex,
    required this.style,
    required this.onCueTap,
    required this.onPickSubtitle,
  });

  final SubtitleDocument document;
  final int activeIndex;
  final int anchorIndex;
  final SubtitleStyleSettings style;
  final ValueChanged<int> onCueTap;
  final VoidCallback onPickSubtitle;

  @override
  State<SubtitleView> createState() => _SubtitleViewState();
}

class _SubtitleViewState extends State<SubtitleView> {
  final ScrollController _scrollController = ScrollController();
  List<GlobalKey> _itemKeys = [];
  bool _userDragging = false;
  Timer? _resumeAutoScrollTimer;

  @override
  void initState() {
    super.initState();
    _rebuildKeys();
  }

  @override
  void didUpdateWidget(covariant SubtitleView oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (oldWidget.document != widget.document ||
        _itemKeys.length != widget.document.cues.length) {
      _rebuildKeys();
      _userDragging = false;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _scrollToIndex(widget.anchorIndex, animated: false);
      });
      return;
    }

    final prevTarget =
        oldWidget.activeIndex >= 0 ? oldWidget.activeIndex : oldWidget.anchorIndex;
    final nextTarget =
        widget.activeIndex >= 0 ? widget.activeIndex : widget.anchorIndex;

    if (prevTarget != nextTarget && !_userDragging && nextTarget >= 0) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _scrollToIndex(nextTarget, animated: true);
      });
    }
  }

  void _rebuildKeys() {
    _itemKeys = List.generate(
      widget.document.cues.length,
      (_) => GlobalKey(),
    );
  }

  void _scrollToIndex(int index, {required bool animated}) {
    if (!mounted || index < 0 || index >= _itemKeys.length) return;
    final ctx = _itemKeys[index].currentContext;
    if (ctx != null) {
      Scrollable.ensureVisible(
        ctx,
        alignment: 0.40,
        duration: animated
            ? const Duration(milliseconds: 420)
            : Duration.zero,
        curve: Curves.easeOutCubic,
      );
      return;
    }

    // 目标项离当前视口较远尚未渲染时，先按估算位置平滑跳近，再二次精对齐
    if (!_scrollController.hasClients) return;
    final maxExtent = _scrollController.position.maxScrollExtent;
    if (maxExtent <= 0 || _itemKeys.length <= 1) return;
    final fraction = index / (_itemKeys.length - 1);
    final roughOffset = (maxExtent * fraction).clamp(0.0, maxExtent);
    if (animated) {
      _scrollController.animateTo(
        roughOffset,
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeOutCubic,
      );
    } else {
      _scrollController.jumpTo(roughOffset);
    }
  }

  void _onUserScroll() {
    if (!_userDragging) {
      setState(() => _userDragging = true);
    }
    _resumeAutoScrollTimer?.cancel();
    _resumeAutoScrollTimer = Timer(const Duration(seconds: 5), () {
      if (!mounted) return;
      setState(() => _userDragging = false);
      final target =
          widget.activeIndex >= 0 ? widget.activeIndex : widget.anchorIndex;
      _scrollToIndex(target, animated: true);
    });
  }

  void _snapBackToCurrent() {
    _resumeAutoScrollTimer?.cancel();
    setState(() => _userDragging = false);
    final target =
        widget.activeIndex >= 0 ? widget.activeIndex : widget.anchorIndex;
    _scrollToIndex(target, animated: true);
  }

  @override
  void dispose() {
    _resumeAutoScrollTimer?.cancel();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.vesper;

    if (widget.document.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 36),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.subtitles_outlined,
                size: 40,
                color: c.textMuted.withValues(alpha: 0.65),
              ),
              const SizedBox(height: 16),
              Text(
                '当前音频尚未匹配台词',
                style: TextStyle(
                  color: c.textSecondary,
                  fontSize: 15,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                '将同名 .vtt 或 .lrc 文件放在音频同目录即可自动加载，也可以手动关联。',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: c.textMuted,
                  fontSize: 13,
                  height: 1.55,
                ),
              ),
              const SizedBox(height: 22),
              OutlinedButton.icon(
                onPressed: widget.onPickSubtitle,
                style: OutlinedButton.styleFrom(
                  foregroundColor: c.accent,
                  side: BorderSide(color: c.accent.withValues(alpha: 0.45)),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 11,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(24),
                  ),
                ),
                icon: const Icon(Icons.attach_file_rounded, size: 17),
                label: const Text('关联 .vtt / .lrc 台词'),
              ),
            ],
          ),
        ),
      );
    }

    return Stack(
      children: [
        NotificationListener<UserScrollNotification>(
          onNotification: (notification) {
            if (notification.direction != ScrollDirection.idle) {
              _onUserScroll();
            }
            return false;
          },
          child: ShaderMask(
            shaderCallback: (bounds) => const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Colors.transparent,
                Colors.white,
                Colors.white,
                Colors.transparent,
              ],
              stops: [0.0, 0.10, 0.88, 1.0],
            ).createShader(bounds),
            blendMode: BlendMode.dstIn,
            child: SingleChildScrollView(
              controller: _scrollController,
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(26, 84, 26, 120),
              child: Column(
                crossAxisAlignment: widget.style.textAlign == TextAlign.center
                    ? CrossAxisAlignment.center
                    : CrossAxisAlignment.start,
                children: List.generate(widget.document.cues.length, (index) {
                  final cue = widget.document.cues[index];
                  final isActive = index == widget.activeIndex;
                  final isAnchorRest =
                      widget.activeIndex == -1 && index == widget.anchorIndex;

                  return _CueRow(
                    key: _itemKeys[index],
                    cue: cue,
                    style: widget.style,
                    isActive: isActive,
                    isAnchorRest: isAnchorRest,
                    onTap: () {
                      HapticFeedback.selectionClick();
                      _resumeAutoScrollTimer?.cancel();
                      if (_userDragging) {
                        setState(() => _userDragging = false);
                      }
                      widget.onCueTap(index);
                    },
                  );
                }),
              ),
            ),
          ),
        ),
        if (_userDragging)
          Positioned(
            right: 20,
            bottom: 14,
            child: GestureDetector(
              onTap: _snapBackToCurrent,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
                decoration: BoxDecoration(
                  color: c.surfaceElevated.withValues(alpha: 0.94),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: c.accent.withValues(alpha: 0.35),
                    width: 0.8,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.my_location_rounded, size: 14, color: c.accent),
                    const SizedBox(width: 6),
                    Text(
                      '回到当前',
                      style: TextStyle(
                        color: c.accent,
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _CueRow extends StatelessWidget {
  const _CueRow({
    super.key,
    required this.cue,
    required this.style,
    required this.isActive,
    required this.isAnchorRest,
    required this.onTap,
  });

  final SubtitleCue cue;
  final SubtitleStyleSettings style;
  final bool isActive;
  final bool isAnchorRest;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.vesper;
    final align = style.textAlign;
    final crossAxis = align == TextAlign.center
        ? CrossAxisAlignment.center
        : CrossAxisAlignment.start;

    final primaryColor = isActive
        ? c.textPrimary
        : isAnchorRest
            ? c.textSecondary
            : c.textMuted.withValues(alpha: 0.72);

    final secondaryColor = isActive
        ? c.accent.withValues(alpha: 0.92)
        : c.textMuted.withValues(alpha: 0.56);

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 6),
        child: AnimatedScale(
          scale: isActive ? 1.03 : 1.0,
          duration: const Duration(milliseconds: 240),
          curve: Curves.easeOutCubic,
          alignment: align == TextAlign.center
              ? Alignment.center
              : Alignment.centerLeft,
          child: Column(
            crossAxisAlignment: crossAxis,
            children: [
              if (cue.speaker != null && cue.speaker!.isNotEmpty) ...[
                Text(
                  cue.speaker!,
                  textAlign: align,
                  style: TextStyle(
                    color: isActive
                        ? c.accent
                        : c.textMuted.withValues(alpha: 0.65),
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.6,
                  ),
                ),
                const SizedBox(height: 3),
              ],
              if (style.showTimestamps) ...[
                Text(
                  formatDuration(cue.start),
                  style: TextStyle(
                    color: isActive
                        ? c.accent.withValues(alpha: 0.75)
                        : c.textMuted.withValues(alpha: 0.45),
                    fontSize: 10.5,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                const SizedBox(height: 2),
              ],
              AnimatedDefaultTextStyle(
                duration: const Duration(milliseconds: 220),
                style: TextStyle(
                  color: primaryColor,
                  fontSize: style.fontSize,
                  height: style.lineHeight,
                  fontWeight: isActive ? FontWeight.w600 : FontWeight.w400,
                  letterSpacing: 0.2,
                ),
                child: Text(
                  cue.lines.first,
                  textAlign: align,
                ),
              ),
              if (cue.lines.length > 1)
                ...cue.lines.skip(1).map(
                  (extraLine) => Padding(
                    padding: const EdgeInsets.only(top: 5),
                    child: AnimatedDefaultTextStyle(
                      duration: const Duration(milliseconds: 220),
                      style: TextStyle(
                        color: secondaryColor,
                        fontSize: (style.fontSize - 2.5).clamp(12.0, 24.0),
                        height: 1.5,
                        fontWeight: FontWeight.w400,
                      ),
                      child: Text(
                        extraLine,
                        textAlign: align,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
