import 'dart:math' as math;
import 'package:flutter/material.dart';

import '../../theme/vesper_theme.dart';

/// Nucleo 光谱几何艺术生成组件：
/// 为无封面的目录与曲目生成确定性的、具有层次透光感的光谱几何视觉
class SpectralArtwork extends StatelessWidget {
  const SpectralArtwork({
    super.key,
    required this.seed,
    this.borderRadius = 14,
  });

  final String seed;
  final double borderRadius;

  @override
  Widget build(BuildContext context) {
    final c = context.vesper;
    final hash = seed.codeUnits.fold<int>(17, (acc, v) => (acc * 31 + v) & 0x7fffffff);
    final variant = hash % 4;

    return ClipRRect(
      borderRadius: BorderRadius.circular(borderRadius),
      child: CustomPaint(
        painter: _SpectralArtworkPainter(
          variant: variant,
          colors: c,
          isDark: Theme.of(context).brightness == Brightness.dark,
        ),
        child: const SizedBox.expand(),
      ),
    );
  }
}

class _SpectralArtworkPainter extends CustomPainter {
  _SpectralArtworkPainter({
    required this.variant,
    required this.colors,
    required this.isDark,
  });

  final int variant;
  final VesperColors colors;
  final bool isDark;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;

    // 哑光深邃画布底色
    final bgPaint = Paint()
      ..shader = RadialGradient(
        center: const Alignment(0.0, -0.1),
        radius: 0.95,
        colors: isDark
            ? const [Color(0xFF1B1D2D), Color(0xFF10111A), Color(0xFF0B0C12)]
            : const [Color(0xFF1D2033), Color(0xFF141624), Color(0xFF0E101A)],
      ).createShader(rect);
    canvas.drawRect(rect, bgPaint);

    final spectrumShader = LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [
        colors.spectrumGold,
        colors.spectrumCoral,
        colors.spectrumIndigo,
        colors.spectrumCyan,
      ],
      stops: const [0.0, 0.34, 0.68, 1.0],
    ).createShader(rect);

    switch (variant) {
      case 0:
        _paintLayeredDiscs(canvas, size, spectrumShader);
      case 1:
        _paintPrismOrb(canvas, size, spectrumShader);
      case 2:
        _paintSteppedSpire(canvas, size, spectrumShader);
      default:
        _paintLightHorizon(canvas, size, spectrumShader);
    }
  }

  /// 风格 0：层叠半透明光谱圆盘（呼应 Nucleo 圆形序列）
  void _paintLayeredDiscs(Canvas canvas, Size size, Shader shader) {
    final cy = size.height * 0.5;
    final ry = size.height * 0.31;
    const layers = 6;
    for (var i = 0; i < layers; i++) {
      final t = i / (layers - 1);
      final cx = size.width * (0.30 + t * 0.40);
      final rx = size.width * (0.24 - t * 0.17);
      final alpha = 0.14 + t * 0.72;
      final paint = Paint()
        ..shader = shader
        ..color = Colors.white.withValues(alpha: alpha);
      canvas.drawOval(
        Rect.fromCenter(center: Offset(cx, cy), width: rx * 2, height: ry * 2),
        paint,
      );
    }
  }

  /// 风格 1：球形光晕层叠弧面
  void _paintPrismOrb(Canvas canvas, Size size, Shader shader) {
    final center = Offset(size.width * 0.5, size.height * 0.5);
    final radius = math.min(size.width, size.height) * 0.34;
    canvas.save();
    canvas.clipPath(
      Path()..addOval(Rect.fromCircle(center: center, radius: radius)),
    );
    const slices = 7;
    for (var i = 0; i < slices; i++) {
      final t = i / (slices - 1);
      final offsetY = (t - 0.5) * radius * 0.72;
      final paint = Paint()
        ..shader = shader
        ..color = Colors.white.withValues(alpha: 0.16 + (1 - (t - 0.5).abs()) * 0.45);
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(center.dx, center.dy + offsetY),
          width: radius * 2.2,
          height: radius * (1.2 + t * 0.5),
        ),
        paint,
      );
    }
    canvas.restore();

    final rimPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.9
      ..color = Colors.white.withValues(alpha: 0.18);
    canvas.drawCircle(center, radius, rimPaint);
  }

  /// 风格 2：叠层光谱棱锥（呼应 Steep / 陡峭）
  void _paintSteppedSpire(Canvas canvas, Size size, Shader shader) {
    const steps = 8;
    final baseY = size.height * 0.80;
    final topY = size.height * 0.18;
    for (var i = 0; i < steps; i++) {
      final t = i / (steps - 1);
      final apexY = topY + t * (baseY - topY) * 0.52;
      final halfW = size.width * (0.36 - t * 0.18);
      final path = Path()
        ..moveTo(size.width * 0.5, apexY)
        ..lineTo(size.width * 0.5 - halfW, baseY)
        ..lineTo(size.width * 0.5 + halfW, baseY)
        ..close();
      final paint = Paint()
        ..shader = shader
        ..color = Colors.white.withValues(alpha: 0.16 + t * 0.52);
      canvas.drawPath(path, paint);
    }
  }

  /// 风格 3：叠层光谱光幕（呼应 Burning Bridges / 渐层光幕）
  void _paintLightHorizon(Canvas canvas, Size size, Shader shader) {
    const bars = 9;
    final topY = size.height * 0.20;
    final bottomY = size.height * 0.80;
    for (var i = 0; i < bars; i++) {
      final t = i / (bars - 1);
      final y = topY + t * (bottomY - topY);
      final halfW = size.width * (0.10 + t * 0.28);
      final h = size.height * 0.065;
      final paint = Paint()
        ..shader = shader
        ..color = Colors.white.withValues(alpha: 0.16 + t * 0.65);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset(size.width * 0.5, y),
            width: halfW * 2,
            height: h,
          ),
          const Radius.circular(2),
        ),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _SpectralArtworkPainter oldDelegate) =>
      oldDelegate.variant != variant || oldDelegate.isDark != isDark;
}

