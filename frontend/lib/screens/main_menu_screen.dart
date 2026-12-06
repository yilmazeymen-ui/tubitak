import 'dart:async';

import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart' show LatLng;

import '../config/api_config.dart';
import '../models/historical_place.dart';
import '../services/app_router.dart';
import '../services/auth_controller.dart';
import '../services/custom_route_storage.dart';
import '../services/local_places_storage.dart';
import '../services/location_service.dart';
import '../services/places_api_service.dart';
import '../services/theme_controller.dart';
import '../theme/app_theme.dart';
import '../utils/external_link.dart';
import '../widgets/account_action_button.dart';
import '../widgets/custom_route_builder_dialog.dart';
import '../widgets/home_stats_and_showcase.dart';
import '../widgets/nearby_places_dialog.dart';
import '../widgets/place_symbol.dart';
import '../widgets/smooth_scroll_view.dart';
import '../widgets/vector_icons.dart';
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
    this.navigationController,
  });

  final bool enableNetworkTiles;
  final PlacesApiService? apiService;
  final AuthController? authController;
  final LocationService? locationService;
  final AppNavigationController? navigationController;

  @override
  State<MainMenuScreen> createState() => _MainMenuScreenState();
}

class _MainMenuScreenState extends State<MainMenuScreen>
    with SingleTickerProviderStateMixin {
  final ScrollController _scrollController = ScrollController();
  late final AnimationController _entranceController;
  late final PlacesApiService _apiService;
  late final bool _ownsApiService;
  late final LocationService _locationService;
  final LocalPlacesStorage _localStorage = const LocalPlacesStorage();
  final CustomRouteStorage _customRouteStorage = const CustomRouteStorage();

  List<HistoricalPlace> _homePlaces = const [];
  List<String> _savedCustomRouteIds = const [];
  bool _isLoadingPlaces = true;
  String? _placesError;
  bool _wasMapOpen = false;

  @override
  void initState() {
    super.initState();
    _ownsApiService = widget.apiService == null;
    _apiService = widget.apiService ?? PlacesApiService();
    _locationService = widget.locationService ?? const LocationService();
    _wasMapOpen = widget.navigationController?.current.isMap ?? false;
    widget.navigationController?.addListener(_handleNavigationChanged);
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
    _loadSavedCustomRoute();
  }

  Future<void> _loadSavedCustomRoute() async {
    final ids = await _customRouteStorage.loadRoutePlaceIds();
    if (!mounted) return;
    setState(() => _savedCustomRouteIds = ids);
  }

  @override
  void didUpdateWidget(covariant MainMenuScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.navigationController != widget.navigationController) {
      oldWidget.navigationController?.removeListener(_handleNavigationChanged);
      widget.navigationController?.addListener(_handleNavigationChanged);
      _wasMapOpen = widget.navigationController?.current.isMap ?? false;
    }
  }

  void _handleNavigationChanged() {
    final isMapNow = widget.navigationController?.current.isMap ?? false;
    if (_wasMapOpen && !isMapNow && mounted) {
      _loadHomePlaces();
    }
    _wasMapOpen = isMapNow;
  }

  @override
  void dispose() {
    widget.navigationController?.removeListener(_handleNavigationChanged);
    if (_ownsApiService) {
      _apiService.dispose();
    }
    _scrollController.dispose();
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

  Future<void> _openMap(
    BuildContext context, {
    bool initialShowRoute = true,
    bool autoSelectFirstStop = false,
    String? initialPlaceId,
    LatLng? userLocation,
    List<String>? customRoutePlaceIds,
  }) async {
    final nav =
        widget.navigationController ?? AppNavigationScope.readOf(context);
    if (nav != null) {
      nav.openDesktopMap(
        initialShowRoute: initialShowRoute,
        autoSelectFirstStop: autoSelectFirstStop,
        initialPlaceId: initialPlaceId,
        userLocation: userLocation,
        customRoutePlaceIds: customRoutePlaceIds,
      );
      return;
    }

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
          initialCustomRoutePlaceIds: customRoutePlaceIds,
          onBackToMenu: () => Navigator.of(routeContext).pop(),
        ),
      ),
    );
    if (mounted) {
      _loadHomePlaces();
    }
  }

  Future<void> _openCustomRouteBuilder(BuildContext context) async {
    if (_homePlaces.isEmpty) {
      await _loadHomePlaces();
      if (!context.mounted) return;
    }
    if (_homePlaces.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Rota oluşturmak için duraklar henüz yüklenmedi.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    final selectedIds = await showDialog<List<String>>(
      context: context,
      builder: (_) => CustomRouteBuilderDialog(
        places: _homePlaces,
        initialSelectedIds: _savedCustomRouteIds,
        allowNetworkPhotos: widget.enableNetworkTiles,
      ),
    );

    if (!context.mounted || selectedIds == null || selectedIds.isEmpty) return;

    await _customRouteStorage.saveRoutePlaceIds(selectedIds);
    if (!mounted) return;
    setState(() => _savedCustomRouteIds = selectedIds);
    if (!context.mounted) return;

    await _openMap(
      context,
      initialShowRoute: true,
      autoSelectFirstStop: true,
      customRoutePlaceIds: selectedIds,
    );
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
              SizedBox(
                width: 42,
                height: 42,
                child: Image.asset(
                  'assets/images/app_icon.png',
                  fit: BoxFit.contain,
                  color: palette.isDark
                      ? AppColors.skyBlue
                      : AppColors.primaryBlue,
                  filterQuality: FilterQuality.high,
                  errorBuilder: (_, _, _) => Icon(
                    Icons.location_on_rounded,
                    size: 28,
                    color: palette.primary,
                  ),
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
      body: Column(
        children: [
          // 1. Sade sabit üst çubuk
          _TopNavbar(
            isWide: isWide,
            onAboutTap: () => _openAboutDialog(context),
            authController: widget.authController,
          ),

          // 2. Tam genişlik editöryal akış (akıcı tekerlek süzülmesi + GPU katman izolasyonu)
          Expanded(
            child: SafeArea(
              top: false,
              child: SmoothWheelScrollView(
                controller: _scrollController,
                child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // Tam genişlik, ortasında otomatik değişen konum görselli Hero
                        RepaintBoundary(
                          child: _EditorialRotatingHero(
                            isWide: isWide,
                            places: _homePlaces,
                            allowNetworkPhotos: widget.enableNetworkTiles,
                            entranceController: _entranceController,
                            onStartExploring: () => _openMap(context),
                            onExploreNearby: () => _openNearbyPlaces(context),
                            onSelectPlace: (place) => _openMap(
                              context,
                              initialShowRoute: true,
                              initialPlaceId: place.id,
                            ),
                          ),
                        ),

                        // Kutusuz, ince çizgili 3 sütunlu sade gezinme şeridi
                        RepaintBoundary(
                          child: Center(
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 1080),
                              child: Padding(
                                padding: EdgeInsets.symmetric(
                                  horizontal: isWide ? 36 : 20,
                                  vertical: isWide ? 48 : 30,
                                ),
                                child: _SlideUpReveal(
                                  controller: _entranceController,
                                  beginInterval: 0.25,
                                  endInterval: 0.72,
                                  distancePx: 36,
                                  child: _EditorialFeatureStrip(
                                    isWide: isWide,
                                    onOpenMap: () => _openMap(context),
                                    onStartRoute: () => _openMap(
                                      context,
                                      initialShowRoute: true,
                                      autoSelectFirstStop: true,
                                    ),
                                    onOpenDirectory: () =>
                                        _openPlacesDirectory(context),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),

                        // 50/50 görsel + sade metin editöryal bant (artehukuk esinli)
                        ScrollRevealSection(
                          scrollController: _scrollController,
                          child: _EditorialHeritageSplitBand(
                            isWide: isWide,
                            places: _homePlaces,
                            allowNetworkPhotos: widget.enableNetworkTiles,
                            onOpenDirectory: () =>
                                _openPlacesDirectory(context),
                            onSelectPlace: (place) => _openMap(
                              context,
                              initialShowRoute: true,
                              initialPlaceId: place.id,
                            ),
                          ),
                        ),

                        // Kişisel Rota Oluşturucu bandı ("Nereleri Görmek İstiyorsun? Rota Oluştur!")
                        ScrollRevealSection(
                          scrollController: _scrollController,
                          child: _EditorialCustomRouteBand(
                            isWide: isWide,
                            places: _homePlaces,
                            savedRouteIds: _savedCustomRouteIds,
                            onCreateRoute: () =>
                                _openCustomRouteBuilder(context),
                            onOpenSavedRoute: (ids) => _openMap(
                              context,
                              initialShowRoute: true,
                              autoSelectFirstStop: true,
                              customRoutePlaceIds: ids,
                            ),
                          ),
                        ),

                        // Çerçevesiz editöryal tarihî yerler vitrini
                        ScrollRevealSection(
                          scrollController: _scrollController,
                          child: Center(
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 1080),
                              child: Padding(
                                padding: EdgeInsets.fromLTRB(
                                  isWide ? 36 : 20,
                                  isWide ? 56 : 36,
                                  isWide ? 36 : 20,
                                  isWide ? 64 : 44,
                                ),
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
                            ),
                          ),
                        ),

                        // Kurumumuz — Çanakkale Anadolu İmam Hatip Lisesi bölümü
                        ScrollRevealSection(
                          scrollController: _scrollController,
                          child: _EditorialSchoolSection(isWide: isWide),
                        ),

                        // Minimalist alt bilgi şeridi
                        ScrollRevealSection(
                          scrollController: _scrollController,
                          offsetY: 18,
                          child: _EditorialFooter(
                            isWide: isWide,
                            onOpenMap: () => _openMap(context),
                            onOpenDirectory: () =>
                                _openPlacesDirectory(context),
                            onAboutTap: () => _openAboutDialog(context),
                          ),
                        ),
                      ],
                    ),
              ),
            ),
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
        // Animasyon tamamlandığında GPU Opacity saveLayer yükünü tamamen kaldır.
        if (t >= 0.999) return child!;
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
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(4),
        hoverColor: Colors.white.withValues(alpha: 0.08),
        onTap: onAboutTap,
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: isWide ? 10 : 8,
            vertical: isWide ? 8 : 6,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.info_outline_rounded,
                size: isWide ? 15 : 14,
                color: AppColors.skyBlue,
              ),
              const SizedBox(width: 6),
              Text(
                'Proje Hakkında',
                style: TextStyle(
                  fontSize: isWide ? 13 : 12,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.3,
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
              color: Colors.transparent,
              child: InkWell(
                key: const ValueKey('desktop_theme_toggle'),
                borderRadius: BorderRadius.circular(4),
                hoverColor: Colors.white.withValues(alpha: 0.08),
                onTap: themeController.toggleTheme,
                child: Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: isWide ? 10 : 8,
                    vertical: isWide ? 8 : 6,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        palette.isDark
                            ? Icons.light_mode_rounded
                            : Icons.dark_mode_rounded,
                        size: isWide ? 15 : 14,
                        color: AppColors.skyBlue,
                      ),
                      if (showExpandedAuth) ...[
                        const SizedBox(width: 6),
                        Text(
                          palette.isDark ? 'Gündüz' : 'Karanlık',
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 0.3,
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

class _HeroSlideData {
  const _HeroSlideData({
    required this.key,
    required this.title,
    required this.subtitle,
    required this.imagePath,
    this.photo,
    this.place,
  });

  final String key;
  final String title;
  final String subtitle;
  final String imagePath;
  final PlacePhoto? photo;
  final HistoricalPlace? place;
}

class _EditorialRotatingHero extends StatefulWidget {
  const _EditorialRotatingHero({
    required this.isWide,
    required this.places,
    required this.allowNetworkPhotos,
    required this.entranceController,
    required this.onStartExploring,
    required this.onExploreNearby,
    required this.onSelectPlace,
  });

  final bool isWide;
  final List<HistoricalPlace> places;
  final bool allowNetworkPhotos;
  final AnimationController entranceController;
  final VoidCallback onStartExploring;
  final VoidCallback onExploreNearby;
  final ValueChanged<HistoricalPlace> onSelectPlace;

  @override
  State<_EditorialRotatingHero> createState() => _EditorialRotatingHeroState();
}

class _EditorialRotatingHeroState extends State<_EditorialRotatingHero> {
  static const _rotationDuration = Duration(milliseconds: 4200);

  static const List<_HeroSlideData> _fallbackSlides = [
    _HeroSlideData(
      key: 'fallback_saat_kulesi',
      title: 'Çanakkale Saat Kulesi',
      subtitle: 'Anıt & Meydan',
      imagePath: 'assets/images/saat_kulesi/1.jpg',
    ),
    _HeroSlideData(
      key: 'fallback_cimenlik_kalesi',
      title: 'Çimenlik Kalesi',
      subtitle: 'Kale & Müze',
      imagePath: 'assets/images/cimenlik_kalesi/1.jpg',
    ),
    _HeroSlideData(
      key: 'fallback_yali_camii',
      title: 'Yalı Camii',
      subtitle: 'Cami & İbadethane',
      imagePath: 'assets/images/yali_camii/1.jpg',
    ),
    _HeroSlideData(
      key: 'fallback_aynali_carsi',
      title: 'Aynalı Çarşı',
      subtitle: 'Çarşı & Ticaret',
      imagePath: 'assets/images/aynali_carsi/1.jpg',
    ),
  ];

  Timer? _timer;
  int _currentIndex = 0;

  List<_HeroSlideData> _buildSlides() {
    final slides = <_HeroSlideData>[];
    for (final place in widget.places) {
      if (place.photos.isEmpty) continue;
      PlacePhoto? chosen;
      for (final photo in place.photos) {
        if (photo.assetPath.isEmpty) continue;
        if (!widget.allowNetworkPhotos && photo.isNetworkImage) continue;
        chosen = photo;
        break;
      }
      if (chosen == null) continue;
      slides.add(
        _HeroSlideData(
          key: 'place_${place.id}_${chosen.assetPath}',
          title: place.name,
          subtitle: place.category.label,
          imagePath: chosen.assetPath,
          photo: chosen,
          place: place,
        ),
      );
      if (slides.length >= 8) break;
    }
    return slides.isNotEmpty ? slides : _fallbackSlides;
  }

  void _startRotation() {
    _timer?.cancel();
    _timer = Timer.periodic(_rotationDuration, (_) {
      if (!mounted) return;
      final slides = _buildSlides();
      if (slides.length <= 1) return;
      setState(() {
        _currentIndex = (_currentIndex + 1) % slides.length;
      });
    });
  }

  void _selectSlide(int index) {
    setState(() {
      _currentIndex = index;
    });
    _startRotation();
  }

  @override
  void initState() {
    super.initState();
    _startRotation();
  }

  @override
  void didUpdateWidget(covariant _EditorialRotatingHero oldWidget) {
    super.didUpdateWidget(oldWidget);
    final slides = _buildSlides();
    if (_currentIndex >= slides.length) {
      _currentIndex = 0;
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Widget _buildSlidePhoto(_HeroSlideData slide) {
    Widget fallback() {
      return const DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [AppColors.deepSea, AppColors.navy, AppColors.deepBlue],
          ),
        ),
      );
    }

    final photo = slide.photo;
    if (photo != null) {
      if (photo.isDataUri) {
        final bytes = photo.decodeDataUri();
        if (bytes != null) {
          return Image.memory(
            bytes,
            key: ValueKey(slide.key),
            fit: BoxFit.cover,
            gaplessPlayback: true,
            filterQuality: FilterQuality.medium,
            width: double.infinity,
            height: double.infinity,
            errorBuilder: (_, _, _) => fallback(),
          );
        }
      }
      if (photo.isNetworkImage && widget.allowNetworkPhotos) {
        return Image.network(
          ApiConfig.resolveMediaUrl(photo.assetPath),
          key: ValueKey(slide.key),
          fit: BoxFit.cover,
          gaplessPlayback: true,
          filterQuality: FilterQuality.medium,
          width: double.infinity,
          height: double.infinity,
          errorBuilder: (_, _, _) => fallback(),
        );
      }
    }

    return Image.asset(
      slide.imagePath,
      key: ValueKey(slide.key),
      fit: BoxFit.cover,
      gaplessPlayback: true,
      filterQuality: FilterQuality.medium,
      width: double.infinity,
      height: double.infinity,
      errorBuilder: (_, _, _) => fallback(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isWide = widget.isWide;
    final slides = _buildSlides();
    final safeIndex = _currentIndex % slides.length;
    final activeSlide = slides[safeIndex];
    final minHeight = isWide ? 540.0 : 450.0;

    final palette = context.palette;

    return Container(
      width: double.infinity,
      constraints: BoxConstraints(minHeight: minHeight),
      decoration: BoxDecoration(
        color: AppColors.deepSea,
        border: Border(
          bottom: BorderSide(color: palette.border, width: 1),
        ),
      ),
      clipBehavior: Clip.hardEdge,
      child: Stack(
        alignment: Alignment.center,
        children: [
          // Arka planda kısa aralıklarla otomatik değişen Çanakkale konum fotoğrafı
          Positioned.fill(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 900),
              switchInCurve: Curves.easeInOut,
              switchOutCurve: Curves.easeInOut,
              layoutBuilder: (currentChild, previousChildren) {
                return Stack(
                  fit: StackFit.expand,
                  children: [
                    ...previousChildren,
                    ?currentChild,
                  ],
                );
              },
              child: _buildSlidePhoto(activeSlide),
            ),
          ),

          // Marka laciverti atmosferik örtü (görseli yumuşatır, tipografiyi öne çıkarır)
          Positioned.fill(
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    stops: const [0.0, 0.45, 0.85, 1.0],
                    colors: [
                      AppColors.deepSea.withValues(alpha: 0.84),
                      AppColors.navy.withValues(alpha: 0.64),
                      AppColors.deepSea.withValues(alpha: 0.80),
                      AppColors.deepSea.withValues(alpha: 0.94),
                    ],
                  ),
                ),
              ),
            ),
          ),

          // Editöryal merkez içerik sütunu
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 960),
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  isWide ? 36 : 20,
                  isWide ? 56 : 40,
                  isWide ? 36 : 20,
                  isWide ? 28 : 22,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Üst ince dikey çizgi
                    Container(
                      width: 1,
                      height: isWide ? 40 : 28,
                      color: AppColors.skyBlue.withValues(alpha: 0.68),
                    ),
                    const SizedBox(height: 18),

                    // Minimalist üst etiket (kutusuz)
                    Text(
                      'TÜBİTAK 2204 · ÇANAKKALE TARİH VE KÜLTÜR REHBERİ',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: AppColors.skyBlue,
                        fontSize: isWide ? 11.5 : 10.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 2.2,
                      ),
                    ),
                    const SizedBox(height: 18),

                    // Playfair Display serif başlık
                    Text.rich(
                      TextSpan(
                        style: TextStyle(
                          fontFamily: 'PlayfairDisplay',
                          color: AppColors.white,
                          fontSize: isWide ? 52 : 33,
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
                              color: AppColors.skyBlue,
                              fontSize: isWide ? 53 : 34,
                            ),
                          ),
                          const TextSpan(text: ' öğrenmeye'),
                        ],
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 22),

                    // Alt ince dikey çizgi
                    Container(
                      width: 1,
                      height: isWide ? 28 : 20,
                      color: AppColors.skyBlue.withValues(alpha: 0.50),
                    ),
                    const SizedBox(height: 26),

                    // Sade, keskin köşeli iki ana aksiyon butonu
                    Wrap(
                      spacing: 14,
                      runSpacing: 12,
                      alignment: WrapAlignment.center,
                      children: [
                        _SlideUpReveal(
                          controller: widget.entranceController,
                          beginInterval: 0.10,
                          endInterval: 0.52,
                          distancePx: 32,
                          child: FilledButton.icon(
                            onPressed: widget.onStartExploring,
                            style: FilledButton.styleFrom(
                              backgroundColor: AppColors.primaryBlue,
                              foregroundColor: AppColors.white,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(3),
                              ),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 28,
                                vertical: 18,
                              ),
                              textStyle: const TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.8,
                              ),
                            ),
                            icon: const Icon(Icons.map_outlined, size: 18),
                            label: const Text('Haritayı Şimdi Aç'),
                          ),
                        ),
                        _SlideUpReveal(
                          controller: widget.entranceController,
                          beginInterval: 0.16,
                          endInterval: 0.58,
                          distancePx: 32,
                          child: OutlinedButton.icon(
                            key: const ValueKey('menu_explore_nearby_button'),
                            onPressed: widget.onExploreNearby,
                            style: OutlinedButton.styleFrom(
                              foregroundColor: AppColors.white,
                              backgroundColor:
                                  AppColors.deepSea.withValues(alpha: 0.32),
                              side: BorderSide(
                                color: AppColors.skyBlue.withValues(alpha: 0.65),
                                width: 1,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(3),
                              ),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 26,
                                vertical: 18,
                              ),
                              textStyle: const TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.8,
                              ),
                            ),
                            icon: const Icon(
                              Icons.my_location_rounded,
                              size: 17,
                              color: AppColors.skyBlue,
                            ),
                            label: const Text('Çevreyi Keşfet'),
                          ),
                        ),
                      ],
                    ),

                    SizedBox(height: isWide ? 54 : 36),

                    // Alt şerit: ekranda görünen konum bilgisi + ince ilerleme çizgileri
                    Container(
                      padding: const EdgeInsets.only(top: 16),
                      decoration: BoxDecoration(
                        border: Border(
                          top: BorderSide(
                            color: Colors.white.withValues(alpha: 0.14),
                            width: 1,
                          ),
                        ),
                      ),
                      child: Wrap(
                        spacing: 16,
                        runSpacing: 10,
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          InkWell(
                            onTap: activeSlide.place != null
                                ? () =>
                                    widget.onSelectPlace(activeSlide.place!)
                                : widget.onStartExploring,
                            borderRadius: BorderRadius.circular(4),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 4,
                                vertical: 4,
                              ),
                              child: AnimatedSwitcher(
                                duration: const Duration(milliseconds: 420),
                                child: Row(
                                  key: ValueKey('caption_${activeSlide.key}'),
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      '${(safeIndex + 1).toString().padLeft(2, '0')} / ${slides.length.toString().padLeft(2, '0')}',
                                      style: const TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w700,
                                        letterSpacing: 1.2,
                                        color: AppColors.skyBlue,
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Container(
                                      width: 1,
                                      height: 12,
                                      color:
                                          Colors.white.withValues(alpha: 0.28),
                                    ),
                                    const SizedBox(width: 12),
                                    Flexible(
                                      child: Text(
                                        '${activeSlide.title} · ${activeSlide.subtitle}',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w500,
                                          color: AppColors.softSky,
                                          letterSpacing: 0.2,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    Icon(
                                      Icons.arrow_forward_rounded,
                                      size: 14,
                                      color: AppColors.skyBlue
                                          .withValues(alpha: 0.85),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: List.generate(slides.length, (index) {
                              final active = index == safeIndex;
                              return MouseRegion(
                                cursor: SystemMouseCursors.click,
                                child: GestureDetector(
                                  onTap: () => _selectSlide(index),
                                  behavior: HitTestBehavior.opaque,
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 3,
                                      vertical: 8,
                                    ),
                                    child: AnimatedContainer(
                                      duration:
                                          const Duration(milliseconds: 280),
                                      width: active ? 26 : 10,
                                      height: 2,
                                      color: active
                                          ? AppColors.skyBlue
                                          : Colors.white
                                              .withValues(alpha: 0.28),
                                    ),
                                  ),
                                ),
                              );
                            }),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Kutusuz, 1px ince çizgilerle ayrılmış 3 sütunlu sade gezinme şeridi.
class _EditorialFeatureStrip extends StatelessWidget {
  const _EditorialFeatureStrip({
    required this.isWide,
    required this.onOpenMap,
    required this.onStartRoute,
    required this.onOpenDirectory,
  });

  final bool isWide;
  final VoidCallback onOpenMap;
  final VoidCallback onStartRoute;
  final VoidCallback onOpenDirectory;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    final items = [
      _EditorialFeatureItem(
        number: '01',
        title: 'Haritayı Keşfet',
        description:
            'Kuş bakışı uydu ve sokak haritası üzerinde tüm tarihî noktaları özgürce gez.',
        icon: AppVectorIconType.compass,
        onTap: onOpenMap,
      ),
      _EditorialFeatureItem(
        number: '02',
        title: 'Adım Adım Rota Başlat',
        description:
            '1. duraktan başlayarak rehberli yürüyüş rotasını sırayla takip et.',
        icon: AppVectorIconType.route,
        onTap: onStartRoute,
      ),
      _EditorialFeatureItem(
        number: '03',
        title: 'Tarihî Duraklar',
        description:
            'Camiler, kaleler, anıtlar ve çarşıları dizin halinde incele; haritada aç.',
        icon: AppVectorIconType.monument,
        onTap: onOpenDirectory,
      ),
    ];

    if (!isWide) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < items.length; i++) ...[
            items[i],
            if (i < items.length - 1)
              Divider(height: 1, thickness: 1, color: palette.border),
          ],
        ],
      );
    }

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < items.length; i++) ...[
            Expanded(child: items[i]),
            if (i < items.length - 1)
              VerticalDivider(
                width: 1,
                thickness: 1,
                indent: 12,
                endIndent: 12,
                color: palette.border,
              ),
          ],
        ],
      ),
    );
  }
}

