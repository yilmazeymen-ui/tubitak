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
import '../utils/sensor_filters.dart';

/// AR sensörlerinin anlık güvenilirlik seviyesi.
enum ArSensorQuality { good, fair, poor }

/// AR ekranı için gerçek GPS/pusula/IMU sensör füzyonunu veya test amaçlı
/// simülasyon verilerini yönetir.
class ArSensorController extends ChangeNotifier {
  ArSensorController({
    required List<HistoricalPlace> places,
    bool initialSimulationMode = false,
    LatLng? initialSimulatedLocation,
    double? initialGpsAccuracyMeters,
    double initialHeadingDegrees = 0.0,
    double initialPitchDegrees = 0.0,
    String? initialTargetPlaceId,
  })  : _places = places.where((p) => p.arEnabled).toList(growable: false),
        _simulationMode = initialSimulationMode,
        _headingDegrees = initialHeadingDegrees,
        _headingStage1 = initialHeadingDegrees,
        _pitchDegrees = initialPitchDegrees,
        _pitchStage1 = initialPitchDegrees,
        _rollStage1 = 0.0,
        _userLocation = initialSimulatedLocation,
        _gpsAccuracyMeters = initialGpsAccuracyMeters,
        _activeTargetId = initialTargetPlaceId,
        _orientationFilter = ComplementaryOrientationFilter(
          initialHeadingDegrees: initialHeadingDegrees,
          initialPitchDegrees: initialPitchDegrees,
        ) {
    _updateDeclination();
    _recomputeTargets();
  }

  /// Bu değerin altındaki GPS doğruluğunda (ve temiz sensör kalitesinde)
  /// AR başlatmadan önce 8 çizme kalibrasyonu istenmez.
  static const double directStartMaxGpsAccuracyMeters = 12.0;

  // 2. kademe (ağır yumuşatma — metin kutusu için)
  static const double _pitchCardAlpha = 0.10;
  static const double _pitchCardDeadband = 0.35;

  static const double _headingCardAlpha = 0.11;
  static const double _headingCardDeadband = 0.50;

  static const double _rollDeadband = 0.25;
  static const double _minNotifyAngleDelta = 0.12;
  static const int _minNotifyIntervalMs = 16; // ~60 FPS tavanı

  // Çanakkale varsayılan konumu (ilk GPS gelene kadar manyetik sapma tahmini için)
  static const LatLng _defaultReferenceLocation = LatLng(40.1553, 26.4142);

  static const String _prefHeadingOffsetKey = 'ar_calibration_heading_offset';
  static const String _prefPitchOffsetKey = 'ar_calibration_pitch_offset';
  static const String _prefFovScaleKey = 'ar_calibration_fov_scale';

  List<HistoricalPlace> _places;
  bool _simulationMode;
  LatLng? _userLocation;
  double? _gpsAccuracyMeters;
  double _headingDegrees;
  double _headingStage1;
  double _pitchDegrees;
  double _pitchStage1;
  double _rollStage1;
  double _headingOffsetDegrees = 0.0;
  double _pitchOffsetDegrees = 0.0;
  double _fovScale = 1.0;
  double _magneticDeclinationDegrees = 0.0;
  double? _rawCompassHeadingDegrees;
  bool _hasCompassData = false;
  bool _hasPitchData = false;
  String? _activeTargetId;
  String? _statusMessage;

  final GpsKalmanFilter _gpsFilter = GpsKalmanFilter(
    maxAccuracyMeters: 35.0,
    processNoiseMps: 1.6,
  );
  final ComplementaryOrientationFilter _orientationFilter;

  DateTime? _lastGyroTimestamp;
  DateTime? _lastNotifyTimestamp;
  double _lastNotifiedHeading = 0.0;
  double _lastNotifiedPitch = 0.0;
  double _lastNotifiedRoll = 0.0;

  List<ArTarget> _targets = const [];

