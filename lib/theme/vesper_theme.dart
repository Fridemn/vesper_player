import 'package:flutter/material.dart';

/// 暮音 Vesper 色彩与排版主题（暗夜护眼暮色 + 暖纸浅色）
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

  static const dark = VesperColors(
    background: Color(0xFF0E1015),
    surface: Color(0xFF161922),
    surfaceElevated: Color(0xFF1E222E),
    border: Color(0x14FFFFFF),
    accent: Color(0xFFD9B382),
    accentSoft: Color(0x26D9B382),
    textPrimary: Color(0xFFF2EFE9),
    textSecondary: Color(0xFF9EA5B4),
    textMuted: Color(0xFF5D6474),
    vttBadge: Color(0xFF8AB4B8),
    lrcBadge: Color(0xFFD9B382),
  );

  static const light = VesperColors(
    background: Color(0xFFF6F3ED),
    surface: Color(0xFFFFFFFF),
    surfaceElevated: Color(0xFFEDE8DF),
    border: Color(0x14000000),
    accent: Color(0xFF9E7447),
    accentSoft: Color(0x229E7447),
    textPrimary: Color(0xFF1B1D24),
    textSecondary: Color(0xFF5E6472),
    textMuted: Color(0xFF9BA1AE),
    vttBadge: Color(0xFF3E7B82),
    lrcBadge: Color(0xFF9E7447),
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
      onPrimary: isDark ? const Color(0xFF14110C) : const Color(0xFFFFFFFF),
      secondary: palette.vttBadge,
      onSecondary: isDark ? const Color(0xFF0E1415) : const Color(0xFFFFFFFF),
      error: const Color(0xFFD66A6A),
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
          fontSize: 20,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.4,
        ),
      ),
      dividerTheme: DividerThemeData(
        color: palette.border,
        thickness: 0.8,
        space: 1,
      ),
      sliderTheme: SliderThemeData(
        activeTrackColor: palette.accent,
        inactiveTrackColor: palette.border,
        thumbColor: palette.accent,
        overlayColor: palette.accentSoft,
        trackHeight: 2.5,
        thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 5.5),
        overlayShape: const RoundSliderOverlayShape(overlayRadius: 14),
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
