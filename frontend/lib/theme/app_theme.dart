import 'package:flutter/material.dart';

/// Ege Zümrüdü ve Çam Yeşili temelli modern, ferah renk paleti.
class AppColors {
  static const Color primaryBlue = Color(0xFF059669); // Canlı Ege zümrüdü
  static const Color deepBlue = Color(0xFF047857); // Derin çam zümrüdü
  static const Color navy = Color(0xFF0B3D2E); // Derin orman / çam yeşili
  static const Color deepSea = Color(0xFF06291F); // Gece çam yeşili
  static const Color skyBlue = Color(0xFF34D399); // Ferah nane / parlak zümrüt
  static const Color softSky = Color(0xFFE8F8F1); // Yumuşak nane yüzeyi
  static const Color iceSurface = Color(0xFFF3FBF7); // Ferah açık yeşil-beyaz zemin
  static const Color white = Color(0xFFFFFFFF);
  static const Color cardSurface = Color(0xFFFFFFFF);
  static const Color ink = Color(0xFF0B261D);
  static const Color mutedInk = Color(0xFF466B5E);
  static const Color border = Color(0xFFCBE8DC);

  // Harita kategorileri için yeşil paletle uyumlu ayırt edici renkler
  static const Color cobalt = Color(0xFF0F766E);
  static const Color oceanTeal = Color(0xFF0284C7);
  static const Color coastalTeal = Color(0xFF10B981);
  static const Color indigo = Color(0xFF2E7D32);
  static const Color heritageViolet = Color(0xFF6D4C7D);
  static const Color stoneSlate = Color(0xFF4B635B);
  static const Color errorRed = Color(0xFFD93025);
}

/// Gündüz ve karanlık mod arasında tutarlı, yüksek kontrastlı yüzey/metin paleti.
@immutable
class AppPalette extends ThemeExtension<AppPalette> {
  const AppPalette({
    required this.isDark,
    required this.scaffoldBg,
    required this.pageBg,
    required this.cardSurface,
    required this.elevatedSurface,
    required this.heading,
    required this.ink,
    required this.mutedInk,
    required this.border,
    required this.accentText,
    required this.primary,
    required this.skyAccent,
    required this.chipSelectedBg,
    required this.navBarBg,
    required this.navBarBorder,
    required this.heroGradientStart,
    required this.heroGradientEnd,
    required this.menuBgTop,
    required this.menuBgMid,
    required this.menuBgBottom,
    required this.mapPlaceholderBg,
    required this.shadowColor,
    required this.errorColor,
    required this.successColor,
  });

  final bool isDark;
  final Color scaffoldBg;
  final Color pageBg;
  final Color cardSurface;
  final Color elevatedSurface;
  final Color heading;
  final Color ink;
  final Color mutedInk;
  final Color border;
  final Color accentText;
  final Color primary;
  final Color skyAccent;
  final Color chipSelectedBg;
  final Color navBarBg;
  final Color navBarBorder;
  final Color heroGradientStart;
  final Color heroGradientEnd;
  final Color menuBgTop;
  final Color menuBgMid;
  final Color menuBgBottom;
  final Color mapPlaceholderBg;
  final Color shadowColor;
  final Color errorColor;
  final Color successColor;

  /// Yüksek kontrastlı uyarı rengi (onay bekleyen, uyarı logları vb.).
  Color get warningColor =>
      isDark ? const Color(0xFFFBBF24) : const Color(0xFFB45309);

  /// Yüksek kontrastlı bilgi rengi (şehirler, istatistikler vb.).
  Color get infoColor =>
      isDark ? const Color(0xFF38BDF8) : const Color(0xFF0369A1);

  /// Gündüz/karanlık modda yüksek kontrastlı SnackBar zemini.
  Color get snackBarBg => isDark ? elevatedSurface : AppColors.navy;

  static const AppPalette light = AppPalette(
    isDark: false,
    scaffoldBg: AppColors.white,
    pageBg: AppColors.iceSurface,
    cardSurface: AppColors.cardSurface,
    elevatedSurface: AppColors.softSky,
    heading: AppColors.navy,
    ink: AppColors.ink,
    mutedInk: Color(0xFF3A5A4F),
    border: AppColors.border,
    accentText: AppColors.deepBlue,
    primary: AppColors.primaryBlue,
    skyAccent: AppColors.skyBlue,
    chipSelectedBg: AppColors.navy,
    navBarBg: AppColors.deepSea,
    navBarBorder: Color(0xFF0F4636),
    heroGradientStart: AppColors.navy,
    heroGradientEnd: AppColors.deepBlue,
    menuBgTop: AppColors.white,
    menuBgMid: AppColors.iceSurface,
    menuBgBottom: AppColors.softSky,
    mapPlaceholderBg: Color(0xFFD8ECE3),
    shadowColor: AppColors.deepSea,
    errorColor: AppColors.errorRed,
    successColor: Color(0xFF15803D),
  );

