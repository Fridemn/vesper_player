import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

enum PhotoOrientation {
  landscape,
  portrait,
  square,
}

/// 离线图片宽高比探测与内存缓存（避免轮播切换时重复解码）
class ImageAspectResolver {
  static final Map<String, double> _cache = {};

  static double? peekCached(String path) => _cache[path];

  static PhotoOrientation classify(double aspectRatio) {
    if (aspectRatio > 1.12) return PhotoOrientation.landscape;
    if (aspectRatio < 0.88) return PhotoOrientation.portrait;
    return PhotoOrientation.square;
  }

  static Future<double?> resolve(String path) async {
    final cached = _cache[path];
    if (cached != null) return cached;

    try {
      final file = File(path);
      if (!await file.exists()) return null;
      final bytes = await file.readAsBytes();
      final buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
      try {
        final descriptor = await ui.ImageDescriptor.encoded(buffer);
        try {
          if (descriptor.height <= 0) return null;
          final ratio = descriptor.width / descriptor.height;
          if (_cache.length > 200) {
            _cache.remove(_cache.keys.first);
          }
          _cache[path] = ratio;
          return ratio;
        } finally {
          descriptor.dispose();
        }
      } finally {
        buffer.dispose();
      }
    } catch (_) {
      return null;
    }
  }
}

/// 音乐相册自适应背景：
/// - 丝滑 1.1s 淡入淡出切换 + 轻微呼吸推拉感（Ken Burns）
/// - 根据图片比例与当前屏幕方向自动选择“全屏满铺”或“模糊氛围底 + 完整画框居中”
class AlbumPhotoBackdrop extends StatefulWidget {
  const AlbumPhotoBackdrop({
    super.key,
    required this.imagePath,
    required this.scrimOpacity,
    required this.isPlaying,
    this.ambientOnly = false,
    this.onAspectResolved,
  });

  final String imagePath;
  final double scrimOpacity;
  final bool isPlaying;

  /// 横屏分栏模式下，右侧台词区和底层只展示柔和模糊氛围底，主图由左侧相框清晰呈现
  final bool ambientOnly;
  final ValueChanged<double>? onAspectResolved;

  @override
  State<AlbumPhotoBackdrop> createState() => _AlbumPhotoBackdropState();
}

class _AlbumPhotoBackdropState extends State<AlbumPhotoBackdrop>
    with SingleTickerProviderStateMixin {
  late final AnimationController _driftController;
  double? _aspectRatio;

  @override
  void initState() {
    super.initState();
    _driftController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 14),
    );
    if (widget.isPlaying) {
      _driftController.repeat(reverse: true);
    }
    _resolveCurrentImage();
  }

  @override
  void didUpdateWidget(covariant AlbumPhotoBackdrop oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.imagePath != widget.imagePath) {
      _resolveCurrentImage();
      _driftController.forward(from: 0);
      if (widget.isPlaying) {
        _driftController.repeat(reverse: true);
      }
    } else if (oldWidget.isPlaying != widget.isPlaying) {
      if (widget.isPlaying) {
        _driftController.repeat(reverse: true);
      } else {
        _driftController.stop();
      }
    }
  }

  Future<void> _resolveCurrentImage() async {
    final targetPath = widget.imagePath;
    final cached = ImageAspectResolver.peekCached(targetPath);
    if (cached != null) {
      _aspectRatio = cached;
      widget.onAspectResolved?.call(cached);
      return;
    }

    final ratio = await ImageAspectResolver.resolve(targetPath);
    if (!mounted || widget.imagePath != targetPath || ratio == null) return;
    setState(() => _aspectRatio = ratio);
    widget.onAspectResolved?.call(ratio);
  }

  @override
  void dispose() {
    _driftController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scrim = widget.scrimOpacity.clamp(0.20, 0.85);

    return LayoutBuilder(
      builder: (context, constraints) {
        final viewportRatio = constraints.maxHeight > 0
            ? constraints.maxWidth / constraints.maxHeight
            : 1.0;
        final imgRatio = _aspectRatio;

        // 当图片方向与当前屏幕方向不匹配（例如竖屏看宽横图），使用双层相册构图防止粗暴裁切
        final mismatchOrientation = !widget.ambientOnly &&
            imgRatio != null &&
            ((imgRatio > 1.15 && viewportRatio < 0.92) ||
                (imgRatio < 0.85 && viewportRatio > 1.08));

        return Stack(
          fit: StackFit.expand,
          children: [
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 1100),
              switchInCurve: Curves.easeOutCubic,
              switchOutCurve: Curves.easeInCubic,
              child: KeyedSubtree(
                key: ValueKey('${widget.imagePath}_${widget.ambientOnly}_$mismatchOrientation'),
                child: widget.ambientOnly
                    ? _BlurredAmbientLayer(imagePath: widget.imagePath)
                    : mismatchOrientation
                        ? _FramedAdaptiveLayer(
                            imagePath: widget.imagePath,
                            driftAnimation: _driftController,
                          )
                        : _FullBleedCoverLayer(
                            imagePath: widget.imagePath,
                            driftAnimation: _driftController,
                          ),
              ),
            ),

            // 精致三段渐变遮罩：确保顶部标题、中间台词、底部控件始终清晰护眼
            IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      const Color(0xFF0A0B12).withValues(
                        alpha: (scrim + 0.16).clamp(0.0, 0.92),
                      ),
                      const Color(0xFF0A0B12).withValues(
                        alpha: widget.ambientOnly
                            ? (scrim + 0.12).clamp(0.0, 0.88)
                            : (scrim * 0.78).clamp(0.15, 0.78),
                      ),
                      const Color(0xFF0A0B12).withValues(
                        alpha: (scrim + 0.24).clamp(0.0, 0.95),
                      ),
                    ],
                    stops: const [0.0, 0.46, 1.0],
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _FullBleedCoverLayer extends StatelessWidget {
  const _FullBleedCoverLayer({
    required this.imagePath,
    required this.driftAnimation,
  });

  final String imagePath;
  final Animation<double> driftAnimation;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: driftAnimation,
      builder: (_, child) {
        final scale = 1.0 + driftAnimation.value * 0.045;
        return Transform.scale(scale: scale, child: child);
      },
      child: Image.file(
        File(imagePath),
        fit: BoxFit.cover,
        width: double.infinity,
        height: double.infinity,
        gaplessPlayback: true,
        errorBuilder: (_, _, _) => const SizedBox.shrink(),
      ),
    );
  }
}