  StreamSubscription<CompassEvent>? _compassSubscription;
  StreamSubscription<AccelerometerEvent>? _accelerometerSubscription;
  StreamSubscription<GyroscopeEvent>? _gyroscopeSubscription;
  StreamSubscription<MagnetometerEvent>? _magnetometerSubscription;
  StreamSubscription<Position>? _positionSubscription;
  bool _isPaused = false;
  bool _disposed = false;

  bool get simulationMode => _simulationMode;
  bool get isPaused => _isPaused;
  LatLng? get userLocation => _userLocation;
  double? get gpsAccuracyMeters => _gpsAccuracyMeters;
  double? get compassAccuracyDegrees =>
      _orientationFilter.lastCompassAccuracyDegrees;
  double? get rawCompassHeadingDegrees => _rawCompassHeadingDegrees;
  bool get isMagneticDisturbance => _orientationFilter.isMagneticDisturbance;
  bool get isGyroscopeActive => _orientationFilter.hasGyroscope;
  double get magneticDeclinationDegrees => _magneticDeclinationDegrees;

  double get headingOffsetDegrees => _headingOffsetDegrees;
  double get pitchOffsetDegrees => _pitchOffsetDegrees;
  double get fovScale => _fovScale;
  bool get hasCalibrationOffset =>
      _headingOffsetDegrees.abs() >= 0.5 ||
      _pitchOffsetDegrees.abs() >= 0.5 ||
      (_fovScale - 1.0).abs() >= 0.02;

  double get headingDegrees =>
      (_headingDegrees + _headingOffsetDegrees + 360.0) % 360.0;
  double get pitchDegrees =>
      (_pitchDegrees + _pitchOffsetDegrees).clamp(-85.0, 85.0).toDouble();

  /// Nokta (pin) için daha seri tepki veren 1. kademe pusula, eğim ve roll açıları.
  double get fastHeadingDegrees =>
      ((_simulationMode ? _headingDegrees : _headingStage1) +
              _headingOffsetDegrees +
              360.0) %
          360.0;
  double get fastPitchDegrees =>
      ((_simulationMode ? _pitchDegrees : _pitchStage1) + _pitchOffsetDegrees)
          .clamp(-85.0, 85.0)
          .toDouble();
  double get rollDegrees => _simulationMode ? 0.0 : _rollStage1;

  bool get hasCompassData => _hasCompassData || _simulationMode;
  bool get hasPitchData => _hasPitchData || _simulationMode;
  String? get statusMessage => _statusMessage;
  List<ArTarget> get targets => _targets;

  /// GPS doğruluğu yeterince iyiyse (<= 12 m) ve manyetik parazit / düşük pusula
  /// uyarısı yoksa 8 çizme kalibrasyonu istemeden AR doğrudan başlatılabilir.
  bool get isAccuracySufficientForDirectStart {
    if (_simulationMode) return true;
    final gpsAcc = _gpsAccuracyMeters;
    if (gpsAcc == null || !gpsAcc.isFinite) return false;
    return gpsAcc <= directStartMaxGpsAccuracyMeters &&
        sensorQuality == ArSensorQuality.good;
  }

  /// GPS + Pusula + Manyetik alan kalitesinin birleşik özeti.
  ArSensorQuality get sensorQuality {
    if (_simulationMode) return ArSensorQuality.good;
    final gpsAcc = _gpsAccuracyMeters;
    final compassAcc = compassAccuracyDegrees;
    // Android sabit doğrulukları: HIGH=15, MEDIUM=30, LOW=45.
    if (isMagneticDisturbance ||
        (gpsAcc != null && gpsAcc > 25.0) ||
        (compassAcc != null && (compassAcc < 0 || compassAcc > 40.0))) {
      return ArSensorQuality.poor;
    }
    if ((gpsAcc != null && gpsAcc > 12.0) ||
        (compassAcc != null && compassAcc > 25.0)) {
      return ArSensorQuality.fair;
    }
    return ArSensorQuality.good;
  }

