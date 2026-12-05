import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_compass/flutter_compass.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:sensors_plus/sensors_plus.dart';

import '../models/ar_target.dart';
import '../models/historical_place.dart';
import '../utils/ar_math.dart';

/// AR ekranı için gerçek GPS/pusula sensörlerini veya test amaçlı simülasyon verilerini yönetir.
class ArSensorController extends ChangeNotifier {
  ArSensorController({
    required List<HistoricalPlace> places,
    bool initialSimulationMode = false,
    LatLng? initialSimulatedLocation,
    double initialHeadingDegrees = 0.0,
    double initialPitchDegrees = 0.0,
    String? initialTargetPlaceId,
  })  : _places = places.where((p) => p.arEnabled).toList(growable: false),
        _simulationMode = initialSimulationMode,
        _headingDegrees = initialHeadingDegrees,
        _pitchDegrees = initialPitchDegrees,
        _userLocation = initialSimulatedLocation,
        _activeTargetId = initialTargetPlaceId {
    _recomputeTargets();
  }

  static const double _pitchSmoothingAlpha = 0.18;

  List<HistoricalPlace> _places;
  bool _simulationMode;
  LatLng? _userLocation;
  double _headingDegrees;
  double _pitchDegrees;
  bool _hasCompassData = false;
  bool _hasPitchData = false;
  String? _activeTargetId;
  String? _statusMessage;

  List<ArTarget> _targets = const [];

  StreamSubscription<CompassEvent>? _compassSubscription;
  StreamSubscription<AccelerometerEvent>? _accelerometerSubscription;
  StreamSubscription<Position>? _positionSubscription;
  bool _disposed = false;

  bool get simulationMode => _simulationMode;
  LatLng? get userLocation => _userLocation;
  double get headingDegrees => _headingDegrees;
  double get pitchDegrees => _pitchDegrees;
  bool get hasCompassData => _hasCompassData || _simulationMode;
  bool get hasPitchData => _hasPitchData || _simulationMode;
  String? get statusMessage => _statusMessage;
  List<ArTarget> get targets => _targets;

  ArTarget? get activeTarget {
    if (_targets.isEmpty) return null;
    if (_activeTargetId != null) {
      for (final target in _targets) {
        if (target.place.id == _activeTargetId) {
          return target;
        }
      }
    }
    return _targets.first;
  }

  ArTarget? get closestWithinTriggerRadius {
    for (final target in _targets) {
      if (target.isWithinTriggerRadius) {
        return target;
      }
    }
    return null;
  }

  void updatePlaces(List<HistoricalPlace> places) {
    _places = places.where((p) => p.arEnabled).toList(growable: false);
    _recomputeTargets();
    _safeNotify();
  }

  /// Gerçek cihaz GPS ve pusula akışını başlatır (simülasyon modu kapalıysa).
  Future<void> startSensors() async {
    if (_simulationMode) {
      _statusMessage = 'Simülasyon modu etkin';
      _safeNotify();
      return;
    }

    _startCompassStream();
    _startPitchStream();
    await _startLocationStream();
  }

  void _startPitchStream() {
    _accelerometerSubscription?.cancel();
    if (kIsWeb) return;

    try {
      _accelerometerSubscription = accelerometerEventStream(
        samplingPeriod: SensorInterval.uiInterval,
      ).listen(
        (event) {
          if (_simulationMode) return;
          final rawPitch = ArMath.calculatePitchFromAccelerometer(
            ax: event.x,
            ay: event.y,
            az: event.z,
          ).clamp(-85.0, 85.0).toDouble();

          if (!_hasPitchData) {
            _pitchDegrees = rawPitch;
            _hasPitchData = true;
          } else {
            _pitchDegrees = _pitchDegrees +
                _pitchSmoothingAlpha * (rawPitch - _pitchDegrees);
          }
          _safeNotify();
        },
        onError: (_) {},
      );
    } catch (_) {
      // İvmeölçer olmayan ortamlarda sessizce 0° (ufuk) kullanılır.
    }
  }

  void _startCompassStream() {
    _compassSubscription?.cancel();
    if (kIsWeb) {
      _statusMessage =
          'Tarayıcıda pusula sensörü yok; yönü kaydırıcıyla ayarlayabilirsiniz.';
      _safeNotify();
      return;
    }

    try {
      final events = FlutterCompass.events;
      if (events == null) {
        _statusMessage = 'Bu cihazda pusula sensörü bulunamadı.';
        _safeNotify();
        return;
      }
      _compassSubscription = events.listen(
        (event) {
          final heading = event.heading;
          if (heading == null || heading.isNaN) return;
          _hasCompassData = true;
          _headingDegrees = (heading + 360.0) % 360.0;
          _safeNotify();
        },
        onError: (_) {
          _statusMessage = 'Pusula verisi okunamadı.';
          _safeNotify();
        },
      );
    } catch (_) {
      _statusMessage = 'Pusula başlatılamadı; manuel yön kontrolü kullanılabilir.';
      _safeNotify();
    }
  }

