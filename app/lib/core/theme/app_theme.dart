import 'package:flutter/material.dart';

enum SkynetThemePreset {
  matrixGhost, // Default: Pitch OLED Black & Electric Matrix Green
  cyberObsidian, // Deep Navy-Black & Neon Cyan
  stealthAmber, // Carbon Black & Tactical Gold
  phantomCrimson, // Void Black & Red Ops
}

class SkynetPalette {
  final SkynetThemePreset id;
  final String name;
  final String tagline;
  final Color bgVoid;
  final Color bgSurface;
  final Color bgCard;
  final Color bgElevated;
  final Color borderSubtle;
  final Color borderGlow;
  final Color primary;
  final Color secondary;
  final Color tertiary;
  final Color amber;
  final Color crimson;
  final Color textPrimary;
  final Color textSecondary;
  final Color textMuted;

  const SkynetPalette({
    required this.id,
    required this.name,
    required this.tagline,
    required this.bgVoid,
    required this.bgSurface,
    required this.bgCard,
    required this.bgElevated,
    required this.borderSubtle,
    required this.borderGlow,
    required this.primary,
    required this.secondary,
    required this.tertiary,
    required this.amber,
    required this.crimson,
    required this.textPrimary,
    required this.textSecondary,
    required this.textMuted,
  });

  /// Default: Razor-sharp Pitch OLED Black & Electric Phosphor Green
  static const matrixGhost = SkynetPalette(
    id: SkynetThemePreset.matrixGhost,
    name: 'Matrix Ghost',
    tagline: 'Pitch OLED Black & Electric Emerald',
    bgVoid: Color(0xFF030604),
    bgSurface: Color(0xFF070E0A),
    bgCard: Color(0xFF0B150F),
    bgElevated: Color(0xFF112118),
    borderSubtle: Color(0xFF173022),
    borderGlow: Color(0xFF235237),
    primary: Color(0xFF00FF88),
    secondary: Color(0xFF39FFB6),
    tertiary: Color(0xFFA6FF3B),
    amber: Color(0xFFFFB830),
    crimson: Color(0xFFFF4769),
    textPrimary: Color(0xFFECFDF3),
    textSecondary: Color(0xFF8CA998),
    textMuted: Color(0xFF537060),
  );

  static const cyberObsidian = SkynetPalette(
    id: SkynetThemePreset.cyberObsidian,
    name: 'Cyber Obsidian',
    tagline: 'Deep Void Navy & Neon Cyan',
    bgVoid: Color(0xFF060A11),
    bgSurface: Color(0xFF0C121E),
    bgCard: Color(0xFF111A2B),
    bgElevated: Color(0xFF172338),
    borderSubtle: Color(0xFF1E2D45),
    borderGlow: Color(0xFF2B4163),
    primary: Color(0xFF00F0FF),
    secondary: Color(0xFF10E89A),
    tertiary: Color(0xFF8B7BFF),
    amber: Color(0xFFFFB020),
    crimson: Color(0xFFFF4D6D),
    textPrimary: Color(0xFFF1F5F9),
    textSecondary: Color(0xFF94A3B8),
    textMuted: Color(0xFF64748B),
  );

  static const stealthAmber = SkynetPalette(
    id: SkynetThemePreset.stealthAmber,
    name: 'Tactical Gold',
    tagline: 'Carbon Black & Deus-Ex Amber',
    bgVoid: Color(0xFF070604),
    bgSurface: Color(0xFF110E08),
    bgCard: Color(0xFF19140B),
    bgElevated: Color(0xFF241D10),
    borderSubtle: Color(0xFF332814),
    borderGlow: Color(0xFF54411E),
    primary: Color(0xFFFFB82E),
    secondary: Color(0xFFFFDF73),
    tertiary: Color(0xFF22E58A),
    amber: Color(0xFFFF9F1C),
    crimson: Color(0xFFFF4D6D),
    textPrimary: Color(0xFFFFFBEB),
    textSecondary: Color(0xFFB8AA90),
    textMuted: Color(0xFF786B54),
  );

  static const phantomCrimson = SkynetPalette(
    id: SkynetThemePreset.phantomCrimson,
    name: 'Redline Ops',
    tagline: 'Pure Black & Crimson Laser',
    bgVoid: Color(0xFF060304),
    bgSurface: Color(0xFF11070A),
    bgCard: Color(0xFF1A0B10),
    bgElevated: Color(0xFF261018),
    borderSubtle: Color(0xFF381722),
    borderGlow: Color(0xFF5C2336),
    primary: Color(0xFFFF3B6B),
    secondary: Color(0xFFFF7A9A),
    tertiary: Color(0xFF00FF9D),
    amber: Color(0xFFFFB830),
    crimson: Color(0xFFFF2E55),
    textPrimary: Color(0xFFFFF1F4),
    textSecondary: Color(0xFFB5929B),
    textMuted: Color(0xFF75535C),
  );

  static const List<SkynetPalette> all = [
    matrixGhost,
    cyberObsidian,
    stealthAmber,
    phantomCrimson,
  ];

  static SkynetPalette fromPreset(SkynetThemePreset preset) {
    switch (preset) {
      case SkynetThemePreset.matrixGhost:
        return matrixGhost;
      case SkynetThemePreset.cyberObsidian:
        return cyberObsidian;
      case SkynetThemePreset.stealthAmber:
        return stealthAmber;
      case SkynetThemePreset.phantomCrimson:
        return phantomCrimson;
    }
  }
}