  /// Kalibrasyon ve üst bilgi bandı için kısa Türkçe sensör teşhis mesajı.
  String? get sensorQualityHint {
    if (_simulationMode) return null;
    if (isMagneticDisturbance) {
      return 'Manyetik parazit algılandı — metal/araçlardan uzaklaşıp telefonu 8 çizer gibi çevirin.';
    }
    final compassAcc = compassAccuracyDegrees;
    if (compassAcc != null && (compassAcc < 0 || compassAcc > 40.0)) {
      return 'Pusula doğruluğu düşük — telefonu havada 8 çizer gibi çevirerek kalibre edin.';
    }
    final gpsAcc = _gpsAccuracyMeters;
    if (gpsAcc != null && gpsAcc > 20.0) {
      return 'GPS sinyali zayıf (±${gpsAcc.round()} m) — açık gökyüzüne geçin.';
    }
    return null;
  }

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

  /// Gerçek cihaz GPS, pusula ve IMU sensör füzyonunu başlatır (simülasyon kapalıysa).
  Future<void> startSensors() async {
    if (_disposed || _isPaused) return;
    if (_simulationMode) {
      _statusMessage = 'Simülasyon modu etkin';
      _safeNotify();
      return;
    }

    _startGyroscopeStream();
    _startPitchStream();
    _startMagnetometerStream();
    _startCompassStream();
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
    _gyroscopeSubscription?.cancel();
    _gyroscopeSubscription = null;
    _magnetometerSubscription?.cancel();
    _magnetometerSubscription = null;
    _positionSubscription?.cancel();
    _positionSubscription = null;
    _lastGyroTimestamp = null;
  }

  void _updateDeclination() {
    // Android `heading` ve iOS `headingForCameraMode` (CMDeviceMotion xMagneticNorthZVertical)
    // her ikisi de manyetik kuzeye göre olduğu için her iki mobil platformda sapma uygulanır.
    final shouldApply = !kIsWeb &&
        (defaultTargetPlatform == TargetPlatform.android ||
            defaultTargetPlatform == TargetPlatform.iOS);
    if (!shouldApply) {
      _magneticDeclinationDegrees = 0.0;
      return;
    }
    _magneticDeclinationDegrees = ArMath.estimateMagneticDeclinationDegrees(
      _userLocation ?? _defaultReferenceLocation,
    );
  }

  /// Android'de flutter_compass `headingForCameraMode` alanını hiç doldurmuyor (hep 0.0);
  /// `heading` ise telefon dik tutulduğunda zaten arka kameranın yönünü veriyor.
  /// iOS'ta `headingForCameraMode` CMDeviceMotion tabanlı gerçek kamera yönüdür.
  double? _selectCameraHeading(CompassEvent event) {
    final isAndroid = defaultTargetPlatform == TargetPlatform.android;
    final value = isAndroid
        ? event.heading
        : (event.headingForCameraMode ?? event.heading);
    if (value == null || !value.isFinite) return null;
    return value;
  }

  void _startGyroscopeStream() {
    _gyroscopeSubscription?.cancel();
    _lastGyroTimestamp = null;
    if (kIsWeb) return;

    try {
      _gyroscopeSubscription = gyroscopeEventStream(
        samplingPeriod: SensorInterval.gameInterval,
      ).listen(
        (event) {
          if (_simulationMode || _isPaused || _disposed) return;
          final now = event.timestamp;
          final prev = _lastGyroTimestamp;
          _lastGyroTimestamp = now;
          if (prev == null) return;

          final dtSeconds = now.difference(prev).inMicroseconds / 1e6;
          _orientationFilter.onGyroscope(
            gx: event.x,
            gy: event.y,
            gz: event.z,
            dtSeconds: dtSeconds,
          );
          _syncFromOrientationFilter();
        },
        onError: (_) {},
      );
    } catch (_) {
      // Jiroskop bulunmayan cihazlarda ivmeölçer + pusula geri dönüşü devrede kalır.
    }
  }

