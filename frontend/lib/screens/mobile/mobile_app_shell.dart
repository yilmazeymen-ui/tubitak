import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';

import '../../models/historical_place.dart';
import '../../services/app_router.dart';
import '../../services/auth_controller.dart';
import '../../services/local_places_storage.dart';
import '../../services/location_service.dart';
import '../../services/places_api_service.dart';
import '../../services/walking_route_service.dart';
import '../../theme/app_theme.dart';
import '../ar/ar_test_menu_screen.dart';
import 'mobile_discover_tab.dart';
import 'mobile_map_tab.dart';
import 'mobile_places_tab.dart';
import 'mobile_profile_tab.dart';

/// Telefon ekranları (< 720px) için 4 sekmeli ayrı mobil uygulama kabuğu.
class MobileAppShell extends StatefulWidget {
  const MobileAppShell({
    super.key,
    this.enableNetworkTiles = true,
    this.apiService,
    this.authController,
    this.locationService,
    this.walkingRouteService,
    this.navigationController,
  });

  final bool enableNetworkTiles;
  final PlacesApiService? apiService;
  final AuthController? authController;
  final LocationService? locationService;
  final WalkingRouteService? walkingRouteService;
  final AppNavigationController? navigationController;

  @override
  State<MobileAppShell> createState() => _MobileAppShellState();
}

class _MobileAppShellState extends State<MobileAppShell> {
  final GlobalKey<MobileMapTabState> _mapTabKey =
      GlobalKey<MobileMapTabState>();
  final LocalPlacesStorage _localStorage = const LocalPlacesStorage();

  late final PlacesApiService _apiService;
  late final bool _ownsApiService;
  late final LocationService _locationService;

  int _selectedIndex = 0;
  MobilePlacesMode _placesMode = MobilePlacesMode.all;

