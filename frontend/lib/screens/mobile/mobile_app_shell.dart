import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';

import '../../models/historical_place.dart';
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
  });

  final bool enableNetworkTiles;
  final PlacesApiService? apiService;
  final AuthController? authController;
  final LocationService? locationService;
  final WalkingRouteService? walkingRouteService;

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
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _ownsApiService = widget.apiService == null;
    _apiService = widget.apiService ?? PlacesApiService();
    _locationService = widget.locationService ?? const LocationService();
    _loadPlaces();
  }

  @override
  void dispose() {
    if (_ownsApiService) {
      _apiService.dispose();
    }
    super.dispose();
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
        _isLoading = false;
      });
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
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _mapTabKey.currentState?.focusPlace(
        place,
        showRoute: true,
        userLocation: userLocation,
      );
    });
  }

  void _openCategoryOnMap(PlaceCategory category) {
    setState(() => _selectedIndex = 1);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _mapTabKey.currentState?.applyCategoryFilter(category);
    });
  }

  void _startGuidedRoute() {
    setState(() => _selectedIndex = 1);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _mapTabKey.currentState?.startGuidedRoute();
    });
  }

  void _openPlacesTab({required MobilePlacesMode mode}) {
    setState(() {
      _placesMode = mode;
      _selectedIndex = 2;
    });
  }

  void _openArTestMenu() {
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
      body: IndexedStack(
        index: _selectedIndex,
        children: [
          MobileDiscoverTab(
            places: _places,
            isLoading: _isLoading,
            errorMessage: _errorMessage,
            authController: widget.authController,
            onRefresh: _loadPlaces,
            onOpenMap: () => setState(() => _selectedIndex = 1),
            onStartRoute: _startGuidedRoute,
            onOpenNearby: () =>
                _openPlacesTab(mode: MobilePlacesMode.nearby),
            onOpenArMenu: _openArTestMenu,
            onOpenCategoryOnMap: _openCategoryOnMap,
            onSelectPlace: (place) => _openPlaceOnMap(place),
            onOpenAllPlaces: () =>
                _openPlacesTab(mode: MobilePlacesMode.all),
            onOpenProfile: () => setState(() => _selectedIndex = 3),
          ),
          MobileMapTab(
            key: _mapTabKey,
            places: _places,
            isLoading: _isLoading,
            errorMessage: _errorMessage,
            onRetry: _loadPlaces,
            enableNetworkTiles: widget.enableNetworkTiles,
            walkingRouteService: widget.walkingRouteService,
            onDeleteCustomPlace: _deleteCustomPlace,
            onOpenMainMenu: () => setState(() => _selectedIndex = 0),
            onOpenArMenu: _openArTestMenu,
          ),
          MobilePlacesTab(
            places: _places,
            isLoading: _isLoading,
            errorMessage: _errorMessage,
            locationService: _locationService,
            mode: _placesMode,
            onModeChanged: (mode) => setState(() => _placesMode = mode),
            onRefresh: _loadPlaces,
            onSelectPlace: (place, {userLocation}) => _openPlaceOnMap(
              place,
              userLocation: userLocation,
            ),
          ),
          MobileProfileTab(
            authController: widget.authController,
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
            onDestinationSelected: (idx) =>
                setState(() => _selectedIndex = idx),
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
