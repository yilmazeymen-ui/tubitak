import 'package:flutter/material.dart';

/// flutter.dev esinli modern mavi tonları ve ferah beyaz renk paleti.
class AppColors {
  static const Color primaryBlue = Color(0xFF027DFD); // Flutter vivid blue
  static const Color deepBlue = Color(0xFF0553B1); // Flutter royal blue
  static const Color navy = Color(0xFF042B59); // Flutter deep navy
  static const Color deepSea = Color(0xFF041E42);
  static const Color skyBlue = Color(0xFF13B9FD); // Flutter sky accent
  static const Color softSky = Color(0xFFEAF4FF); // Light blue tint
  static const Color iceSurface = Color(0xFFF5F9FF); // Clean subtle surface
  static const Color white = Color(0xFFFFFFFF);
  static const Color cardSurface = Color(0xFFFFFFFF);
  static const Color ink = Color(0xFF0F1F38);
  static const Color mutedInk = Color(0xFF4A607A);
  static const Color border = Color(0xFFD6E5F7);
  static const Color darkNavbar = Color(0xFF101418); // Cool charcoal-slate
  static const Color darkNavbarBorder = Color(0xFF202933);

  // Harita kategorileri için uyumlu renk paleti
  static const Color cobalt = Color(0xFF1D4ED8);
  static const Color oceanTeal = Color(0xFF0284C7);
  static const Color coastalTeal = Color(0xFF0D9488);
  static const Color indigo = Color(0xFF3B5BDB);
  static const Color heritageViolet = Color(0xFF6D28D9);
  static const Color stoneSlate = Color(0xFF475569);
  static const Color errorRed = Color(0xFFD93025);
}

class AppTheme {
  static ThemeData get lightTheme {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: AppColors.primaryBlue,
      primary: AppColors.primaryBlue,
      secondary: AppColors.deepBlue,
      tertiary: AppColors.skyBlue,
      surface: AppColors.white,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: AppColors.white,
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.primaryBlue,
          foregroundColor: AppColors.white,
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
          textStyle: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w700,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(999),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.deepBlue,
          side: const BorderSide(color: AppColors.primaryBlue, width: 1.4),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          textStyle: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w700,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(999),
          ),
        ),
      ),
      cardTheme: CardThemeData(
        color: AppColors.cardSurface,
        elevation: 2,
        shadowColor: AppColors.deepBlue.withValues(alpha: 0.10),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: AppColors.border, width: 1),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: AppColors.white,
        selectedColor: AppColors.primaryBlue,
        labelStyle: const TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: AppColors.ink,
        ),
        secondaryLabelStyle: const TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: AppColors.white,
        ),
        side: const BorderSide(color: AppColors.border),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(999),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.iceSurface,
        hintStyle: const TextStyle(color: AppColors.mutedInk, fontSize: 14),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 12,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(999),
          borderSide: const BorderSide(color: AppColors.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(999),
          borderSide: const BorderSide(color: AppColors.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(999),
          borderSide: const BorderSide(color: AppColors.primaryBlue, width: 1.6),
        ),
      ),
    );
  }
}