/// 播放页极轻呼吸感背景光谱光晕（不干扰台词清晰阅读）
class SpectralAmbientBackdrop extends StatelessWidget {
  const SpectralAmbientBackdrop({
    super.key,
    required this.isPlaying,
  });

  final bool isPlaying;

  @override
  Widget build(BuildContext context) {
    final c = context.vesper;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return IgnorePointer(
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 650),
        opacity: isPlaying ? (isDark ? 1.0 : 0.45) : (isDark ? 0.55 : 0.25),
        child: CustomPaint(
          painter: _AmbientSpectralPainter(colors: c, isDark: isDark),
          child: const SizedBox.expand(),
        ),
      ),
    );
  }
}

class _AmbientSpectralPainter extends CustomPainter {
  _AmbientSpectralPainter({required this.colors, required this.isDark});

  final VesperColors colors;
  final bool isDark;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width * 0.5, size.height * 0.44);
    final baseR = size.width * 0.44;

    // 极柔和三层偏移光谱晕染
    final topGlow = Paint()
      ..shader = RadialGradient(
        colors: [
          colors.spectrumCoral.withValues(alpha: isDark ? 0.11 : 0.08),
          colors.spectrumGold.withValues(alpha: isDark ? 0.05 : 0.03),
          Colors.transparent,
        ],
      ).createShader(
        Rect.fromCircle(
          center: Offset(center.dx, center.dy - baseR * 0.35),
          radius: baseR * 1.15,
        ),
      );
    canvas.drawCircle(
      Offset(center.dx, center.dy - baseR * 0.35),
      baseR * 1.15,
      topGlow,
    );

    final bottomGlow = Paint()
      ..shader = RadialGradient(
        colors: [
          colors.spectrumIndigo.withValues(alpha: isDark ? 0.13 : 0.08),
          colors.spectrumCyan.withValues(alpha: isDark ? 0.06 : 0.04),
          Colors.transparent,
        ],
      ).createShader(
        Rect.fromCircle(
          center: Offset(center.dx, center.dy + baseR * 0.45),
          radius: baseR * 1.2,
        ),
      );
    canvas.drawCircle(
      Offset(center.dx, center.dy + baseR * 0.45),
      baseR * 1.2,
      bottomGlow,
    );

    // 极细腻同心棱镜细线
    final ringPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.7
      ..color = Colors.white.withValues(alpha: isDark ? 0.045 : 0.06);
    for (var i = 0; i < 3; i++) {
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(center.dx + (i - 1) * 18.0, center.dy),
          width: baseR * (1.1 + i * 0.18),
          height: baseR * 1.45,
        ),
        ringPaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _AmbientSpectralPainter oldDelegate) =>
      oldDelegate.isDark != isDark;
}

/// 纤细光谱渐变进度条
class SpectralHairlineProgress extends StatelessWidget {
  const SpectralHairlineProgress({
    super.key,
    required this.value,
    this.height = 2.0,
  });

  final double value;
  final double height;

  @override
  Widget build(BuildContext context) {
    final c = context.vesper;
    final clamped = value.clamp(0.0, 1.0);

    return SizedBox(
      height: height,
      width: double.infinity,
      child: LayoutBuilder(
        builder: (_, constraints) {
          return Stack(
            children: [
              Container(color: c.border.withValues(alpha: 0.4)),
              Container(
                width: constraints.maxWidth * clamped,
                decoration: BoxDecoration(gradient: c.spectrumLinear),
              ),
            ],
          );
        },
      ),
    );
  }
}