  Future<void> _startLocationStream() async {
    _positionSubscription?.cancel();
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        _statusMessage = 'Konum servisi kapalı.';
        _safeNotify();
        return;
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }

      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        _statusMessage = 'Konum izni verilmedi.';
        _safeNotify();
        return;
      }

      final current = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
        ),
      );
      _userLocation = LatLng(current.latitude, current.longitude);
      _statusMessage = null;
      _recomputeTargets();
      _safeNotify();

      _positionSubscription = Geolocator.getPositionStream(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          distanceFilter: 2,
        ),
      ).listen(
        (position) {
          if (_simulationMode) return;
          _userLocation = LatLng(position.latitude, position.longitude);
          _recomputeTargets();
          _safeNotify();
        },
        onError: (_) {
          _statusMessage = 'Canlı konum akışı kesildi.';
          _safeNotify();
        },
      );
    } catch (_) {
      _statusMessage = 'Konum alınamadı; simülasyon modunu kullanabilirsiniz.';
      _safeNotify();
    }
  }

  void setSimulationMode(bool enabled) {
    if (_simulationMode == enabled) return;
    _simulationMode = enabled;
    if (enabled) {
      _compassSubscription?.cancel();
      _accelerometerSubscription?.cancel();
      _positionSubscription?.cancel();
      _statusMessage = 'Simülasyon modu etkin';
      if (_userLocation == null && _places.isNotEmpty) {
        simulateNearPlace(_places.first, distanceMeters: 45);
        return;
      }
    } else {
      _statusMessage = null;
      unawaited(startSensors());
    }
    _recomputeTargets();
    _safeNotify();
  }

  /// Kullanıcıyı seçili [place] durağının [distanceMeters] güneyinde konumlandırır
  /// (böylece hedef doğrudan kuzeyde / 0° yönünde olur) ve hedefi aktif yapar.
  void simulateNearPlace(
    HistoricalPlace place, {
    double distanceMeters = 45.0,
    double bearingFromPlaceDegrees = 180.0,
    double? headingDegrees,
  }) {
    _simulationMode = true;
    _compassSubscription?.cancel();
    _accelerometerSubscription?.cancel();
    _positionSubscription?.cancel();
    _activeTargetId = place.id;
    _userLocation = ArMath.offsetPoint(
      place.coordinates,
      distanceMeters: distanceMeters,
      bearingDegrees: bearingFromPlaceDegrees,
    );
    _recomputeTargets();
    if (headingDegrees != null) {
      _headingDegrees = (headingDegrees + 360.0) % 360.0;
    } else if (activeTarget != null) {
      // İlk açılışta hedefin hafif soluna bakarak kullanıcının okun dönüşünü görmesini sağlar.
      _headingDegrees = (activeTarget!.bearingDegrees - 35.0 + 360.0) % 360.0;
    }
    _statusMessage = 'Simülasyon: ${place.name} yakınında';
    _safeNotify();
  }

  void setSimulatedHeading(double degrees) {
    _headingDegrees = ((degrees % 360.0) + 360.0) % 360.0;
    _safeNotify();
  }

  void setSimulatedPitch(double degrees) {
    _pitchDegrees = degrees.clamp(-75.0, 75.0).toDouble();
    _safeNotify();
  }

  void setSimulatedDistanceToActiveTarget(double distanceMeters) {
    final target = activeTarget;
    if (target == null) return;
    _simulationMode = true;
    final clamped = distanceMeters.clamp(3.0, 500.0).toDouble();
    final reverseBearing = (target.bearingDegrees + 180.0) % 360.0;
    _userLocation = ArMath.offsetPoint(
      target.place.coordinates,
      distanceMeters: clamped,
      bearingDegrees: reverseBearing,
    );
    _recomputeTargets();
    _safeNotify();
  }

  void selectTarget(String placeId) {
    _activeTargetId = placeId;
    _safeNotify();
  }

  void _recomputeTargets() {
    if (_places.isEmpty) {
      _targets = const [];
      return;
    }
    final origin = _userLocation;
    if (origin == null) {
      _targets = _places
          .map(
            (place) => ArTarget(
              place: place,
              distanceMeters: 0,
              bearingDegrees: 0,
              isWithinTriggerRadius: false,
            ),
          )
          .toList(growable: false);
      return;
    }

    final list = _places
        .map(
          (place) => ArTarget.fromCoordinates(
            place: place,
            userLocation: origin,
          ),
        )
        .toList()
      ..sort((a, b) => a.distanceMeters.compareTo(b.distanceMeters));
    _targets = list;
  }

  void _safeNotify() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _compassSubscription?.cancel();
    _accelerometerSubscription?.cancel();
    _positionSubscription?.cancel();
    super.dispose();
  }
}
