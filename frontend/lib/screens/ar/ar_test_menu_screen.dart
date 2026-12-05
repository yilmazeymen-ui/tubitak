import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';

import '../../models/ar_target.dart';
import '../../models/historical_place.dart';
import '../../services/location_service.dart';
import '../../services/places_api_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/ar_math.dart';
import '../../widgets/ar_proximity_banner.dart';
import 'ar_camera_screen.dart';

/// Sadeleştirilmiş AR Deneme Menüsü.
class ArTestMenuScreen extends StatefulWidget {
  const ArTestMenuScreen({
    super.key,
    required this.places,
    this.apiService,
    this.locationService,
    this.enableHardwareCamera = true,
  });

  final List<HistoricalPlace> places;
  final PlacesApiService? apiService;
  final LocationService? locationService;
  final bool enableHardwareCamera;

  @override
  State<ArTestMenuScreen> createState() => _ArTestMenuScreenState();
}

class _ArTestMenuScreenState extends State<ArTestMenuScreen> {
  static const List<double> _distancePresets = [15.0, 40.0, 100.0];
  static const List<double> _roomHeightPresets = [1.5, 4.0, 10.0];

  ArTarget? _activeProximityTarget;
  bool _isSimulatedProximity = false;
  double _simulatedDistanceMeters = 40.0;
  double _roomHeightMeters = 1.5;

  bool _isScanningGps = false;
  bool _isPlacingRoomPoint = false;
  String? _gpsMessage;
  List<ArTarget> _gpsNearbyTargets = const [];
  HistoricalPlace? _roomTestPlace;

  List<HistoricalPlace> get _arPlaces => [
        ?_roomTestPlace,
        ...widget.places.where((p) => p.arEnabled),
      ];

  Future<void> _placeArInMyRoom() async {
    setState(() {
      _isPlacingRoomPoint = true;
      _gpsMessage = null;
    });

    final locationService = widget.locationService ?? const LocationService();
    LatLng userOrigin;
    bool usedSimulation = false;

    try {
      userOrigin = await locationService.getCurrentLocation();
    } catch (_) {
      usedSimulation = true;
      userOrigin = const LatLng(40.149612, 26.402049);
    }

    // Mevcut konumun 5 metre kuzeyine geçici deneme noktası yerleştir
    final roomCoords = ArMath.offsetPoint(
      userOrigin,
      distanceMeters: 5.0,
      bearingDegrees: 0.0,
    );

    final roomPlace = HistoricalPlace(
      id: 'room_ar_test_point',
      stopNumber: 0,
      name: 'Deneme Noktası',
      subtitle: 'Geçici AR Konumu',
      category: PlaceCategory.monument,
      era: HistoricalEra.republic,
      yearLabel: 'Test',
      coordinates: roomCoords,
      symbolType: PlaceSymbolType.trojanHorse,
      imageFolder: '',
      photos: const [],
      summary: 'AR kamera ve yön okunu test etmek için oluşturulan geçici nokta.',
      history:
          'Mevcut konumunuzun 5 metre kuzeyine yerleştirilmiştir. Kamerayı kuzeye çevirerek yön okunu ve bilgi kartını test edebilirsiniz.',
      culturalNote: 'Geçici test noktasıdır; uygulama kapatıldığında silinir.',
      address: 'Mevcut Konum (+5 m Kuzey)',
      sources: const [],
      isLocalCustom: true,
      arEnabled: true,
      arTriggerRadiusMeters: 50,
      arHeightMeters: _roomHeightMeters,
      arShortGuide:
          'Geçici deneme noktası. Kamerayı kuzeye çevirerek yön okunu ve bilgi kartını test edin.',
    );

    final target = ArTarget.fromCoordinates(
      place: roomPlace,
      userLocation: userOrigin,
    );

    if (!mounted) return;
    setState(() {
      _isPlacingRoomPoint = false;
      _roomTestPlace = roomPlace;
      _activeProximityTarget = target;
      _isSimulatedProximity = usedSimulation;
      _gpsMessage = usedSimulation
          ? 'Konum alınamadı; deneme noktası simülasyon modunda (5 m) oluşturuldu.'
          : 'Deneme noktası 5 m kuzeyinize eklendi. "AR Aç" ile deneyebilirsiniz.';
    });
  }