  static const AppPalette dark = AppPalette(
    isDark: true,
    scaffoldBg: Color(0xFF041A14), // Derin gece çam yeşili
    pageBg: Color(0xFF06241B), // Koyu orman yeşili bölüm zemini
    cardSurface: Color(0xFF093125), // Zümrüt-çam kart yüzeyi
    elevatedSurface: Color(0xFF0F4535), // Yükseltilmiş çam yeşili
    heading: AppColors.white, // Net beyaz başlık
    ink: Color(0xFFF0FDF7), // Yüksek kontrastlı ferah nane-beyaz gövde metni
    mutedInk: Color(0xFFB2DFCE), // Yüksek kontrastlı adaçayı/nane ikincil metin
    border: Color(0xFF1F6A53), // Belirgin zümrüt-çam ince çizgi
    accentText: AppColors.skyBlue, // #34D399 parlak zümrüt vurgu
    primary: Color(0xFF10B981), // Canlı zümrüt ana aksiyon
    skyAccent: AppColors.skyBlue, // #34D399 ferah nane vurgusu
    chipSelectedBg: AppColors.skyBlue,
    navBarBg: AppColors.deepSea, // #06291F üst/alt çam yeşili
    navBarBorder: Color(0xFF134B3A),
    heroGradientStart: AppColors.navy, // #0B3D2E derin orman yeşili
    heroGradientEnd: AppColors.deepBlue, // #047857 derin zümrüt
    menuBgTop: Color(0xFF041A14),
    menuBgMid: AppColors.deepSea, // #06291F
    menuBgBottom: Color(0xFF093326),
    mapPlaceholderBg: Color(0xFF06241B),
    shadowColor: Color(0xFF020D0A),
    errorColor: Color(0xFFFF7B72),
    successColor: Color(0xFF34D399),
  );

  /// Kategori rengi karanlık yüzeylerde okunaksız derecede koyuysa parlaklaştırır.
  Color readableAccent(Color color) {
    if (!isDark) return color;
    if (color == AppColors.navy || color == AppColors.deepBlue) {
      return AppColors.skyBlue;
    }
    final lum = color.computeLuminance();
    if (lum < 0.08) {
      return Color.lerp(color, AppColors.softSky, 0.62) ?? color;
    }
    if (lum < 0.18) {
      return Color.lerp(color, AppColors.softSky, 0.42) ?? color;
    }
    return Color.lerp(color, AppColors.white, 0.18) ?? color;
  }

  static AppPalette of(BuildContext context) {
    final ext = Theme.of(context).extension<AppPalette>();
    if (ext != null) return ext;
    return Theme.of(context).brightness == Brightness.dark ? dark : light;
  }

  @override
  AppPalette copyWith({
    bool? isDark,
    Color? scaffoldBg,
    Color? pageBg,
    Color? cardSurface,
    Color? elevatedSurface,
    Color? heading,
    Color? ink,
    Color? mutedInk,
    Color? border,
    Color? accentText,
    Color? primary,
    Color? skyAccent,
    Color? chipSelectedBg,
    Color? navBarBg,
    Color? navBarBorder,
    Color? heroGradientStart,
    Color? heroGradientEnd,
    Color? menuBgTop,
    Color? menuBgMid,
    Color? menuBgBottom,
    Color? mapPlaceholderBg,
    Color? shadowColor,
    Color? errorColor,
    Color? successColor,
  }) {
    return AppPalette(
      isDark: isDark ?? this.isDark,
      scaffoldBg: scaffoldBg ?? this.scaffoldBg,
      pageBg: pageBg ?? this.pageBg,
      cardSurface: cardSurface ?? this.cardSurface,
      elevatedSurface: elevatedSurface ?? this.elevatedSurface,
      heading: heading ?? this.heading,
      ink: ink ?? this.ink,
      mutedInk: mutedInk ?? this.mutedInk,
      border: border ?? this.border,
      accentText: accentText ?? this.accentText,
      primary: primary ?? this.primary,
      skyAccent: skyAccent ?? this.skyAccent,
      chipSelectedBg: chipSelectedBg ?? this.chipSelectedBg,
      navBarBg: navBarBg ?? this.navBarBg,
      navBarBorder: navBarBorder ?? this.navBarBorder,
      heroGradientStart: heroGradientStart ?? this.heroGradientStart,
      heroGradientEnd: heroGradientEnd ?? this.heroGradientEnd,
      menuBgTop: menuBgTop ?? this.menuBgTop,
      menuBgMid: menuBgMid ?? this.menuBgMid,
      menuBgBottom: menuBgBottom ?? this.menuBgBottom,
      mapPlaceholderBg: mapPlaceholderBg ?? this.mapPlaceholderBg,
      shadowColor: shadowColor ?? this.shadowColor,
      errorColor: errorColor ?? this.errorColor,
      successColor: successColor ?? this.successColor,
    );
  }

