import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart' show LatLng;

import '../models/historical_place.dart';
import '../services/auth_controller.dart';
import '../services/local_places_storage.dart';
import '../services/location_service.dart';
import '../services/places_api_service.dart';
import '../services/theme_controller.dart';
import '../theme/app_theme.dart';
import '../widgets/account_action_button.dart';
import '../widgets/home_stats_and_showcase.dart';
import '../widgets/nearby_places_dialog.dart';
import '../widgets/place_symbol.dart';
import '../widgets/vector_icons.dart';
import 'ar/ar_test_menu_screen.dart';
import 'map_home_screen.dart';

/// Uygulama açıldığında kullanıcıyı ilk karşılayan, flutter.dev esinli
/// mavi-beyaz ve aşağıdan yukarıya animasyonlu Ana Menü ekranı.
class MainMenuScreen extends StatefulWidget {
  const MainMenuScreen({
    super.key,
    this.enableNetworkTiles = true,
    this.apiService,
    this.authController,
    this.locationService,
  });

  final bool enableNetworkTiles;
  final PlacesApiService? apiService;
  final AuthController? authController;
  final LocationService? locationService;

  @override
  State<MainMenuScreen> createState() => _MainMenuScreenState();
}

class _MainMenuScreenState extends State<MainMenuScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _entranceController;
  late final PlacesApiService _apiService;
  late final bool _ownsApiService;
  late final LocationService _locationService;
  final LocalPlacesStorage _localStorage = const LocalPlacesStorage();

  List<HistoricalPlace> _homePlaces = const [];
  bool _isLoadingPlaces = true;
  String? _placesError;

  @override
  void initState() {
    super.initState();
    _ownsApiService = widget.apiService == null;
    _apiService = widget.apiService ?? PlacesApiService();
    _locationService = widget.locationService ?? const LocationService();
    _entranceController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1450),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _entranceController.forward();
      }
    });
    _loadHomePlaces();
  }

  @override
  void dispose() {
    if (_ownsApiService) {
      _apiService.dispose();
    }
    _entranceController.dispose();
    super.dispose();
  }

  Future<void> _loadHomePlaces() async {
    setState(() {
      _isLoadingPlaces = true;
      _placesError = null;
    });

    final customPlaces = await _localStorage.loadCustomPlaces();

    try {
      final serverPlaces = await _apiService.fetchPlaces();
      if (!mounted) return;
      final merged = [...serverPlaces, ...customPlaces]
        ..sort((a, b) => a.stopNumber.compareTo(b.stopNumber));
      setState(() {
        _homePlaces = merged;
        _isLoadingPlaces = false;
      });
    } on PlacesApiException catch (e) {
      if (!mounted) return;
      final sortedCustom = [...customPlaces]
        ..sort((a, b) => a.stopNumber.compareTo(b.stopNumber));
      setState(() {
        _homePlaces = sortedCustom;
        _isLoadingPlaces = false;
        _placesError = e.message;
      });
    } catch (_) {
      if (!mounted) return;
      final sortedCustom = [...customPlaces]
        ..sort((a, b) => a.stopNumber.compareTo(b.stopNumber));
      setState(() {
        _homePlaces = sortedCustom;
        _isLoadingPlaces = false;
        _placesError = 'Tarihî yerler yüklenirken bir hata oluştu.';
      });
    }
  }

  Future<void> _openArTestMenu(BuildContext context) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ArTestMenuScreen(
          places: _homePlaces,
          apiService: _apiService,
          locationService: _locationService,
        ),
      ),
    );
  }

  Future<void> _openMap(
    BuildContext context, {
    bool initialShowRoute = true,
    bool autoSelectFirstStop = false,
    String? initialPlaceId,
    LatLng? userLocation,
  }) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (routeContext) => MapHomeScreen(
          enableNetworkTiles: widget.enableNetworkTiles,
          apiService: widget.apiService,
          authController: widget.authController,
          initialShowRoute: initialShowRoute,
          autoSelectFirstStop: autoSelectFirstStop,
          initialPlaceId: initialPlaceId,
          userLocation: userLocation,
          onBackToMenu: () => Navigator.of(routeContext).pop(),
        ),
      ),
    );
    if (mounted) {
      _loadHomePlaces();
    }
  }

  void _openNearbyPlaces(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => NearbyPlacesDialog(
        places: _homePlaces,
        locationService: _locationService,
        onEnsurePlacesLoaded: () async {
          if (_homePlaces.isEmpty) {
            await _loadHomePlaces();
          }
          return _homePlaces;
        },
        onSelectPlace: (place, userLocation) {
          Navigator.of(dialogContext).pop();
          _openMap(
            context,
            initialShowRoute: true,
            initialPlaceId: place.id,
            userLocation: userLocation,
          );
        },
      ),
    );
  }

  void _openPlacesDirectory(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => _PlacesDirectoryDialog(
        apiService: widget.apiService,
        onSelectPlace: (place) {
          Navigator.of(dialogContext).pop();
          _openMap(
            context,
            initialShowRoute: true,
            initialPlaceId: place.id,
          );
        },
      ),
    );
  }

  void _openAboutDialog(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) {
        final palette = dialogContext.palette;
        return AlertDialog(
          backgroundColor: palette.cardSurface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
            side: BorderSide(color: palette.border),
          ),
          title: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [AppColors.skyBlue, AppColors.primaryBlue],
                  ),
                  borderRadius: BorderRadius.circular(12),
                ),
                alignment: Alignment.center,
                child: const PlaceSymbol(
                  type: PlaceSymbolType.trojanHorse,
                  size: 24,
                  color: Colors.white,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Adım Adım Çanakkale',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: palette.heading,
                      ),
                    ),
                    Text(
                      'TÜBİTAK 2204 • Tarih ve Sosyal Kültür',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: palette.accentText,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Projenin Amacı',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: palette.heading,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Çanakkale\'nin tarihî ve kültürel mirasını kuş bakışı etkileşimli harita '
                  'üzerinde görseller, tarihçe metinleri ve adım adım yürüyüş rotalarıyla '
                  'herkes için erişilebilir ve akılda kalıcı biçimde sunmak.',
                  style: TextStyle(
                    fontSize: 13.5,
                    height: 1.55,
                    color: palette.ink,
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  'Nasıl Kullanılır?',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: palette.heading,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  '• Haritada kuş bakışı (uydu) veya sokak görünümü arasında geçiş yapabilirsiniz.\n'
                  '• Her tarihî yapının kendine özgü sembolüne tıklayarak fotoğraf galerisi ve tarihçesini açabilirsiniz.\n'
                  '• Kategori filtreleri ve "Önceki / Sonraki Durak" butonlarıyla Çanakkale\'yi adım adım gezebilirsiniz.',
                  style: TextStyle(
                    fontSize: 13,
                    height: 1.55,
                    color: palette.mutedInk,
                  ),
                ),
              ],
            ),
          ),
          actions: [
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Kapat'),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final screenWidth = MediaQuery.sizeOf(context).width;
    final isWide = screenWidth >= 760;

    return Scaffold(
      backgroundColor: palette.scaffoldBg,
      body: Stack(
        children: [
          // Ferah flutter.dev tarzı gündüz / karanlık arka plan gradyanı
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  stops: const [0.0, 0.48, 1.0],
                  colors: [
                    palette.menuBgTop,
                    palette.menuBgMid,
                    palette.menuBgBottom,
                  ],
                ),
              ),
            ),
          ),

          // Yumuşak mavi ışıltı daireleri (flutter.dev hero arka plan hissi)
          Positioned(
            top: -120,
            right: -90,
            child: IgnorePointer(
              child: Container(
                width: 360,
                height: 360,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      AppColors.skyBlue.withValues(
                        alpha: palette.isDark ? 0.14 : 0.22,
                      ),
                      AppColors.skyBlue.withValues(alpha: 0.0),
                    ],
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            bottom: -140,
            left: -100,
            child: IgnorePointer(
              child: Container(
                width: 400,
                height: 400,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      AppColors.primaryBlue.withValues(
                        alpha: palette.isDark ? 0.14 : 0.16,
                      ),
                      AppColors.primaryBlue.withValues(alpha: 0.0),
                    ],
                  ),
                ),
              ),
            ),
          ),

          // Ana içerik (üst çubuk tepede sabit, alt içerik kayar)
          Column(
            children: [
              // 1. Sabit üst çubuk — sol üstte "Proje Hakkında", ortada Adım Adım Çanakkale logosu, sağda Hesap
              _TopNavbar(
                isWide: isWide,
                onAboutTap: () => _openAboutDialog(context),
                authController: widget.authController,
              ),

              // 2. Karşılama ve aşağıdan gelen butonlar
              Expanded(
                child: SafeArea(
                  top: false,
                  child: SingleChildScrollView(
                    child: Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: isWide ? 36 : 18,
                        vertical: isWide ? 20 : 16,
                      ),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 960),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            // Hero bölümü (başlık üstte belirir, içindeki butonlar aşağıdan yükselir)
                            _FlutterStyleHero(
                              isWide: isWide,
                              entranceController: _entranceController,
                              onStartExploring: () => _openMap(context),
                              onExploreNearby: () => _openNearbyPlaces(context),
                              onOpenDirectory: () =>
                                  _openPlacesDirectory(context),
                            ),

                            const SizedBox(height: 30),

                            // Alt menü kartları — 3 ana kart aşağıdan yukarıya sırayla yükselir
                            if (isWide)
                              IntrinsicHeight(
                                child: Row(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    Expanded(
                                      child: _SlideUpReveal(
                                        controller: _entranceController,
                                        beginInterval: 0.34,
                                        endInterval: 0.78,
                                        distancePx: 96,
                                        child: _MenuActionCard(
                                          title: 'Haritayı Keşfet',
                                          description:
                                              'Kuş bakışı uydu ve sokak haritası üzerinde Çanakkale\'nin tarihî noktalarını özgürce gez.',
                                          badgeText: 'Harita',
                                          accentColor: AppColors.primaryBlue,
                                          icon: AppVectorIconType.compass,
                                          secondaryIcon: AppVectorIconType.pin,
                                          isPrimary: true,
                                          onTap: () => _openMap(context),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 16),
                                    Expanded(
                                      child: _SlideUpReveal(
                                        controller: _entranceController,
                                        beginInterval: 0.44,
                                        endInterval: 0.88,
                                        distancePx: 96,
                                        child: _MenuActionCard(
                                          title: 'Adım Adım Rota Başlat',
                                          description:
                                              '1. duraktan başlayarak sırayla tüm tarihî noktaları rehberli rota çizgisiyle takip et.',
                                          badgeText: 'Rota',
                                          accentColor: AppColors.deepBlue,
                                          icon: AppVectorIconType.route,
                                          secondaryIcon: AppVectorIconType.flag,
                                          onTap: () => _openMap(
                                            context,
                                            initialShowRoute: true,
                                            autoSelectFirstStop: true,
                                          ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 16),
                                    Expanded(
                                      child: _SlideUpReveal(
                                        controller: _entranceController,
                                        beginInterval: 0.54,
                                        endInterval: 0.98,
                                        distancePx: 96,
                                        child: _MenuActionCard(
                                          title: 'Tarihî Duraklar',
                                          description:
                                              'Camiler, kaleler, anıtlar ve çarşıları liste halinde incele; seçtiğin noktaya haritada git.',
                                          badgeText: 'Rehber',
                                          accentColor: AppColors.oceanTeal,
                                          icon: AppVectorIconType.monument,
                                          secondaryIcon:
                                              AppVectorIconType.gallery,
                                          onTap: () =>
                                              _openPlacesDirectory(context),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              )
                            else
                              Column(
                                children: [
                                  _SlideUpReveal(
                                    controller: _entranceController,
                                    beginInterval: 0.34,
                                    endInterval: 0.76,
                                    distancePx: 88,
                                    child: _MenuActionCard(
                                      title: 'Haritayı Keşfet',
                                      description:
                                          'Kuş bakışı uydu ve sokak haritası üzerinde Çanakkale\'nin tarihî noktalarını özgürce gez.',
                                      badgeText: 'Harita',
                                      accentColor: AppColors.primaryBlue,
                                      icon: AppVectorIconType.compass,
                                      secondaryIcon: AppVectorIconType.pin,
                                      isPrimary: true,
                                      onTap: () => _openMap(context),
                                    ),
                                  ),
                                  const SizedBox(height: 12),
                                  _SlideUpReveal(
                                    controller: _entranceController,
                                    beginInterval: 0.44,
                                    endInterval: 0.88,
                                    distancePx: 88,
                                    child: _MenuActionCard(
                                      title: 'Adım Adım Rota Başlat',
                                      description:
                                          '1. duraktan başlayarak sırayla tüm tarihî noktaları rehberli rota çizgisiyle takip et.',
                                      badgeText: 'Rota',
                                      accentColor: AppColors.deepBlue,
                                      icon: AppVectorIconType.route,
                                      secondaryIcon: AppVectorIconType.flag,
                                      onTap: () => _openMap(
                                        context,
                                        initialShowRoute: true,
                                        autoSelectFirstStop: true,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 12),
                                  _SlideUpReveal(
                                    controller: _entranceController,
                                    beginInterval: 0.54,
                                    endInterval: 0.98,
                                    distancePx: 88,
                                    child: _MenuActionCard(
                                      title: 'Tarihî Duraklar',
                                      description:
                                          'Camiler, kaleler, anıtlar ve çarşıları liste halinde incele; seçtiğin noktaya haritada git.',
                                      badgeText: 'Rehber',
                                      accentColor: AppColors.oceanTeal,
                                      icon: AppVectorIconType.monument,
                                      secondaryIcon: AppVectorIconType.gallery,
                                      onTap: () =>
                                          _openPlacesDirectory(context),
                                    ),
                                  ),
                                ],
                              ),

                            const SizedBox(height: 16),

                            // 2b. AR Kamera & Deneme Menüsü kartı
                            _SlideUpReveal(
                              controller: _entranceController,
                              beginInterval: 0.56,
                              endInterval: 0.98,
                              distancePx: 72,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 20,
                                  vertical: 16,
                                ),
                                decoration: BoxDecoration(
                                  gradient: const LinearGradient(
                                    colors: [
                                      AppColors.navy,
                                      AppColors.deepBlue,
                                    ],
                                    begin: Alignment.centerLeft,
                                    end: Alignment.centerRight,
                                  ),
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(
                                    color: AppColors.softSky
                                        .withValues(alpha: 0.35),
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    Container(
                                      width: 44,
                                      height: 44,
                                      decoration: BoxDecoration(
                                        color: AppColors.primaryBlue
                                            .withValues(alpha: 0.35),
                                        borderRadius:
                                            BorderRadius.circular(14),
                                      ),
                                      child: const Icon(
                                        Icons.view_in_ar_rounded,
                                        color: AppColors.white,
                                        size: 24,
                                      ),
                                    ),
                                    const SizedBox(width: 14),
                                    const Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Text(
                                            'AR Canlı Tanıtım & Deneme Menüsü',
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              color: AppColors.white,
                                              fontSize: 15.5,
                                              fontWeight: FontWeight.w800,
                                            ),
                                          ),
                                          SizedBox(height: 2),
                                          Text(
                                            'Yön oku, konuma sabitlenen bilgi kartı ve Zaman Penceresi ile canlı AR deneyimini test et.',
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              color: AppColors.softSky,
                                              fontSize: 12.5,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    FilledButton.icon(
                                      key: const ValueKey(
                                        'main_menu_open_ar_button',
                                      ),
                                      onPressed: () => _openArTestMenu(context),
                                      style: FilledButton.styleFrom(
                                        backgroundColor: AppColors.skyBlue,
                                        foregroundColor: AppColors.deepSea,
                                      ),
                                      icon: const Icon(
                                        Icons.camera_alt_rounded,
                                        size: 18,
                                      ),
                                      label: const Text(
                                        'AR Deneme Menüsü',
                                        style: TextStyle(
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),

                            const SizedBox(height: 28),

                            // 3. Editöryal 4 sütunlu istatistik şeridi
                            _SlideUpReveal(
                              controller: _entranceController,
                              beginInterval: 0.60,
                              endInterval: 1.0,
                              distancePx: 64,
                              child: HomeStatsStrip(
                                places: _homePlaces,
                                isLoading: _isLoadingPlaces,
                              ),
                            ),

                            const SizedBox(height: 34),

                            // 4. Anasayfada Çanakkale'nin Tarihî Yerleri vitrini
                            _SlideUpReveal(
                              controller: _entranceController,
                              beginInterval: 0.68,
                              endInterval: 1.0,
                              distancePx: 64,
                              child: HomePlacesShowcase(
                                places: _homePlaces,
                                isLoading: _isLoadingPlaces,
                                errorMessage: _placesError,
                                onRetry: _loadHomePlaces,
                                onSelectPlace: (place) => _openMap(
                                  context,
                                  initialShowRoute: true,
                                  initialPlaceId: place.id,
                                ),
                                onOpenAllOnMap: () => _openMap(context),
                              ),
                            ),
                            const SizedBox(height: 18),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Elemanların sayfa yüklendikten sonra belirgin ve akıcı bir şekilde
/// aşağıdan yukarıya (piksel tabanlı) yükselerek gelmesini sağlar.
class _SlideUpReveal extends StatelessWidget {
  const _SlideUpReveal({
    required this.controller,
    required this.beginInterval,
    required this.endInterval,
    required this.child,
    this.distancePx = 84,
  });

  final AnimationController controller;
  final double beginInterval;
  final double endInterval;
  final double distancePx;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final curved = CurvedAnimation(
      parent: controller,
      curve: Interval(beginInterval, endInterval, curve: Curves.easeOutQuart),
    );

    return AnimatedBuilder(
      animation: curved,
      child: child,
      builder: (context, child) {
        final t = curved.value;
        return Opacity(
          opacity: t.clamp(0.0, 1.0),
          child: Transform.translate(
            offset: Offset(0, distancePx * (1.0 - t)),
            child: child,
          ),
        );
      },
    );
  }
}

class _TopNavbar extends StatelessWidget {
  const _TopNavbar({
    required this.isWide,
    required this.onAboutTap,
    this.authController,
  });

  final bool isWide;
  final VoidCallback onAboutTap;
  final AuthController? authController;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final themeController = ThemeScope.maybeOf(context);
    final graphicHeight = isWide ? 70.0 : 50.0;
    final screenWidth = MediaQuery.sizeOf(context).width;
    final showExpandedAuth = screenWidth >= 960;

    final aboutButton = Material(
      color: Colors.white.withValues(alpha: 0.08),
      borderRadius: BorderRadius.circular(999),
      child: InkWell(
        borderRadius: BorderRadius.circular(999),
        hoverColor: Colors.white.withValues(alpha: 0.12),
        onTap: onAboutTap,
        child: Container(
          padding: EdgeInsets.symmetric(
            horizontal: isWide ? 12 : 10,
            vertical: isWide ? 7 : 6,
          ),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.18),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.info_outline_rounded,
                size: isWide ? 16 : 15,
                color: AppColors.skyBlue,
              ),
              const SizedBox(width: 6),
              Text(
                'Proje Hakkında',
                style: TextStyle(
                  fontSize: isWide ? 12.5 : 11.5,
                  fontWeight: FontWeight.w700,
                  color: AppColors.softSky,
                ),
              ),
            ],
          ),
        ),
      ),
    );

    final themeToggleButton = themeController == null
        ? null
        : Tooltip(
            message: palette.isDark
                ? 'Gündüz Moduna Geç'
                : 'Karanlık Moda Geç',
            child: Material(
              color: Colors.white.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(999),
              child: InkWell(
                key: const ValueKey('desktop_theme_toggle'),
                borderRadius: BorderRadius.circular(999),
                hoverColor: Colors.white.withValues(alpha: 0.14),
                onTap: themeController.toggleTheme,
                child: Container(
                  padding: EdgeInsets.symmetric(
                    horizontal: isWide ? 11 : 9,
                    vertical: isWide ? 7 : 6,
                  ),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.18),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        palette.isDark
                            ? Icons.light_mode_rounded
                            : Icons.dark_mode_rounded,
                        size: isWide ? 16 : 15,
                        color: palette.isDark
                            ? const Color(0xFFFFCA28)
                            : AppColors.skyBlue,
                      ),
                      if (showExpandedAuth) ...[
                        const SizedBox(width: 5),
                        Text(
                          palette.isDark ? 'Gündüz' : 'Karanlık',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: AppColors.softSky,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          );

    final centeredBrand = Semantics(
      label: 'Adım Adım Çanakkale',
      child: Image.asset(
        'assets/images/adim_adim_canakkale_logo_dark.png',
        height: graphicHeight,
        fit: BoxFit.contain,
        filterQuality: FilterQuality.high,
        errorBuilder: (context, error, stackTrace) {
          return const Text(
            'Adım Adım Çanakkale',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w900,
              color: AppColors.white,
            ),
          );
        },
      ),
    );

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: palette.navBarBg,
        border: Border(
          bottom: BorderSide(color: palette.navBarBorder, width: 1),
        ),
      ),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: isWide ? 28 : 14,
            vertical: isWide ? 12 : 10,
          ),
          child: isWide
              ? Stack(
                  alignment: Alignment.center,
                  children: [
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          aboutButton,
                          if (themeToggleButton != null) ...[
                            const SizedBox(width: 8),
                            themeToggleButton,
                          ],
                        ],
                      ),
                    ),
                    centeredBrand,
                    if (authController != null)
                      Align(
                        alignment: Alignment.centerRight,
                        child: AccountActionButton(
                          authController: authController!,
                          compact: !showExpandedAuth,
                          onDarkSurface: true,
                        ),
                      ),
                  ],
                )
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        aboutButton,
                        if (themeToggleButton != null) ...[
                          const SizedBox(width: 8),
                          themeToggleButton,
                        ],
                        const Spacer(),
                        if (authController != null)
                          AccountActionButton(
                            authController: authController!,
                            compact: true,
                            onDarkSurface: true,
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Center(child: centeredBrand),
                  ],
                ),
        ),
      ),
    );
  }
}

class _FlutterStyleHero extends StatefulWidget {
  const _FlutterStyleHero({
    required this.isWide,
    required this.entranceController,
    required this.onStartExploring,
    required this.onExploreNearby,
    required this.onOpenDirectory,
  });

  final bool isWide;
  final AnimationController entranceController;
  final VoidCallback onStartExploring;
  final VoidCallback onExploreNearby;
  final VoidCallback onOpenDirectory;

  @override
  State<_FlutterStyleHero> createState() => _FlutterStyleHeroState();
}

class _FlutterStyleHeroState extends State<_FlutterStyleHero>
    with SingleTickerProviderStateMixin {
  late final AnimationController _hoverController;
  late final Animation<double> _hoverCurve;

  @override
  void initState() {
    super.initState();
    _hoverController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 780),
      reverseDuration: const Duration(milliseconds: 520),
    );
    _hoverCurve = CurvedAnimation(
      parent: _hoverController,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    );
  }

  @override
  void dispose() {
    _hoverController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final isWide = widget.isWide;

    return MouseRegion(
      onEnter: (_) => _hoverController.forward(),
      onExit: (_) => _hoverController.reverse(),
      child: AnimatedBuilder(
        animation: _hoverCurve,
        builder: (context, child) {
          final t = _hoverCurve.value;
          return Stack(
            clipBehavior: Clip.none,
            children: [
              // Ana kart (dış halesi ve kenarlığı yavaşça canlanır)
              Container(
                width: double.infinity,
                decoration: BoxDecoration(
                  color: palette.cardSurface,
                  borderRadius: BorderRadius.circular(28),
                  border: Border.all(
                    color: Color.lerp(
                          palette.border,
                          palette.primary.withValues(alpha: 0.72),
                          t,
                        ) ??
                        palette.border,
                    width: 1.2 + (0.6 * t),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Color.lerp(
                            palette.shadowColor.withValues(
                              alpha: palette.isDark ? 0.36 : 0.08,
                            ),
                            palette.primary.withValues(alpha: 0.24),
                            t,
                          ) ??
                          palette.shadowColor.withValues(alpha: 0.08),
                      blurRadius: 24 + (14 * t),
                      spreadRadius: 1.5 * t,
                      offset: const Offset(0, 10),
                    ),
                    if (t > 0.01)
                      BoxShadow(
                        color: AppColors.skyBlue.withValues(alpha: 0.24 * t),
                        blurRadius: 20 * t,
                        spreadRadius: 0.8 * t,
                        offset: Offset.zero,
                      ),
                  ],
                ),
                clipBehavior: Clip.antiAlias,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    // 4 köşeden içeriğe doğru yavaşça yayılan yumuşak mavi iç parıltı
                    if (t > 0.005)
                      Positioned.fill(
                        child: IgnorePointer(
                          child: CustomPaint(
                            painter: _InwardCornerWashPainter(
                              progress: t,
                              skyColor: AppColors.skyBlue,
                              primaryColor: AppColors.primaryBlue,
                            ),
                          ),
                        ),
                      ),
                    SizedBox(
                      width: double.infinity,
                      child: Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: isWide ? 36 : 22,
                          vertical: isWide ? 34 : 24,
                        ),
                        child: child,
                      ),
                    ),
                  ],
                ),
              ),

              // Dış köşelerden kenarlara doğru yavaşça uzanan parlak mavi hatlar
              if (t > 0.005)
                Positioned.fill(
                  child: IgnorePointer(
                    child: CustomPaint(
                      painter: _CornerGlowPainter(
                        progress: t,
                        radius: 28,
                        glowColor: AppColors.skyBlue,
                        accentColor: AppColors.primaryBlue,
                      ),
                    ),
                  ),
                ),
            ],
          );
        },
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
                // Üst küçük büyük-harfli editöryal etiket
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: palette.elevatedSurface,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: palette.primary.withValues(alpha: 0.28),
                    ),
                  ),
                  child: Text(
                    'TÜBİTAK 2204 · TARİH VE SOSYAL KÜLTÜR PROJESİ',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: palette.accentText,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.5,
                    ),
                  ),
                ),
                const SizedBox(height: 18),

                // Playfair Display serif + italik vurgulu editöryal slogan
                Text.rich(
                  TextSpan(
                    style: TextStyle(
                      fontFamily: 'PlayfairDisplay',
                      color: palette.heading,
                      fontSize: isWide ? 46 : 31,
                      fontWeight: FontWeight.w500,
                      height: 1.15,
                      letterSpacing: -0.4,
                    ),
                    children: [
                      const TextSpan(text: 'Adım Adım Çanakkale,\n'),
                      const TextSpan(text: 'Tarihimizi '),
                      TextSpan(
                        text: 'Adım Adım',
                        style: TextStyle(
                          fontFamily: 'PlayfairDisplay',
                          fontStyle: FontStyle.italic,
                          fontWeight: FontWeight.w500,
                          color: palette.isDark
                              ? palette.skyAccent
                              : AppColors.primaryBlue,
                          fontSize: isWide ? 47 : 32,
                        ),
                      ),
                      const TextSpan(text: ' öğrenmeye'),
                    ],
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 660),
                  child: Text(
                    'Çanakkale\'nin kadim mirası Truva Atı, Saat Kulesi, Yalı Camii, '
                    'Aynalı Çarşı ve Çimenlik Kalesi\'ni; özgün görseller, tarihçe '
                    'metinleri ve etkileşimli harita ile adım adım geleceğe taşıyoruz.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: palette.mutedInk,
                      fontSize: isWide ? 15.5 : 13.5,
                      height: 1.65,
                    ),
                  ),
                ),
                const SizedBox(height: 20),

                // Sembol şeridi
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  alignment: WrapAlignment.center,
                  children: PlaceSymbolType.values.map((symbol) {
                    return Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: palette.elevatedSurface,
                        shape: BoxShape.circle,
                        border: Border.all(color: palette.border),
                      ),
                      alignment: Alignment.center,
                      child: PlaceSymbol(
                        type: symbol,
                        size: 20,
                        color: palette.isDark
                            ? palette.skyAccent
                            : AppColors.primaryBlue,
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 24),

                // Aşağıdan yukarıya kayarak gelen ana flutter.dev tarzı pill butonlar
                Wrap(
                  spacing: 12,
                  runSpacing: 10,
                  alignment: WrapAlignment.center,
                  children: [
                    _SlideUpReveal(
                      controller: widget.entranceController,
                      beginInterval: 0.14,
                      endInterval: 0.56,
                      distancePx: 82,
                      child: FilledButton.icon(
                        onPressed: widget.onStartExploring,
                        style: FilledButton.styleFrom(
                          backgroundColor: palette.primary,
                          foregroundColor: AppColors.white,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 26,
                            vertical: 16,
                          ),
                          textStyle: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        icon: const Icon(Icons.map_rounded, size: 20),
                        label: const Text('Haritayı Şimdi Aç'),
                      ),
                    ),
                    _SlideUpReveal(
                      controller: widget.entranceController,
                      beginInterval: 0.18,
                      endInterval: 0.60,
                      distancePx: 82,
                      child: FilledButton.icon(
                        key: const ValueKey('menu_explore_nearby_button'),
                        onPressed: widget.onExploreNearby,
                        style: FilledButton.styleFrom(
                          backgroundColor: palette.isDark
                              ? palette.elevatedSurface
                              : AppColors.navy,
                          foregroundColor: AppColors.white,
                          side: palette.isDark
                              ? BorderSide(color: palette.border)
                              : null,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 24,
                            vertical: 16,
                          ),
                          textStyle: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        icon: const Icon(Icons.my_location_rounded, size: 19),
                        label: const Text('Çevreyi Keşfet'),
                      ),
                    ),
                    _SlideUpReveal(
                      controller: widget.entranceController,
                      beginInterval: 0.24,
                      endInterval: 0.66,
                      distancePx: 82,
                      child: OutlinedButton.icon(
                        onPressed: widget.onOpenDirectory,
                        style: OutlinedButton.styleFrom(
                          foregroundColor: palette.accentText,
                          backgroundColor: palette.cardSurface,
                          side: BorderSide(
                            color: palette.primary,
                            width: 1.5,
                          ),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 24,
                            vertical: 16,
                          ),
                          textStyle: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        icon: const Icon(Icons.location_city_rounded, size: 19),
                        label: const Text('Durakları Listele'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
      ),
    );
  }
}

/// 4 köşeden kartın içine (içeriğe) doğru yavaşça yayılan yumuşak mavi ışık katmanı.
class _InwardCornerWashPainter extends CustomPainter {
  const _InwardCornerWashPainter({
    required this.progress,
    required this.skyColor,
    required this.primaryColor,
  });

  final double progress;
  final Color skyColor;
  final Color primaryColor;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    // Işık yarıçapı 0 -> köşeden içeriğe doğru yavaşça genişler
    final maxRadius = (math.min(w, h) * 0.62).clamp(110.0, 230.0);
    final currentRadius = 26.0 + (maxRadius - 26.0) * progress;

    final cornerCenters = [
      const Offset(0, 0),
      Offset(w, 0),
      Offset(w, h),
      Offset(0, h),
    ];

    for (final center in cornerCenters) {
      final rect = Rect.fromCircle(center: center, radius: currentRadius);
      final paint = Paint()
        ..shader = RadialGradient(
          colors: [
            primaryColor.withValues(alpha: 0.20 * progress),
            skyColor.withValues(alpha: 0.13 * progress),
            skyColor.withValues(alpha: 0.0),
          ],
          stops: const [0.0, 0.48, 1.0],
        ).createShader(rect);
      canvas.drawCircle(center, currentRadius, paint);
    }

    // Dış kenardan içe doğru çok ince parlayan iç çerçeve yansıması
    final innerRim = Paint()
      ..color = skyColor.withValues(alpha: 0.26 * progress)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 6.0 * progress
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, 8.0 * progress + 1.0)
      ..isAntiAlias = true;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(2, 2, w - 4, h - 4),
        const Radius.circular(26),
      ),
      innerRim,
    );
  }

  @override
  bool shouldRepaint(covariant _InwardCornerWashPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.skyColor != skyColor ||
      oldDelegate.primaryColor != primaryColor;
}