  void _startPitchStream() {
    _accelerometerSubscription?.cancel();
    if (kIsWeb) return;

    try {
      _accelerometerSubscription = accelerometerEventStream(
        samplingPeriod: SensorInterval.gameInterval,
      ).listen(
        (event) {
          if (_simulationMode || _isPaused || _disposed) return;
          final hadPitch = _hasPitchData;
          _orientationFilter.onAccelerometer(
            ax: event.x,
            ay: event.y,
            az: event.z,
          );
          _hasPitchData = _orientationFilter.hasPitch;

          if (!hadPitch && _hasPitchData) {
            _pitchStage1 = _orientationFilter.pitchDegrees;
            _pitchDegrees = _pitchStage1;
            _rollStage1 = _orientationFilter.rollDegrees;
            _safeNotify(force: true);
            return;
          }

          _syncFromOrientationFilter();
        },
        onError: (_) {},
      );
    } catch (_) {
      // İvmeölçer olmayan ortamlarda sessizce 0° (ufuk) kullanılır.
    }
  }

  void _startMagnetometerStream() {
    _magnetometerSubscription?.cancel();
    if (kIsWeb) return;

    try {
      _magnetometerSubscription = magnetometerEventStream(
        samplingPeriod: SensorInterval.uiInterval,
      ).listen(
        (event) {
          if (_simulationMode || _isPaused || _disposed) return;
          final prevDisturbance = _orientationFilter.isMagneticDisturbance;
          _orientationFilter.onMagnetometer(
            mx: event.x,
            my: event.y,
            mz: event.z,
          );
          if (prevDisturbance != _orientationFilter.isMagneticDisturbance) {
            _safeNotify(force: true);
          }
        },
        onError: (_) {},
      );
    } catch (_) {
      // Manyetometre yoksa parazit uyarısı pasif kalır.
    }
  }

  void _startCompassStream() {
    _compassSubscription?.cancel();
    if (kIsWeb) {
      _statusMessage =
          'Tarayıcıda pusula sensörü yok; yönü kaydırıcıyla ayarlayabilirsiniz.';
      _safeNotify(force: true);
      return;
    }

    try {
      final events = FlutterCompass.events;
      if (events == null) {
        _statusMessage = 'Bu cihazda pusula sensörü bulunamadı.';
        _safeNotify(force: true);
        return;
      }
      _compassSubscription = events.listen(
        (event) {
          if (_simulationMode || _isPaused || _disposed) return;
          final rawHeading = _selectCameraHeading(event);
          if (rawHeading == null) return;

          _rawCompassHeadingDegrees = (rawHeading + 360.0) % 360.0;
          final trueHeading =
              (rawHeading + _magneticDeclinationDegrees + 360.0) % 360.0;

          final hadCompass = _hasCompassData;
          _orientationFilter.onCompass(
            headingDegrees: trueHeading,
            accuracyDegrees: event.accuracy,
          );
          _hasCompassData = _orientationFilter.hasHeading;

          if (!hadCompass && _hasCompassData) {
            _headingStage1 = _orientationFilter.headingDegrees;
            _headingDegrees = _headingStage1;
            _safeNotify(force: true);
            return;
          }

          _syncFromOrientationFilter();
        },
        onError: (_) {
          _statusMessage = 'Pusula verisi okunamadı.';
          _safeNotify(force: true);
        },
      );
    } catch (_) {
      _statusMessage = 'Pusula başlatılamadı; manuel yön kontrolü kullanılabilir.';
      _safeNotify(force: true);
    }
  }

