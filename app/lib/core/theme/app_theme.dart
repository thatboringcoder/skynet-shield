import 'package:flutter/material.dart';

/// Cyber-Minimal Obsidian design system for Skynet Shield.
/// Uses offline-bundled Space Grotesk + JetBrains Mono typography so the UI
/// renders cleanly even on restricted college Wi-Fi before the VPN connects.
class SkynetTheme {
  // Core Obsidian Palette
  static const Color bgVoid = Color(0xFF060A11);
  static const Color bgSurface = Color(0xFF0C121E);
  static const Color bgCard = Color(0xFF111A2B);
  static const Color bgElevated = Color(0xFF172338);
  static const Color borderSubtle = Color(0xFF1E2D45);
  static const Color borderGlow = Color(0xFF2B4163);

  // Semantic Signal Colors
  static const Color cyan = Color(0xFF00F0FF);
  static const Color emerald = Color(0xFF10E89A);
  static const Color amber = Color(0xFFFFB020);
  static const Color crimson = Color(0xFFFF4D6D);
  static const Color violet = Color(0xFF8B7BFF);

  // Typography Colors
  static const Color textPrimary = Color(0xFFF1F5F9);
  static const Color textSecondary = Color(0xFF94A3B8);
  static const Color textMuted = Color(0xFF64748B);

  static const String fontDisplay = 'SpaceGrotesk';
  static const String fontMono = 'JetBrainsMono';

  static TextStyle mono({
    double size = 12,
    FontWeight weight = FontWeight.w400,
    Color color = textPrimary,
    double? height,
    double? letterSpacing,
  }) {
    return TextStyle(
      fontFamily: fontMono,
      fontSize: size,
      fontWeight: weight,
      color: color,
      height: height,
      letterSpacing: letterSpacing,
    );
  }

  static TextStyle display({
    double size = 16,
    FontWeight weight = FontWeight.w600,
    Color color = textPrimary,
    double? height,
    double? letterSpacing,
  }) {
    return TextStyle(
      fontFamily: fontDisplay,
      fontSize: size,
      fontWeight: weight,
      color: color,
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
      color: fillColor ?? bgCard.withValues(alpha: 0.92),
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(
        color: borderColor ?? borderSubtle,
        width: 1,
      ),
      boxShadow: shadows ??
          [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.32),
              blurRadius: 20,
              offset: const Offset(0, 8),
            ),
          ],
    );
  }

  static ThemeData darkTheme() {
    final colorScheme = ColorScheme.dark(
      surface: bgSurface,
      primary: cyan,
      secondary: emerald,
      tertiary: violet,
      error: crimson,
      onSurface: textPrimary,
      onPrimary: bgVoid,
      onSecondary: bgVoid,
      outline: borderSubtle,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: bgVoid,
      fontFamily: fontDisplay,
      textTheme: const TextTheme(
        headlineLarge: TextStyle(
          fontFamily: fontDisplay,
          fontSize: 30,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.6,
          color: textPrimary,
        ),
        headlineMedium: TextStyle(
          fontFamily: fontDisplay,
          fontSize: 22,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.3,
          color: textPrimary,
        ),
        titleLarge: TextStyle(
          fontFamily: fontDisplay,
          fontSize: 18,
          fontWeight: FontWeight.w600,
          color: textPrimary,
        ),
        titleMedium: TextStyle(
          fontFamily: fontDisplay,
          fontSize: 15,
          fontWeight: FontWeight.w600,
          color: textPrimary,
        ),
        bodyLarge: TextStyle(
          fontFamily: fontDisplay,
          fontSize: 15,
          color: textPrimary,
        ),
        bodyMedium: TextStyle(
          fontFamily: fontDisplay,
          fontSize: 13.5,
          color: textSecondary,
        ),
        labelLarge: TextStyle(
          fontFamily: fontDisplay,
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: textPrimary,
        ),
      ),
      cardTheme: CardThemeData(
        color: bgCard,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: borderSubtle),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: bgSurface,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: borderSubtle),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: borderSubtle),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: cyan, width: 1.4),
        ),
        hintStyle: const TextStyle(color: textMuted),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: cyan,
          foregroundColor: bgVoid,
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
          foregroundColor: textPrimary,
          side: const BorderSide(color: borderGlow),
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
        backgroundColor: bgElevated,
        contentTextStyle: const TextStyle(
          fontFamily: fontDisplay,
          color: textPrimary,
          fontSize: 13.5,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: borderGlow),
        ),
        behavior: SnackBarBehavior.floating,
      ),
      dividerTheme: const DividerThemeData(color: borderSubtle, thickness: 1),
    );
  }
}