/// Kutunun 4 yuvarlatılmış köşesinden kenarlara doğru yavaşça uzanan parlak ışık çizgileri.
class _CornerGlowPainter extends CustomPainter {
  const _CornerGlowPainter({
    required this.progress,
    required this.radius,
    required this.glowColor,
    required this.accentColor,
  });

  final double progress;
  final double radius;
  final Color glowColor;
  final Color accentColor;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    // Köşe kolları 0px -> 44px yavaşça uzar
    final arm = 44.0 * progress;

    final outerBlur = Paint()
      ..color = glowColor.withValues(alpha: 0.80 * progress)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4.0 + (4.5 * progress)
      ..strokeCap = StrokeCap.round
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, 4.0 + (7.0 * progress))
      ..isAntiAlias = true;

    final crispCore = Paint()
      ..color = accentColor.withValues(alpha: 0.92 * progress)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round
      ..isAntiAlias = true;

    final corners = <Path>[
      // Sol üst köşe
      Path()
        ..moveTo(0, radius + arm)
        ..lineTo(0, radius)
        ..arcToPoint(
          Offset(radius, 0),
          radius: Radius.circular(radius),
        )
        ..lineTo(radius + arm, 0),
      // Sağ üst köşe
      Path()
        ..moveTo(w - radius - arm, 0)
        ..lineTo(w - radius, 0)
        ..arcToPoint(
          Offset(w, radius),
          radius: Radius.circular(radius),
        )
        ..lineTo(w, radius + arm),
      // Sağ alt köşe
      Path()
        ..moveTo(w, h - radius - arm)
        ..lineTo(w, h - radius)
        ..arcToPoint(
          Offset(w - radius, h),
          radius: Radius.circular(radius),
        )
        ..lineTo(w - radius - arm, h),
      // Sol alt köşe
      Path()
        ..moveTo(radius + arm, h)
        ..lineTo(radius, h)
        ..arcToPoint(
          Offset(0, h - radius),
          radius: Radius.circular(radius),
        )
        ..lineTo(0, h - radius - arm),
    ];

    for (final path in corners) {
      canvas.drawPath(path, outerBlur);
      canvas.drawPath(path, crispCore);
    }
  }

  @override
  bool shouldRepaint(covariant _CornerGlowPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.radius != radius ||
      oldDelegate.glowColor != glowColor ||
      oldDelegate.accentColor != accentColor;
}