class _EditorialFeatureItem extends StatefulWidget {
  const _EditorialFeatureItem({
    required this.number,
    required this.title,
    required this.description,
    required this.icon,
    required this.onTap,
  });

  final String number;
  final String title;
  final String description;
  final AppVectorIconType icon;
  final VoidCallback onTap;

  @override
  State<_EditorialFeatureItem> createState() => _EditorialFeatureItemState();
}

class _EditorialFeatureItemState extends State<_EditorialFeatureItem> {
  bool _isHovered = false;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final accent = palette.isDark ? palette.skyAccent : AppColors.primaryBlue;

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: widget.onTap,
          hoverColor: palette.primary.withValues(alpha: 0.04),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      widget.number,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.6,
                        color: accent,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Container(
                      width: 22,
                      height: 1,
                      color: accent.withValues(alpha: 0.45),
                    ),
                    const Spacer(),
                    AppVectorIcon(
                      type: widget.icon,
                      size: 20,
                      color: _isHovered ? accent : palette.mutedInk,
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Text(
                  widget.title,
                  style: TextStyle(
                    fontFamily: 'PlayfairDisplay',
                    fontSize: 22,
                    fontWeight: FontWeight.w600,
                    color: _isHovered ? accent : palette.heading,
                    height: 1.2,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  widget.description,
                  style: TextStyle(
                    fontSize: 13.5,
                    height: 1.6,
                    color: palette.mutedInk,
                  ),
                ),
                const SizedBox(height: 16),
                AnimatedContainer(
                  duration: const Duration(milliseconds: 220),
                  width: _isHovered ? 44 : 20,
                  height: 1.5,
                  color: _isHovered ? accent : palette.border,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 50/50 tam genişlik fotoğraf + sade metin editöryal bant (artehukuk esinli).
class _EditorialHeritageSplitBand extends StatelessWidget {
  const _EditorialHeritageSplitBand({
    required this.isWide,
    required this.places,
    required this.allowNetworkPhotos,
    required this.onOpenDirectory,
    required this.onSelectPlace,
  });

  final bool isWide;
  final List<HistoricalPlace> places;
  final bool allowNetworkPhotos;
  final VoidCallback onOpenDirectory;
  final ValueChanged<HistoricalPlace> onSelectPlace;

  HistoricalPlace? _pickFeaturePlace() {
    final withPhoto = places.where((p) {
      if (p.photos.isEmpty) return false;
      return p.photos.any(
        (photo) =>
            photo.assetPath.isNotEmpty &&
            (allowNetworkPhotos || !photo.isNetworkImage),
      );
    }).toList();
    if (withPhoto.isEmpty) return null;
    // Hero'nun ilk karesiyle aynı olmasın diye 2. veya 3. durağı seç
    return withPhoto.length > 1 ? withPhoto[1] : withPhoto.first;
  }

  Widget _buildPhoto(HistoricalPlace? featurePlace) {
    Widget fallback() {
      return Image.asset(
        'assets/images/cimenlik_kalesi/1.jpg',
        fit: BoxFit.cover,
        width: double.infinity,
        height: double.infinity,
        errorBuilder: (_, _, _) => const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [AppColors.deepSea, AppColors.navy],
            ),
          ),
        ),
      );
    }

    if (featurePlace != null) {
      for (final photo in featurePlace.photos) {
        if (photo.assetPath.isEmpty) continue;
        if (photo.isDataUri) {
          final bytes = photo.decodeDataUri();
          if (bytes != null) {
            return Image.memory(
              bytes,
              fit: BoxFit.cover,
              width: double.infinity,
              height: double.infinity,
              errorBuilder: (_, _, _) => fallback(),
            );
          }
        }
        if (photo.isNetworkImage && allowNetworkPhotos) {
          return Image.network(
            ApiConfig.resolveMediaUrl(photo.assetPath),
            fit: BoxFit.cover,
            width: double.infinity,
            height: double.infinity,
            errorBuilder: (_, _, _) => fallback(),
          );
        }
        if (!photo.isNetworkImage) {
          return Image.asset(
            photo.assetPath,
            fit: BoxFit.cover,
            width: double.infinity,
            height: double.infinity,
            errorBuilder: (_, _, _) => fallback(),
          );
        }
      }
    }

    return fallback();
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final featurePlace = _pickFeaturePlace();
    final accent = palette.isDark ? palette.skyAccent : AppColors.primaryBlue;
    final bandBg = palette.isDark
        ? palette.pageBg
        : AppColors.softSky.withValues(alpha: 0.55);

    final photoPane = MouseRegion(
      cursor: featurePlace != null
          ? SystemMouseCursors.click
          : SystemMouseCursors.basic,
      child: GestureDetector(
        onTap: featurePlace != null ? () => onSelectPlace(featurePlace) : null,
        child: SizedBox(
          height: isWide ? 360 : 230,
          width: double.infinity,
          child: Stack(
            fit: StackFit.expand,
            children: [
              _buildPhoto(featurePlace),
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      AppColors.deepSea.withValues(alpha: 0.10),
                      AppColors.deepSea.withValues(alpha: 0.45),
                    ],
                  ),
                ),
              ),
              if (featurePlace != null)
                Positioned(
                  left: 20,
                  bottom: 16,
                  child: Text(
                    '${featurePlace.name} · ${featurePlace.category.label}',
                    style: const TextStyle(
                      color: AppColors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0.4,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );

    final textPane = Padding(
      padding: EdgeInsets.symmetric(
        horizontal: isWide ? 48 : 22,
        vertical: isWide ? 42 : 30,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          // 3 dikey ince marka çizgisi (artehukuk tarzı sade vurgu)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var i = 0; i < 3; i++) ...[
                Container(
                  width: 1.5,
                  height: 22,
                  color: accent.withValues(alpha: i == 1 ? 0.95 : 0.48),
                ),
                if (i < 2) const SizedBox(width: 4),
              ],
              const SizedBox(width: 14),
              Text(
                'ARŞİV VE YÜRÜYÜŞ REHBERİ',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 2.0,
                  color: accent,
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Text(
            'Geçmişin İzlerini Bugünün Haritasında Buluşturuyoruz',
            style: TextStyle(
              fontFamily: 'PlayfairDisplay',
              fontSize: isWide ? 32 : 24,
              fontWeight: FontWeight.w500,
              color: palette.heading,
              height: 1.22,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'Eski ve yeni arşiv fotoğrafları, özgün tarihçe notları ve sokak bazlı yürüyüş rotalarıyla Çanakkale\'nin tarihî belleğini sade bir deneyimde keşfedin.',
            style: TextStyle(
              fontSize: 14,
              height: 1.7,
              color: palette.mutedInk,
            ),
          ),
          const SizedBox(height: 26),
          OutlinedButton.icon(
            onPressed: onOpenDirectory,
            style: OutlinedButton.styleFrom(
              foregroundColor: palette.heading,
              side: BorderSide(
                color: accent.withValues(alpha: 0.72),
                width: 1,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(3),
              ),
              padding: const EdgeInsets.symmetric(
                horizontal: 22,
                vertical: 15,
              ),
              textStyle: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.6,
              ),
            ),
            icon: Icon(
              Icons.location_city_outlined,
              size: 17,
              color: accent,
            ),
            label: const Text('Durakları Listele'),
          ),
        ],
      ),
    );

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: bandBg,
        border: Border(
          top: BorderSide(color: palette.border, width: 1),
          bottom: BorderSide(color: palette.border, width: 1),
        ),
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1200),
          child: isWide
              ? Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(child: photoPane),
                    Expanded(child: textPane),
                  ],
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    photoPane,
                    textPane,
                  ],
                ),
        ),
      ),
    );
  }
}

