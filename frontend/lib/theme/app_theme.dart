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

  // Harita kategorileri için uyumlu renk paleti
  static const Color cobalt = Color(0xFF1D4ED8);
  static const Color oceanTeal = Color(0xFF0284C7);
  static const Color coastalTeal = Color(0xFF0D9488);
  static const Color indigo = Color(0xFF3B5BDB);
  static const Color heritageViolet = Color(0xFF6D28D9);
  static const Color stoneSlate = Color(0xFF475569);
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

  static const AppPalette light = AppPalette(
    isDark: false,
    scaffoldBg: AppColors.white,
    pageBg: AppColors.iceSurface,
    cardSurface: AppColors.cardSurface,
    elevatedSurface: AppColors.softSky,
    heading: AppColors.navy,
    ink: AppColors.ink,
    mutedInk: AppColors.mutedInk,
    border: AppColors.border,
    accentText: AppColors.deepBlue,
    primary: AppColors.primaryBlue,
    skyAccent: AppColors.skyBlue,
    chipSelectedBg: AppColors.navy,
    navBarBg: AppColors.navy,
    navBarBorder: AppColors.deepSea,
    heroGradientStart: AppColors.navy,
    heroGradientEnd: AppColors.deepBlue,
    menuBgTop: AppColors.white,
    menuBgMid: AppColors.iceSurface,
    menuBgBottom: AppColors.softSky,
    mapPlaceholderBg: Color(0xFFDCE6EE),
    shadowColor: AppColors.deepBlue,
    errorColor: AppColors.errorRed,
    successColor: Color(0xFF15803D),
  );

  static const AppPalette dark = AppPalette(
    isDark: true,
    scaffoldBg: Color(0xFF03152E), // Derin Ege gece laciverti (#041E42 ailesi)
    pageBg: Color(0xFF041A38),
    cardSurface: Color(0xFF06254E), // Marka laciverti kart yüzeyi (#042B59 uyumlu)
    elevatedSurface: Color(0xFF0B356B), // Yükseltilmiş kraliyet laciverti
    heading: AppColors.white, // Logodaki net beyaz başlık
    ink: AppColors.softSky, // #EAF4FF ferah açık mavi-beyaz gövde metni
    mutedInk: Color(0xFF9AC5F4), // Marka mavisi tonlu ikincil metin
    border: Color(0xFF154784), // Belirgin okyanus mavisi çerçeve
    accentText: AppColors.skyBlue, // #13B9FD marka gök mavisi vurgu
    primary: AppColors.primaryBlue, // #027DFD birebir ana marka mavisi
    skyAccent: AppColors.skyBlue, // #13B9FD birebir gök mavisi
    chipSelectedBg: AppColors.primaryBlue,
    navBarBg: AppColors.deepSea, // #041E42 üst/alt marka laciverti
    navBarBorder: Color(0xFF113E75),
    heroGradientStart: AppColors.navy, // #042B59 imza hero başlangıcı
    heroGradientEnd: AppColors.deepBlue, // #0553B1 imza hero bitişi
    menuBgTop: Color(0xFF03152E),
    menuBgMid: AppColors.deepSea, // #041E42
    menuBgBottom: Color(0xFF062958), // Alt kısımda yumuşak marka laciverti parıltısı
    mapPlaceholderBg: Color(0xFF041A36),
    shadowColor: Color(0xFF020B1A),
    errorColor: Color(0xFFFF6B63),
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
    final colorScheme = ColorScheme.fromSeed(
      seedColor: palette.primary,
      brightness: brightness,
      primary: palette.primary,
      secondary: palette.accentText,
      tertiary: palette.skyAccent,
      surface: palette.cardSurface,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: palette.scaffoldBg,
      extensions: [palette],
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
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: palette.cardSurface,
        surfaceTintColor: Colors.transparent,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: palette.primary,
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
          side: BorderSide(color: palette.primary, width: 1.4),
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
        backgroundColor: palette.cardSurface,
        selectedColor: palette.primary,
        labelStyle: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: palette.ink,
        ),
        secondaryLabelStyle: const TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: AppColors.white,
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
          borderSide: BorderSide(color: palette.primary, width: 1.6),
        ),
      ),
      listTileTheme: ListTileThemeData(
        textColor: palette.ink,
        iconColor: palette.heading,
      ),
    );
  }
}