  /// Füzyon filtresinden 1. kademe (seri pin) ve 2. kademe (sakin kart) açılarını günceller.
  void _syncFromOrientationFilter() {
    _headingStage1 = _orientationFilter.headingDegrees;
    _pitchStage1 = _orientationFilter.pitchDegrees;

    final targetRoll = _orientationFilter.rollDegrees;
    if ((targetRoll - _rollStage1).abs() >= _rollDeadband) {
      _rollStage1 = targetRoll;
    }

    // 2. kademe: Metin kutusu için güçlü yumuşatma
    final deltaHeadingCard = ArMath.normalizeRelativeAngle(
      _headingStage1,
      _headingDegrees,
    );
    if (deltaHeadingCard.abs() >= _headingCardDeadband) {
      final alphaH =
          deltaHeadingCard.abs() > 8.0 ? 0.24 : _headingCardAlpha;
      _headingDegrees =
          (_headingDegrees + alphaH * deltaHeadingCard + 360.0) % 360.0;
    }

    final deltaPitchCard = _pitchStage1 - _pitchDegrees;
    if (deltaPitchCard.abs() >= _pitchCardDeadband) {
      final alphaP = deltaPitchCard.abs() > 6.0 ? 0.22 : _pitchCardAlpha;
      _pitchDegrees =
          (_pitchDegrees + alphaP * deltaPitchCard).clamp(-85.0, 85.0);
    }

    // ~60 FPS sınırı ve anlamlı açı değişimi ile gereksiz rebuild'leri önle
    final headingDelta = ArMath.normalizeRelativeAngle(
      _headingStage1,
      _lastNotifiedHeading,
    ).abs();
    final pitchDelta = (_pitchStage1 - _lastNotifiedPitch).abs();
    final rollDelta = (_rollStage1 - _lastNotifiedRoll).abs();

    if (headingDelta < _minNotifyAngleDelta &&
        pitchDelta < _minNotifyAngleDelta &&
        rollDelta < _rollDeadband) {
      return;
    }

    final now = DateTime.now();
    if (_lastNotifyTimestamp != null &&
        now.difference(_lastNotifyTimestamp!).inMilliseconds <
            _minNotifyIntervalMs) {
      return;
    }

    _lastNotifyTimestamp = now;
    _lastNotifiedHeading = _headingStage1;
    _lastNotifiedPitch = _pitchStage1;
    _lastNotifiedRoll = _rollStage1;
    _safeNotify();
  }

