import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../config/map_config.dart';
import '../models/historical_place.dart';
import '../services/places_api_service.dart';
import '../theme/app_theme.dart';
import '../widgets/map_overlay_controls.dart';
import '../widgets/place_detail_panel.dart';
import '../widgets/place_marker.dart';

class MapHomeScreen extends StatefulWidget {
  const MapHomeScreen({
    super.key,
    this.apiService,
    this.enableNetworkTiles = true,
  });

  final PlacesApiService? apiService;

  /// Widget testlerinde ağ isteği yapmamak için `false` verilebilir.
  final bool enableNetworkTiles;

  @override
  State<MapHomeScreen> createState() => _MapHomeScreenState();
}

class _MapHomeScreenState extends State<MapHomeScreen>
    with TickerProviderStateMixin {
  final MapController _mapController = MapController();
  final TextEditingController _searchController = TextEditingController();

  late final PlacesApiService _apiService;
  late final bool _ownsApiService;

  List<HistoricalPlace> _places = const [];
  bool _isLoading = true;
  String? _errorMessage;

  MapLayerMode _layerMode = MapLayerMode.satellite;
  bool _showRoute = true;
  PlaceCategory? _selectedCategory;
  String _searchQuery = '';
  HistoricalPlace? _selectedPlace;

  static const double _initialZoom = 15.2;
  static const double _minZoom = 11.0;
  static const double _maxZoom = 18.5;

  @override
  void initState() {
    super.initState();
    _ownsApiService = widget.apiService == null;
    _apiService = widget.apiService ?? PlacesApiService();
    _loadPlaces();
  }

  Future<void> _loadPlaces() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final fetchedPlaces = await _apiService.fetchPlaces();
      if (!mounted) return;
      setState(() {
        _places = fetchedPlaces;
        _isLoading = false;
        if (_selectedPlace != null &&
            !fetchedPlaces.any((p) => p.id == _selectedPlace!.id)) {
          _selectedPlace = null;
        }
      });
    } on PlacesApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _errorMessage = e.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _errorMessage = 'Veriler yüklenirken beklenmeyen bir hata oluştu.';
      });
    }
  }

  List<HistoricalPlace> get _filteredPlaces {
    final query = _searchQuery.trim().toLowerCase();
    return _places.where((place) {
      final matchesCategory =
          _selectedCategory == null || place.category == _selectedCategory;
      final matchesQuery = query.isEmpty ||
          place.name.toLowerCase().contains(query) ||
          place.subtitle.toLowerCase().contains(query) ||
          place.category.label.toLowerCase().contains(query) ||
          place.era.label.toLowerCase().contains(query);
      return matchesCategory && matchesQuery;
    }).toList();
  }

  @override
  void dispose() {
    if (_ownsApiService) {
      _apiService.dispose();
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

  void _selectPlace(HistoricalPlace place, {bool closeSearch = false}) {
    setState(() {
      _selectedPlace = place;
      if (closeSearch) {
        _searchQuery = '';
        _searchController.clear();
      }
    });

    final targetZoom = _mapController.camera.zoom < 16.2
        ? 16.5
        : _mapController.camera.zoom;
    _animatedMapMove(place.coordinates, targetZoom);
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
    _selectPlace(list[nextIdx]);
  }

  void _zoomBy(double delta) {
    final camera = _mapController.camera;
    _animatedMapMove(camera.center, camera.zoom + delta);
  }

  void _resetCenter() {
    _animatedMapMove(canakkaleCenter, _initialZoom);
  }

  String get _tileUrl => _layerMode == MapLayerMode.satellite
      ? 'https://server.arcgisonline.com/ArcGIS/rest/services/World_Imagery/MapServer/tile/{z}/{y}/{x}'
      : 'https://tile.openstreetmap.org/{z}/{x}/{y}.png';

  String get _attributionText => _layerMode == MapLayerMode.satellite
      ? 'Uydu Görüntüsü: Esri World Imagery'
      : 'Harita Verisi: © OpenStreetMap katkıda bulunanlar';

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.sizeOf(context).width;
    final isWide = screenWidth >= 860;
    final visiblePlaces = _filteredPlaces;
    final selected = _selectedPlace;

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
          FlutterMap(
            mapController: _mapController,
            options: MapOptions(
              initialCenter: canakkaleCenter,
              initialZoom: _initialZoom,
              minZoom: _minZoom,
              maxZoom: _maxZoom,
              cameraConstraint: CameraConstraint.contain(
                bounds: LatLngBounds(
                  canakkaleSouthWestBound,
                  canakkaleNorthEastBound,
                ),
              ),
              interactionOptions: const InteractionOptions(
                flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
              ),
              onTap: (_, _) {
                if (!isWide && _selectedPlace != null) {
                  setState(() => _selectedPlace = null);
                }
              },
            ),
            children: [
              if (widget.enableNetworkTiles)
                TileLayer(
                  key: ValueKey(_layerMode),
                  urlTemplate: _tileUrl,
                  userAgentPackageName: 'tr.tubitak.adim_adim_canakkale',
                  maxNativeZoom: 19,
                )
              else
                const ColoredBox(color: Color(0xFFDCE6EE)),

              // Adım Adım Yürüyüş Rotası çizgisi
              if (_showRoute && visiblePlaces.length >= 2)
                PolylineLayer(
                  polylines: [
                    Polyline(
                      points: visiblePlaces.map((p) => p.coordinates).toList(),
                      strokeWidth: 4,
                      color: AppColors.antiqueGold.withValues(alpha: 0.92),
                      borderStrokeWidth: 2,
                      borderColor: AppColors.navy.withValues(alpha: 0.7),
                      pattern: StrokePattern.dashed(segments: const [10, 7]),
                    ),
                  ],
                ),

              // Özel sembollü tarihi nokta marker'ları
              MarkerLayer(
                markers: visiblePlaces.map((place) {
                  final isSelected = selected?.id == place.id;
                  return Marker(
                    point: place.coordinates,
                    width: 156,
                    height: 98,
                    alignment: Alignment.center,
                    child: PlaceMarkerWidget(
                      place: place,
                      isSelected: isSelected,
                      onTap: () => _selectPlace(place),
                    ),
                  );
                }).toList(),
              ),
            ],
          ),

          // 2. Üst-Sol: Başlık, Arama ve Kategori Filtreleri
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Align(
                alignment: Alignment.topLeft,
                child: TopMapBar(
                  searchController: _searchController,
                  searchQuery: _searchQuery,
                  selectedCategory: _selectedCategory,
                  matchingPlaces: visiblePlaces,
                  onSearchChanged: (value) =>
                      setState(() => _searchQuery = value),
                  onClearSearch: () => setState(() {
                    _searchQuery = '';
                    _searchController.clear();
                  }),
                  onCategorySelected: (category) => setState(() {
                    _selectedCategory = category;
                  }),
                  onPlacePicked: (place) =>
                      _selectPlace(place, closeSearch: true),
                ),
              ),
            ),
          ),

          // 3. Sağ / Alt-Sağ Harita Kontrolleri (Uydu/Harita, Rota, Zoom)
          AnimatedPositioned(
            duration: const Duration(milliseconds: 240),
            curve: Curves.easeOutCubic,
            right: isWide && selected != null ? 436 : 16,
            bottom: !isWide && selected != null ? 24 : 24,
            child: SafeArea(
              child: MapActionButtons(
                layerMode: _layerMode,
                showRoute: _showRoute,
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

          // 4. Alt-Sol: Başlangıç ipucu + Harita kaynak atfı
          Positioned(
            left: 16,
            bottom: 16,
            child: SafeArea(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (selected == null && !_isLoading && _errorMessage == null && _places.isNotEmpty)
                    Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 13,
                        vertical: 9,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.navy.withValues(alpha: 0.92),
                        borderRadius: BorderRadius.circular(14),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.2),
                            blurRadius: 10,
                            offset: const Offset(0, 3),
                          ),
                        ],
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.touch_app_rounded,
                            color: AppColors.antiqueGold,
                            size: 18,
                          ),
                          SizedBox(width: 8),
                          Text(
                            'Bir sembole tıklayarak görselleri ve tarihçeyi inceleyin',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.88),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      _attributionText,
                      style: const TextStyle(
                        fontSize: 11,
                        color: AppColors.mutedInk,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          // 5. Geniş Ekranda (Web/Masaüstü) Sağ Yan Detay Paneli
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
                          currentIndex: effectiveIndex,
                          totalCount: navList.length,
                          onClose: () => setState(() => _selectedPlace = null),
                          onPrevious: () => _stepToAdjacentPlace(-1),
                          onNext: () => _stepToAdjacentPlace(1),
                          onFocusMap: () =>
                              _animatedMapMove(selected.coordinates, 17.2),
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
                  currentIndex: effectiveIndex,
                  totalCount: navList.length,
                  scrollController: scrollController,
                  isBottomSheet: true,
                  onClose: () => setState(() => _selectedPlace = null),
                  onPrevious: () => _stepToAdjacentPlace(-1),
                  onNext: () => _stepToAdjacentPlace(1),
                  onFocusMap: () =>
                      _animatedMapMove(selected.coordinates, 17.2),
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
                            color: AppColors.antiqueGold,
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
          else if (_errorMessage != null)
            Positioned.fill(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 380),
                  child: Card(
                    margin: const EdgeInsets.all(20),
                    elevation: 10,
                    color: AppColors.cardSurface,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(18),
                      side: const BorderSide(color: AppColors.border),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.cloud_off_rounded,
                            size: 38,
                            color: AppColors.troyCrimson,
                          ),
                          const SizedBox(height: 10),
                          const Text(
                            'Durak Verileri Alınamadı',
                            style: TextStyle(
                              fontSize: 16.5,
                              fontWeight: FontWeight.w800,
                              color: AppColors.ink,
                            ),
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            _errorMessage!,
                            style: const TextStyle(
                              fontSize: 13,
                              height: 1.45,
                              color: AppColors.mutedInk,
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