class _BlurredAmbientLayer extends StatelessWidget {
  const _BlurredAmbientLayer({required this.imagePath});

  final String imagePath;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        Image.file(
          File(imagePath),
          fit: BoxFit.cover,
          width: double.infinity,
          height: double.infinity,
          gaplessPlayback: true,
          errorBuilder: (_, _, _) => const SizedBox.shrink(),
        ),
        BackdropFilter(
          filter: ui.ImageFilter.blur(sigmaX: 28, sigmaY: 28),
          child: Container(color: const Color(0x550B0C14)),
        ),
      ],
    );
  }
}

/// 竖屏展示横图 / 横屏展示竖图时的双层画廊构图：模糊氛围铺底 + 完整画幅微光相框
class _FramedAdaptiveLayer extends StatelessWidget {
  const _FramedAdaptiveLayer({
    required this.imagePath,
    required this.driftAnimation,
  });

  final String imagePath;
  final Animation<double> driftAnimation;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        _BlurredAmbientLayer(imagePath: imagePath),
        SafeArea(
          child: Align(
            alignment: const Alignment(0, -0.22),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 56, 18, 180),
              child: AnimatedBuilder(
                animation: driftAnimation,
                builder: (_, child) {
                  final scale = 1.0 + driftAnimation.value * 0.025;
                  return Transform.scale(scale: scale, child: child);
                },
                child: Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.14),
                      width: 0.9,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.45),
                        blurRadius: 28,
                        offset: const Offset(0, 12),
                      ),
                    ],
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Image.file(
                    File(imagePath),
                    fit: BoxFit.contain,
                    gaplessPlayback: true,
                    errorBuilder: (_, _, _) => const SizedBox.shrink(),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// 横屏音乐相册左侧主画框（完整呈现横图细节，支持左右滑动手动切图）
class LandscapeAlbumShowcase extends StatelessWidget {
  const LandscapeAlbumShowcase({
    super.key,
    required this.imagePath,
    required this.currentIndex,
    required this.totalCount,
    required this.onNext,
    required this.onPrevious,
    required this.onOpenSettings,
  });

  final String imagePath;
  final int currentIndex;
  final int totalCount;
  final VoidCallback onNext;
  final VoidCallback onPrevious;
  final VoidCallback onOpenSettings;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onHorizontalDragEnd: (details) {
        final v = details.primaryVelocity ?? 0;
        if (v < -180) {
          onNext();
        } else if (v > 180) {
          onPrevious();
        }
      },
      onTap: onOpenSettings,
      child: Stack(
        alignment: Alignment.center,
        children: [
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 950),
            switchInCurve: Curves.easeOutCubic,
            switchOutCurve: Curves.easeInCubic,
            child: Container(
              key: ValueKey(imagePath),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.16),
                  width: 0.9,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.48),
                    blurRadius: 30,
                    offset: const Offset(0, 14),
                  ),
                ],
              ),
              clipBehavior: Clip.antiAlias,
              child: Image.file(
                File(imagePath),
                fit: BoxFit.contain,
                gaplessPlayback: true,
                errorBuilder: (_, _, _) => const SizedBox.shrink(),
              ),
            ),
          ),
          if (totalCount > 1)
            Positioned(
              right: 12,
              bottom: 12,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color(0xAA0D0E15),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.16),
                    width: 0.7,
                  ),
                ),
                child: Text(
                  '${currentIndex + 1} / $totalCount',
                  style: const TextStyle(
                    color: Color(0xFFF3F4F8),
                    fontSize: 11,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