  LocationSettings _buildArLocationSettings() {
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      return AndroidSettings(
        accuracy: LocationAccuracy.bestForNavigation,
        distanceFilter: 1,
        intervalDuration: const Duration(seconds: 1),
      );
    }
    if (!kIsWeb &&
        (defaultTargetPlatform == TargetPlatform.iOS ||
            defaultTargetPlatform == TargetPlatform.macOS)) {
      return AppleSettings(
        accuracy: LocationAccuracy.bestForNavigation,
        activityType: ActivityType.fitness,
        distanceFilter: 1,
      );
    }
    return const LocationSettings(
      accuracy: LocationAccuracy.best,
      distanceFilter: 1,
    );
  }

  void _applyPosition(Position position) {
    final result = _gpsFilter.update(
      GpsMeasurement(
        latitude: position.latitude,
        longitude: position.longitude,
        accuracyMeters: position.accuracy,
        timestamp: position.timestamp,
        speedMps: position.speed >= 0 ? position.speed : null,
        headingDegrees: position.heading >= 0 ? position.heading : null,
      ),
    );
    if (!result.accepted) return;

    _userLocation = result.location;
    _gpsAccuracyMeters = result.accuracyMeters;
    _statusMessage = null;
    _updateDeclination();
    _recomputeTargets();
    _safeNotify(force: true);
  }

  Future<void> _startLocationStream() async {
    _positionSubscription?.cancel();
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        _statusMessage = 'Konum servisi kapalı.';
        _safeNotify(force: true);
        return;
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }

      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        _statusMessage = 'Konum izni verilmedi.';
        _safeNotify(force: true);
        return;
      }

      final settings = _buildArLocationSettings();

      try {
        final current = await Geolocator.getCurrentPosition(
          locationSettings: settings,
        );
        if (_disposed || _isPaused || _simulationMode) return;
        _applyPosition(current);
      } catch (_) {
        // İlk tekil konum başarısızsa canlı akış beklenir.
      }

      _positionSubscription = Geolocator.getPositionStream(
        locationSettings: settings,
      ).listen(
        (position) {
          if (_simulationMode || _isPaused || _disposed) return;
          _applyPosition(position);
        },
        onError: (_) {
          _statusMessage = 'Canlı konum akışı kesildi.';
          _safeNotify(force: true);
        },
      );
    } catch (_) {
      _statusMessage = 'Konum alınamadı; simülasyon modunu kullanabilirsiniz.';
      _safeNotify(force: true);
    }
  }

  void setSimulationMode(bool enabled) {
    if (_simulationMode == enabled) return;
    _simulationMode = enabled;
    if (enabled) {
      _cancelSensorSubscriptions();
      _statusMessage = 'Simülasyon modu etkin';
      if (_userLocation == null && _places.isNotEmpty) {
        simulateNearPlace(_places.first, distanceMeters: 45);
        return;
      }
    } else {
      _gpsFilter.reset();
      _orientationFilter.reset();
      _statusMessage = null;
      unawaited(startSensors());
    }
    _recomputeTargets();
    _safeNotify(force: true);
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
    _cancelSensorSubscriptions();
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
    _safeNotify(force: true);
  }

  void setSimulatedHeading(double degrees) {
    _headingDegrees = ((degrees % 360.0) + 360.0) % 360.0;
    _safeNotify(force: true);
  }

  void setSimulatedPitch(double degrees) {
    _pitchDegrees = degrees.clamp(-75.0, 75.0).toDouble();
    _safeNotify(force: true);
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
    _safeNotify(force: true);
  }

  void selectTarget(String placeId) {
    _activeTargetId = placeId;
    _safeNotify(force: true);
  }

  /// Daha önce kaydedilmiş pusula/eğim/FOV kalibrasyon sapmalarını yükler.
  Future<void> loadSavedCalibration() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (_disposed) return;
      final savedHeading = prefs.getDouble(_prefHeadingOffsetKey) ?? 0.0;
      final savedPitch = prefs.getDouble(_prefPitchOffsetKey) ?? 0.0;
      final savedFovScale = prefs.getDouble(_prefFovScaleKey) ?? 1.0;
      _headingOffsetDegrees = savedHeading.clamp(-180.0, 180.0).toDouble();
      _pitchOffsetDegrees = savedPitch.clamp(-35.0, 35.0).toDouble();
      _fovScale = savedFovScale.clamp(0.7, 1.4).toDouble();
      _safeNotify(force: true);
    } catch (_) {
      // Depolama erişilemezse varsayılan 0° kalibrasyon korunur.
    }
  }

  Future<void> _persistCalibration() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setDouble(_prefHeadingOffsetKey, _headingOffsetDegrees);
      await prefs.setDouble(_prefPitchOffsetKey, _pitchOffsetDegrees);
      await prefs.setDouble(_prefFovScaleKey, _fovScale);
    } catch (_) {}
  }

  /// Kullanıcı kalibrasyon kaydırıcılarını güncellediğinde sapmaları uygular.
  void setCalibrationOffsets({
    double? headingOffsetDegrees,
    double? pitchOffsetDegrees,
    double? fovScale,
    bool persist = true,
  }) {
    if (headingOffsetDegrees != null) {
      _headingOffsetDegrees =
          headingOffsetDegrees.clamp(-180.0, 180.0).toDouble();
    }
    if (pitchOffsetDegrees != null) {
      _pitchOffsetDegrees = pitchOffsetDegrees.clamp(-35.0, 35.0).toDouble();
    }
    if (fovScale != null) {
      _fovScale = fovScale.clamp(0.7, 1.4).toDouble();
    }
    _safeNotify(force: true);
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
    _safeNotify(force: true);
    if (persist) {
      unawaited(_persistCalibration());
    }
  }

  /// Tüm pusula, eğim ve FOV kalibrasyon sapmalarını sıfırlar.
  void resetCalibration({bool persist = true}) {
    _headingOffsetDegrees = 0.0;
    _pitchOffsetDegrees = 0.0;
    _fovScale = 1.0;
    _safeNotify(force: true);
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

  void _safeNotify({bool force = false}) {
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