/// Ana menüde Arşiv bandı ile Tarihî Yerler vitrini arasında yer alan
/// "Nereleri Görmek İstiyorsun? Rota Oluştur!" kişisel rota planlayıcı bölümü.
class _EditorialCustomRouteBand extends StatelessWidget {
  const _EditorialCustomRouteBand({
    required this.isWide,
    required this.places,
    required this.savedRouteIds,
    required this.onCreateRoute,
    required this.onOpenSavedRoute,
  });

  final bool isWide;
  final List<HistoricalPlace> places;
  final List<String> savedRouteIds;
  final VoidCallback onCreateRoute;
  final ValueChanged<List<String>> onOpenSavedRoute;

  List<HistoricalPlace> _resolveSavedStops() {
    if (savedRouteIds.isEmpty || places.isEmpty) return const [];
    final byId = {for (final p in places) p.id: p};
    return [
      for (final id in savedRouteIds)
        if (byId[id] != null) byId[id]!,
    ];
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final accent = palette.isDark ? palette.skyAccent : AppColors.primaryBlue;
    final savedStops = _resolveSavedStops();
    final totalMeters =
        CustomRoutePlanner.calculateTotalDistanceMeters(savedStops);
    final totalMinutes = CustomRoutePlanner.estimateWalkingMinutes(totalMeters);

    final leftColumn = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < 3; i++) ...[
              Container(
                width: 1.5,
                height: 20,
                color: accent.withValues(alpha: i == 1 ? 0.95 : 0.45),
              ),
              if (i < 2) const SizedBox(width: 4),
            ],
            const SizedBox(width: 14),
            Text(
              'KİŞİSEL GEZİ PLANLAYICI',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                letterSpacing: 2.0,
                color: accent,
              ),
            ),
          ],
        ),
        const SizedBox(height: 18),
        Text(
          'Nereleri Görmek İstiyorsun?',
          style: TextStyle(
            fontFamily: 'PlayfairDisplay',
            fontSize: isWide ? 36 : 26,
            fontWeight: FontWeight.w500,
            color: palette.heading,
            height: 1.18,
            letterSpacing: -0.2,
          ),
        ),
        const SizedBox(height: 14),
        Text(
          'İlgini çeken tarihî durakları kendin seç, gezi sıranı belirle ya da en kısa yürüyüş düzenine göre otomatik sırala; sana özel Çanakkale rotasını haritada adım adım takip et.',
          style: TextStyle(
            fontSize: 14,
            height: 1.68,
            color: palette.mutedInk,
          ),
        ),
        const SizedBox(height: 24),
        Wrap(
          spacing: 12,
          runSpacing: 10,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            FilledButton.icon(
              key: const ValueKey('main_menu_create_route_button'),
              onPressed: onCreateRoute,
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.primaryBlue,
                foregroundColor: AppColors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(3),
                ),
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 16,
                ),
                textStyle: const TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.5,
                ),
              ),
              icon: const Icon(Icons.alt_route_rounded, size: 18),
              label: Text(
                savedStops.isNotEmpty ? 'Rotanı Düzenle' : 'Rota Oluştur!',
              ),
            ),
            if (savedStops.isNotEmpty)
              OutlinedButton.icon(
                key: const ValueKey('main_menu_open_saved_route_button'),
                onPressed: () => onOpenSavedRoute(
                  savedStops.map((p) => p.id).toList(growable: false),
                ),
                style: OutlinedButton.styleFrom(
                  foregroundColor: palette.heading,
                  side: BorderSide(
                    color: accent.withValues(alpha: 0.72),
                    width: 1,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(3),
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 16,
                  ),
                  textStyle: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.4,
                  ),
                ),
                icon: Icon(Icons.map_outlined, size: 17, color: accent),
                label: Text('Kayıtlı Rotayı Aç (${savedStops.length} Durak)'),
              ),
          ],
        ),
      ],
    );

    final rightCard = Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: palette.cardSurface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: palette.border),
      ),
      child: savedStops.isNotEmpty
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Icon(Icons.route_rounded, size: 17, color: accent),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'KAYITLI KİŞİSEL ROTAN',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.5,
                          color: accent,
                        ),
                      ),
                    ),
                    if (savedStops.length >= 2)
                      Text(
                        '~${CustomRoutePlanner.formatDistance(totalMeters)} · ~$totalMinutes dk',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: palette.mutedInk,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 14),
                for (var i = 0; i < savedStops.take(4).length; i++) ...[
                  Row(
                    children: [
                      Container(
                        width: 24,
                        height: 24,
                        decoration: BoxDecoration(
                          color: accent.withValues(alpha: 0.16),
                          shape: BoxShape.circle,
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          '${i + 1}',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                            color: accent,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          savedStops[i].name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            color: palette.heading,
                          ),
                        ),
                      ),
                      Text(
                        savedStops[i].category.label,
                        style: TextStyle(
                          fontSize: 11,
                          color: palette.mutedInk,
                        ),
                      ),
                    ],
                  ),
                  if (i < savedStops.take(4).length - 1)
                    Padding(
                      padding: const EdgeInsets.only(left: 11.5),
                      child: Container(
                        width: 1,
                        height: 12,
                        color: palette.border,
                      ),
                    ),
                ],
                if (savedStops.length > 4) ...[
                  const SizedBox(height: 8),
                  Text(
                    '+${savedStops.length - 4} durak daha',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: palette.mutedInk,
                    ),
                  ),
                ],
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '3 ADIMDA ÖZEL ROTAN',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.5,
                    color: accent,
                  ),
                ),
                const SizedBox(height: 14),
                _CustomRouteStepRow(
                  step: '01',
                  title: 'Duraklarını Seç',
                  subtitle: 'Camiler, kaleler, çarşılar ve anıtlardan dilediğini ekle.',
                  accent: accent,
                ),
                const SizedBox(height: 12),
                _CustomRouteStepRow(
                  step: '02',
                  title: 'Sırala veya Optimize Et',
                  subtitle: 'Tek tıkla en kısa yürüyüş sırasını oluştur.',
                  accent: accent,
                ),
                const SizedBox(height: 12),
                _CustomRouteStepRow(
                  step: '03',
                  title: 'Haritada Adım Adım Gez',
                  subtitle: 'Sokak bazlı yaya rotasıyla kendi turunu başlat.',
                  accent: accent,
                ),
              ],
            ),
    );

    return Container(
      key: const ValueKey('main_menu_custom_route_band'),
      width: double.infinity,
      decoration: BoxDecoration(
        color: palette.scaffoldBg,
        border: Border(
          bottom: BorderSide(color: palette.border, width: 1),
        ),
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1080),
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: isWide ? 36 : 20,
              vertical: isWide ? 52 : 34,
            ),
            child: isWide
                ? Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Expanded(flex: 12, child: leftColumn),
                      const SizedBox(width: 44),
                      Expanded(flex: 10, child: rightCard),
                    ],
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      leftColumn,
                      const SizedBox(height: 24),
                      rightCard,
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}

