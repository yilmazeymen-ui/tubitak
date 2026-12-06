import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../config/map_config.dart';
import '../models/historical_place.dart';
import '../services/app_router.dart';
import '../services/auth_controller.dart';
import '../services/local_places_storage.dart';
import '../services/location_service.dart';
import '../services/places_api_service.dart';
import '../services/theme_controller.dart';
import '../services/walking_route_service.dart';
import '../theme/app_theme.dart';
import '../utils/place_clustering.dart';
import '../widgets/add_place_dialog.dart';
import '../widgets/custom_route_builder_dialog.dart';
import '../widgets/map_overlay_controls.dart';
import '../widgets/place_cluster_marker.dart';
import '../widgets/place_detail_panel.dart';
import '../widgets/place_marker.dart';
import '../widgets/place_symbol.dart';
import '../widgets/vector_icons.dart';

class MapHomeScreen extends StatefulWidget {
  const MapHomeScreen({
    super.key,
    this.apiService,
    this.authController,
    this.navigationController,
    this.walkingRouteService,
    this.locationService,
    this.enableNetworkTiles = true,
    this.enableAddLocation = false,
    this.initialShowRoute = true,
    this.autoSelectFirstStop = false,
    this.initialPlaceId,
    this.userLocation,
    this.initialCustomRoutePlaceIds,
    this.onBackToMenu,
  });

  final PlacesApiService? apiService;
  final AuthController? authController;
  final AppNavigationController? navigationController;
  final WalkingRouteService? walkingRouteService;
  final LocationService? locationService;

  /// Widget testlerinde ağ isteği yapmamak için `false` verilebilir.
  final bool enableNetworkTiles;

  /// Yeni konum ekleme akışı şimdilik kapalıdır (`false`).
  final bool enableAddLocation;
  final bool initialShowRoute;
  final bool autoSelectFirstStop;
  final String? initialPlaceId;
  final LatLng? userLocation;

  /// Kullanıcının "Rota Oluştur!" ile seçtiği sıralı durak kimlikleri.
  final List<String>? initialCustomRoutePlaceIds;
  final VoidCallback? onBackToMenu;

  @override
  State<MapHomeScreen> createState() => _MapHomeScreenState();
}

