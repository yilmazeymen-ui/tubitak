
import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart' show LatLng;

import '../models/historical_place.dart';
import '../services/app_router.dart';
import '../services/auth_controller.dart';
import '../services/custom_route_storage.dart';
import '../services/local_places_storage.dart';
import '../services/location_service.dart';
import '../services/places_api_service.dart';
import '../services/theme_controller.dart';
import '../theme/app_theme.dart';
import '../widgets/account_action_button.dart';
import '../widgets/custom_route_builder_dialog.dart';
import '../widgets/desktop_home_content.dart';
import '../widgets/home_background_path.dart';
import '../widgets/home_editorial_sections.dart';
import '../widgets/nearby_places_dialog.dart';
import '../widgets/place_symbol.dart';
import '../widgets/smooth_scroll_view.dart';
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
    showAboutProjectDialog(context);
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
            onOpenMap: () => _openMap(context),
            onExploreNearby: () => _openNearbyPlaces(context),
            onStartGuidedRoute: () => _openMap(
              context,
              initialShowRoute: true,
              autoSelectFirstStop: true,
            ),
            onCreateRoute: () => _openCustomRouteBuilder(context),
            onOpenDirectory: () => _openPlacesDirectory(context),
            authController: widget.authController,
          ),

          // 2. Tam genişlik editöryal akış (akıcı tekerlek süzülmesi + GPU katman izolasyonu)
          Expanded(
            child: SafeArea(
              top: false,
              child: LayoutBuilder(
                builder: (context, viewportConstraints) {
                  return SmoothWheelScrollView(
                    controller: _scrollController,
                    child: HomeBackgroundPathLayer(
                      isWide: isWide,
                      startY: isWide ? 428.0 : 386.0,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          DesktopHomeContent(
                            isWide: isWide,
                            places: _homePlaces,
                            isLoadingPlaces: _isLoadingPlaces,
                            placesError: _placesError,
                            allowNetworkPhotos: widget.enableNetworkTiles,
                            onRetryLoadPlaces: _loadHomePlaces,
                            onOpenMap: () => _openMap(context),
                            onExploreNearby: () => _openNearbyPlaces(context),
                            onSelectPlace: (place) => _openMap(
                              context,
                              initialShowRoute: true,
                              initialPlaceId: place.id,
                            ),
                          ),
                          HomeEditorialContent(
                            isWide: isWide,
                            showHero: false,
                            heroViewportHeight: viewportConstraints.maxHeight,
                            scrollController: _scrollController,
                            entranceController: _entranceController,
                            places: _homePlaces,
                            isLoadingPlaces: _isLoadingPlaces,
                            placesError: _placesError,
                            allowNetworkPhotos: widget.enableNetworkTiles,
                            savedCustomRouteIds: _savedCustomRouteIds,
                            onRetryLoadPlaces: _loadHomePlaces,
                            onOpenMap: () => _openMap(context),
                            onExploreNearby: () => _openNearbyPlaces(context),
                            onStartGuidedRoute: () => _openMap(
                              context,
                              initialShowRoute: true,
                              autoSelectFirstStop: true,
                            ),
                            onCreateRoute: () =>
                                _openCustomRouteBuilder(context),
                            onOpenSavedRoute: (ids) => _openMap(
                              context,
                              initialShowRoute: true,
                              autoSelectFirstStop: true,
                              customRoutePlaceIds: ids,
                            ),
                            onOpenDirectory: () =>
                                _openPlacesDirectory(context),
                            onSelectPlace: (place) => _openMap(
                              context,
                              initialShowRoute: true,
                              initialPlaceId: place.id,
                            ),
                            onAboutTap: () => _openAboutDialog(context),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TopNavbar extends StatelessWidget {
  const _TopNavbar({
    required this.isWide,
    required this.onOpenMap,
    required this.onExploreNearby,
    required this.onStartGuidedRoute,
    required this.onCreateRoute,
    required this.onOpenDirectory,
    this.authController,
  });

  final bool isWide;
  final VoidCallback onOpenMap;
  final VoidCallback onExploreNearby;
  final VoidCallback onStartGuidedRoute;
  final VoidCallback onCreateRoute;
  final VoidCallback onOpenDirectory;
  final AuthController? authController;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final themeController = ThemeScope.maybeOf(context);
    final graphicHeight = isWide ? 70.0 : 50.0;
    final screenWidth = MediaQuery.sizeOf(context).width;
    final useSingleRowDesktop = screenWidth >= 1140;
    final showExpandedAuth = screenWidth >= 960;

    final navLinks = _ExpandableNavBar(
      isWide: isWide,
      items: [
        _ExpandableNavItemData(
          itemKey: const ValueKey('navbar_link_map'),
          icon: Icons.map_outlined,
          label: 'Harita',
          onTap: onOpenMap,
        ),
        _ExpandableNavItemData(
          itemKey: const ValueKey('navbar_link_nearby'),
          icon: Icons.my_location_rounded,
          label: 'Çevreyi Keşfet',
          onTap: onExploreNearby,
        ),
        _ExpandableNavItemData(
          itemKey: const ValueKey('navbar_link_guided_route'),
          icon: Icons.directions_walk_rounded,
          label: 'Adım Adım Rota',
          onTap: onStartGuidedRoute,
        ),
        _ExpandableNavItemData(
          itemKey: const ValueKey('navbar_link_route'),
          icon: Icons.alt_route_rounded,
          label: 'Rota Oluştur',
          onTap: onCreateRoute,
        ),
        _ExpandableNavItemData(
          itemKey: const ValueKey('navbar_link_directory'),
          icon: Icons.location_city_rounded,
          label: 'Duraklar',
          onTap: onOpenDirectory,
        ),
      ],
    );

    final themeToggleButton = themeController == null
        ? null
        : Material(
            color: Colors.transparent,
            child: InkWell(
              key: const ValueKey('desktop_theme_toggle'),
              borderRadius: BorderRadius.circular(4),
              hoverColor: Colors.white.withValues(alpha: 0.08),
              onTap: themeController.toggleTheme,
              child: Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: isWide ? 9 : 8,
                  vertical: isWide ? 8 : 6,
                ),
                child: Icon(
                  palette.isDark
                      ? Icons.light_mode_rounded
                      : Icons.dark_mode_rounded,
                  size: isWide ? 17 : 15.5,
                  color: AppColors.skyBlue,
                ),
              ),
            ),
          );

    final rightControls = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (themeToggleButton != null) ...[
          themeToggleButton,
          if (authController != null) SizedBox(width: isWide ? 10 : 8),
        ],
        if (authController != null)
          AccountActionButton(
            authController: authController!,
            compact: !showExpandedAuth,
            onDarkSurface: true,
          ),
      ],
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
            horizontal: isWide ? 24 : 14,
            vertical: isWide ? 12 : 10,
          ),
          child: useSingleRowDesktop
              ? Stack(
                  alignment: Alignment.center,
                  children: [
                    Align(
                      alignment: Alignment.centerLeft,
                      child: navLinks,
                    ),
                    centeredBrand,
                    if (themeToggleButton != null || authController != null)
                      Align(
                        alignment: Alignment.centerRight,
                        child: rightControls,
                      ),
                  ],
                )
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Stack(
                      alignment: Alignment.center,
                      children: [
                        centeredBrand,
                        if (themeToggleButton != null || authController != null)
                          Align(
                            alignment: Alignment.centerRight,
                            child: rightControls,
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: navLinks,
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}

class _ExpandableNavItemData {
  const _ExpandableNavItemData({
    required this.itemKey,
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final Key itemKey;
  final IconData icon;
  final String label;
  final VoidCallback onTap;
}

class _ExpandableNavBar extends StatefulWidget {
  const _ExpandableNavBar({
    required this.isWide,
    required this.items,
  });

  final bool isWide;
  final List<_ExpandableNavItemData> items;

  @override
  State<_ExpandableNavBar> createState() => _ExpandableNavBarState();
}

class _ExpandableNavBarState extends State<_ExpandableNavBar>
    with SingleTickerProviderStateMixin {
  static const double _labelGap = 7.0;
  static const TextStyle _labelStyle = TextStyle(
    fontSize: 12.6,
    fontWeight: FontWeight.w600,
    letterSpacing: 0.2,
    color: AppColors.softSky,
  );

  late final AnimationController _controller;
  late final Animation<double> _curve;
  late List<double> _startWeights;
  late List<double> _targetWeights;
  int? _activeIndex;

  @override
  void initState() {
    super.initState();
    final count = widget.items.length;
    _startWeights = List<double>.filled(count, 0.0);
    _targetWeights = List<double>.filled(count, 0.0);
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 200),
      value: 1.0,
    );
    _curve = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOutCubic,
    );
  }

  @override
  void didUpdateWidget(covariant _ExpandableNavBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.items.length != _targetWeights.length) {
      final count = widget.items.length;
      _activeIndex = null;
      _startWeights = List<double>.filled(count, 0.0);
      _targetWeights = List<double>.filled(count, 0.0);
      _controller.value = 1.0;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  double _currentWeight(int index) {
    final t = _curve.value;
    return _startWeights[index] +
        (_targetWeights[index] - _startWeights[index]) * t;
  }

  double _computeMaxLabelWidth(BuildContext context) {
    final textScaler = MediaQuery.textScalerOf(context);
    final textDirection = Directionality.of(context);
    var maxWidth = 0.0;
    for (final item in widget.items) {
      final painter = TextPainter(
        text: TextSpan(text: item.label, style: _labelStyle),
        maxLines: 1,
        textDirection: textDirection,
        textScaler: textScaler,
      )..layout();
      if (painter.width > maxWidth) {
        maxWidth = painter.width;
      }
    }
    return maxWidth.ceilToDouble() + 2.0;
  }

  void _setActiveIndex(int? index) {
    if (_activeIndex == index) return;
    final count = widget.items.length;
    _startWeights = List<double>.generate(count, _currentWeight);
    _targetWeights = List<double>.generate(
      count,
      (i) => i == index ? 1.0 : 0.0,
    );
    _activeIndex = index;
    _controller.forward(from: 0.0);
  }

  @override
  Widget build(BuildContext context) {
    final iconSize = widget.isWide ? 17.0 : 15.5;
    final horizontalPadding = widget.isWide ? 9.0 : 8.0;
    const itemOuterMargin = 2.0;

    final collapsedItemWidth =
        iconSize + (horizontalPadding * 2) + (itemOuterMargin * 2);
    final expandedLabelWidth = _computeMaxLabelWidth(context);
    final labelExtraWidth = _labelGap + expandedLabelWidth;

    return MouseRegion(
      onExit: (_) => _setActiveIndex(null),
      child: AnimatedBuilder(
        animation: _curve,
        builder: (context, _) {
          var totalWidth = 0.0;
          final widths = List<double>.generate(widget.items.length, (i) {
            final w = collapsedItemWidth + (_currentWeight(i) * labelExtraWidth);
            totalWidth += w;
            return w;
          });

          return SizedBox(
            width: totalWidth,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var i = 0; i < widget.items.length; i++)
                  _ExpandableNavItem(
                    itemKey: widget.items[i].itemKey,
                    icon: widget.items[i].icon,
                    iconSize: iconSize,
                    horizontalPadding: horizontalPadding,
                    outerMargin: itemOuterMargin,
                    labelGap: _labelGap,
                    label: widget.items[i].label,
                    labelStyle: _labelStyle,
                    labelExtraWidth: labelExtraWidth,
                    width: widths[i],
                    expandFactor: _currentWeight(i),
                    isWide: widget.isWide,
                    onHoverEnter: () => _setActiveIndex(i),
                    onTap: widget.items[i].onTap,
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _ExpandableNavItem extends StatelessWidget {
  const _ExpandableNavItem({
    required this.itemKey,
    required this.icon,
    required this.iconSize,
    required this.horizontalPadding,
    required this.outerMargin,
    required this.labelGap,
    required this.label,
    required this.labelStyle,
    required this.labelExtraWidth,
    required this.width,
    required this.expandFactor,
    required this.isWide,
    required this.onHoverEnter,
    required this.onTap,
  });

  final Key itemKey;
  final IconData icon;
  final double iconSize;
  final double horizontalPadding;
  final double outerMargin;
  final double labelGap;
  final String label;
  final TextStyle labelStyle;
  final double labelExtraWidth;
  final double width;
  final double expandFactor;
  final bool isWide;
  final VoidCallback onHoverEnter;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final textOpacity = ((expandFactor - 0.15) / 0.85).clamp(0.0, 1.0);

    return Semantics(
      button: true,
      label: label,
      child: MouseRegion(
        onEnter: (_) => onHoverEnter(),
        child: SizedBox(
          width: width,
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: outerMargin),
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                key: itemKey,
                borderRadius: BorderRadius.circular(4),
                hoverColor: Colors.white.withValues(alpha: 0.08),
                onTap: onTap,
                child: Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: horizontalPadding,
                    vertical: isWide ? 8 : 6,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        icon,
                        size: iconSize,
                        color: AppColors.skyBlue,
                      ),
                      if (expandFactor > 0.001)
                        ClipRect(
                          child: Align(
                            alignment: Alignment.centerLeft,
                            widthFactor: expandFactor,
                            child: Opacity(
                              opacity: textOpacity,
                              child: Padding(
                                padding: EdgeInsets.only(left: labelGap),
                                child: SizedBox(
                                  width: labelExtraWidth - labelGap,
                                  child: Text(
                                    label,
                                    maxLines: 1,
                                    softWrap: false,
                                    style: labelStyle,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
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
