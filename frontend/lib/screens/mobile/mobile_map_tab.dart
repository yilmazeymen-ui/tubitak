import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../../config/map_config.dart';
import '../../models/ar_target.dart';
import '../../models/historical_place.dart';
import '../../services/ar_audio_guide_controller.dart';
import '../../services/location_service.dart';
import '../../services/theme_controller.dart';
import '../../services/walking_route_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/place_clustering.dart';
import '../../widgets/ar_proximity_banner.dart';
import '../../widgets/map_audio_guide_player.dart';
import '../../widgets/map_overlay_controls.dart';
import '../../widgets/place_cluster_marker.dart';
import '../../widgets/place_detail_panel.dart';
import '../../widgets/place_marker.dart';
import '../../widgets/place_symbol.dart';
import '../ar/ar_camera_screen.dart';
import 'mobile_place_bottom_sheet.dart';

/// Telefon ekranları için tam ekran, sadeleştirilmiş ve tek elle kullanılabilir Harita sekmesi.
class MobileMapTab extends StatefulWidget {
  const MobileMapTab({
    super.key,
    required this.places,
    required this.isLoading,
    required this.errorMessage,
    required this.onRetry,
    this.enableNetworkTiles = true,
    this.walkingRouteService,
    this.locationService,
    this.enableHardwareArCamera = true,
    this.audioPlaybackAdapter,
    this.onDeleteCustomPlace,
    this.onOpenMainMenu,
    this.onSelectedPlaceChanged,
  });

  final List<HistoricalPlace> places;
  final bool isLoading;
  final String? errorMessage;
  final VoidCallback onRetry;
  final bool enableNetworkTiles;
  final WalkingRouteService? walkingRouteService;
  final LocationService? locationService;
  final bool enableHardwareArCamera;
  final ArAudioPlaybackAdapter? audioPlaybackAdapter;
  final ValueChanged<HistoricalPlace>? onDeleteCustomPlace;
  final VoidCallback? onOpenMainMenu;
  final void Function(String? placeId, {required bool replace})?
      onSelectedPlaceChanged;

  @override
  State<MobileMapTab> createState() => MobileMapTabState();
}

