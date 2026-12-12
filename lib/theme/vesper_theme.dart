import 'package:flutter/material.dart';

/// 暮音 Vesper 色彩系统 —— Nucleo 光谱极简主义（深邃曜石黑底 + 透光棱镜光谱）
class VesperColors extends ThemeExtension<VesperColors> {
  const VesperColors({
    required this.background,
    required this.surface,
    required this.surfaceElevated,
    required this.border,
    required this.accent,
    required this.accentSoft,
    required this.textPrimary,
    required this.textSecondary,
    required this.textMuted,
    required this.vttBadge,
    required this.lrcBadge,
    required this.spectrumGold,
    required this.spectrumCoral,
    required this.spectrumIndigo,
    required this.spectrumCyan,
  });

  final Color background;
  final Color surface;
  final Color surfaceElevated;
  final Color border;
  final Color accent;
  final Color accentSoft;
  final Color textPrimary;
  final Color textSecondary;
  final Color textMuted;
  final Color vttBadge;
  final Color lrcBadge;
  final Color spectrumGold;
  final Color spectrumCoral;
  final Color spectrumIndigo;
  final Color spectrumCyan;

  LinearGradient get spectrumLinear => LinearGradient(
    colors: [spectrumCyan, spectrumIndigo, spectrumCoral, spectrumGold],
  );

  LinearGradient get spectrumVertical => LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [spectrumGold, spectrumCoral, spectrumIndigo, spectrumCyan],
  );

  static const dark = VesperColors(
    background: Color(0xFF0D0E15),
    surface: Color(0xFF141622),
    surfaceElevated: Color(0xFF1B1E2E),
    border: Color(0x18FFFFFF),
    accent: Color(0xFFFFCA6B),
    accentSoft: Color(0x22FFCA6B),
    textPrimary: Color(0xFFF3F4F8),
    textSecondary: Color(0xFFA0A5BA),
    textMuted: Color(0xFF60667D),
    vttBadge: Color(0xFF5BF0DB),
    lrcBadge: Color(0xFFFFCA6B),
    spectrumGold: Color(0xFFFFE58F),
    spectrumCoral: Color(0xFFFF596B),
    spectrumIndigo: Color(0xFF5B4AE6),
    spectrumCyan: Color(0xFF58F0DB),
  );

  static const light = VesperColors(
    background: Color(0xFFF4F5F9),
    surface: Color(0xFFFFFFFF),
    surfaceElevated: Color(0xFFECEEF5),
    border: Color(0x140D0E15),
    accent: Color(0xFF4F46E5),
    accentSoft: Color(0x1B4F46E5),
    textPrimary: Color(0xFF131521),
    textSecondary: Color(0xFF555B70),
    textMuted: Color(0xFF8C92A8),
    vttBadge: Color(0xFF0F8B8D),
    lrcBadge: Color(0xFFD96B43),
    spectrumGold: Color(0xFFF5B841),
    spectrumCoral: Color(0xFFE84C63),
    spectrumIndigo: Color(0xFF4F46E5),
    spectrumCyan: Color(0xFF1BB8B2),
  );

  @override
  VesperColors copyWith({
    Color? background,
    Color? surface,
    Color? surfaceElevated,
    Color? border,
    Color? accent,
    Color? accentSoft,
    Color? textPrimary,
    Color? textSecondary,
    Color? textMuted,
    Color? vttBadge,
    Color? lrcBadge,
    Color? spectrumGold,
    Color? spectrumCoral,
    Color? spectrumIndigo,
    Color? spectrumCyan,
  }) {
    return VesperColors(
      background: background ?? this.background,
      surface: surface ?? this.surface,
      surfaceElevated: surfaceElevated ?? this.surfaceElevated,
      border: border ?? this.border,
      accent: accent ?? this.accent,
      accentSoft: accentSoft ?? this.accentSoft,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      textMuted: textMuted ?? this.textMuted,
      vttBadge: vttBadge ?? this.vttBadge,
      lrcBadge: lrcBadge ?? this.lrcBadge,
      spectrumGold: spectrumGold ?? this.spectrumGold,
      spectrumCoral: spectrumCoral ?? this.spectrumCoral,
      spectrumIndigo: spectrumIndigo ?? this.spectrumIndigo,
      spectrumCyan: spectrumCyan ?? this.spectrumCyan,
    );
  }

  @override
  VesperColors lerp(ThemeExtension<VesperColors>? other, double t) {
    if (other is! VesperColors) return this;
    return VesperColors(
      background: Color.lerp(background, other.background, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      surfaceElevated: Color.lerp(surfaceElevated, other.surfaceElevated, t)!,
      border: Color.lerp(border, other.border, t)!,
      accent: Color.lerp(accent, other.accent, t)!,
      accentSoft: Color.lerp(accentSoft, other.accentSoft, t)!,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t)!,
      textSecondary: Color.lerp(textSecondary, other.textSecondary, t)!,
      textMuted: Color.lerp(textMuted, other.textMuted, t)!,
      vttBadge: Color.lerp(vttBadge, other.vttBadge, t)!,
      lrcBadge: Color.lerp(lrcBadge, other.lrcBadge, t)!,
      spectrumGold: Color.lerp(spectrumGold, other.spectrumGold, t)!,
      spectrumCoral: Color.lerp(spectrumCoral, other.spectrumCoral, t)!,
      spectrumIndigo: Color.lerp(spectrumIndigo, other.spectrumIndigo, t)!,
      spectrumCyan: Color.lerp(spectrumCyan, other.spectrumCyan, t)!,
    );
  }
}

extension VesperThemeContext on BuildContext {
  VesperColors get vesper =>
      Theme.of(this).extension<VesperColors>() ?? VesperColors.dark;
}

class VesperTheme {
  static ThemeData build(Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    final palette = isDark ? VesperColors.dark : VesperColors.light;

    final colorScheme = ColorScheme(
      brightness: brightness,
      primary: palette.accent,
      onPrimary: isDark ? const Color(0xFF0E0F17) : const Color(0xFFFFFFFF),
      secondary: palette.vttBadge,
      onSecondary: isDark ? const Color(0xFF0D1417) : const Color(0xFFFFFFFF),
      error: const Color(0xFFFF6B7A),
      onError: Colors.white,
      surface: palette.surface,
      onSurface: palette.textPrimary,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: palette.background,
      extensions: [palette],
      appBarTheme: AppBarTheme(
        backgroundColor: palette.background,
        foregroundColor: palette.textPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          color: palette.textPrimary,
          fontSize: 19,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.6,
        ),
      ),
      dividerTheme: DividerThemeData(
        color: palette.border,
        thickness: 0.8,
        space: 1,
      ),
      sliderTheme: SliderThemeData(
        activeTrackColor: palette.spectrumCoral,
        inactiveTrackColor: palette.border,
        thumbColor: palette.spectrumGold,
        overlayColor: palette.accentSoft,
        trackHeight: 2.2,
        thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 5),
        overlayShape: const RoundSliderOverlayShape(overlayRadius: 13),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: palette.surface,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: palette.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: palette.surfaceElevated,
        contentTextStyle: TextStyle(color: palette.textPrimary, fontSize: 13.5),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    );
  }
}