  @override
  AppPalette lerp(ThemeExtension<AppPalette>? other, double t) {
    if (other is! AppPalette) return this;
    return AppPalette(
      isDark: t < 0.5 ? isDark : other.isDark,
      scaffoldBg: Color.lerp(scaffoldBg, other.scaffoldBg, t)!,
      pageBg: Color.lerp(pageBg, other.pageBg, t)!,
      cardSurface: Color.lerp(cardSurface, other.cardSurface, t)!,
      elevatedSurface: Color.lerp(elevatedSurface, other.elevatedSurface, t)!,
      heading: Color.lerp(heading, other.heading, t)!,
      ink: Color.lerp(ink, other.ink, t)!,
      mutedInk: Color.lerp(mutedInk, other.mutedInk, t)!,
      border: Color.lerp(border, other.border, t)!,
      accentText: Color.lerp(accentText, other.accentText, t)!,
      primary: Color.lerp(primary, other.primary, t)!,
      skyAccent: Color.lerp(skyAccent, other.skyAccent, t)!,
      chipSelectedBg: Color.lerp(chipSelectedBg, other.chipSelectedBg, t)!,
      navBarBg: Color.lerp(navBarBg, other.navBarBg, t)!,
      navBarBorder: Color.lerp(navBarBorder, other.navBarBorder, t)!,
      heroGradientStart:
          Color.lerp(heroGradientStart, other.heroGradientStart, t)!,
      heroGradientEnd: Color.lerp(heroGradientEnd, other.heroGradientEnd, t)!,
      menuBgTop: Color.lerp(menuBgTop, other.menuBgTop, t)!,
      menuBgMid: Color.lerp(menuBgMid, other.menuBgMid, t)!,
      menuBgBottom: Color.lerp(menuBgBottom, other.menuBgBottom, t)!,
      mapPlaceholderBg:
          Color.lerp(mapPlaceholderBg, other.mapPlaceholderBg, t)!,
      shadowColor: Color.lerp(shadowColor, other.shadowColor, t)!,
      errorColor: Color.lerp(errorColor, other.errorColor, t)!,
      successColor: Color.lerp(successColor, other.successColor, t)!,
    );
  }
}

extension AppPaletteContext on BuildContext {
  AppPalette get palette => AppPalette.of(this);
  bool get isDarkMode => palette.isDark;
}

class AppTheme {
  static ThemeData get lightTheme => _buildTheme(AppPalette.light);
  static ThemeData get darkTheme => _buildTheme(AppPalette.dark);

  static ThemeData _buildTheme(AppPalette palette) {
    final brightness = palette.isDark ? Brightness.dark : Brightness.light;
    final baseScheme = ColorScheme.fromSeed(
      seedColor: palette.primary,
      brightness: brightness,
      primary: palette.primary,
      secondary: palette.accentText,
      tertiary: palette.skyAccent,
      surface: palette.cardSurface,
    );
    final colorScheme = baseScheme.copyWith(
      onSurface: palette.ink,
      onSurfaceVariant: palette.mutedInk,
      error: palette.errorColor,
      outline: palette.border,
      surfaceContainerHighest: palette.elevatedSurface,
    );
    final baseTheme = ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: colorScheme,
    );
    final chipSelectedFg =
        palette.isDark ? AppColors.deepSea : AppColors.white;