class MobileMapTabState extends State<MobileMapTab>
    with TickerProviderStateMixin {
  final MapController _mapController = MapController();
  final TextEditingController _searchController = TextEditingController();

  late final WalkingRouteService _walkingRouteService;
  late final bool _ownsWalkingRouteService;
  late final LocationService _locationService;
  late final ArAudioGuideController _mapAudioController;

  StreamSubscription<LocationFix>? _liveLocationSub;
  bool _isTrackingLiveLocation = false;
  bool _isRefreshingLocation = false;
  final Set<String> _dismissedArPlaceIds = {};
  HistoricalPlace? _activeAudioPlace;

  String? _resolvedRouteKey;
  String? _pendingRouteKey;
  List<LatLng> _resolvedRoutePoints = const [];
  int _routeRequestSeq = 0;

  MapLayerMode _layerMode = MapLayerMode.satellite;
  bool _showRoute = true;
  PlaceCategory? _selectedCategory;
  String _searchQuery = '';
  HistoricalPlace? _selectedPlace;
  LatLng? _userLocation;
  double? _userAccuracyMeters;

  static const double _initialZoom = 15.0;
  static const double _minZoom = 5.0;
  static const double _maxZoom = 18.5;

  /// Zoom'u 0.25'lik adımlara kuantize ederek yalnızca MarkerLayer'ı günceller.
  final ValueNotifier<int> _zoomLevel =
      ValueNotifier<int>((_initialZoom * 4).round());

  // Türetilmiş veriler (her build'de yeniden hesaplanmaz).
  List<HistoricalPlace> _categoryPlaces = const [];
  List<HistoricalPlace> _visiblePlaces = const [];
  Map<String, int> _displayStopNumbers = const {};
  Map<PlaceCategory, int> _categoryCounts = const {};
  List<PlaceCategory> _availableCategories = const [];
  List<LatLng> _routeWaypoints = const [];
  String? _routeKey;
  List<Polyline> _cachedPolylines = const [];
  List<LatLng>? _lastPolylinePoints;

  final Map<int, List<PlaceCluster>> _clusterCache = {};
  final Map<int, List<Marker>> _markerCache = {};

  bool get _shouldUseStreetRouting =>
      widget.walkingRouteService != null || widget.enableNetworkTiles;

  @override
  void initState() {
    super.initState();
    _ownsWalkingRouteService = widget.walkingRouteService == null;
    _walkingRouteService = widget.walkingRouteService ?? WalkingRouteService();
    _locationService = widget.locationService ?? const LocationService();
    _mapAudioController = ArAudioGuideController(
      adapter: widget.audioPlaybackAdapter,
    );
    _recomputeDerived();
    unawaited(_startLiveLocationTracking(silent: true, moveCamera: false));
  }

  @override
  void didUpdateWidget(covariant MobileMapTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    final placesChanged = !identical(oldWidget.places, widget.places);
    final routingChanged =
        oldWidget.enableNetworkTiles != widget.enableNetworkTiles ||
            oldWidget.walkingRouteService != widget.walkingRouteService;

    if (_selectedPlace != null &&
        !widget.places.any((p) => p.id == _selectedPlace!.id)) {
      _selectedPlace = null;
      _markerCache.clear();
    }

    if (placesChanged || routingChanged) {
      _recomputeDerived();
    }
  }

  @override
  void dispose() {
    _liveLocationSub?.cancel();
    _mapAudioController.dispose();
    if (_ownsWalkingRouteService) {
      _walkingRouteService.dispose();
    }
    _zoomLevel.dispose();
    _searchController.dispose();
    _mapController.dispose();
    super.dispose();
  }

  Future<void> _refreshUserLocation() async {
    if (_isRefreshingLocation) return;
    setState(() {
      _isRefreshingLocation = true;
    });

    try {
      await _liveLocationSub?.cancel();
      _liveLocationSub = null;

      final stream = await _locationService.watchLocationFixes();
      if (!mounted) return;
      _liveLocationSub = stream.listen(
        (fix) {
          if (!mounted) return;
          setState(() {
            _userLocation = fix.location;
            _userAccuracyMeters = fix.accuracyMeters;
          });
        },
        onError: (_) {
          if (!mounted) return;
          _stopLiveLocationTracking();
        },
      );

      setState(() {
        _isTrackingLiveLocation = true;
      });

      final current = await _locationService.getCurrentLocation();
      if (!mounted) return;
      setState(() {
        _userLocation = current;
      });
      _animatedMapMove(current, 16.4);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text('Konum güncellendi.'),
            duration: Duration(seconds: 2),
            behavior: SnackBarBehavior.floating,
          ),
        );
    } on LocationLookupException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(e.message),
            behavior: SnackBarBehavior.floating,
          ),
        );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text('Konum yenilenemedi. GPS/konum servisini kontrol edin.'),
            behavior: SnackBarBehavior.floating,
          ),
        );
    } finally {
      if (mounted) {
        setState(() {
          _isRefreshingLocation = false;
        });
      }
    }
  }

  Future<void> _toggleLiveLocationTracking() async {
    if (_isTrackingLiveLocation && _userLocation != null) {
      _animatedMapMove(_userLocation!, 16.4);
      try {
        final refreshed = await _locationService.getCurrentLocation();
        if (!mounted || !_isTrackingLiveLocation) return;
        setState(() {
          _userLocation = refreshed;
        });
        _animatedMapMove(refreshed, 16.4);
      } catch (_) {
        // Canlı akış arka planda devam eder.
      }
      return;
    }

    await _startLiveLocationTracking(silent: false, moveCamera: true);
  }

  Future<void> _startLiveLocationTracking({
    required bool silent,
    required bool moveCamera,
  }) async {
    try {
      final stream = await _locationService.watchLocationFixes();
      if (!mounted) return;
      await _liveLocationSub?.cancel();
      _liveLocationSub = stream.listen(
        (fix) {
          if (!mounted) return;
          final hadLocation = _userLocation != null;
          setState(() {
            _userLocation = fix.location;
            _userAccuracyMeters = fix.accuracyMeters;
          });
          if (!hadLocation && moveCamera) {
            _animatedMapMove(fix.location, 16.0);
          }
        },
        onError: (_) {
          if (!mounted) return;
          _stopLiveLocationTracking();
        },
      );

      setState(() {
        _isTrackingLiveLocation = true;
      });

      // İlk konumu hızlıca al (akış ilk olayı göndermeden önce)
      try {
        final current = await _locationService.getCurrentLocation();
        if (!mounted || !_isTrackingLiveLocation) return;
        setState(() {
          _userLocation = current;
        });
        if (moveCamera) {
          _animatedMapMove(current, 16.0);
        }
      } on LocationLookupException catch (e) {
        if (!mounted || silent || _userLocation != null) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.message),
            behavior: SnackBarBehavior.floating,
          ),
        );
      } catch (_) {
        if (!mounted || silent || _userLocation != null) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Konum alınamadı. GPS/konum servisini kontrol edin.'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } on LocationLookupException catch (e) {
      if (!mounted || silent) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.message),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (_) {
      if (!mounted || silent) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Canlı konum takibi başlatılamadı.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _stopLiveLocationTracking() async {
    await _liveLocationSub?.cancel();
    _liveLocationSub = null;
    if (mounted) {
      setState(() {
        _isTrackingLiveLocation = false;
      });
    }
  }

  bool _hasAudioGuide(HistoricalPlace place) {
    final track = place.arAudioTrack;
    return track != null && track.audioUrl.trim().isNotEmpty;
  }

  bool _isNearPlace(HistoricalPlace place) {
    final loc = _userLocation;
    if (loc == null || !place.arEnabled) return false;
    return ArTarget.fromCoordinates(
      place: place,
      userLocation: loc,
    ).isWithinTriggerRadius;
  }

  ArTarget? _resolveNearbyArTarget() {
    final loc = _userLocation;
    if (loc == null) return null;

    final selected = _selectedPlace;
    if (selected != null &&
        selected.arEnabled &&
        !_dismissedArPlaceIds.contains(selected.id)) {
      final selectedCandidate = ArTarget.fromCoordinates(
        place: selected,
        userLocation: loc,
      );
      if (selectedCandidate.isWithinTriggerRadius) {
        return selectedCandidate;
      }
    }

    ArTarget? closest;
    for (final place in widget.places) {
      if (!place.arEnabled) continue;
      if (_dismissedArPlaceIds.contains(place.id)) continue;
      final candidate = ArTarget.fromCoordinates(
        place: place,
        userLocation: loc,
      );
      if (candidate.isWithinTriggerRadius &&
          (closest == null ||
              candidate.distanceMeters < closest.distanceMeters)) {
        closest = candidate;
      }
    }
    return closest;
  }

  void _startMapAudioForPlace(HistoricalPlace place) {
    if (!_hasAudioGuide(place)) return;
    setState(() {
      _activeAudioPlace = place;
      _selectedPlace = null;
      _markerCache.clear();
    });
    widget.onSelectedPlaceChanged?.call(null, replace: true);
    unawaited(_mapAudioController.playForPlace(place));
  }

  void _stopMapAudio() {
    setState(() {
      _activeAudioPlace = null;
    });
    unawaited(_mapAudioController.stop());
  }

  void _openArForPlace(HistoricalPlace place) {
    if (_activeAudioPlace != null) {
      setState(() {
        _activeAudioPlace = null;
      });
      unawaited(_mapAudioController.stop());
    }
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ArCameraScreen(
          places: widget.places,
          initialPlace: place,
          simulationMode: false,
          enableHardwareCamera: widget.enableHardwareArCamera,
          initialGpsAccuracyMeters: _userAccuracyMeters,
        ),
      ),
    );
  }

  /// Dış sekmelerden (Keşfet / Duraklar) haritada belirli bir durağa odaklanmak için.
  void focusPlace(
    HistoricalPlace place, {
    bool showRoute = true,
    LatLng? userLocation,
    bool notifyRouter = true,
  }) {
    final hadSelection = _selectedPlace != null;
    setState(() {
      _showRoute = showRoute;
      if (userLocation != null) {
        _userLocation = userLocation;
      }
      if (_selectedCategory != null && place.category != _selectedCategory) {
        _selectedCategory = null;
      }
      _searchQuery = '';
      _searchController.clear();
      _selectedPlace = place;
      _recomputeDerived();
    });
    if (notifyRouter) {
      widget.onSelectedPlaceChanged?.call(place.id, replace: hadSelection);
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _animatedMapMove(place.coordinates, 16.4);
      }
    });
  }

  /// Tarayıcı geri/ileri tuşu ile gelen durak kimliğini harita seçimine uygular.
  void selectPlaceById(String placeId, {bool notifyRouter = false}) {
    if (_selectedPlace?.id == placeId) return;
    for (final p in widget.places) {
      if (p.id == placeId) {
        focusPlace(p, showRoute: _showRoute, notifyRouter: notifyRouter);
        return;
      }
    }
  }

  /// Açık olan durak detay kutusunu kapatır.
  void clearSelectedPlace({bool notifyRouter = true}) {
    if (_selectedPlace == null) return;
    setState(() {
      _selectedPlace = null;
      _markerCache.clear();
    });
    if (notifyRouter) {
      widget.onSelectedPlaceChanged?.call(null, replace: true);
    }
  }

  /// Dış sekmelerden belirli bir kategoriyi haritada filtrelemek için.
  void applyCategoryFilter(PlaceCategory? category) {
    _selectCategory(category);
  }

  /// Adım adım rehberli rotayı 1. duraktan başlatır.
  void startGuidedRoute({bool notifyRouter = true}) {
    if (widget.places.isEmpty) {
      setState(() {
        _showRoute = true;
        _ensureWalkingRoute();
      });
      return;
    }
    focusPlace(
      widget.places.first,
      showRoute: true,
      notifyRouter: notifyRouter,
    );
  }

  void _recomputeDerived() {
    final counts = {for (final c in PlaceCategory.values) c: 0};
    for (final p in widget.places) {
      counts[p.category] = (counts[p.category] ?? 0) + 1;
    }
    _categoryCounts = counts;
    _availableCategories = PlaceCategory.values
        .where((c) => (counts[c] ?? 0) > 0 || _selectedCategory == c)
        .toList(growable: false);

    _categoryPlaces = _selectedCategory == null
        ? widget.places
        : widget.places
            .where((p) => p.category == _selectedCategory)
            .toList(growable: false);

    _displayStopNumbers = _selectedCategory == null
        ? {for (final p in widget.places) p.id: p.stopNumber}
        : {
            for (var i = 0; i < _categoryPlaces.length; i++)
              _categoryPlaces[i].id: i + 1,
          };

    final q = _searchQuery.trim().toLowerCase();
    _visiblePlaces = q.isEmpty
        ? _categoryPlaces
        : _categoryPlaces.where((p) {
            return p.name.toLowerCase().contains(q) ||
                p.subtitle.toLowerCase().contains(q) ||
                p.category.label.toLowerCase().contains(q) ||
                p.era.label.toLowerCase().contains(q);
          }).toList(growable: false);

    _clusterCache.clear();
    _markerCache.clear();

    if (_visiblePlaces.length >= 2) {
      _routeWaypoints =
          _visiblePlaces.map((p) => p.coordinates).toList(growable: false);
      _routeKey = WalkingRouteService.buildCacheKey(_routeWaypoints);
    } else {
      _routeWaypoints = const [];
      _routeKey = null;
    }

    _ensureWalkingRoute();
  }

  void _updatePolylineCache(List<LatLng>? points) {
    if (identical(points, _lastPolylinePoints)) return;
    _lastPolylinePoints = points;
    if (points == null || points.length < 2) {
      _cachedPolylines = const [];
      return;
    }
    _cachedPolylines = [
      Polyline(
        points: points,
        strokeWidth: 4.0,
        color: AppColors.skyBlue.withValues(alpha: 0.95),
        borderStrokeWidth: 2,
        borderColor: AppColors.navy.withValues(alpha: 0.72),
        strokeCap: StrokeCap.round,
        strokeJoin: StrokeJoin.round,
        pattern: StrokePattern.dashed(segments: const [9, 6]),
      ),
    ];
  }

  void _ensureWalkingRoute() {
    if (!_showRoute || _routeWaypoints.length < 2 || _routeKey == null) {
      _updatePolylineCache(null);
      return;
    }
    final cached = _walkingRouteService.getCached(_routeWaypoints);
    if (cached != null) {
      _updatePolylineCache(cached.points);
      return;
    }
    if (_resolvedRouteKey == _routeKey && _resolvedRoutePoints.length >= 2) {
      _updatePolylineCache(_resolvedRoutePoints);
      return;
    }
    if (!_shouldUseStreetRouting) {
      _updatePolylineCache(_routeWaypoints);
      return;
    }
    _updatePolylineCache(null);
    if (_pendingRouteKey != _routeKey) {
      _startWalkingRouteFetch(_routeWaypoints, _routeKey!);
    }
  }

  String _tileUrl({required bool isDark}) => resolveMapTileUrl(
        isSatellite: _layerMode == MapLayerMode.satellite,
        isDarkMode: isDark,
      );

  void _startWalkingRouteFetch(List<LatLng> waypoints, String routeKey) {
    _pendingRouteKey = routeKey;
    final requestId = ++_routeRequestSeq;
    _walkingRouteService.fetchWalkingRoute(waypoints).then((result) {
      if (!mounted || requestId != _routeRequestSeq) return;
      setState(() {
        _pendingRouteKey = null;
        _resolvedRouteKey = routeKey;
        _resolvedRoutePoints = result.points;
        if (_showRoute && _routeKey == routeKey) {
          _updatePolylineCache(result.points);
        }
      });
    });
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
      duration: const Duration(milliseconds: 420),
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

  void _selectCategory(PlaceCategory? category) {
    setState(() {
      _selectedCategory = category;
      if (category != null &&
          _selectedPlace != null &&
          _selectedPlace!.category != category) {
        _selectedPlace = null;
      }
      _recomputeDerived();
    });

    if (category == null) {
      _animatedMapMove(canakkaleCenter, _initialZoom);
      return;
    }

    final targets = _categoryPlaces;
    if (targets.isEmpty) return;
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
    _animatedMapMove(
      LatLng((minLat + maxLat) / 2.0, (minLng + maxLng) / 2.0),
      14.2,
    );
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
        FocusScope.of(context).unfocus();
        _recomputeDerived();
      } else {
        _markerCache.clear();
      }
    });
    widget.onSelectedPlaceChanged?.call(
      place.id,
      replace: replaceHistory || hadSelection,
    );
    final targetZoom =
        _mapController.camera.zoom < 16.0 ? 16.4 : _mapController.camera.zoom;
    _animatedMapMove(place.coordinates, targetZoom);
  }

  void _stepToAdjacentPlace(int delta) {
    final list = _visiblePlaces.isNotEmpty ? _visiblePlaces : widget.places;
    if (list.isEmpty) return;
    final currentIdx = _selectedPlace == null
        ? 0
        : list.indexWhere((p) => p.id == _selectedPlace!.id);
    final nextIdx =
        ((currentIdx == -1 ? 0 : currentIdx) + delta + list.length) %
            list.length;
    _selectPlace(list[nextIdx], replaceHistory: true);
  }

  void _handleClusterTap(PlaceCluster cluster) {
    final b = cluster.bounds;
    final latSpan = (b.maxLat - b.minLat).abs();
    final lngSpan = (b.maxLng - b.minLng).abs();
    final currentZoom = _mapController.camera.zoom;

    if (currentZoom >= _maxZoom - 0.35 ||
        (latSpan < 0.00012 && lngSpan < 0.00012)) {
      _showClusterBottomSheet(cluster);
      return;
    }

    final centerLat = (b.minLat + b.maxLat) / 2.0;
    final centerLng = (b.minLng + b.maxLng) / 2.0;
    final targetZoom =
        math.min(_maxZoom, currentZoom + 1.5).clamp(_minZoom, _maxZoom);
    _animatedMapMove(LatLng(centerLat, centerLng), targetZoom);
  }

  void _showClusterBottomSheet(PlaceCluster cluster) {
    final displayStopNumbers = _displayStopNumbers;
    final palette = context.palette;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: palette.cardSurface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (sheetContext) {
        final sheetPalette = sheetContext.palette;
        return SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 10),
              Container(
                width: 38,
                height: 4,
                decoration: BoxDecoration(
                  color: sheetPalette.border,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 12, 12, 10),
                child: Row(
                  children: [
                    Icon(
                      Icons.layers_rounded,
                      color: sheetPalette.primary,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Bu Bölgedeki Duraklar (${cluster.places.length})',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: sheetPalette.heading,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.of(sheetContext).pop(),
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ],
                ),
              ),
              Divider(height: 1, color: sheetPalette.border),
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: cluster.places.length,
                  separatorBuilder: (_, _) =>
                      Divider(height: 1, color: sheetPalette.border),
                  itemBuilder: (_, index) {
                    final place = cluster.places[index];
                    return ListTile(
                      leading: CircleAvatar(
                        backgroundColor: place.category.color,
                        child: PlaceSymbol(
                          type: place.symbolType,
                          size: 18,
                          color: Colors.white,
                        ),
                      ),
                      title: Text(
                        '${displayStopNumbers[place.id] ?? place.stopNumber}. ${place.name}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: sheetPalette.heading,
                        ),
                      ),
                      subtitle: Text(
                        place.category.label,
                        style: TextStyle(
                          fontSize: 12,
                          color: sheetPalette.mutedInk,
                        ),
                      ),
                      trailing: Icon(
                        Icons.chevron_right_rounded,
                        color: sheetPalette.mutedInk,
                      ),
                      onTap: () {
                        Navigator.of(sheetContext).pop();
                        _selectPlace(place);
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  List<Marker> _markersFor(int zoomLevel) {
    final cached = _markerCache[zoomLevel];
    if (cached != null) return cached;

    final clusters = _clusterCache.putIfAbsent(
      zoomLevel,
      () => PlaceClusterer.cluster(
        places: _visiblePlaces,
        zoom: zoomLevel / 4.0,
      ),
    );

    final selected = _selectedPlace;
    final markers = <Marker>[];
    Marker? selectedMarker;

    for (final cluster in clusters) {
      if (cluster.isCluster) {
        final containsSelected =
            selected != null && cluster.places.any((p) => p.id == selected.id);
        final repCount =
            cluster.representativePlaces(maxIcons: 3).length.clamp(1, 3);
        final digitCount = cluster.places.length.toString().length;
        // Sembol topları + dolgu + "+N" rozeti için taşmasız genişlik
        final clusterWidth = 88.0 + (repCount - 1) * 22.0 + digitCount * 14.0;
        final marker = Marker(
          key: ValueKey('mobile_cluster_${cluster.key}'),
          point: cluster.center,
          width: clusterWidth,
          height: 54,
          alignment: Alignment.center,
          child: PlaceClusterMarkerWidget(
            cluster: cluster,
            containsSelected: containsSelected,
            onTap: () => _handleClusterTap(cluster),
          ),
        );
        if (containsSelected) {
          selectedMarker = marker;
        } else {
          markers.add(marker);
        }
        continue;
      }

      final place = cluster.singlePlace;
      final isSelected = selected?.id == place.id;
      final marker = Marker(
        key: ValueKey('mobile_marker_${place.id}'),
        point: place.coordinates,
        width: isSelected ? 156 : 64,
        height: isSelected ? 112 : 64,
        alignment: Alignment.center,
        child: PlaceMarkerWidget(
          key: ValueKey('place_marker_${place.id}'),
          place: place,
          isSelected: isSelected,
          displayStopNumber: _displayStopNumbers[place.id] ?? place.stopNumber,
          onTap: () => _selectPlace(place),
        ),
      );
      if (isSelected) {
        selectedMarker = marker;
      } else {
        markers.add(marker);
      }
    }

    if (selectedMarker != null) {
      markers.add(selectedMarker);
    }

    final result = List<Marker>.unmodifiable(markers);
    _markerCache[zoomLevel] = result;
    return result;
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final themeController = ThemeScope.maybeOf(context);
    final isDark = palette.isDark;
    final visiblePlaces = _visiblePlaces;
    final displayStopNumbers = _displayStopNumbers;
    final categoryCounts = _categoryCounts;
    final availableCategories = _availableCategories;
    final selected = _selectedPlace;

    final navList = visiblePlaces.isNotEmpty ? visiblePlaces : widget.places;
    final effectiveIndex = selected == null || navList.isEmpty
        ? 0
        : navList
            .indexWhere((p) => p.id == selected.id)
            .clamp(0, navList.length - 1);

    return Scaffold(
      body: Stack(
        children: [
          // 1. Tam ekran etkileşimli harita
          FlutterMap(
            mapController: _mapController,
            options: MapOptions(
              initialCenter: canakkaleCenter,
              initialZoom: _initialZoom,
              minZoom: _minZoom,
              maxZoom: _maxZoom,
              backgroundColor: palette.mapPlaceholderBg,
              cameraConstraint: const CameraConstraint.unconstrained(),
              interactionOptions: const InteractionOptions(
                flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
              ),
              onPositionChanged: (camera, _) {
                final nextLevel = (camera.zoom * 4).round();
                if (nextLevel == _zoomLevel.value) return;
                if (SchedulerBinding.instance.schedulerPhase ==
                    SchedulerPhase.persistentCallbacks) {
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    if (mounted && nextLevel != _zoomLevel.value) {
                      _zoomLevel.value = nextLevel;
                    }
                  });
                } else if (mounted) {
                  _zoomLevel.value = nextLevel;
                }
              },
              onTap: (_, _) {
                clearSelectedPlace();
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
                  panBuffer: 0,
                  keepBuffer: 1,
                  tileDisplay: const TileDisplay.fadeIn(
                    duration: Duration(milliseconds: 80),
                  ),
                )
              else
                ColoredBox(color: palette.mapPlaceholderBg),
              if (_cachedPolylines.isNotEmpty)
                PolylineLayer(
                  simplificationTolerance: 0.8,
                  polylines: _cachedPolylines,
                ),
              ValueListenableBuilder<int>(
                valueListenable: _zoomLevel,
                builder: (context, level, _) {
                  return MarkerLayer(
                    markers: _markersFor(level),
                  );
                },
              ),
              if (_userLocation != null &&
                  _userAccuracyMeters != null &&
                  _userAccuracyMeters! > 0)
                CircleLayer(
                  circles: [
                    CircleMarker(
                      point: _userLocation!,
                      radius: _userAccuracyMeters!.clamp(4.0, 60.0).toDouble(),
                      useRadiusInMeter: true,
                      color: AppColors.primaryBlue.withValues(alpha: 0.14),
                      borderColor: AppColors.skyBlue.withValues(alpha: 0.55),
                      borderStrokeWidth: 1.5,
                    ),
                  ],
                ),
              if (_userLocation != null)
                MarkerLayer(
                  markers: [
                    Marker(
                      key: const ValueKey('mobile_user_location_marker'),
                      point: _userLocation!,
                      width: 44,
                      height: 44,
                      alignment: Alignment.center,
                      child: const _UserLocationDot(),
                    ),
                  ],
                ),
            ],
          ),

          // 2. Üst yüzen kompakt arama çubuğu + yatay kategori çipleri
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // İnce tek satırlı arama çubuğu
                    Material(
                      color: palette.cardSurface.withValues(alpha: 0.96),
                      elevation: 5,
                      shadowColor: Colors.black.withValues(
                        alpha: isDark ? 0.36 : 0.16,
                      ),
                      borderRadius: BorderRadius.circular(16),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          TextField(
                            key: const ValueKey('mobile_map_search_field'),
                            controller: _searchController,
                            onChanged: (v) => setState(() {
                              _searchQuery = v;
                              _recomputeDerived();
                            }),
                            decoration: InputDecoration(
                              hintText: 'Tarihî durak ara...',
                              filled: false,
                              isDense: true,
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 12,
                              ),
                              border: InputBorder.none,
                              enabledBorder: InputBorder.none,
                              focusedBorder: InputBorder.none,
                              prefixIcon: Icon(
                                Icons.search_rounded,
                                color: palette.heading,
                                size: 20,
                              ),
                              suffixIcon: _searchQuery.isNotEmpty
                                  ? IconButton(
                                      onPressed: () {
                                        _searchController.clear();
                                        setState(() {
                                          _searchQuery = '';
                                          _recomputeDerived();
                                        });
                                      },
                                      icon: const Icon(
                                        Icons.close_rounded,
                                        size: 18,
                                      ),
                                    )
                                  : null,
                            ),
                          ),
                          if (_searchQuery.trim().isNotEmpty) ...[
                            Divider(height: 1, color: palette.border),
                            if (visiblePlaces.isEmpty)
                              Padding(
                                padding: const EdgeInsets.all(12),
                                child: Text(
                                  'Eşleşen durak bulunamadı.',
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    color: palette.mutedInk,
                                  ),
                                ),
                              )
                            else
                              ConstrainedBox(
                                constraints:
                                    const BoxConstraints(maxHeight: 190),
                                child: ListView.separated(
                                  shrinkWrap: true,
                                  itemCount: visiblePlaces.length,
                                  separatorBuilder: (_, _) => Divider(
                                    height: 1,
                                    color: palette.border,
                                  ),
                                  itemBuilder: (context, index) {
                                    final place = visiblePlaces[index];
                                    return ListTile(
                                      dense: true,
                                      leading: CircleAvatar(
                                        radius: 15,
                                        backgroundColor: place.category.color,
                                        child: PlaceSymbol(
                                          type: place.symbolType,
                                          size: 15,
                                          color: Colors.white,
                                        ),
                                      ),
                                      title: Text(
                                        '${displayStopNumbers[place.id] ?? place.stopNumber}. ${place.name}',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.w700,
                                          color: palette.heading,
                                        ),
                                      ),
                                      subtitle: Text(
                                        place.category.label,
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          color: palette.mutedInk,
                                        ),
                                      ),
                                      onTap: () => _selectPlace(
                                        place,
                                        closeSearch: true,
                                      ),
                                    );
                                  },
                                ),
                              ),
                          ],
                        ],
                      ),
                    ),

                    // Yatay kaydırılabilir kategori çipleri (arama kapalıyken)
                    if (_searchQuery.trim().isEmpty &&
                        availableCategories.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      SizedBox(
                        height: 36,
                        child: ListView(
                          scrollDirection: Axis.horizontal,
                          children: [
                            _MapCategoryChip(
                              key: const ValueKey('mobile_map_cat_all'),
                              label: 'Tümü (${widget.places.length})',
                              selected: _selectedCategory == null,
                              color: palette.chipSelectedBg,
                              onTap: () => _selectCategory(null),
                            ),
                            for (final cat in availableCategories) ...[
                              const SizedBox(width: 6),
                              _MapCategoryChip(
                                key: ValueKey('mobile_map_cat_${cat.name}'),
                                label:
                                    '${cat.label} (${categoryCounts[cat] ?? 0})',
                                category: cat,
                                selected: _selectedCategory == cat,
                                color: cat.color,
                                onTap: () => _selectCategory(
                                  _selectedCategory == cat ? null : cat,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),

          // 2b. Kullanıcı bir tarihî esere yaklaştığında çıkan AR / Sesli Dinle seçeneği
          ...(() {
            final closestAr = _resolveNearbyArTarget();
            final activeAudioPlace = _activeAudioPlace;
            final showAudioPlayer =
                activeAudioPlace != null && selected == null;
            final hasProximityBanner =
                !showAudioPlayer && closestAr != null && selected == null;
            final bottomControlsOffset =
                (showAudioPlayer || hasProximityBanner) ? 132.0 : 18.0;
            return <Widget>[
              // 3. Sağ alt kompakt ikon butonları + Ana Menü butonu (detay paneli kapalıyken)
              if (selected == null)
                Positioned(
                  right: 12,
                  bottom: bottomControlsOffset,
                  child: SafeArea(
                    top: false,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        _MobileMapCircleButton(
                          key: const ValueKey('mobile_map_live_location_toggle'),
                          icon: _isTrackingLiveLocation
                              ? Icons.my_location_rounded
                              : Icons.location_searching_rounded,
                          tooltip: _isTrackingLiveLocation
                              ? 'Konumuma Odaklan'
                              : 'Konumumu Göster',
                          active: _isTrackingLiveLocation,
                          onTap: _toggleLiveLocationTracking,
                        ),
                        const SizedBox(height: 10),
                        _MobileMapCircleButton(
                          key: const ValueKey('mobile_map_refresh_location'),
                          icon: Icons.refresh_rounded,
                          tooltip: 'Konumu Yenile',
                          active: false,
                          isLoading: _isRefreshingLocation,
                          onTap: _refreshUserLocation,
                        ),
                        const SizedBox(height: 10),
                        if (themeController != null) ...[
                          _MobileMapCircleButton(
                            key: const ValueKey('mobile_map_theme_toggle'),
                            icon: isDark
                                ? Icons.light_mode_rounded
                                : Icons.dark_mode_rounded,
                            tooltip: isDark
                                ? 'Gündüz Moduna Geç'
                                : 'Karanlık Moda Geç',
                            active: false,
                            iconColorOverride:
                                isDark ? AppColors.skyBlue : null,
                            onTap: themeController.toggleTheme,
                          ),
                          const SizedBox(height: 10),
                        ],
                        _MobileMapCircleButton(
                          key: const ValueKey('mobile_map_layer_toggle'),
                          icon: _layerMode == MapLayerMode.satellite
                              ? Icons.map_rounded
                              : Icons.satellite_alt_rounded,
                          tooltip: _layerMode == MapLayerMode.satellite
                              ? 'Sokak Haritası'
                              : 'Kuş Bakışı (Uydu)',
                          active: _layerMode == MapLayerMode.satellite,
                          onTap: () => setState(() {
                            _layerMode = _layerMode == MapLayerMode.satellite
                                ? MapLayerMode.street
                                : MapLayerMode.satellite;
                          }),
                        ),
                        const SizedBox(height: 10),
                        _MobileMapCircleButton(
                          key: const ValueKey('mobile_map_route_toggle'),
                          icon: Icons.route_rounded,
                          tooltip:
                              _showRoute ? 'Rotayı Gizle' : 'Adım Adım Rota',
                          active: _showRoute,
                          onTap: () => setState(() {
                            _showRoute = !_showRoute;
                            _ensureWalkingRoute();
                          }),
                        ),
                        const SizedBox(height: 10),
                        _MobileMapCircleButton(
                          key: const ValueKey('mobile_map_recenter'),
                          icon: Icons.center_focus_strong_rounded,
                          tooltip: 'Çanakkale merkezine dön',
                          active: false,
                          onTap: () =>
                              _animatedMapMove(canakkaleCenter, _initialZoom),
                        ),
                        if (widget.onOpenMainMenu != null) ...[
                          const SizedBox(height: 10),
                          _MobileMapHomeButton(onTap: widget.onOpenMainMenu!),
                        ],
                      ],
                    ),
                  ),
                ),
              if (showAudioPlayer)
                Positioned(
                  left: 12,
                  right: 12,
                  bottom: 18,
                  child: SafeArea(
                    top: false,
                    child: MapAudioGuidePlayer(
                      place: activeAudioPlace,
                      controller: _mapAudioController,
                      onClose: _stopMapAudio,
                      onSwitchToAr: activeAudioPlace.arEnabled
                          ? () => _openArForPlace(activeAudioPlace)
                          : null,
                    ),
                  ),
                ),
              if (hasProximityBanner)
                Positioned(
                  left: 12,
                  right: 12,
                  bottom: 18,
                  child: SafeArea(
                    top: false,
                    child: ArProximityBanner(
                      key: const ValueKey('mobile_map_ar_proximity_banner'),
                      target: closestAr,
                      onOpenArCamera: () => _openArForPlace(closestAr.place),
                      onListenAudio: _hasAudioGuide(closestAr.place)
                          ? () => _startMapAudioForPlace(closestAr.place)
                          : null,
                      onDismiss: () => setState(
                        () => _dismissedArPlaceIds.add(closestAr.place.id),
                      ),
                    ),
                  ),
                ),
            ];
          })(),

          // 4. Seçili durak için takılmasız, 3 duraklı detay sheet'i
          if (selected != null)
            MobilePlaceBottomSheet(
              key: ValueKey('mobile_sheet_${selected.id}'),
              floatingAction: widget.onOpenMainMenu != null
                  ? _MobileMapHomeButton(onTap: widget.onOpenMainMenu!)
                  : null,
              onDismiss: clearSelectedPlace,
              builder: (context, scrollController, scrollPhysics) {
                final isNearSelected = _isNearPlace(selected);
                return PlaceDetailPanel(
                  place: selected,
                  displayStopNumber:
                      displayStopNumbers[selected.id] ?? selected.stopNumber,
                  currentIndex: effectiveIndex,
                  totalCount: navList.length,
                  scrollController: scrollController,
                  scrollPhysics: scrollPhysics,
                  isBottomSheet: true,
                  showDragHandle: false,
                  onClose: clearSelectedPlace,
                  onPrevious: () => _stepToAdjacentPlace(-1),
                  onNext: () => _stepToAdjacentPlace(1),
                  onFocusMap: () => _animatedMapMove(selected.coordinates, 17.2),
                  onOpenAr: isNearSelected
                      ? () => _openArForPlace(selected)
                      : null,
                  onListenAudio: isNearSelected && _hasAudioGuide(selected)
                      ? () => _startMapAudioForPlace(selected)
                      : null,
                  onDeleteCustomPlace: selected.isLocalCustom &&
                          widget.onDeleteCustomPlace != null
                      ? () => widget.onDeleteCustomPlace!(selected)
                      : null,
                );
              },
            ),

          // 5. Yükleme veya Hata durumu
          if (widget.isLoading && widget.places.isEmpty)
            const Center(
              child: Card(
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2.4),
                      ),
                      SizedBox(width: 12),
                      Text(
                        'Duraklar yükleniyor...',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ],
                  ),
                ),
              ),
            )
          else if (widget.errorMessage != null && widget.places.isEmpty)
            Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.cloud_off_rounded,
                          size: 34,
                          color: palette.errorColor,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          widget.errorMessage!,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 13,
                            color: palette.mutedInk,
                          ),
                        ),
                        const SizedBox(height: 12),
                        FilledButton.icon(
                          onPressed: widget.onRetry,
                          icon: const Icon(Icons.refresh_rounded, size: 18),
                          label: const Text('Tekrar Dene'),
                        ),
                      ],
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