  void _simulateApproach(HistoricalPlace place, {double? distanceMeters}) {
    final dist = distanceMeters ?? _simulatedDistanceMeters;
    final simulatedOrigin = ArMath.offsetPoint(
      place.coordinates,
      distanceMeters: dist,
      bearingDegrees: 180.0,
    );
    final target = ArTarget.fromCoordinates(
      place: place,
      userLocation: simulatedOrigin,
    );
    setState(() {
      _activeProximityTarget = target;
      _isSimulatedProximity = true;
      _gpsMessage = null;
    });
  }

  Future<void> _scanWithRealGps() async {
    setState(() {
      _isScanningGps = true;
      _gpsMessage = null;
    });

    final locationService = widget.locationService ?? const LocationService();
    try {
      final LatLng position = await locationService.getCurrentLocation();
      List<ArTarget> targets = const [];

      if (widget.apiService != null) {
        try {
          targets = await widget.apiService!.fetchNearbyArPlaces(
            lat: position.latitude,
            lng: position.longitude,
            radiusMeters: 2500,
          );
        } catch (_) {
          targets = _computeLocalTargets(position);
        }
      } else {
        targets = _computeLocalTargets(position);
      }

      if (!mounted) return;
      final closestWithin = targets.where((t) => t.isWithinTriggerRadius);
      setState(() {
        _isScanningGps = false;
        _gpsNearbyTargets = targets;
        if (closestWithin.isNotEmpty) {
          _activeProximityTarget = closestWithin.first;
          _isSimulatedProximity = false;
          _gpsMessage =
              'Yakınınızda ${closestWithin.length} AR noktası bulundu.';
        } else if (targets.isNotEmpty) {
          _gpsMessage =
              'En yakın: ${targets.first.place.name} (${targets.first.formattedDistance})';
        } else {
          _gpsMessage = 'Yakında AR destekli durak bulunamadı.';
        }
      });
    } on LocationLookupException catch (e) {
      if (!mounted) return;
      setState(() {
        _isScanningGps = false;
        _gpsMessage = e.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isScanningGps = false;
        _gpsMessage = 'Konum alınamadı.';
      });
    }
  }

  List<ArTarget> _computeLocalTargets(LatLng origin) {
    return _arPlaces
        .map(
          (place) => ArTarget.fromCoordinates(
            place: place,
            userLocation: origin,
          ),
        )
        .toList()
      ..sort((a, b) => a.distanceMeters.compareTo(b.distanceMeters));
  }