class _MapHomeScreenState extends State<MapHomeScreen>
    with TickerProviderStateMixin {
  final MapController _mapController = MapController();
  final TextEditingController _searchController = TextEditingController();

  late final PlacesApiService _apiService;
  late final bool _ownsApiService;
  late final WalkingRouteService _walkingRouteService;
  late final bool _ownsWalkingRouteService;
  late final LocationService _locationService;
  final LocalPlacesStorage _localStorage = const LocalPlacesStorage();

  StreamSubscription<LatLng>? _liveLocationSub;
  LatLng? _liveUserLocation;
  LatLng? get _effectiveUserLocation => _liveUserLocation ?? widget.userLocation;

  String? _resolvedRouteKey;
  String? _pendingRouteKey;
  List<LatLng> _resolvedRoutePoints = const [];
  int _routeRequestSeq = 0;

  bool get _shouldUseStreetRouting =>
      widget.walkingRouteService != null || widget.enableNetworkTiles;

  List<HistoricalPlace> _serverPlaces = const [];
  List<HistoricalPlace> _customPlaces = const [];
  List<HistoricalPlace> _places = const [];
  bool _isLoading = true;
  String? _errorMessage;

  MapLayerMode _layerMode = MapLayerMode.satellite;
  late bool _showRoute;
  List<String> _activeCustomRouteIds = const [];
  PlaceCategory? _selectedCategory;
  bool? _categoryPanelExpanded;
  String _searchQuery = '';
  HistoricalPlace? _selectedPlace;
  String? _hoveredPlaceId;
  bool _initialSelectionApplied = false;

  bool _isPickingLocation = false;
  LatLng? _pendingPinLocation;

  static const double _initialZoom = 15.2;
  static const double _minZoom = 11.0;
  static const double _maxZoom = 18.5;

  double _currentZoom = _initialZoom;

  @override
  void initState() {
    super.initState();
    _showRoute = widget.initialShowRoute;
    _activeCustomRouteIds = List<String>.unmodifiable(
      widget.initialCustomRoutePlaceIds ?? const [],
    );
    _ownsApiService = widget.apiService == null;
    _apiService = widget.apiService ?? PlacesApiService();
    _ownsWalkingRouteService = widget.walkingRouteService == null;
    _walkingRouteService = widget.walkingRouteService ?? WalkingRouteService();
    _locationService = widget.locationService ?? const LocationService();
    _liveUserLocation = widget.userLocation;
    widget.navigationController?.addListener(_syncPlaceFromNavigation);
    _loadPlaces();
    unawaited(_startSilentLocationTracking());
  }

  Future<void> _startSilentLocationTracking() async {
    try {
      final stream = await _locationService.watchLocation();
      if (!mounted) return;
      await _liveLocationSub?.cancel();
      _liveLocationSub = stream.listen(
        (pos) {
          if (!mounted) return;
          setState(() => _liveUserLocation = pos);
        },
        onError: (_) {},
      );
      try {
        final current = await _locationService.getCurrentLocation();
        if (!mounted) return;
        setState(() => _liveUserLocation = current);
      } catch (_) {}
    } catch (_) {
      // İzin verilmezse veya cihaz konum sağlamıyorsa sessizce geç.
    }
  }

  @override
  void didUpdateWidget(covariant MapHomeScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.navigationController != widget.navigationController) {
      oldWidget.navigationController?.removeListener(_syncPlaceFromNavigation);
      widget.navigationController?.addListener(_syncPlaceFromNavigation);
    }
  }

  void _syncPlaceFromNavigation() {
    final nav = widget.navigationController;
    if (nav == null || !mounted || !nav.current.isMap) return;
    final targetId = nav.current.placeId;
    if (targetId == null) {
      if (_selectedPlace != null) {
        setState(() => _selectedPlace = null);
      }
      return;
    }
    if (_selectedPlace?.id == targetId) return;
    for (final p in _places) {
      if (p.id == targetId) {
        setState(() => _selectedPlace = p);
        _animatedMapMove(p.coordinates, 16.5);
        return;
      }
    }
  }

  List<HistoricalPlace> _mergeAndSortPlaces(
    List<HistoricalPlace> server,
    List<HistoricalPlace> custom,
  ) {
    final combined = [...server, ...custom];
    combined.sort((a, b) => a.stopNumber.compareTo(b.stopNumber));
    return combined;
  }

  int get _nextSuggestedStopNumber {
    if (_places.isEmpty) return 1;
    var maxStop = 0;
    for (final p in _places) {
      if (p.stopNumber > maxStop) maxStop = p.stopNumber;
    }
    return maxStop + 1;
  }

  Future<void> _loadPlaces() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    final savedCustom = await _localStorage.loadCustomPlaces();

    try {
      final fetchedPlaces = await _apiService.fetchPlaces();
      if (!mounted) return;

      final merged = _mergeAndSortPlaces(fetchedPlaces, savedCustom);

      HistoricalPlace? autoSelected;
      if (!_initialSelectionApplied && merged.isNotEmpty) {
        _initialSelectionApplied = true;
        if (widget.initialPlaceId != null) {
          for (final place in merged) {
            if (place.id == widget.initialPlaceId) {
              autoSelected = place;
              break;
            }
          }
        } else if (widget.autoSelectFirstStop) {
          if (_activeCustomRouteIds.isNotEmpty) {
            final byId = {for (final p in merged) p.id: p};
            for (final id in _activeCustomRouteIds) {
              if (byId[id] != null) {
                autoSelected = byId[id];
                break;
              }
            }
          }
          autoSelected ??= merged.first;
        }
      }

      setState(() {
        _serverPlaces = fetchedPlaces;
        _customPlaces = savedCustom;
        _places = merged;
        _isLoading = false;
        if (autoSelected != null) {
          _selectedPlace = autoSelected;
        } else if (_selectedPlace != null &&
            !merged.any((p) => p.id == _selectedPlace!.id)) {
          _selectedPlace = null;
        }
      });

      if (autoSelected != null) {
        final target = autoSelected.coordinates;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            _animatedMapMove(target, 16.5);
          }
        });
      }
    } on PlacesApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _customPlaces = savedCustom;
        _places = _mergeAndSortPlaces(const [], savedCustom);
        _isLoading = false;
        _errorMessage = e.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _customPlaces = savedCustom;
        _places = _mergeAndSortPlaces(const [], savedCustom);
        _isLoading = false;
        _errorMessage = 'Veriler yüklenirken beklenmeyen bir hata oluştu.';
      });
    }
  }

  void _toggleLocationPickingMode() {
    setState(() {
      _isPickingLocation = !_isPickingLocation;
      _pendingPinLocation = null;
      if (_isPickingLocation) {
        _selectedPlace = null;
      }
    });
  }

  Future<void> _handlePickedMapPoint(LatLng point) async {
    setState(() {
      _isPickingLocation = false;
      _pendingPinLocation = point;
    });

    final created = await showDialog<HistoricalPlace>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => AddPlaceDialog(
        coordinates: point,
        suggestedStopNumber: _nextSuggestedStopNumber,
        onRepickOnMap: () {
          setState(() {
            _pendingPinLocation = null;
            _isPickingLocation = true;
          });
        },
      ),
    );

    if (!mounted) return;

    if (created == null) {
      setState(() => _pendingPinLocation = null);
      return;
    }

    final updatedCustom = [..._customPlaces, created];
    final merged = _mergeAndSortPlaces(_serverPlaces, updatedCustom);

    setState(() {
      _customPlaces = updatedCustom;
      _places = merged;
      _pendingPinLocation = null;
      _selectedCategory = null;
      _selectedPlace = created;
      _errorMessage = null;
    });

    await _localStorage.saveCustomPlaces(updatedCustom);
    if (!mounted) return;

    _animatedMapMove(created.coordinates, 16.5);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          '"${created.name}" (${created.stopNumber}. durak) haritaya eklendi.',
        ),
        backgroundColor: AppColors.navy,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _deleteCustomPlace(HistoricalPlace place) async {
    final updatedCustom =
        _customPlaces.where((p) => p.id != place.id).toList();
    final merged = _mergeAndSortPlaces(_serverPlaces, updatedCustom);

    setState(() {
      _customPlaces = updatedCustom;
      _places = merged;
      if (_selectedPlace?.id == place.id) {
        _selectedPlace = null;
      }
    });

    await _localStorage.saveCustomPlaces(updatedCustom);
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('"${place.name}" haritadan kaldırıldı.'),
        backgroundColor: AppColors.navy,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  List<HistoricalPlace> get _routeScopedPlaces {
    if (_activeCustomRouteIds.isEmpty) return _places;
    final byId = {for (final p in _places) p.id: p};
    final ordered = <HistoricalPlace>[];
    for (final id in _activeCustomRouteIds) {
      final place = byId[id];
      if (place != null) {
        ordered.add(place);
      }
    }
    return ordered.isEmpty ? _places : ordered;
  }

  List<HistoricalPlace> get _categoryPlaces {
    final base = _routeScopedPlaces;
    if (_selectedCategory == null) return base;
    return base
        .where((place) => place.category == _selectedCategory)
        .toList(growable: false);
  }

  /// Kategori filtresi veya kişisel rota etkinken durakları 1, 2, 3... şeklinde numaralandırır.
  Map<String, int> get _displayStopNumbers {
    if (_selectedCategory == null && _activeCustomRouteIds.isEmpty) {
      return {for (final place in _places) place.id: place.stopNumber};
    }
    final scoped = _categoryPlaces;
    return {
      for (var i = 0; i < scoped.length; i++) scoped[i].id: i + 1,
    };
  }

  Future<void> _openEditCustomRouteDialog() async {
    if (_places.isEmpty) return;
    final updatedIds = await showDialog<List<String>>(
      context: context,
      builder: (_) => CustomRouteBuilderDialog(
        places: _places,
        initialSelectedIds: _activeCustomRouteIds,
        allowNetworkPhotos: widget.enableNetworkTiles,
      ),
    );
    if (!mounted || updatedIds == null || updatedIds.isEmpty) return;
    setState(() {
      _activeCustomRouteIds = List<String>.unmodifiable(updatedIds);
      _selectedCategory = null;
      _showRoute = true;
      final scoped = _routeScopedPlaces;
      if (scoped.isNotEmpty) {
        _selectedPlace = scoped.first;
      }
    });
    final scoped = _routeScopedPlaces;
    if (scoped.isNotEmpty) {
      _animatedMapMove(scoped.first.coordinates, 15.8);
    }
  }

  void _clearCustomRoute() {
    setState(() {
      _activeCustomRouteIds = const [];
    });
  }

  Map<PlaceCategory, int> get _categoryCounts {
    final counts = {for (final category in PlaceCategory.values) category: 0};
    for (final place in _places) {
      counts[place.category] = (counts[place.category] ?? 0) + 1;
    }
    return counts;
  }

  void _selectCategory(PlaceCategory? category, {required bool isWide}) {
    setState(() {
      _selectedCategory = category;
      if (category != null &&
          _selectedPlace != null &&
          _selectedPlace!.category != category) {
        _selectedPlace = null;
      }
      if (!isWide) {
        _categoryPanelExpanded = false;
      }
    });

    if (category == null) {
      _animatedMapMove(canakkaleCenter, _initialZoom);
      return;
    }

    final targets = _categoryPlaces;
    if (targets.isEmpty) return;
    _fitPlacesOnMap(targets);
  }

  void _fitPlacesOnMap(List<HistoricalPlace> targets) {
    if (targets.length == 1) {
      _animatedMapMove(targets.first.coordinates, 15.8);
      return;
    }

    var minLat = targets.first.coordinates.latitude;
    var maxLat = minLat;
    var minLng = targets.first.coordinates.longitude;
    var maxLng = minLng;
    for (final p in targets.skip(1)) {
      if (p.coordinates.latitude < minLat) minLat = p.coordinates.latitude;
      if (p.coordinates.latitude > maxLat) maxLat = p.coordinates.latitude;
      if (p.coordinates.longitude < minLng) minLng = p.coordinates.longitude;
      if (p.coordinates.longitude > maxLng) maxLng = p.coordinates.longitude;
    }

    final centerLat = (minLat + maxLat) / 2.0;
    final centerLng = (minLng + maxLng) / 2.0;
    final latSpan = (maxLat - minLat).abs();
    final lngSpan = (maxLng - minLng).abs();
    final size = MediaQuery.sizeOf(context);
    final usableWidth = math.max(240.0, size.width * 0.45);
    final usableHeight = math.max(240.0, size.height * 0.50);
    final cosLat = math.cos(centerLat * math.pi / 180.0).clamp(0.2, 1.0);

    final zoomX = lngSpan > 1e-5
        ? math.log((usableWidth * 360.0) / (256.0 * lngSpan)) / math.ln2
        : 16.0;
    final zoomY = latSpan > 1e-5
        ? math.log((usableHeight * 180.0 * cosLat) / (256.0 * latSpan)) /
            math.ln2
        : 16.0;
    final targetZoom = math.min(zoomX, zoomY).clamp(12.2, 16.0);

    _animatedMapMove(LatLng(centerLat, centerLng), targetZoom);
  }

  List<HistoricalPlace> get _filteredPlaces {
    final query = _searchQuery.trim().toLowerCase();
    return _categoryPlaces.where((place) {
      final matchesQuery = query.isEmpty ||
          place.name.toLowerCase().contains(query) ||
          place.subtitle.toLowerCase().contains(query) ||
          place.category.label.toLowerCase().contains(query) ||
          place.era.label.toLowerCase().contains(query);
      return matchesQuery;
    }).toList();
  }

  void _startWalkingRouteFetch(List<LatLng> waypoints, String routeKey) {
    _pendingRouteKey = routeKey;
    final requestId = ++_routeRequestSeq;
    _walkingRouteService.fetchWalkingRoute(waypoints).then((result) {
      if (!mounted || requestId != _routeRequestSeq) return;
      setState(() {
        _pendingRouteKey = null;
        _resolvedRouteKey = routeKey;
        _resolvedRoutePoints = result.points;
      });
    });
  }

  @override
  void dispose() {
    _liveLocationSub?.cancel();
    widget.navigationController?.removeListener(_syncPlaceFromNavigation);
    if (_ownsApiService) {
      _apiService.dispose();
    }
    if (_ownsWalkingRouteService) {
      _walkingRouteService.dispose();
    }
    _searchController.dispose();
    _mapController.dispose();
    super.dispose();
  }

  void _animatedMapMove(LatLng destLocation, double destZoom) {
    final camera = _mapController.camera;
    final latTween = Tween<double>(
      begin: camera.center.latitude,
      end: destLocation.latitude,
    );
    final lngTween = Tween<double>(
      begin: camera.center.longitude,
      end: destLocation.longitude,
    );
    final zoomTween = Tween<double>(
      begin: camera.zoom,
      end: destZoom.clamp(_minZoom, _maxZoom),
    );

    final controller = AnimationController(
      duration: const Duration(milliseconds: 480),
      vsync: this,
    );
    final animation = CurvedAnimation(
      parent: controller,
      curve: Curves.easeInOutCubic,
    );

    controller.addListener(() {
      _mapController.move(
        LatLng(latTween.evaluate(animation), lngTween.evaluate(animation)),
        zoomTween.evaluate(animation),
      );
    });

    animation.addStatusListener((status) {
      if (status == AnimationStatus.completed ||
          status == AnimationStatus.dismissed) {
        controller.dispose();
      }
    });

    controller.forward();
  }

  void _selectPlace(
    HistoricalPlace place, {
    bool closeSearch = false,
    bool replaceHistory = false,
  }) {
    final hadSelection = _selectedPlace != null;
    setState(() {
      _selectedPlace = place;
      if (closeSearch) {
        _searchQuery = '';
        _searchController.clear();
      }
    });

    widget.navigationController?.setSelectedMapPlace(
      place.id,
      replace: replaceHistory || hadSelection,
    );

    final targetZoom = _mapController.camera.zoom < 16.2
        ? 16.5
        : _mapController.camera.zoom;
    _animatedMapMove(place.coordinates, targetZoom);
  }

  void _clearSelectedPlace() {
    if (_selectedPlace == null) return;
    setState(() => _selectedPlace = null);
    widget.navigationController?.setSelectedMapPlace(null, replace: true);
  }

  void _stepToAdjacentPlace(int delta) {
    final list = _filteredPlaces.isNotEmpty ? _filteredPlaces : _places;
    if (list.isEmpty) return;

    final currentIdx = _selectedPlace == null
        ? 0
        : list.indexWhere((p) => p.id == _selectedPlace!.id);
    final nextIdx =
        ((currentIdx == -1 ? 0 : currentIdx) + delta + list.length) %
            list.length;
    _selectPlace(list[nextIdx], replaceHistory: true);
  }

  void _zoomBy(double delta) {
    final camera = _mapController.camera;
    _animatedMapMove(camera.center, camera.zoom + delta);
  }

  void _resetCenter() {
    _animatedMapMove(canakkaleCenter, _initialZoom);
  }

  void _handleClusterTap(PlaceCluster cluster) {
    if (_isPickingLocation) {
      _handlePickedMapPoint(cluster.center);
      return;
    }

    final b = cluster.bounds;
    final latSpan = (b.maxLat - b.minLat).abs();
    final lngSpan = (b.maxLng - b.minLng).abs();

    // Zaten en yakın seviyeye yakınsak veya duraklar aynı noktadaysa liste aç.
    if (_currentZoom >= _maxZoom - 0.35 ||
        (latSpan < 0.00012 && lngSpan < 0.00012)) {
      _showClusterPlacesDialog(cluster);
      return;
    }

    final size = MediaQuery.sizeOf(context);
    final usableWidth = math.max(240.0, size.width * 0.52);
    final usableHeight = math.max(240.0, size.height * 0.52);
    final centerLat = (b.minLat + b.maxLat) / 2.0;
    final centerLng = (b.minLng + b.maxLng) / 2.0;
    final cosLat = math.cos(centerLat * math.pi / 180.0).clamp(0.2, 1.0);

    final zoomX = lngSpan > 1e-6
        ? math.log((usableWidth * 360.0) / (256.0 * lngSpan)) / math.ln2
        : _maxZoom;
    final zoomY = latSpan > 1e-6
        ? math.log((usableHeight * 180.0 * cosLat) / (256.0 * latSpan)) /
            math.ln2
        : _maxZoom;
    final fittedZoom = math.min(zoomX, zoomY).clamp(_minZoom, _maxZoom);
    final targetZoom =
        math.max(_currentZoom + 1.35, fittedZoom).clamp(_minZoom, _maxZoom);

    _animatedMapMove(LatLng(centerLat, centerLng), targetZoom);
  }

  void _showClusterPlacesDialog(PlaceCluster cluster) {
    final displayStopNumbers = _displayStopNumbers;
    showDialog<void>(
      context: context,
      builder: (dialogContext) {
        final palette = dialogContext.palette;
        return Dialog(
          backgroundColor: palette.cardSurface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(22),
            side: BorderSide(color: palette.border),
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420, maxHeight: 500),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 16, 10, 12),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: palette.primary.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(
                          Icons.layers_rounded,
                          color: palette.primary,
                          size: 20,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Bu Bölgedeki Duraklar',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                                color: palette.heading,
                              ),
                            ),
                            Text(
                              '${cluster.places.length} tarihî konum — incelemek için seçin',
                              style: TextStyle(
                                fontSize: 12,
                                color: palette.mutedInk,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.of(dialogContext).pop(),
                        icon: const Icon(Icons.close_rounded),
                      ),
                    ],
                  ),
                ),
                Divider(height: 1, color: palette.border),
                Flexible(
                  child: ListView.separated(
                    shrinkWrap: true,
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    itemCount: cluster.places.length,
                    separatorBuilder: (_, _) => Divider(
                      height: 1,
                      indent: 68,
                      color: palette.border,
                    ),
                    itemBuilder: (_, index) {
                      final place = cluster.places[index];
                      return ListTile(
                        leading: Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: place.category.color,
                            shape: BoxShape.circle,
                          ),
                          alignment: Alignment.center,
                          child: PlaceSymbol(
                            type: place.symbolType,
                            size: 20,
                            color: Colors.white,
                          ),
                        ),
                        title: Text(
                          '${displayStopNumbers[place.id] ?? place.stopNumber}. ${place.name}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: palette.heading,
                          ),
                        ),
                        subtitle: Text(
                          place.subtitle.isNotEmpty
                              ? place.subtitle
                              : place.category.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12,
                            color: palette.mutedInk,
                          ),
                        ),
                        trailing: Icon(
                          Icons.chevron_right_rounded,
                          color: palette.mutedInk,
                        ),
                        onTap: () {
                          Navigator.of(dialogContext).pop();
                          _selectPlace(place);
                        },
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  String _tileUrl({required bool isDark}) => resolveMapTileUrl(
        isSatellite: _layerMode == MapLayerMode.satellite,
        isDarkMode: isDark,
      );

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final themeController = ThemeScope.maybeOf(context);
    final isDark = palette.isDark;
    final screenWidth = MediaQuery.sizeOf(context).width;
    final isWide = screenWidth >= 860;
    final visiblePlaces = _filteredPlaces;
    final displayStopNumbers = _displayStopNumbers;
    final categoryCounts = _categoryCounts;
    final isCategoryExpanded = _categoryPanelExpanded ?? isWide;
    final selected = _selectedPlace;

    // Sokaklardan geçen gerçek yürüyüş rotası noktalarını belirle
    List<LatLng>? activeRoutePoints;
    if (_showRoute && visiblePlaces.length >= 2) {
      final waypoints =
          visiblePlaces.map((p) => p.coordinates).toList(growable: false);
      final routeKey = WalkingRouteService.buildCacheKey(waypoints);
      final cached = _walkingRouteService.getCached(waypoints);
      if (cached != null) {
        activeRoutePoints = cached.points;
      } else if (_resolvedRouteKey == routeKey &&
          _resolvedRoutePoints.length >= 2) {
        activeRoutePoints = _resolvedRoutePoints;
      } else if (!_shouldUseStreetRouting) {
        activeRoutePoints = waypoints;
      } else if (_pendingRouteKey != routeKey) {
        _startWalkingRouteFetch(waypoints, routeKey);
      }
    }
    final placeClusters = PlaceClusterer.cluster(
      places: visiblePlaces,
      zoom: _currentZoom,
    );
    // Seçili durağı ve fareyle üzerine gelinen durağı en üst katmanda çiz.
    final orderedClusters = List<PlaceCluster>.from(placeClusters);
    if (selected != null || _hoveredPlaceId != null) {
      int priority(PlaceCluster c) {
        if (_hoveredPlaceId != null &&
            c.places.any((p) => p.id == _hoveredPlaceId)) {
          return 2;
        }
        if (selected != null && c.places.any((p) => p.id == selected.id)) {
          return 1;
        }
        return 0;
      }

      orderedClusters.sort((a, b) => priority(a).compareTo(priority(b)));
    }

    final selectedIndex = selected == null
        ? -1
        : visiblePlaces.indexWhere((p) => p.id == selected.id);
    final navList = visiblePlaces.isNotEmpty ? visiblePlaces : _places;
    final effectiveIndex = selected == null || navList.isEmpty
        ? 0
        : (selectedIndex != -1
            ? selectedIndex
            : navList.indexWhere((p) => p.id == selected.id).clamp(
                  0,
                  navList.length - 1,
                ));

    return Scaffold(
      body: Stack(
        children: [
          // 1. Etkileşimli Harita Katmanı
          MouseRegion(
            cursor: _isPickingLocation
                ? SystemMouseCursors.precise
                : MouseCursor.defer,
            child: FlutterMap(
              mapController: _mapController,
              options: MapOptions(
                initialCenter: canakkaleCenter,
                initialZoom: _initialZoom,
                minZoom: _minZoom,
                maxZoom: _maxZoom,
                backgroundColor: palette.mapPlaceholderBg,
                cameraConstraint: CameraConstraint.contain(
                  bounds: LatLngBounds(
                    canakkaleSouthWestBound,
                    canakkaleNorthEastBound,
                  ),
                ),
                interactionOptions: const InteractionOptions(
                  flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
                ),
                onPositionChanged: (camera, _) {
                  final nextZoom = camera.zoom;
                  if ((nextZoom - _currentZoom).abs() < 0.08) return;
                  if (SchedulerBinding.instance.schedulerPhase ==
                      SchedulerPhase.persistentCallbacks) {
                    WidgetsBinding.instance.addPostFrameCallback((_) {
                      if (mounted && (nextZoom - _currentZoom).abs() >= 0.08) {
                        setState(() => _currentZoom = nextZoom);
                      }
                    });
                  } else if (mounted) {
                    setState(() => _currentZoom = nextZoom);
                  }
                },
                onTap: (_, latLng) {
                  if (_isPickingLocation) {
                    _handlePickedMapPoint(latLng);
                    return;
                  }
                  if (!isWide && _selectedPlace != null) {
                    setState(() => _selectedPlace = null);
                  }
                },
              ),
              children: [
                if (widget.enableNetworkTiles)
                  TileLayer(
                    key: ValueKey('${_layerMode.name}_${isDark ? 'dark' : 'light'}'),
                    urlTemplate: _tileUrl(isDark: isDark),
                    tileBuilder: resolveMapTileBuilder(
                      isSatellite: _layerMode == MapLayerMode.satellite,
                      isDarkMode: isDark,
                    ),
                    userAgentPackageName: 'tr.tubitak.adim_adim_canakkale',
                    maxNativeZoom: 19,
                  )
                else
                  ColoredBox(color: palette.mapPlaceholderBg),

                // Adım Adım Yürüyüş Rotası çizgisi (gerçek sokak & yaya yollarından)
                if (activeRoutePoints != null && activeRoutePoints.length >= 2)
                  PolylineLayer(
                    polylines: [
                      Polyline(
                        points: activeRoutePoints,
                        strokeWidth: 4.2,
                        color: AppColors.skyBlue.withValues(alpha: 0.95),
                        borderStrokeWidth: 2,
                        borderColor: AppColors.navy.withValues(alpha: 0.72),
                        strokeCap: StrokeCap.round,
                        strokeJoin: StrokeJoin.round,
                        pattern: StrokePattern.dashed(segments: const [9, 6]),
                      ),
                    ],
                  ),

                // Özel sembollü tarihi nokta marker'ları (uzaklaşınca küme) + geçici pin
                MarkerLayer(
                  markers: [
                    ...orderedClusters.map((cluster) {
                      if (cluster.isCluster) {
                        final containsSelected = selected != null &&
                            cluster.places.any((p) => p.id == selected.id);
                        return Marker(
                          key: ValueKey(
                            'cluster_${cluster.places.map((p) => p.id).join('_')}',
                          ),
                          point: cluster.center,
                          width: 164,
                          height: 60,
                          alignment: Alignment.center,
                          child: PlaceClusterMarkerWidget(
                            cluster: cluster,
                            containsSelected: containsSelected,
                            onTap: () => _handleClusterTap(cluster),
                          ),
                        );
                      }

                      final place = cluster.singlePlace;
                      final isSelected = selected?.id == place.id;
                      return Marker(
                        key: ValueKey('marker_${place.id}'),
                        point: place.coordinates,
                        width: 176,
                        height: 112,
                        alignment: Alignment.center,
                        child: PlaceMarkerWidget(
                          key: ValueKey('marker_widget_${place.id}'),
                          place: place,
                          isSelected: isSelected,
                          displayStopNumber:
                              displayStopNumbers[place.id] ?? place.stopNumber,
                          onHoverChanged: (hovered) {
                            if (hovered) {
                              if (_hoveredPlaceId != place.id) {
                                setState(() => _hoveredPlaceId = place.id);
                              }
                            } else if (_hoveredPlaceId == place.id) {
                              setState(() => _hoveredPlaceId = null);
                            }
                          },
                          onTap: () {
                            if (_isPickingLocation) {
                              _handlePickedMapPoint(place.coordinates);
                            } else {
                              _selectPlace(place);
                            }
                          },
                        ),
                      );
                    }),
                    if (_effectiveUserLocation != null)
                      Marker(
                        key: const ValueKey('user_location_marker'),
                        point: _effectiveUserLocation!,
                        width: 44,
                        height: 44,
                        alignment: Alignment.center,
                        child: Tooltip(
                          message: 'Mevcut Konumunuz',
                          child: Container(
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color:
                                  AppColors.primaryBlue.withValues(alpha: 0.22),
                            ),
                            alignment: Alignment.center,
                            child: Container(
                              width: 18,
                              height: 18,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: AppColors.primaryBlue,
                                border: Border.all(
                                  color: Colors.white,
                                  width: 3,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: AppColors.primaryBlue
                                        .withValues(alpha: 0.45),
                                    blurRadius: 8,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    if (_pendingPinLocation != null)
                      Marker(
                        point: _pendingPinLocation!,
                        width: 56,
                        height: 56,
                        alignment: Alignment.center,
                        child: Container(
                          decoration: BoxDecoration(
                            color: AppColors.primaryBlue,
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white, width: 3),
                            boxShadow: [
                              BoxShadow(
                                color: AppColors.primaryBlue
                                    .withValues(alpha: 0.45),
                                blurRadius: 14,
                              ),
                            ],
                          ),
                          child: const Icon(
                            Icons.add_location_alt_rounded,
                            color: Colors.white,
                            size: 28,
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),

          // Konum seçme modu üst bilgi çubuğu
          if (_isPickingLocation)
            Positioned(
              top: 16,
              left: 0,
              right: 0,
              child: SafeArea(
                child: Center(
                  child: Material(
                    color: AppColors.primaryBlue,
                    elevation: 10,
                    borderRadius: BorderRadius.circular(999),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(18, 10, 10, 10),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.touch_app_rounded,
                            color: Colors.white,
                            size: 20,
                          ),
                          const SizedBox(width: 10),
                          const Text(
                            'Haritada yeni konum eklemek istediğiniz noktaya tıklayın',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(width: 10),
                          TextButton(
                            onPressed: _toggleLocationPickingMode,
                            style: TextButton.styleFrom(
                              backgroundColor:
                                  Colors.white.withValues(alpha: 0.2),
                              foregroundColor: Colors.white,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(999),
                              ),
                            ),
                            child: const Text('İptal'),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),

          // 2. Üst-Sol: Sol Dikey Kategori Paneli
          Positioned(
            top: isWide ? 0 : 186,
            left: 0,
            bottom: 14,
            child: SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 14, 14, 0),
                child: Align(
                  alignment: Alignment.topLeft,
                  child: MapCategorySidebar(
                    isExpanded: isCategoryExpanded,
                    selectedCategory: _selectedCategory,
                    totalCount: _places.length,
                    categoryCounts: categoryCounts,
                    onToggleExpanded: () => setState(() {
                      _categoryPanelExpanded = !isCategoryExpanded;
                    }),
                    onCategorySelected: (category) =>
                        _selectCategory(category, isWide: isWide),
                  ),
                ),
              ),
            ),
          ),

          // 2a. Üst-Orta: Başlık ve Arama Çubuğu
          AnimatedPositioned(
            duration: const Duration(milliseconds: 240),
            curve: Curves.easeOutCubic,
            top: isWide ? 14 : 62,
            left: 16,
            right: isWide && selected != null ? 436 : 16,
            child: SafeArea(
              bottom: false,
              child: Align(
                alignment: Alignment.topCenter,
                child: TopMapBar(
                  searchController: _searchController,
                  searchQuery: _searchQuery,
                  matchingPlaces: visiblePlaces,
                  displayStopNumbers: displayStopNumbers,
                  onSearchChanged: (value) =>
                      setState(() => _searchQuery = value),
                  onClearSearch: () => setState(() {
                    _searchQuery = '';
                    _searchController.clear();
                  }),
                  onPlacePicked: (place) =>
                      _selectPlace(place, closeSearch: true),
                ),
              ),
            ),
          ),

          // 2b. Sağ Üst: Tema değiştirme ve "Ana Menüye Dön" ikon butonları
          if (widget.onBackToMenu != null || themeController != null)
            AnimatedPositioned(
              duration: const Duration(milliseconds: 240),
              curve: Curves.easeOutCubic,
              top: 16,
              right: isWide && selected != null ? 436 : 16,
              child: SafeArea(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (themeController != null) ...[
                      _MapThemeIconButton(
                        key: const ValueKey('desktop_map_theme_toggle'),
                        isDark: isDark,
                        onTap: themeController.toggleTheme,
                      ),
                      if (widget.onBackToMenu != null)
                        const SizedBox(width: 10),
                    ],
                    if (widget.onBackToMenu != null)
                      _MapHomeIconButton(
                        onTap: widget.onBackToMenu!,
                      ),
                  ],
                ),
              ),
            ),

          // 3b. Aktif Kişisel Rota Bilgi Bandı
          if (_activeCustomRouteIds.isNotEmpty)
            Positioned(
              left: isWide ? 286 : 16,
              right: isWide && selected != null ? 510 : 88,
              bottom: 24,
              child: SafeArea(
                top: false,
                child: Center(
                  child: Container(
                    key: const ValueKey('map_custom_route_banner'),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.navy.withValues(alpha: 0.94),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: AppColors.skyBlue.withValues(alpha: 0.55),
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.28),
                          blurRadius: 14,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    child: Wrap(
                      spacing: 10,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        const Icon(
                          Icons.alt_route_rounded,
                          size: 17,
                          color: AppColors.skyBlue,
                        ),
                        Text(
                          'Kişisel Rota · ${_routeScopedPlaces.length} Durak',
                          style: const TextStyle(
                            color: AppColors.white,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        TextButton(
                          key: const ValueKey('map_edit_custom_route_button'),
                          onPressed: _openEditCustomRouteDialog,
                          style: TextButton.styleFrom(
                            visualDensity: VisualDensity.compact,
                            foregroundColor: AppColors.skyBlue,
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                          ),
                          child: const Text(
                            'Düzenle',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        TextButton(
                          key: const ValueKey('map_clear_custom_route_button'),
                          onPressed: _clearCustomRoute,
                          style: TextButton.styleFrom(
                            visualDensity: VisualDensity.compact,
                            foregroundColor: AppColors.softSky,
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                          ),
                          child: const Text(
                            'Tüm Duraklar',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),

          // 3. Sağ / Alt-Sağ Harita Kontrolleri (Uydu/Harita, Rota, Zoom)
          AnimatedPositioned(
            duration: const Duration(milliseconds: 240),
            curve: Curves.easeOutCubic,
            right: isWide && selected != null ? 436 : 16,
            bottom: 24,
            child: SafeArea(
              child: MapActionButtons(
                layerMode: _layerMode,
                showRoute: _showRoute,
                showAddLocation: widget.enableAddLocation,
                isPickingLocation: _isPickingLocation,
                onToggleAddLocation: _toggleLocationPickingMode,
                onToggleLayer: () => setState(() {
                  _layerMode = _layerMode == MapLayerMode.satellite
                      ? MapLayerMode.street
                      : MapLayerMode.satellite;
                }),
                onToggleRoute: () => setState(() => _showRoute = !_showRoute),
                onZoomIn: () => _zoomBy(1.0),
                onZoomOut: () => _zoomBy(-1.0),
                onResetCenter: _resetCenter,
              ),
            ),
          ),

          // 4. Geniş Ekranda (Web/Masaüstü) Sağ Yan Detay Paneli
          if (isWide)
            Positioned(
              top: 16,
              right: 16,
              bottom: 16,
              width: 404,
              child: SafeArea(
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 240),
                  transitionBuilder: (child, animation) {
                    return FadeTransition(
                      opacity: animation,
                      child: SlideTransition(
                        position: Tween<Offset>(
                          begin: const Offset(0.08, 0),
                          end: Offset.zero,
                        ).animate(animation),
                        child: child,
                      ),
                    );
                  },
                  child: selected == null
                      ? const SizedBox.shrink()
                      : PlaceDetailPanel(
                          key: ValueKey(selected.id),
                          place: selected,
                          displayStopNumber: displayStopNumbers[selected.id] ??
                              selected.stopNumber,
                          currentIndex: effectiveIndex,
                          totalCount: navList.length,
                          onClose: _clearSelectedPlace,
                          onPrevious: () => _stepToAdjacentPlace(-1),
                          onNext: () => _stepToAdjacentPlace(1),
                          onFocusMap: () =>
                              _animatedMapMove(selected.coordinates, 17.2),
                          onDeleteCustomPlace: selected.isLocalCustom
                              ? () => _deleteCustomPlace(selected)
                              : null,
                        ),
                ),
              ),
            ),

          // 6. Dar Ekranda (Mobil) Alttan Açılır Detay Paneli
          if (!isWide && selected != null)
            DraggableScrollableSheet(
              key: ValueKey('sheet_${selected.id}'),
              initialChildSize: 0.52,
              minChildSize: 0.28,
              maxChildSize: 0.90,
              builder: (context, scrollController) {
                return PlaceDetailPanel(
                  place: selected,
                  displayStopNumber:
                      displayStopNumbers[selected.id] ?? selected.stopNumber,
                  currentIndex: effectiveIndex,
                  totalCount: navList.length,
                  scrollController: scrollController,
                  isBottomSheet: true,
                  onClose: _clearSelectedPlace,
                  onPrevious: () => _stepToAdjacentPlace(-1),
                  onNext: () => _stepToAdjacentPlace(1),
                  onFocusMap: () =>
                      _animatedMapMove(selected.coordinates, 17.2),
                  onDeleteCustomPlace: selected.isLocalCustom
                      ? () => _deleteCustomPlace(selected)
                      : null,
                );
              },
            ),

          // 7. Sunucu Yükleme veya Hata Durumu Katmanı
          if (_isLoading)
            Positioned.fill(
              child: IgnorePointer(
                child: Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 14,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.navy.withValues(alpha: 0.92),
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.22),
                          blurRadius: 16,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.4,
                            color: AppColors.skyBlue,
                          ),
                        ),
                        SizedBox(width: 12),
                        Text(
                          'Tarihî duraklar sunucudan yükleniyor...',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            )
          else if (_errorMessage != null && !_isPickingLocation)
            Positioned.fill(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 380),
                  child: Card(
                    margin: const EdgeInsets.all(20),
                    elevation: 10,
                    color: palette.cardSurface,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(18),
                      side: BorderSide(color: palette.border),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.cloud_off_rounded,
                            size: 38,
                            color: palette.errorColor,
                          ),
                          const SizedBox(height: 10),
                          Text(
                            'Durak Verileri Alınamadı',
                            style: TextStyle(
                              fontSize: 16.5,
                              fontWeight: FontWeight.w800,
                              color: palette.heading,
                            ),
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            _errorMessage!,
                            style: TextStyle(
                              fontSize: 13,
                              height: 1.45,
                              color: palette.mutedInk,
                            ),
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 16),
                          FilledButton.icon(
                            onPressed: _loadPlaces,
                            icon: const Icon(Icons.refresh_rounded, size: 18),
                            label: const Text('Tekrar Dene'),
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
    );
  }
}

/// Harita sağ üst köşesindeki gündüz / karanlık tema geçiş butonu.
class _MapThemeIconButton extends StatefulWidget {
  const _MapThemeIconButton({
    super.key,
    required this.isDark,
    required this.onTap,
  });

  final bool isDark;
  final VoidCallback onTap;

  @override
  State<_MapThemeIconButton> createState() => _MapThemeIconButtonState();
}

class _MapThemeIconButtonState extends State<_MapThemeIconButton> {
  bool _isHovered = false;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      child: Tooltip(
        message: widget.isDark ? 'Gündüz Moduna Geç' : 'Karanlık Moda Geç',
        decoration: BoxDecoration(
          color: AppColors.navy,
          borderRadius: BorderRadius.circular(10),
        ),
        textStyle: const TextStyle(
          color: Colors.white,
          fontSize: 12,
          fontWeight: FontWeight.w700,
        ),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          curve: Curves.easeOutCubic,
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            color: _isHovered
                ? palette.primary
                : palette.cardSurface.withValues(alpha: 0.96),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: _isHovered ? palette.primary : palette.border,
              width: 1.2,
            ),
            boxShadow: [
              BoxShadow(
                color: (_isHovered ? palette.primary : Colors.black)
                    .withValues(alpha: _isHovered ? 0.34 : 0.24),
                blurRadius: _isHovered ? 14 : 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Material(
            color: Colors.transparent,
            borderRadius: BorderRadius.circular(14),
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: widget.onTap,
              child: Center(
                child: Icon(
                  widget.isDark
                      ? Icons.light_mode_rounded
                      : Icons.dark_mode_rounded,
                  size: 22,
                  color: _isHovered
                      ? Colors.white
                      : (widget.isDark
                          ? AppColors.skyBlue
                          : palette.heading),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Harita sağ üst köşesindeki yuvarlatılmış kare, sade ev ikonlu Ana Menü butonu.
class _MapHomeIconButton extends StatefulWidget {
  const _MapHomeIconButton({required this.onTap});

  final VoidCallback onTap;

  @override
  State<_MapHomeIconButton> createState() => _MapHomeIconButtonState();
}

class _MapHomeIconButtonState extends State<_MapHomeIconButton> {
  bool _isHovered = false;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      child: Tooltip(
        message: 'Ana Menüye Dön',
        decoration: BoxDecoration(
          color: AppColors.navy,
          borderRadius: BorderRadius.circular(10),
        ),
        textStyle: const TextStyle(
          color: Colors.white,
          fontSize: 12,
          fontWeight: FontWeight.w700,
        ),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          curve: Curves.easeOutCubic,
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            color: _isHovered
                ? palette.primary
                : palette.cardSurface.withValues(alpha: 0.96),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: _isHovered ? palette.primary : palette.border,
              width: 1.2,
            ),
            boxShadow: [
              BoxShadow(
                color: (_isHovered ? palette.primary : Colors.black)
                    .withValues(alpha: _isHovered ? 0.34 : 0.24),
                blurRadius: _isHovered ? 14 : 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Material(
            color: Colors.transparent,
            borderRadius: BorderRadius.circular(14),
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: widget.onTap,
              child: Center(
                child: AppVectorIcon(
                  type: AppVectorIconType.homeOutlined,
                  size: 25,
                  color: _isHovered ? Colors.white : palette.heading,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