class _MapCategoryChip extends StatelessWidget {
  const _MapCategoryChip({
    super.key,
    required this.label,
    required this.selected,
    required this.color,
    required this.onTap,
    this.category,
  });

  final String label;
  final bool selected;
  final Color color;
  final VoidCallback onTap;
  final PlaceCategory? category;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final iconColor = selected ? Colors.white : palette.readableAccent(color);
    return Material(
      color: selected ? color : palette.cardSurface.withValues(alpha: 0.95),
      elevation: 3,
      shadowColor: Colors.black.withValues(alpha: palette.isDark ? 0.36 : 0.14),
      borderRadius: BorderRadius.circular(999),
      child: InkWell(
        borderRadius: BorderRadius.circular(999),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (category != null) ...[
                CategoryVectorIcon(
                  category: category,
                  size: 14,
                  color: iconColor,
                ),
                const SizedBox(width: 5),
              ],
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: selected ? Colors.white : palette.heading,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MobileMapCircleButton extends StatelessWidget {
  const _MobileMapCircleButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.active,
    required this.onTap,
    this.iconColorOverride,
    this.isLoading = false,
  });

  final IconData icon;
  final String tooltip;
  final bool active;
  final VoidCallback onTap;
  final Color? iconColorOverride;
  final bool isLoading;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final foregroundColor =
        iconColorOverride ?? (active ? Colors.white : palette.heading);
    return Tooltip(
      message: tooltip,
      child: Material(
        color: active
            ? palette.chipSelectedBg
            : palette.cardSurface.withValues(alpha: 0.96),
        elevation: 5,
        shadowColor: Colors.black.withValues(alpha: palette.isDark ? 0.42 : 0.22),
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: isLoading ? null : onTap,
          child: SizedBox(
            width: 44,
            height: 44,
            child: isLoading
                ? Center(
                    child: SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.2,
                        color: foregroundColor,
                      ),
                    ),
                  )
                : Icon(
                    icon,
                    size: 21,
                    color: foregroundColor,
                  ),
          ),
        ),
      ),
    );
  }
}

class _MobileMapHomeButton extends StatelessWidget {
  const _MobileMapHomeButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Tooltip(
      message: 'Ana Menü',
      child: Material(
        key: const ValueKey('mobile_map_home_button'),
        color: palette.navBarBg,
        elevation: 6,
        shadowColor: Colors.black.withValues(alpha: palette.isDark ? 0.45 : 0.28),
        borderRadius: BorderRadius.circular(999),
        child: InkWell(
          borderRadius: BorderRadius.circular(999),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.home_rounded,
                  size: 18,
                  color: palette.skyAccent,
                ),
                const SizedBox(width: 6),
                const Text(
                  'Ana Menü',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: AppColors.white,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _UserLocationDot extends StatelessWidget {
  const _UserLocationDot();

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: Tooltip(
        message: 'Konumunuz',
        child: Container(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: AppColors.primaryBlue.withValues(alpha: 0.24),
            border: Border.all(
              color: AppColors.primaryBlue.withValues(alpha: 0.45),
              width: 1.5,
            ),
          ),
          alignment: Alignment.center,
          child: Container(
            width: 17,
            height: 17,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: AppColors.primaryBlue,
              border: Border.all(color: Colors.white, width: 3),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.32),
                  blurRadius: 6,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