    return baseTheme.copyWith(
      scaffoldBackgroundColor: palette.scaffoldBg,
      canvasColor: palette.cardSurface,
      extensions: [palette],
      textTheme: baseTheme.textTheme.apply(
        bodyColor: palette.ink,
        displayColor: palette.heading,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: palette.cardSurface,
        foregroundColor: palette.heading,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
      ),
      iconTheme: IconThemeData(color: palette.heading),
      dividerColor: palette.border,
      dialogTheme: DialogThemeData(
        backgroundColor: palette.cardSurface,
        surfaceTintColor: Colors.transparent,
        titleTextStyle: TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.w800,
          color: palette.heading,
        ),
        contentTextStyle: TextStyle(
          fontSize: 14,
          color: palette.ink,
          height: 1.45,
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: palette.cardSurface,
        surfaceTintColor: Colors.transparent,
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: palette.snackBarBg,
        contentTextStyle: const TextStyle(
          color: AppColors.white,
          fontWeight: FontWeight.w600,
        ),
      ),
      navigationRailTheme: NavigationRailThemeData(
        backgroundColor: palette.cardSurface,
        indicatorColor: palette.isDark
            ? palette.primary.withValues(alpha: 0.28)
            : AppColors.softSky,
        selectedIconTheme: IconThemeData(color: palette.accentText),
        unselectedIconTheme: IconThemeData(color: palette.mutedInk),
        selectedLabelTextStyle: TextStyle(
          color: palette.heading,
          fontWeight: FontWeight.w700,
          fontSize: 13,
        ),
        unselectedLabelTextStyle: TextStyle(
          color: palette.mutedInk,
          fontWeight: FontWeight.w600,
          fontSize: 13,
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: palette.cardSurface,
        surfaceTintColor: Colors.transparent,
        indicatorColor: palette.isDark
            ? palette.primary.withValues(alpha: 0.28)
            : AppColors.softSky,
        iconTheme: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return IconThemeData(color: palette.accentText);
          }
          return IconThemeData(color: palette.mutedInk);
        }),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return TextStyle(
              color: palette.heading,
              fontWeight: FontWeight.w700,
              fontSize: 12,
            );
          }
          return TextStyle(
            color: palette.mutedInk,
            fontWeight: FontWeight.w600,
            fontSize: 12,
          );
        }),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor:
              palette.isDark ? const Color(0xFF05855C) : AppColors.deepBlue,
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
          foregroundColor: palette.accentText,
          side: BorderSide(
            color: palette.isDark
                ? palette.skyAccent.withValues(alpha: 0.72)
                : palette.primary,
            width: 1.4,
          ),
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
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: palette.accentText,
          textStyle: const TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          backgroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.selected)) {
              return palette.chipSelectedBg;
            }
            return palette.isDark
                ? palette.elevatedSurface
                : palette.cardSurface;
          }),
          foregroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.selected)) {
              return chipSelectedFg;
            }
            return palette.heading;
          }),
          side: WidgetStatePropertyAll(BorderSide(color: palette.border)),
        ),
      ),
      cardTheme: CardThemeData(
        color: palette.cardSurface,
        surfaceTintColor: Colors.transparent,
        elevation: palette.isDark ? 3 : 2,
        shadowColor: palette.shadowColor.withValues(
          alpha: palette.isDark ? 0.35 : 0.10,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: palette.border, width: 1),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor:
            palette.isDark ? palette.elevatedSurface : palette.cardSurface,
        selectedColor: palette.chipSelectedBg,
        checkmarkColor: chipSelectedFg,
        iconTheme: IconThemeData(color: palette.accentText, size: 16),
        labelStyle: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: WidgetStateColor.resolveWith((states) {
            if (states.contains(WidgetState.selected)) {
              return chipSelectedFg;
            }
            if (states.contains(WidgetState.disabled)) {
              return palette.mutedInk.withValues(alpha: 0.65);
            }
            return palette.heading;
          }),
        ),
        secondaryLabelStyle: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: chipSelectedFg,
        ),
        side: BorderSide(color: palette.border),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(999),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: palette.isDark ? palette.elevatedSurface : palette.pageBg,
        hintStyle: TextStyle(color: palette.mutedInk, fontSize: 14),
        labelStyle: TextStyle(color: palette.mutedInk, fontSize: 14),
        floatingLabelStyle: TextStyle(
          color: palette.accentText,
          fontSize: 13,
          fontWeight: FontWeight.w600,
        ),
        errorStyle: TextStyle(
          color: palette.errorColor,
          fontWeight: FontWeight.w600,
        ),
        prefixIconColor: palette.mutedInk,
        suffixIconColor: palette.mutedInk,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 12,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(999),
          borderSide: BorderSide(color: palette.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(999),
          borderSide: BorderSide(color: palette.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(999),
          borderSide: BorderSide(color: palette.accentText, width: 1.6),
        ),
      ),
      listTileTheme: ListTileThemeData(
        textColor: palette.ink,
        subtitleTextStyle: TextStyle(color: palette.mutedInk, fontSize: 13),
        iconColor: palette.heading,
      ),
    );
  }
}