class _MenuActionCard extends StatefulWidget {
  const _MenuActionCard({
    required this.title,
    required this.description,
    required this.badgeText,
    required this.accentColor,
    required this.icon,
    required this.secondaryIcon,
    required this.onTap,
    this.isPrimary = false,
  });

  final String title;
  final String description;
  final String badgeText;
  final Color accentColor;
  final AppVectorIconType icon;
  final AppVectorIconType secondaryIcon;
  final VoidCallback onTap;
  final bool isPrimary;

  @override
  State<_MenuActionCard> createState() => _MenuActionCardState();
}

class _MenuActionCardState extends State<_MenuActionCard> {
  bool _isHovered = false;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final readableAccent = palette.readableAccent(widget.accentColor);
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOutCubic,
        transform: Matrix4.translationValues(0, _isHovered ? -4.0 : 0.0, 0),
        decoration: BoxDecoration(
          color: palette.cardSurface,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(
            color: _isHovered || widget.isPrimary
                ? readableAccent.withValues(
                    alpha: _isHovered ? 0.9 : 0.45,
                  )
                : palette.border,
            width: _isHovered || widget.isPrimary ? 1.6 : 1.1,
          ),
          boxShadow: [
            BoxShadow(
              color: palette.shadowColor.withValues(
                alpha: _isHovered
                    ? (palette.isDark ? 0.42 : 0.16)
                    : (palette.isDark ? 0.28 : 0.07),
              ),
              blurRadius: _isHovered ? 24 : 12,
              offset: Offset(0, _isHovered ? 10 : 4),
            ),
          ],
        ),
        child: Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(22),
          child: InkWell(
            borderRadius: BorderRadius.circular(22),
            onTap: widget.onTap,
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      // Katmanlı, parlak halo efektli vektör ikon rozeti
                      Stack(
                        clipBehavior: Clip.none,
                        children: [
                          AnimatedContainer(
                            duration: const Duration(milliseconds: 200),
                            width: 54,
                            height: 54,
                            padding: const EdgeInsets.all(4),
                            decoration: BoxDecoration(
                              color: widget.accentColor.withValues(
                                alpha: _isHovered ? 0.22 : 0.14,
                              ),
                              borderRadius: BorderRadius.circular(18),
                            ),
                            child: Container(
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                  colors: [
                                    Color.lerp(
                                          widget.accentColor,
                                          AppColors.skyBlue,
                                          0.42,
                                        ) ??
                                        widget.accentColor,
                                    widget.accentColor,
                                  ],
                                ),
                                borderRadius: BorderRadius.circular(14),
                                boxShadow: [
                                  BoxShadow(
                                    color: widget.accentColor.withValues(
                                      alpha: _isHovered ? 0.42 : 0.24,
                                    ),
                                    blurRadius: _isHovered ? 12 : 7,
                                    offset: const Offset(0, 4),
                                  ),
                                ],
                              ),
                              alignment: Alignment.center,
                              child: AppVectorIcon(
                                type: widget.icon,
                                size: 25,
                                color: Colors.white,
                              ),
                            ),
                          ),
                          Positioned(
                            right: -4,
                            bottom: -4,
                            child: Container(
                              width: 22,
                              height: 22,
                              decoration: BoxDecoration(
                                color: palette.cardSurface,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: readableAccent.withValues(
                                    alpha: 0.35,
                                  ),
                                  width: 1.2,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withValues(
                                      alpha: 0.14,
                                    ),
                                    blurRadius: 4,
                                    offset: const Offset(0, 1),
                                  ),
                                ],
                              ),
                              alignment: Alignment.center,
                              child: AppVectorIcon(
                                type: widget.secondaryIcon,
                                size: 12.5,
                                color: readableAccent,
                              ),
                            ),
                          ),
                        ],
                      ),
                        const Spacer(),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 11,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: palette.elevatedSurface,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            widget.badgeText,
                            style: TextStyle(
                              color: readableAccent,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Text(
                      widget.title,
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: palette.heading,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      widget.description,
                      style: TextStyle(
                        fontSize: 13.5,
                        height: 1.5,
                        color: palette.mutedInk,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: _isHovered
                            ? widget.accentColor
                            : palette.elevatedSurface,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'İncele',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w800,
                              color: _isHovered
                                  ? AppColors.white
                                  : readableAccent,
                            ),
                          ),
                          const SizedBox(width: 5),
                          Icon(
                            Icons.arrow_forward_rounded,
                            size: 15,
                            color: _isHovered
                                ? AppColors.white
                                : readableAccent,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
    );
  }
}