/// Dynamic theme engine for Skynet Shield.
/// Defaults to Pitch-Black & Electric Matrix Green (`Matrix Ghost`), switchable
/// instantaneously at runtime.
class SkynetTheme {
  static SkynetPalette _current = SkynetPalette.matrixGhost;

  static SkynetPalette get palette => _current;

  static void applyPreset(SkynetThemePreset preset) {
    _current = SkynetPalette.fromPreset(preset);
  }

  // Dynamic Semantic Colors (adapt instantaneously to selected theme)
  static Color get bgVoid => _current.bgVoid;
  static Color get bgSurface => _current.bgSurface;
  static Color get bgCard => _current.bgCard;
  static Color get bgElevated => _current.bgElevated;
  static Color get borderSubtle => _current.borderSubtle;
  static Color get borderGlow => _current.borderGlow;

  static Color get cyan => _current.primary; // Primary neon accent
  static Color get emerald => _current.secondary; // Connected / positive glow
  static Color get violet => _current.tertiary; // Secondary highlight
  static Color get amber => _current.amber;
  static Color get crimson => _current.crimson;

  static Color get textPrimary => _current.textPrimary;
  static Color get textSecondary => _current.textSecondary;
  static Color get textMuted => _current.textMuted;

  static const String fontDisplay = 'SpaceGrotesk';
  static const String fontMono = 'JetBrainsMono';

  static TextStyle mono({
    double size = 12,
    FontWeight weight = FontWeight.w400,
    Color? color,
    double? height,
    double? letterSpacing,
  }) {
    return TextStyle(
      fontFamily: fontMono,
      fontSize: size,
      fontWeight: weight,
      color: color ?? textPrimary,
      height: height,
      letterSpacing: letterSpacing,
    );
  }

  static TextStyle display({
    double size = 16,
    FontWeight weight = FontWeight.w600,
    Color? color,
    double? height,
    double? letterSpacing,
  }) {
    return TextStyle(
      fontFamily: fontDisplay,
      fontSize: size,
      fontWeight: weight,
      color: color ?? textPrimary,
      height: height,
      letterSpacing: letterSpacing,
    );
  }

  static BoxDecoration glassCard({
    Color? borderColor,
    Color? fillColor,
    double radius = 18,
    List<BoxShadow>? shadows,
  }) {
    return BoxDecoration(
      color: fillColor ?? bgCard.withValues(alpha: 0.94),
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(
        color: borderColor ?? borderSubtle,
        width: 1,
      ),
      boxShadow: shadows ??
          [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.45),
              blurRadius: 22,
              offset: const Offset(0, 8),
            ),
          ],
    );
  }

  static ThemeData darkTheme([SkynetThemePreset? preset]) {
    if (preset != null) {
      applyPreset(preset);
    }
    final p = _current;
    final colorScheme = ColorScheme.dark(
      surface: p.bgSurface,
      primary: p.primary,
      secondary: p.secondary,
      tertiary: p.tertiary,
      error: p.crimson,
      onSurface: p.textPrimary,
      onPrimary: p.bgVoid,
      onSecondary: p.bgVoid,
      outline: p.borderSubtle,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: p.bgVoid,
      fontFamily: fontDisplay,
      textTheme: TextTheme(
        headlineLarge: TextStyle(
          fontFamily: fontDisplay,
          fontSize: 30,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.6,
          color: p.textPrimary,
        ),
        headlineMedium: TextStyle(
          fontFamily: fontDisplay,
          fontSize: 22,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.3,
          color: p.textPrimary,
        ),
        titleLarge: TextStyle(
          fontFamily: fontDisplay,
          fontSize: 18,
          fontWeight: FontWeight.w600,
          color: p.textPrimary,
        ),
        titleMedium: TextStyle(
          fontFamily: fontDisplay,
          fontSize: 15,
          fontWeight: FontWeight.w600,
          color: p.textPrimary,
        ),
        bodyLarge: TextStyle(
          fontFamily: fontDisplay,
          fontSize: 15,
          color: p.textPrimary,
        ),
        bodyMedium: TextStyle(
          fontFamily: fontDisplay,
          fontSize: 13.5,
          color: p.textSecondary,
        ),
        labelLarge: TextStyle(
          fontFamily: fontDisplay,
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: p.textPrimary,
        ),
      ),
      cardTheme: CardThemeData(
        color: p.bgCard,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: p.borderSubtle),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: p.bgSurface,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: p.borderSubtle),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: p.borderSubtle),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: p.primary, width: 1.4),
        ),
        hintStyle: TextStyle(color: p.textMuted),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: p.primary,
          foregroundColor: p.bgVoid,
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          textStyle: const TextStyle(
            fontFamily: fontDisplay,
            fontWeight: FontWeight.w700,
            fontSize: 14,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: p.textPrimary,
          side: BorderSide(color: p.borderGlow),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          textStyle: const TextStyle(
            fontFamily: fontDisplay,
            fontWeight: FontWeight.w600,
            fontSize: 13.5,
          ),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: p.bgElevated,
        contentTextStyle: TextStyle(
          fontFamily: fontDisplay,
          color: p.textPrimary,
          fontSize: 13.5,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: p.borderGlow),
        ),
        behavior: SnackBarBehavior.floating,
      ),
      dividerTheme: DividerThemeData(color: p.borderSubtle, thickness: 1),
    );
  }
}
