import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_compass/flutter_compass.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:sensors_plus/sensors_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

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
        _headingStage1 = initialHeadingDegrees,
        _pitchDegrees = initialPitchDegrees,
        _pitchStage1 = initialPitchDegrees,
        _userLocation = initialSimulatedLocation,
        _activeTargetId = initialTargetPlaceId {
    _recomputeTargets();
  }

  // 1. kademe (seri — nokta/pin için)
  static const double _pitchFastSlowAlpha = 0.08;
  static const double _pitchFastHighAlpha = 0.20;
  static const double _pitchFastDeadband = 0.20;

  static const double _headingFastSlowAlpha = 0.10;
  static const double _headingFastHighAlpha = 0.24;
  static const double _headingFastDeadband = 0.25;

  // 2. kademe (ağır yumuşatma — metin kutusu için)
  static const double _pitchCardAlpha = 0.08;
  static const double _pitchCardDeadband = 0.45;

  static const double _headingCardAlpha = 0.09;
  static const double _headingCardDeadband = 0.65;

  static const String _prefHeadingOffsetKey = 'ar_calibration_heading_offset';
  static const String _prefPitchOffsetKey = 'ar_calibration_pitch_offset';

  List<HistoricalPlace> _places;
  bool _simulationMode;
  LatLng? _userLocation;
  double _headingDegrees;
  double _headingStage1;
  double _pitchDegrees;
  double _pitchStage1;
  double _headingOffsetDegrees = 0.0;
  double _pitchOffsetDegrees = 0.0;
  bool _hasCompassData = false;
  bool _hasPitchData = false;
  String? _activeTargetId;
  String? _statusMessage;

  List<ArTarget> _targets = const [];

  StreamSubscription<CompassEvent>? _compassSubscription;
  StreamSubscription<AccelerometerEvent>? _accelerometerSubscription;
  StreamSubscription<Position>? _positionSubscription;
  bool _isPaused = false;
  bool _disposed = false;

  bool get simulationMode => _simulationMode;
  bool get isPaused => _isPaused;
  LatLng? get userLocation => _userLocation;
  double get headingOffsetDegrees => _headingOffsetDegrees;
  double get pitchOffsetDegrees => _pitchOffsetDegrees;
  bool get hasCalibrationOffset =>
      _headingOffsetDegrees.abs() >= 0.5 || _pitchOffsetDegrees.abs() >= 0.5;

  double get headingDegrees =>
      (_headingDegrees + _headingOffsetDegrees + 360.0) % 360.0;
  double get pitchDegrees =>
      (_pitchDegrees + _pitchOffsetDegrees).clamp(-85.0, 85.0).toDouble();

  /// Nokta (pin) için daha seri tepki veren 1. kademe pusula ve eğim açıları.
  double get fastHeadingDegrees =>
      ((_simulationMode ? _headingDegrees : _headingStage1) +
              _headingOffsetDegrees +
              360.0) %
          360.0;
  double get fastPitchDegrees =>
      ((_simulationMode ? _pitchDegrees : _pitchStage1) + _pitchOffsetDegrees)
          .clamp(-85.0, 85.0)
          .toDouble();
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
    if (_disposed || _isPaused) return;
    if (_simulationMode) {
      _statusMessage = 'Simülasyon modu etkin';
      _safeNotify();
      return;
    }

    _startCompassStream();
    _startPitchStream();
    await _startLocationStream();
  }

  /// Uygulama arka plana alındığında tüm donanım sensör akışlarını duraklatır.
  void pauseSensors() {
    if (_isPaused) return;
    _isPaused = true;
    _cancelSensorSubscriptions();
    _safeNotify();
  }

  /// Uygulama tekrar ön plana geldiğinde sensör akışlarını yeniden başlatır.
  Future<void> resumeSensors() async {
    if (!_isPaused || _disposed) return;
    _isPaused = false;
    if (!_simulationMode) {
      await startSensors();
    } else {
      _safeNotify();
    }
  }

  void _cancelSensorSubscriptions() {
    _compassSubscription?.cancel();
    _compassSubscription = null;
    _accelerometerSubscription?.cancel();
    _accelerometerSubscription = null;
    _positionSubscription?.cancel();
    _positionSubscription = null;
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
            _pitchStage1 = rawPitch;
            _pitchDegrees = rawPitch;
            _hasPitchData = true;
            _safeNotify();
            return;
          }

          var changed = false;

          // 1. kademe: Nokta (pin) için önceki seri ayarlar
          final delta1 = rawPitch - _pitchStage1;
          if (delta1.abs() >= _pitchFastDeadband) {
            final alpha1 = delta1.abs() > 3.5
                ? _pitchFastHighAlpha
                : _pitchFastSlowAlpha;
            _pitchStage1 += alpha1 * delta1;
            changed = true;
          }

          // 2. kademe: Metin kutusu için güçlü yumuşatma
          final delta2 = _pitchStage1 - _pitchDegrees;
          if (delta2.abs() >= _pitchCardDeadband) {
            final alpha2 = delta2.abs() > 6.0 ? 0.20 : _pitchCardAlpha;
            _pitchDegrees += alpha2 * delta2;
            changed = true;
          }

          if (changed) _safeNotify();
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
          if (_simulationMode) return;
          final heading = event.heading;
          if (heading == null || heading.isNaN) return;
          final normalized = (heading + 360.0) % 360.0;

          if (!_hasCompassData) {
            _hasCompassData = true;
            _headingStage1 = normalized;
            _headingDegrees = normalized;
            _safeNotify();
            return;
          }

          var changed = false;

          // 1. kademe: Nokta (pin) için önceki seri ayarlar
          final delta1 = ArMath.normalizeRelativeAngle(
            normalized,
            _headingStage1,
          );
          if (delta1.abs() >= _headingFastDeadband) {
            final alpha1 = delta1.abs() > 4.0
                ? _headingFastHighAlpha
                : _headingFastSlowAlpha;
            _headingStage1 = (_headingStage1 + alpha1 * delta1 + 360.0) % 360.0;
            changed = true;
          }

          // 2. kademe: Metin kutusu için güçlü yumuşatma
          final delta2 = ArMath.normalizeRelativeAngle(
            _headingStage1,
            _headingDegrees,
          );
          if (delta2.abs() >= _headingCardDeadband) {
            final alpha2 = delta2.abs() > 8.0 ? 0.22 : _headingCardAlpha;
            _headingDegrees =
                (_headingDegrees + alpha2 * delta2 + 360.0) % 360.0;
            changed = true;
          }

          if (changed) _safeNotify();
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
      if (_disposed || _isPaused || _simulationMode) return;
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
          if (_simulationMode || _isPaused || _disposed) return;
          // Mevcut bir konum varken kapalı alanda oluşan yüksek sapmalı GPS sıçramalarını yok say.
          if (_userLocation != null && position.accuracy > 60.0) return;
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

  /// Daha önce kaydedilmiş pusula/eğim kalibrasyon sapmalarını yükler.
  Future<void> loadSavedCalibration() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (_disposed) return;
      final savedHeading = prefs.getDouble(_prefHeadingOffsetKey) ?? 0.0;
      final savedPitch = prefs.getDouble(_prefPitchOffsetKey) ?? 0.0;
      _headingOffsetDegrees = savedHeading.clamp(-180.0, 180.0).toDouble();
      _pitchOffsetDegrees = savedPitch.clamp(-35.0, 35.0).toDouble();
      _safeNotify();
    } catch (_) {
      // Depolama erişilemezse varsayılan 0° kalibrasyon korunur.
    }
  }

  Future<void> _persistCalibration() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setDouble(_prefHeadingOffsetKey, _headingOffsetDegrees);
      await prefs.setDouble(_prefPitchOffsetKey, _pitchOffsetDegrees);
    } catch (_) {}
  }

  /// Kullanıcı kalibrasyon kaydırıcılarını güncellediğinde sapmaları uygular.
  void setCalibrationOffsets({
    double? headingOffsetDegrees,
    double? pitchOffsetDegrees,
    bool persist = true,
  }) {
    if (headingOffsetDegrees != null) {
      _headingOffsetDegrees =
          headingOffsetDegrees.clamp(-180.0, 180.0).toDouble();
    }
    if (pitchOffsetDegrees != null) {
      _pitchOffsetDegrees = pitchOffsetDegrees.clamp(-35.0, 35.0).toDouble();
    }
    _safeNotify();
    if (persist) {
      unawaited(_persistCalibration());
    }
  }

  /// Kameranın o an baktığı yönü seçili hedefe tek dokunuşla hizalar.
  void alignCalibrationToTarget(ArTarget target, {bool persist = true}) {
    final rawHeading = _simulationMode ? _headingDegrees : _headingStage1;
    final rawPitch = _simulationMode ? _pitchDegrees : _pitchStage1;
    final headingDiff = ArMath.normalizeRelativeAngle(
      target.bearingDegrees,
      rawHeading,
    );
    final pitchDiff = (target.elevationAngleDegrees() - rawPitch)
        .clamp(-35.0, 35.0)
        .toDouble();

    _headingOffsetDegrees = headingDiff.clamp(-180.0, 180.0).toDouble();
    _pitchOffsetDegrees = pitchDiff;
    _safeNotify();
    if (persist) {
      unawaited(_persistCalibration());
    }
  }

  /// Tüm pusula ve eğim kalibrasyon sapmalarını sıfırlar.
  void resetCalibration({bool persist = true}) {
    _headingOffsetDegrees = 0.0;
    _pitchOffsetDegrees = 0.0;
    _safeNotify();
    if (persist) {
      unawaited(_persistCalibration());
    }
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
    _cancelSensorSubscriptions();
    super.dispose();
  }
}