/// Menüden "Tarihî Duraklar" seçildiğinde sunucudaki durakları listeleyen pencere.
class _PlacesDirectoryDialog extends StatefulWidget {
  const _PlacesDirectoryDialog({
    required this.apiService,
    required this.onSelectPlace,
  });

  final PlacesApiService? apiService;
  final ValueChanged<HistoricalPlace> onSelectPlace;

  @override
  State<_PlacesDirectoryDialog> createState() => _PlacesDirectoryDialogState();
}

class _PlacesDirectoryDialogState extends State<_PlacesDirectoryDialog> {
  late final PlacesApiService _service;
  late final bool _ownsService;

  List<HistoricalPlace> _places = const [];
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _ownsService = widget.apiService == null;
    _service = widget.apiService ?? PlacesApiService();
    _load();
  }

  @override
  void dispose() {
    if (_ownsService) {
      _service.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final result = await _service.fetchPlaces();
      if (!mounted) return;
      setState(() {
        _places = result;
        _isLoading = false;
      });
    } on PlacesApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Durak listesi yüklenirken bir hata oluştu.';
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Dialog(
      backgroundColor: palette.cardSurface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: BorderSide(color: palette.border),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520, maxHeight: 560),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 12, 12),
              child: Row(
                children: [
                  Icon(
                    Icons.location_city_rounded,
                    color: palette.primary,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Tarihî Duraklar',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: palette.heading,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded),
                    tooltip: 'Kapat',
                  ),
                ],
              ),
            ),
            Divider(height: 1, color: palette.border),
            Flexible(
              child: _isLoading
                  ? Padding(
                      padding: const EdgeInsets.all(36),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          CircularProgressIndicator(
                            color: palette.primary,
                          ),
                          const SizedBox(height: 14),
                          Text(
                            'Duraklar sunucudan yükleniyor...',
                            style: TextStyle(color: palette.mutedInk),
                          ),
                        ],
                      ),
                    )
                  : _error != null
                      ? Padding(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.cloud_off_rounded,
                                size: 36,
                                color: palette.errorColor,
                              ),
                              const SizedBox(height: 10),
                              Text(
                                _error!,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 13.5,
                                  color: palette.mutedInk,
                                ),
                              ),
                              const SizedBox(height: 14),
                              FilledButton.icon(
                                onPressed: _load,
                                icon: const Icon(
                                  Icons.refresh_rounded,
                                  size: 18,
                                ),
                                label: const Text('Tekrar Dene'),
                              ),
                            ],
                          ),
                        )
                      : ListView.separated(
                          shrinkWrap: true,
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          itemCount: _places.length,
                          separatorBuilder: (_, _) => Divider(
                            height: 1,
                            indent: 72,
                            color: palette.border,
                          ),
                          itemBuilder: (context, index) {
                            final place = _places[index];
                            return ListTile(
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 18,
                                vertical: 4,
                              ),
                              leading: CircleAvatar(
                                radius: 22,
                                backgroundColor: place.category.color,
                                child: PlaceSymbol(
                                  type: place.symbolType,
                                  size: 22,
                                  color: Colors.white,
                                ),
                              ),
                              title: Text(
                                '${place.stopNumber}. ${place.name}',
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: palette.ink,
                                ),
                              ),
                              subtitle: Text(
                                '${place.category.label} • ${place.yearLabel}',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  color: palette.mutedInk,
                                ),
                              ),
                              trailing: Icon(
                                Icons.chevron_right_rounded,
                                color: palette.primary,
                              ),
                              onTap: () => widget.onSelectPlace(place),
                            );
                          },
                        ),
            ),
          ],
        ),
      ),
    );
  }
}