class _CustomRouteStepRow extends StatelessWidget {
  const _CustomRouteStepRow({
    required this.step,
    required this.title,
    required this.subtitle,
    required this.accent,
  });

  final String step;
  final String title;
  final String subtitle;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          step,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w800,
            letterSpacing: 1.2,
            color: accent,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: palette.heading,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: TextStyle(
                  fontSize: 12,
                  height: 1.4,
                  color: palette.mutedInk,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Sayfanın alt kısmında yer alan "Kurumumuz — Çanakkale Anadolu İmam Hatip Lisesi" bölümü.
class _EditorialSchoolSection extends StatefulWidget {
  const _EditorialSchoolSection({required this.isWide});

  final bool isWide;

  @override
  State<_EditorialSchoolSection> createState() =>
      _EditorialSchoolSectionState();
}

class _EditorialSchoolSectionState extends State<_EditorialSchoolSection> {
  static const String _schoolWebsiteUrl = 'https://canakkaleihl.meb.k12.tr/';
  bool _isButtonHovered = false;

  Future<void> _visitSchoolSite() async {
    final opened = await openExternalUrl(_schoolWebsiteUrl);
    if (!opened && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Resmî site: $_schoolWebsiteUrl'),
          duration: Duration(seconds: 3),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final isWide = widget.isWide;
    final accent = palette.isDark ? palette.skyAccent : palette.primary;

    final photoWidget = Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: palette.border.withValues(alpha: palette.isDark ? 0.75 : 0.9),
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: palette.shadowColor.withValues(
              alpha: palette.isDark ? 0.42 : 0.10,
            ),
            blurRadius: 28,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: AspectRatio(
        aspectRatio: 16 / 10,
        child: Image.asset(
          'assets/images/canakkale_aihl.jpg',
          fit: BoxFit.cover,
          gaplessPlayback: true,
          filterQuality: FilterQuality.medium,
          errorBuilder: (_, _, _) => Container(
            color: palette.elevatedSurface,
            alignment: Alignment.center,
            child: Icon(
              Icons.school_outlined,
              size: 48,
              color: accent,
            ),
          ),
        ),
      ),
    );

    final infoWidget = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(
          'KURUMUMUZ',
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w700,
            letterSpacing: 2.2,
            color: accent,
          ),
        ),
        const SizedBox(height: 14),
        Text(
          'Çanakkale Anadolu\nİmam Hatip Lisesi',
          style: TextStyle(
            fontFamily: 'PlayfairDisplay',
            fontSize: isWide ? 42 : 30,
            fontWeight: FontWeight.w500,
            color: palette.heading,
            height: 1.15,
            letterSpacing: -0.3,
          ),
        ),
        const SizedBox(height: 18),
        Text(
          'Köklerinden aldığı güçle geleceği inşa eden, araştıran, sorgulayan '
          've üreten nesillerin merkezi. Okulumuz, akademik ve kültürel '
          'başarılarının yanı sıra TÜBİTAK projeleriyle bölgesinde öne çıkmaktadır.',
          style: TextStyle(
            fontSize: isWide ? 15 : 14,
            height: 1.7,
            color: palette.mutedInk,
          ),
        ),
        const SizedBox(height: 28),
        MouseRegion(
          cursor: SystemMouseCursors.click,
          onEnter: (_) => setState(() => _isButtonHovered = true),
          onExit: (_) => setState(() => _isButtonHovered = false),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            decoration: BoxDecoration(
              color: _isButtonHovered
                  ? accent.withValues(alpha: palette.isDark ? 0.16 : 0.08)
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(
                color: _isButtonHovered ? accent : palette.border,
                width: 1.2,
              ),
              boxShadow: _isButtonHovered
                  ? [
                      BoxShadow(
                        color: accent.withValues(alpha: 0.22),
                        blurRadius: 18,
                        offset: const Offset(0, 4),
                      ),
                    ]
                  : const [],
            ),
            child: Material(
              color: Colors.transparent,
              borderRadius: BorderRadius.circular(999),
              child: InkWell(
                key: const ValueKey('school_official_site_button'),
                borderRadius: BorderRadius.circular(999),
                onTap: _visitSchoolSite,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 24,
                    vertical: 14,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Resmî siteyi ziyaret et',
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.2,
                          color: _isButtonHovered ? accent : palette.heading,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Icon(
                        Icons.arrow_forward_rounded,
                        size: 16,
                        color: _isButtonHovered ? accent : palette.heading,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: palette.isDark
            ? palette.pageBg.withValues(alpha: 0.85)
            : AppColors.iceSurface,
        border: Border(
          top: BorderSide(color: palette.border, width: 1),
        ),
      ),
      padding: EdgeInsets.symmetric(
        horizontal: isWide ? 36 : 20,
        vertical: isWide ? 68 : 42,
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1080),
          child: isWide
              ? Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(flex: 11, child: photoWidget),
                    const SizedBox(width: 52),
                    Expanded(flex: 12, child: infoWidget),
                  ],
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    photoWidget,
                    const SizedBox(height: 28),
                    infoWidget,
                  ],
                ),
        ),
      ),
    );
  }
}