  List<HistoricalPlace> _serverPlaces = const [];
  List<HistoricalPlace> _customPlaces = const [];
  List<HistoricalPlace> _places = const [];
  bool _isLoading = true;
  bool _isOfflineCache = false;
  bool _offlineBannerDismissed = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _ownsApiService = widget.apiService == null;
    _apiService = widget.apiService ?? PlacesApiService();
    _locationService = widget.locationService ?? const LocationService();
    final nav = widget.navigationController;
    if (nav != null) {
      _selectedIndex = nav.current.mobileTabIndex;
      _placesMode = nav.current.nearbyMode
          ? MobilePlacesMode.nearby
          : MobilePlacesMode.all;
      nav.addListener(_syncFromNavigation);
    }
    _loadPlaces();
  }

  @override
  void didUpdateWidget(covariant MobileAppShell oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.navigationController != widget.navigationController) {
      oldWidget.navigationController?.removeListener(_syncFromNavigation);
      widget.navigationController?.addListener(_syncFromNavigation);
      _syncFromNavigation();
    }
  }

  @override
  void dispose() {
    widget.navigationController?.removeListener(_syncFromNavigation);
    if (_ownsApiService) {
      _apiService.dispose();
    }
    super.dispose();
  }

  void _syncFromNavigation() {
    final nav = widget.navigationController;
    if (nav == null || !mounted) return;
    final route = nav.current;
    if (route.isAdmin) return;

    final targetIndex = route.mobileTabIndex;
    final targetMode =
        route.nearbyMode ? MobilePlacesMode.nearby : MobilePlacesMode.all;

    if (_selectedIndex != targetIndex || _placesMode != targetMode) {
      setState(() {
        _selectedIndex = targetIndex;
        _placesMode = targetMode;
      });
    }

    if (targetIndex == 1) {
      _syncMapPlaceFromRoute(route.placeId);
    }
  }

  void _syncMapPlaceFromRoute(String? placeId) {
    final mapState = _mapTabKey.currentState;
    if (mapState == null) return;
    if (placeId == null) {
      mapState.clearSelectedPlace(notifyRouter: false);
    } else {
      mapState.selectPlaceById(placeId, notifyRouter: false);
    }
  }

  void _selectTab(int index, {bool? nearbyMode}) {
    final nextMode = nearbyMode != null
        ? (nearbyMode ? MobilePlacesMode.nearby : MobilePlacesMode.all)
        : _placesMode;
    setState(() {
      _selectedIndex = index;
      _placesMode = nextMode;
    });
    widget.navigationController?.setMobileTab(
      index,
      nearbyMode: nextMode == MobilePlacesMode.nearby,
      clearPlaceId: index != 1,
    );
  }

  List<HistoricalPlace> _mergeAndSort(
    List<HistoricalPlace> server,
    List<HistoricalPlace> custom,
  ) {
    final merged = [...server, ...custom];
    merged.sort((a, b) => a.stopNumber.compareTo(b.stopNumber));
    return merged;
  }

  Future<void> _loadPlaces() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    final customPlaces = await _localStorage.loadCustomPlaces();

    try {
      final serverPlaces = await _apiService.fetchPlaces();
      if (!mounted) return;
      setState(() {
        _serverPlaces = serverPlaces;
        _customPlaces = customPlaces;
        _places = _mergeAndSort(serverPlaces, customPlaces);
        _isOfflineCache = _apiService.lastFetchFromCache;
        if (!_isOfflineCache) {
          _offlineBannerDismissed = false;
        }
        _isLoading = false;
      });
      final route = widget.navigationController?.current;
      if (route != null && route.isMap && route.placeId != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            _syncMapPlaceFromRoute(route.placeId);
          }
        });
      }
    } on PlacesApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _customPlaces = customPlaces;
        _places = _mergeAndSort(const [], customPlaces);
        _isLoading = false;
        _errorMessage = e.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _customPlaces = customPlaces;
        _places = _mergeAndSort(const [], customPlaces);
        _isLoading = false;
        _errorMessage = 'Tarihî yerler yüklenirken bir hata oluştu.';
      });
    }
  }

  Future<void> _deleteCustomPlace(HistoricalPlace place) async {
    final updatedCustom =
        _customPlaces.where((p) => p.id != place.id).toList();
    setState(() {
      _customPlaces = updatedCustom;
      _places = _mergeAndSort(_serverPlaces, updatedCustom);
    });
    await _localStorage.saveCustomPlaces(updatedCustom);
  }

  void _openPlaceOnMap(
    HistoricalPlace place, {
    LatLng? userLocation,
  }) {
    setState(() => _selectedIndex = 1);
    widget.navigationController?.setMobileTab(1, placeId: place.id);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _mapTabKey.currentState?.focusPlace(
        place,
        showRoute: true,
        userLocation: userLocation,
        notifyRouter: false,
      );
    });
  }

  void _openCategoryOnMap(PlaceCategory category) {
    _selectTab(1);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _mapTabKey.currentState?.applyCategoryFilter(category);
    });
  }

  void _startGuidedRoute() {
    final firstId = _places.isNotEmpty ? _places.first.id : null;
    setState(() => _selectedIndex = 1);
    widget.navigationController?.setMobileTab(
      1,
      placeId: firstId,
      clearPlaceId: firstId == null,
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _mapTabKey.currentState?.startGuidedRoute(notifyRouter: false);
    });
  }

  void _startCustomRoute(List<String> placeIds) {
    final byId = {for (final p in _places) p.id: p};
    for (final id in placeIds) {
      final place = byId[id];
      if (place != null) {
        _openPlaceOnMap(place);
        return;
      }
    }
    _startGuidedRoute();
  }

  void _openPlacesTab({required MobilePlacesMode mode}) {
    _selectTab(2, nearbyMode: mode == MobilePlacesMode.nearby);
  }

  void _openArTestMenu() {
    if (widget.authController?.isAdminOrModerator != true) return;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ArTestMenuScreen(
          places: _places,
          apiService: _apiService,
          locationService: _locationService,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return Scaffold(
      body: Stack(
        children: [
          IndexedStack(
            index: _selectedIndex,
            children: [
              MobileDiscoverTab(
                places: _places,
                isLoading: _isLoading,
                errorMessage: _errorMessage,
                authController: widget.authController,
                enableNetworkTiles: widget.enableNetworkTiles,
                onRefresh: _loadPlaces,
                onOpenMap: () => _selectTab(1),
                onStartRoute: _startGuidedRoute,
                onOpenCustomRoute: _startCustomRoute,
                onOpenNearby: () =>
                    _openPlacesTab(mode: MobilePlacesMode.nearby),
                onOpenCategoryOnMap: _openCategoryOnMap,
                onSelectPlace: (place) => _openPlaceOnMap(place),
                onOpenAllPlaces: () =>
                    _openPlacesTab(mode: MobilePlacesMode.all),
                onOpenProfile: () => _selectTab(3),
              ),
              MobileMapTab(
                key: _mapTabKey,
                places: _places,
                isLoading: _isLoading,
                errorMessage: _errorMessage,
                onRetry: _loadPlaces,
                enableNetworkTiles: widget.enableNetworkTiles,
                walkingRouteService: widget.walkingRouteService,
                locationService: _locationService,
                onDeleteCustomPlace: _deleteCustomPlace,
                onOpenMainMenu: () => _selectTab(0),
                onSelectedPlaceChanged: (placeId, {required replace}) {
                  widget.navigationController?.setSelectedMapPlace(
                    placeId,
                    replace: replace,
                  );
                },
              ),
              MobilePlacesTab(
                places: _places,
                isLoading: _isLoading,
                errorMessage: _errorMessage,
                locationService: _locationService,
                mode: _placesMode,
                onModeChanged: (mode) =>
                    _selectTab(2, nearbyMode: mode == MobilePlacesMode.nearby),
                onRefresh: _loadPlaces,
                onSelectPlace: (place, {userLocation}) => _openPlaceOnMap(
                  place,
                  userLocation: userLocation,
                ),
              ),
              MobileProfileTab(
                authController: widget.authController,
                onOpenArTestMenu: _openArTestMenu,
              ),
            ],
          ),
          if (_isOfflineCache && !_offlineBannerDismissed)
            Positioned(
              left: 12,
              right: 12,
              top: 0,
              child: SafeArea(
                bottom: false,
                child: Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Material(
                    key: const ValueKey('mobile_offline_cache_banner'),
                    color: AppColors.navy.withValues(alpha: 0.92),
                    borderRadius: BorderRadius.circular(12),
                    elevation: 4,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 7,
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.cloud_off_rounded,
                            color: AppColors.skyBlue,
                            size: 16,
                          ),
                          const SizedBox(width: 8),
                          const Expanded(
                            child: Text(
                              'Çevrimdışı mod — son kaydedilen duraklar gösteriliyor.',
                              style: TextStyle(
                                color: AppColors.white,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(
                              minWidth: 26,
                              minHeight: 26,
                            ),
                            tooltip: 'Yenile',
                            onPressed: _loadPlaces,
                            icon: const Icon(
                              Icons.refresh_rounded,
                              color: AppColors.skyBlue,
                              size: 16,
                            ),
                          ),
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(
                              minWidth: 26,
                              minHeight: 26,
                            ),
                            tooltip: 'Gizle',
                            onPressed: () => setState(
                              () => _offlineBannerDismissed = true,
                            ),
                            icon: const Icon(
                              Icons.close_rounded,
                              color: AppColors.softSky,
                              size: 16,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
      // Harita sekmesindeyken en alttaki sekme çubuğu gizlenir;
      // ana menüye dönüş harita üzerindeki yüzen butonla sağlanır.
      bottomNavigationBar: _selectedIndex == 1
          ? null
          : Container(
        decoration: BoxDecoration(
          color: palette.navBarBg,
          border: Border(top: BorderSide(color: palette.navBarBorder)),
        ),
        child: NavigationBarTheme(
          data: NavigationBarThemeData(
            backgroundColor: palette.navBarBg,
            surfaceTintColor: Colors.transparent,
            indicatorColor: Colors.white.withValues(alpha: 0.14),
            iconTheme: WidgetStateProperty.resolveWith((states) {
              if (states.contains(WidgetState.selected)) {
                return IconThemeData(color: palette.skyAccent);
              }
              return IconThemeData(
                color: AppColors.softSky.withValues(alpha: 0.78),
              );
            }),
            labelTextStyle: WidgetStateProperty.resolveWith((states) {
              if (states.contains(WidgetState.selected)) {
                return const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: AppColors.white,
                );
              }
              return TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: AppColors.softSky.withValues(alpha: 0.78),
              );
            }),
          ),
          child: NavigationBar(
            key: const ValueKey('mobile_bottom_nav'),
            selectedIndex: _selectedIndex,
            height: 66,
            onDestinationSelected: _selectTab,
            destinations: const [
              NavigationDestination(
                icon: Icon(Icons.explore_outlined),
                selectedIcon: Icon(Icons.explore_rounded),
                label: 'Keşfet',
              ),
              NavigationDestination(
                icon: Icon(Icons.map_outlined),
                selectedIcon: Icon(Icons.map_rounded),
                label: 'Harita',
              ),
              NavigationDestination(
                icon: Icon(Icons.location_city_outlined),
                selectedIcon: Icon(Icons.location_city_rounded),
                label: 'Duraklar',
              ),
              NavigationDestination(
                icon: Icon(Icons.person_outline),
                selectedIcon: Icon(Icons.person),
                label: 'Profil',
              ),
            ],
          ),
        ),
      ),
    );
  }
}