  void _openArCamera({
    required HistoricalPlace place,
    required bool simulationMode,
    double? distanceMeters,
  }) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ArCameraScreen(
          places: _arPlaces,
          initialPlace: place,
          simulationMode: simulationMode,
          initialSimulatedDistanceMeters:
              distanceMeters ?? _simulatedDistanceMeters,
          enableHardwareCamera: widget.enableHardwareCamera,
        ),
      ),
    );
  }

  String? _gpsDistanceFor(String placeId) {
    for (final target in _gpsNearbyTargets) {
      if (target.place.id == placeId) {
        return target.formattedDistance;
      }
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final places = _arPlaces;

    return Scaffold(
      backgroundColor: palette.pageBg,
      appBar: AppBar(
        title: const Text(
          'AR Deneme Menüsü',
          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18),
        ),
        actions: [
          IconButton(
            key: const ValueKey('ar_test_scan_gps_button'),
            tooltip: 'Gerçek GPS ile Tara',
            onPressed: _isScanningGps ? null : _scanWithRealGps,
            icon: _isScanningGps
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.my_location_rounded),
          ),
          if (places.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: FilledButton.icon(
                onPressed: () => _openArCamera(
                  place: _activeProximityTarget?.place ?? places.first,
                  simulationMode: false,
                ),
                style: FilledButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                ),
                icon: const Icon(Icons.camera_alt_rounded, size: 16),
                label: const Text('Canlı AR'),
              ),
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        children: [
          // 1. Yakınlaşma bildirimi (yalnızca bir durak simüle edildiğinde veya yakındaysa)
          if (_activeProximityTarget != null) ...[
            ArProximityBanner(
              key: const ValueKey('ar_test_proximity_banner'),
              target: _activeProximityTarget!,
              isSimulated: _isSimulatedProximity,
              onOpenArCamera: () => _openArCamera(
                place: _activeProximityTarget!.place,
                simulationMode: _isSimulatedProximity,
                distanceMeters: _activeProximityTarget!.distanceMeters,
              ),
              onDismiss: () => setState(() => _activeProximityTarget = null),
            ),
            const SizedBox(height: 12),
          ],

          // 2. GPS bilgi mesajı (yalnızca tarama sonucu varsa)
          if (_gpsMessage != null) ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              decoration: BoxDecoration(
                color: palette.cardSurface,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: palette.border),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.info_outline_rounded,
                    size: 16,
                    color: palette.primary,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _gpsMessage!,
                      style: TextStyle(
                        color: palette.heading,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
          ],

          // 3. Odama AR Noktası Koy butonu + mesafe seçici
          SizedBox(
            width: double.infinity,
            child: FilledButton.tonalIcon(
              key: const ValueKey('ar_place_in_room_button'),
              onPressed: _isPlacingRoomPoint ? null : _placeArInMyRoom,
              style: FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              icon: _isPlacingRoomPoint
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.add_location_alt_rounded, size: 20),
              label: Text(
                _isPlacingRoomPoint
                    ? 'Konum Alınıyor...'
                    : (_roomTestPlace == null
                        ? 'Deneme Noktası Ekle (5 m)'
                        : 'Deneme Noktasını Güncelle'),
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ),

          const SizedBox(height: 12),

          // 4. Tek satırlık sade simülasyon mesafe ve yükseklik seçici
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 6,
            runSpacing: 6,
            children: [
              Text(
                'Mesafe:',
                style: TextStyle(
                  color: palette.mutedInk,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
              for (final preset in _distancePresets)
                ChoiceChip(
                  label: Text('${preset.round()} m'),
                  selected: _simulatedDistanceMeters == preset,
                  visualDensity: VisualDensity.compact,
                  onSelected: (_) =>
                      setState(() => _simulatedDistanceMeters = preset),
                ),
              const SizedBox(width: 8),
              Text(
                'Yükseklik:',
                style: TextStyle(
                  color: palette.mutedInk,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
              for (final h in _roomHeightPresets)
                ChoiceChip(
                  label: Text(
                    h == h.roundToDouble() ? '${h.round()} m' : '$h m',
                  ),
                  selected: _roomHeightMeters == h,
                  visualDensity: VisualDensity.compact,
                  onSelected: (_) => setState(() => _roomHeightMeters = h),
                ),
            ],
          ),

          const SizedBox(height: 12),

          // 4. Sade durak listesi
          if (places.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 32),
              child: Center(
                child: Text(
                  'Henüz AR destekli durak yüklenmedi.',
                  style: TextStyle(color: palette.mutedInk, fontSize: 13.5),
                ),
              ),
            )
          else
            Material(
              color: palette.cardSurface,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: BorderSide(color: palette.border),
              ),
              clipBehavior: Clip.antiAlias,
              child: ListView.separated(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: places.length,
                separatorBuilder: (_, _) =>
                    Divider(height: 1, color: palette.border),
                itemBuilder: (context, index) {
                  final place = places[index];
                  final gpsDist = _gpsDistanceFor(place.id);
                  final isSelected =
                      _activeProximityTarget?.place.id == place.id;

                  return ListTile(
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 4,
                    ),
                    selected: isSelected,
                    leading: CircleAvatar(
                      radius: 16,
                      backgroundColor: place.category.color,
                      child: Text(
                        '${place.stopNumber}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                          fontSize: 12,
                        ),
                      ),
                    ),
                    title: Text(
                      place.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: palette.heading,
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                      ),
                    ),
                    subtitle: Text(
                      gpsDist != null
                          ? '${place.yearLabel} • GPS: $gpsDist'
                          : '${place.yearLabel} • ${place.category.label}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: palette.mutedInk,
                        fontSize: 12,
                      ),
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          key: ValueKey('ar_simulate_${place.id}'),
                          tooltip:
                              'Yaklaş (${_simulatedDistanceMeters.round()} m)',
                          onPressed: () => _simulateApproach(place),
                          icon: Icon(
                            Icons.near_me_rounded,
                            size: 20,
                            color: isSelected
                                ? palette.primary
                                : palette.mutedInk,
                          ),
                        ),
                        IconButton(
                          key: ValueKey('ar_open_direct_${place.id}'),
                          tooltip: 'AR Kamerayı Aç',
                          onPressed: () => _openArCamera(
                            place: place,
                            simulationMode: true,
                          ),
                          icon: Icon(
                            Icons.view_in_ar_rounded,
                            size: 22,
                            color: palette.primary,
                          ),
                        ),
                      ],
                    ),
                    onTap: () => _simulateApproach(place),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }
}
