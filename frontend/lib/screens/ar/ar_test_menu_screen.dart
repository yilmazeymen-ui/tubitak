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

/// AR sistemini masaüstünde, emülatörde veya sahada hızlıca test etmek için
/// hazırlanmış sade AR Deneme Menüsü.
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
  ArTarget? _activeProximityTarget;
  bool _isSimulatedProximity = false;
  double _simulatedDistanceMeters = 40.0;

  bool _isScanningGps = false;
  String? _gpsMessage;
  List<ArTarget> _gpsNearbyTargets = const [];

  List<HistoricalPlace> get _arPlaces =>
      widget.places.where((p) => p.arEnabled).toList(growable: false);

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
              'Yakınınızda ${closestWithin.length} AR noktası tespit edildi!';
        } else if (targets.isNotEmpty) {
          _gpsMessage =
              'En yakın durak: ${targets.first.place.name} (${targets.first.formattedDistance}). '
              'Test etmek için aşağıdan yakınlaşma simülasyonu başlatabilirsiniz.';
        } else {
          _gpsMessage = 'Yakında AR destekli tarihî durak bulunamadı.';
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
        _gpsMessage =
            'Konum alınamadı. Aşağıdaki listeden simülasyon ile deneyebilirsiniz.';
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

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final places = _arPlaces;

    return Scaffold(
      backgroundColor: palette.pageBg,
      appBar: AppBar(
        title: const Text(
          'AR Deneme Menüsü',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        actions: [
          if (places.isNotEmpty)
            TextButton.icon(
              onPressed: () => _openArCamera(
                place: _activeProximityTarget?.place ?? places.first,
                simulationMode: false,
              ),
              icon: const Icon(Icons.camera_alt_rounded, size: 18),
              label: const Text('Canlı AR'),
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
        children: [
          // 1. Aktif Yakınlaşma Bildirimi (konuma yaklaşınca çıkan buton önizlemesi)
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
            const SizedBox(height: 14),
          ],

          // 2. Üst Bilgi & Gerçek GPS Tarama Kartı
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  palette.heroGradientStart,
                  palette.heroGradientEnd,
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(
                      Icons.view_in_ar_rounded,
                      color: AppColors.softSky,
                      size: 24,
                    ),
                    SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Canlı AR Rehber & Simülasyon',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  'Konuma yaklaştığınızda çıkan "AR Aç" butonunu, hedefe dönen AR yön okunu ve Zaman Penceresi arşiv bindirmesini buradan anında deneyebilirsiniz.',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.86),
                    fontSize: 13,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        key: const ValueKey('ar_test_scan_gps_button'),
                        onPressed: _isScanningGps ? null : _scanWithRealGps,
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.skyBlue,
                          foregroundColor: AppColors.deepSea,
                        ),
                        icon: _isScanningGps
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Icon(Icons.my_location_rounded, size: 18),
                        label: Text(
                          _isScanningGps
                              ? 'Konum Taranıyor...'
                              : 'Gerçek GPS ile Tara',
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                      ),
                    ),
                  ],
                ),
                if (_gpsMessage != null) ...[
                  const SizedBox(height: 10),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.25),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      _gpsMessage!,
                      style: const TextStyle(
                        color: AppColors.softSky,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),

          const SizedBox(height: 16),

          // 3. Simülasyon Yaklaşma Mesafesi Ayarı
          Container(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
            decoration: BoxDecoration(
              color: palette.cardSurface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: palette.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.straighten_rounded,
                      color: palette.primary,
                      size: 18,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'Simülasyon Mesafesi',
                      style: TextStyle(
                        color: palette.heading,
                        fontWeight: FontWeight.w700,
                        fontSize: 13.5,
                      ),
                    ),
                    const Spacer(),
                    Text(
                      '${_simulatedDistanceMeters.round()} m',
                      style: TextStyle(
                        color: palette.primary,
                        fontWeight: FontWeight.w800,
                        fontSize: 14,
                      ),
                    ),
                  ],
                ),
                Slider(
                  value: _simulatedDistanceMeters,
                  min: 10,
                  max: 140,
                  divisions: 26,
                  onChanged: (val) =>
                      setState(() => _simulatedDistanceMeters = val),
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),

          // 4. Durak Listesi
          Text(
            'Deneme Yapılacak Tarihî Duraklar (${places.length})',
            style: TextStyle(
              color: palette.heading,
              fontSize: 15,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 10),

          if (places.isEmpty)
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: palette.cardSurface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: palette.border),
              ),
              child: Text(
                'Henüz AR destekli durak yüklenmedi. Harita veya Keşfet ekranından durakların yüklenmesini bekleyin.',
                style: TextStyle(color: palette.mutedInk, fontSize: 13),
              ),
            )
          else
            for (final place in places) ...[
              _ArTestPlaceCard(
                place: place,
                gpsDistanceLabel: _gpsDistanceFor(place.id),
                simulatedDistanceMeters: _simulatedDistanceMeters,
                isSimulatedActive: _activeProximityTarget?.place.id == place.id,
                onSimulateNear: () => _simulateApproach(place),
                onOpenArDirectly: () => _openArCamera(
                  place: place,
                  simulationMode: true,
                ),
              ),
              const SizedBox(height: 10),
            ],
        ],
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
}

class _ArTestPlaceCard extends StatelessWidget {
  const _ArTestPlaceCard({
    required this.place,
    required this.simulatedDistanceMeters,
    required this.isSimulatedActive,
    required this.onSimulateNear,
    required this.onOpenArDirectly,
    this.gpsDistanceLabel,
  });

  final HistoricalPlace place;
  final String? gpsDistanceLabel;
  final double simulatedDistanceMeters;
  final bool isSimulatedActive;
  final VoidCallback onSimulateNear;
  final VoidCallback onOpenArDirectly;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: palette.cardSurface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isSimulatedActive ? palette.primary : palette.border,
          width: isSimulatedActive ? 1.8 : 1.0,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 18,
                backgroundColor: place.category.color,
                child: Text(
                  '${place.stopNumber}',
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                    fontSize: 13,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      place.name,
                      style: TextStyle(
                        color: palette.heading,
                        fontWeight: FontWeight.w800,
                        fontSize: 14.5,
                      ),
                    ),
                    Text(
                      '${place.era.label} • Tetikleme: ${place.arTriggerRadiusMeters} m'
                      '${gpsDistanceLabel != null ? ' • GPS: $gpsDistanceLabel' : ''}',
                      style: TextStyle(
                        color: palette.mutedInk,
                        fontSize: 11.5,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            place.effectiveArGuide,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: palette.mutedInk,
              fontSize: 12.5,
              height: 1.35,
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  key: ValueKey('ar_simulate_${place.id}'),
                  onPressed: onSimulateNear,
                  icon: const Icon(Icons.near_me_rounded, size: 16),
                  label: Text(
                    'Yaklaş (${simulatedDistanceMeters.round()} m)',
                    style: const TextStyle(fontSize: 12.5),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: FilledButton.icon(
                  key: ValueKey('ar_open_direct_${place.id}'),
                  onPressed: onOpenArDirectly,
                  icon: const Icon(Icons.view_in_ar_rounded, size: 16),
                  label: const Text(
                    'AR Kamerayı Aç',
                    style: TextStyle(fontSize: 12.5),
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