/// Minimalist ince çizgili alt bilgi şeridi.
class _EditorialFooter extends StatelessWidget {
  const _EditorialFooter({
    required this.isWide,
    required this.onOpenMap,
    required this.onOpenDirectory,
    required this.onAboutTap,
  });

  final bool isWide;
  final VoidCallback onOpenMap;
  final VoidCallback onOpenDirectory;
  final VoidCallback onAboutTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    Widget footerLink(String label, VoidCallback onTap) {
      return TextButton(
        onPressed: onTap,
        style: TextButton.styleFrom(
          foregroundColor: palette.mutedInk,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          textStyle: const TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.3,
          ),
        ),
        child: Text(label),
      );
    }

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: palette.isDark
            ? palette.pageBg
            : AppColors.softSky.withValues(alpha: 0.45),
        border: Border(
          top: BorderSide(color: palette.border, width: 1),
        ),
      ),
      padding: EdgeInsets.symmetric(
        horizontal: isWide ? 36 : 20,
        vertical: 28,
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1080),
          child: Wrap(
            spacing: 20,
            runSpacing: 12,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Image.asset(
                    palette.isDark
                        ? 'assets/images/adim_adim_canakkale_logo_dark.png'
                        : 'assets/images/adim_adim_canakkale_logo.png',
                    height: 40,
                    fit: BoxFit.contain,
                    filterQuality: FilterQuality.high,
                    errorBuilder: (_, _, _) => Text(
                      'Çanakkale Tarih Rehberi',
                      style: TextStyle(
                        fontFamily: 'PlayfairDisplay',
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                        color: palette.heading,
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'TÜBİTAK 2204 · Tarih ve Sosyal Kültür Projesi',
                    style: TextStyle(
                      fontSize: 12,
                      color: palette.mutedInk,
                    ),
                  ),
                ],
              ),
              Wrap(
                spacing: 4,
                children: [
                  footerLink('Harita', onOpenMap),
                  footerLink('Duraklar', onOpenDirectory),
                  footerLink('Hakkında', onAboutTap),
                ],
              ),
            ],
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
