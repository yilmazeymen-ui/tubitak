import 'dart:math' as math;

import 'package:latlong2/latlong.dart';

import 'ar_math.dart';

/// Tek bir ham GPS ölçümü.
class GpsMeasurement {
  const GpsMeasurement({
    required this.latitude,
    required this.longitude,
    required this.accuracyMeters,
    required this.timestamp,
    this.speedMps,
    this.headingDegrees,
  });

  final double latitude;
  final double longitude;
  final double accuracyMeters;
  final DateTime timestamp;
  final double? speedMps;
  final double? headingDegrees;

  LatLng get latLng => LatLng(latitude, longitude);
}

/// GPS Kalman filtresinin çıktı durumu.
class GpsFilterResult {
  const GpsFilterResult({
    required this.location,
    required this.accuracyMeters,
    required this.accepted,
    this.rejectedReason,
  });

  final LatLng location;
  final double accuracyMeters;
  final bool accepted;
  final String? rejectedReason;
}

/// Doğruluk (accuracy) ağırlıklı 2B GPS Kalman filtresi ve aykırı sıçrama (teleport) reddi.
///
/// - Sabit dururken GPS'in 5-15 m etrafta gezmesini ("GPS wander") yumuşatır.
/// - Yüksek sapmalı kapalı alan sıçramalarını ve fiziksel olarak imkânsız hızları reddeder.
/// - Ardışık tutarlı ölçümler geldiğinde yeni konuma hızla yakınsar (kilitlenme yapmaz).
class GpsKalmanFilter {
  GpsKalmanFilter({
    this.maxAccuracyMeters = 35.0,
    this.initialMaxAccuracyMeters = 120.0,
    this.minAccuracyMeters = 3.0,
    this.processNoiseMps = 1.6,
    this.maxPlausibleSpeedMps = 12.0,
  });

  /// Mevcut bir konum varken bu değerden kötü doğruluklu ölçümler reddedilir.
  final double maxAccuracyMeters;

  /// İlk konum kilidi alınırken kabul edilecek en yüksek doğruluk yarıçapı (metre).
  final double initialMaxAccuracyMeters;

  /// GPS doğruluk değeri 0 veya çok küçük gelse bile kullanılacak alt sınır (metre).
  final double minAccuracyMeters;

  /// Yürüyüş senaryosu için süreç gürültüsü (m/s).
  final double processNoiseMps;

  /// Yaya için makul üst hız sınırı (m/s, ~43 km/sa). Üstü ışınlanma sayılır.
  final double maxPlausibleSpeedMps;

  double? _lat;
  double? _lng;
  double _variance = -1.0; // m^2
  DateTime? _lastTimestamp;

  // Ardışık aykırı ölçüm sayacı: ilk konum hatalıysa 2 tutarlı ölçümle yeni konuma geçebilmek için.
  int _consecutiveOutliers = 0;
  GpsMeasurement? _lastOutlier;

  bool get isInitialized => _lat != null && _lng != null && _variance >= 0;

  LatLng? get currentLocation =>
      isInitialized ? LatLng(_lat!, _lng!) : null;

  double? get estimatedAccuracyMeters =>
      isInitialized ? math.sqrt(_variance) : null;

  void reset() {
    _lat = null;
    _lng = null;
    _variance = -1.0;
    _lastTimestamp = null;
    _consecutiveOutliers = 0;
    _lastOutlier = null;
  }

  GpsFilterResult update(GpsMeasurement measurement) {
    final safeAccuracy = measurement.accuracyMeters.isFinite &&
            measurement.accuracyMeters > 0
        ? math.max(measurement.accuracyMeters, minAccuracyMeters)
        : maxAccuracyMeters;

    // İlk ölçüm: çok aşırı bozuk değilse başlangıç noktası olarak kabul et.
    if (!isInitialized) {
      if (measurement.accuracyMeters.isFinite &&
          measurement.accuracyMeters > initialMaxAccuracyMeters) {
        return GpsFilterResult(
          location: measurement.latLng,
          accuracyMeters: safeAccuracy,
          accepted: false,
          rejectedReason: 'İlk GPS ölçümünün doğruluğu çok düşük',
        );
      }
      _initialize(measurement, safeAccuracy);
      return GpsFilterResult(
        location: LatLng(_lat!, _lng!),
        accuracyMeters: math.sqrt(_variance),
        accepted: true,
      );
    }

    // Doğruluk eşiği kontrolü
    if (measurement.accuracyMeters.isFinite &&
        measurement.accuracyMeters > maxAccuracyMeters) {
      return GpsFilterResult(
        location: LatLng(_lat!, _lng!),
        accuracyMeters: math.sqrt(_variance),
        accepted: false,
        rejectedReason: 'GPS doğruluğu eşik dışında',
      );
    }

    final dtMs = _lastTimestamp != null
        ? measurement.timestamp.difference(_lastTimestamp!).inMilliseconds
        : 1000;
    final dtSec = (dtMs / 1000.0).clamp(0.05, 60.0);

    final current = LatLng(_lat!, _lng!);
    final jumpMeters =
        ArMath.calculateDistanceMeters(current, measurement.latLng);

    // Aykırı sıçrama (teleport) kontrolü
    final allowedJump = math.max(
      maxPlausibleSpeedMps * dtSec + safeAccuracy * 1.5,
      35.0,
    );
    if (jumpMeters > allowedJump) {
      // Eğer ardışık iki ölçüm aynı yeni bölgede tutarlıysa eski konum hatalıymış; sıfırla.
      if (_lastOutlier != null) {
        final outlierConsistency = ArMath.calculateDistanceMeters(
          _lastOutlier!.latLng,
          measurement.latLng,
        );
        if (outlierConsistency <= math.max(safeAccuracy * 2.0, 25.0)) {
          _consecutiveOutliers++;
        } else {
          _consecutiveOutliers = 1;
        }
      } else {
        _consecutiveOutliers = 1;
      }
      _lastOutlier = measurement;

      if (_consecutiveOutliers >= 2) {
        _initialize(measurement, safeAccuracy);
        return GpsFilterResult(
          location: LatLng(_lat!, _lng!),
          accuracyMeters: math.sqrt(_variance),
          accepted: true,
        );
      }

      return GpsFilterResult(
        location: current,
        accuracyMeters: math.sqrt(_variance),
        accepted: false,
        rejectedReason: 'Aykırı GPS sıçraması reddedildi',
      );
    }

    _consecutiveOutliers = 0;
    _lastOutlier = null;

    // 1. Tahmin adımı (Predict): zamana ve yürüyüş hızına göre belirsizliği artır.
    final effectiveQ = (measurement.speedMps != null &&
            measurement.speedMps!.isFinite &&
            measurement.speedMps! > 0.5)
        ? math.max(processNoiseMps, measurement.speedMps! * 1.15)
        : processNoiseMps;
    _variance += dtSec * effectiveQ * effectiveQ;

    // 2. Güncelleme adımı (Update): Kalman kazancı K = P / (P + R)
    final measurementVariance = safeAccuracy * safeAccuracy;
    var kalmanGain = _variance / (_variance + measurementVariance);

    // Kullanıcı neredeyse sabitken (düşük hız + küçük sapma) GPS gezintisini ekstra sönümle.
    final isStationary = (measurement.speedMps == null ||
            measurement.speedMps! < 0.35) &&
        jumpMeters < safeAccuracy * 0.45;
    if (isStationary) {
      kalmanGain *= 0.45;
    }

    _lat = _lat! + kalmanGain * (measurement.latitude - _lat!);
    _lng = _lng! + kalmanGain * (measurement.longitude - _lng!);
    _variance = math.max(
      minAccuracyMeters * minAccuracyMeters,
      (1.0 - kalmanGain) * _variance,
    );
    _lastTimestamp = measurement.timestamp;

    return GpsFilterResult(
      location: LatLng(_lat!, _lng!),
      accuracyMeters: math.sqrt(_variance),
      accepted: true,
    );
  }

  void _initialize(GpsMeasurement measurement, double safeAccuracy) {
    _lat = measurement.latitude;
    _lng = measurement.longitude;
    _variance = safeAccuracy * safeAccuracy;
    _lastTimestamp = measurement.timestamp;
    _consecutiveOutliers = 0;
    _lastOutlier = null;
  }
}

/// Jiroskop + İvmeölçer + Pusula (+ Manyetometre parazit tespiti) birleştiren
/// 3 eksenli Tamamlayıcı Filtre (Complementary Filter).
///
/// - Kısa vadede jiroskop entegrasyonu ile gecikmesiz ve yürüyüş sarsıntısından arınmış
///   `heading` (yaw), `pitch` ve `roll` üretir.
/// - Uzun vadede ivmeölçer (yerçekimi) ve pusula (kuzey) ile jiroskop kaymasını (drift)
///   düzeltir.
/// - Yürüyüş adımı (doğrusal ivme) veya manyetik parazit (demir/araç) tespit edildiğinde
///   ilgili referans sensörün ağırlığını geçici olarak düşürür.
class ComplementaryOrientationFilter {
  ComplementaryOrientationFilter({
    double initialHeadingDegrees = 0.0,
    double initialPitchDegrees = 0.0,
    double initialRollDegrees = 0.0,
  })  : _headingDegrees = _normalize360(initialHeadingDegrees),
        _pitchDegrees = initialPitchDegrees.clamp(-85.0, 85.0).toDouble(),
        _rollDegrees = initialRollDegrees.clamp(-60.0, 60.0).toDouble();

  static const double _gravityMps2 = 9.80665;
  static const double _radToDeg = 180.0 / math.pi;
  static const double _degToRad = math.pi / 180.0;

  // Dünya manyetik alanı tipik aralığı (µT). Türkiye ~46 µT.
  static const double _minNormalMagneticFieldUt = 22.0;
  static const double _maxNormalMagneticFieldUt = 72.0;

  double _headingDegrees;
  double _pitchDegrees;
  double _rollDegrees;

  bool _hasHeading = false;
  bool _hasPitch = false;
  bool _hasGyro = false;

  bool _magneticDisturbance = false;
  double? _lastMagneticFieldUt;
  double? _lastCompassAccuracyDegrees;
  double? _lastRawCompassHeadingDegrees;
  bool _linearAccelDisturbance = false;

  // Tutarlılık kapısı: jiroskop aktifken tekil >60° pusula sıçramalarını (eksen çevrilmesi
  // veya ani parazit) yok say, ancak ardışık 15 tutarlı örnek (~0.5 sn) gelirse yeniden hizala.
  static const double _compassOutlierThresholdDegrees = 60.0;
  static const int _compassRealignRequiredSamples = 15;
  int _consecutiveCompassOutliers = 0;
  double? _lastCompassOutlierHeading;

  double get headingDegrees => _headingDegrees;
  double get pitchDegrees => _pitchDegrees;
  double get rollDegrees => _rollDegrees;

  bool get hasHeading => _hasHeading;
  bool get hasPitch => _hasPitch;
  bool get hasGyroscope => _hasGyro;

  bool get isMagneticDisturbance => _magneticDisturbance;
  bool get isLinearAccelDisturbance => _linearAccelDisturbance;
  double? get lastMagneticFieldUt => _lastMagneticFieldUt;
  double? get lastCompassAccuracyDegrees => _lastCompassAccuracyDegrees;
  double? get lastRawCompassHeadingDegrees => _lastRawCompassHeadingDegrees;

  /// Jiroskop örneği (rad/s, standart cihaz eksenleri: +X sağ, +Y yukarı, +Z ekrandan kullanıcıya).
  void onGyroscope({
    required double gx,
    required double gy,
    required double gz,
    required double dtSeconds,
  }) {
    if (!dtSeconds.isFinite || dtSeconds <= 0.0 || dtSeconds > 0.25) return;
    if (!gx.isFinite || !gy.isFinite || !gz.isFinite) return;

    _hasGyro = true;

    // 1. Pitch: +X etrafında dönüş (kamera yukarı bakarken gx > 0)
    final dPitch = gx * _radToDeg * dtSeconds;
    _pitchDegrees = (_pitchDegrees + dPitch).clamp(-85.0, 85.0).toDouble();

    // 2. Roll: +Z etrafında dönüş (saat yönü eğilme = -gz)
    final dRoll = -gz * _radToDeg * dtSeconds;
    _rollDegrees = (_rollDegrees + dRoll).clamp(-60.0, 60.0).toDouble();

    // 3. Heading (Yaw): Dünya dikey ekseni etrafında dönüş.
    // Telefon pitch açısıyla eğildiğinde dikey eksen cihazın Y ve Z eksenlerine dağılır:
    // omega_up = gy * cos(pitch) - gz * sin(pitch); sağa dönüş (heading+) = -omega_up.
    if (_hasHeading) {
      final pitchRad = _pitchDegrees * _degToRad;
      final omegaUp = gy * math.cos(pitchRad) - gz * math.sin(pitchRad);
      final dHeading = -omegaUp * _radToDeg * dtSeconds;
      _headingDegrees = _normalize360(_headingDegrees + dHeading);
    }
  }

  /// İvmeölçer örneği (m/s²): yerçekimi vektörüyle pitch ve roll kaymasını düzeltir.
  void onAccelerometer({
    required double ax,
    required double ay,
    required double az,
  }) {
    if (!ax.isFinite || !ay.isFinite || !az.isFinite) return;

    final rawPitch = ArMath.calculatePitchFromAccelerometer(
      ax: ax,
      ay: ay,
      az: az,
    ).clamp(-85.0, 85.0).toDouble();
    final rawRoll = ArMath.calculateRollFromAccelerometer(
      ax: ax,
      ay: ay,
      az: az,
    ).clamp(-60.0, 60.0).toDouble();

    if (!_hasPitch) {
      _pitchDegrees = rawPitch;
      _rollDegrees = rawRoll;
      _hasPitch = true;
      return;
    }

    // Doğrusal ivme (yürüyüş adımı / sarsıntı) tespiti: |g| ≈ 9.81 m/s² olmalı.
    final gMag = math.sqrt(ax * ax + ay * ay + az * az);
    final gError = (gMag - _gravityMps2).abs();
    _linearAccelDisturbance = gError > 1.2;

    double alpha;
    if (_hasGyro) {
      // Jiroskop aktifken ivmeölçer sadece yavaş drift düzeltici olarak çalışır.
      if (gError > 2.5) {
        alpha = 0.005; // Güçlü adım/sarsıntı anında jiroskopa güven
      } else if (gError > 0.8) {
        alpha = 0.02;
      } else {
        alpha = 0.05;
      }
    } else {
      // Jiroskop olmayan cihazlarda uyarlamalı EMA geri dönüşü
      final delta = (rawPitch - _pitchDegrees).abs();
      alpha = gError > 1.5 ? 0.04 : (delta > 3.5 ? 0.20 : 0.09);
    }

    _pitchDegrees =
        (_pitchDegrees + alpha * (rawPitch - _pitchDegrees)).clamp(-85.0, 85.0);
    _rollDegrees =
        (_rollDegrees + alpha * (rawRoll - _rollDegrees)).clamp(-60.0, 60.0);
  }

  /// Manyetometre örneği (µT): çevresel manyetik paraziti (demir, araç, kablo) tespit eder.
  void onMagnetometer({
    required double mx,
    required double my,
    required double mz,
  }) {
    if (!mx.isFinite || !my.isFinite || !mz.isFinite) return;
    final fieldUt = math.sqrt(mx * mx + my * my + mz * mz);
    final prev = _lastMagneticFieldUt;
    _lastMagneticFieldUt = fieldUt;

    final outOfRange = fieldUt < _minNormalMagneticFieldUt ||
        fieldUt > _maxNormalMagneticFieldUt;
    final suddenSpike = prev != null && (fieldUt - prev).abs() > 14.0;
    _magneticDisturbance = outOfRange || suddenSpike;
  }

  /// Pusula örneği (derece, true-north düzeltilmiş).
  void onCompass({
    required double headingDegrees,
    double? accuracyDegrees,
  }) {
    if (!headingDegrees.isFinite) return;
    final normalized = _normalize360(headingDegrees);
    _lastRawCompassHeadingDegrees = normalized;
    if (accuracyDegrees != null && accuracyDegrees.isFinite) {
      _lastCompassAccuracyDegrees = accuracyDegrees;
    }

    if (!_hasHeading) {
      _headingDegrees = normalized;
      _hasHeading = true;
      _consecutiveCompassOutliers = 0;
      _lastCompassOutlierHeading = null;
      return;
    }

    // Telefon çok yukarı/aşağı bakarken (|pitch| > 40°) Android pusula eksen eşlemesi
    // değişip 180° atlayabilir; bu bölgede yalnızca jiroskopa güven.
    if (_hasGyro && _pitchDegrees.abs() > 40.0) {
      return;
    }

    final diff = ArMath.normalizeRelativeAngle(normalized, _headingDegrees);
    // Android sabit doğruluk değerleri: HIGH=15, MEDIUM=30, LOW=45.
    // 40° üzeri (Android LOW veya kötü iOS kalibrasyonu) zayıf kabul edilir.
    final poorAccuracy = accuracyDegrees != null &&
        accuracyDegrees.isFinite &&
        (accuracyDegrees < 0 || accuracyDegrees > 40.0);

    // Tutarlılık kapısı: jiroskop aktifken tekil >60° sıçramaları reddet;
    // ardışık 15 tutarlı örnek (~0.5 sn) gelirse yeniden hizala.
    if (_hasGyro && diff.abs() > _compassOutlierThresholdDegrees) {
      if (_lastCompassOutlierHeading != null &&
          ArMath.normalizeRelativeAngle(normalized, _lastCompassOutlierHeading!)
                  .abs() <=
              20.0) {
        _consecutiveCompassOutliers++;
      } else {
        _consecutiveCompassOutliers = 1;
      }
      _lastCompassOutlierHeading = normalized;

      if (_consecutiveCompassOutliers >= _compassRealignRequiredSamples) {
        _headingDegrees = normalized;
        _consecutiveCompassOutliers = 0;
        _lastCompassOutlierHeading = null;
      }
      return;
    }

    _consecutiveCompassOutliers = 0;
    _lastCompassOutlierHeading = null;

    double alpha;
    if (_hasGyro) {
      if (_magneticDisturbance || poorAccuracy) {
        // Manyetik parazit veya düşük kalibrasyonda pusulaya çok az ağırlık ver
        alpha = 0.005;
      } else {
        // ~30 Hz pusulada ~1.6 sn zaman sabiti: dönüşlerde tamamen jiroskop hakim,
        // pusula yalnızca uzun vadeli kaymayı (drift) yavaşça düzeltir.
        alpha = 0.02;
      }
    } else {
      // Jiroskop yoksa uyarlamalı EMA
      if (_magneticDisturbance || poorAccuracy) {
        alpha = 0.05;
      } else {
        alpha = diff.abs() > 4.0 ? 0.24 : 0.10;
      }
    }

    _headingDegrees = _normalize360(_headingDegrees + alpha * diff);
  }

  void reset({
    double headingDegrees = 0.0,
    double pitchDegrees = 0.0,
    double rollDegrees = 0.0,
  }) {
    _headingDegrees = _normalize360(headingDegrees);
    _pitchDegrees = pitchDegrees.clamp(-85.0, 85.0).toDouble();
    _rollDegrees = rollDegrees.clamp(-60.0, 60.0).toDouble();
    _hasHeading = false;
    _hasPitch = false;
    _hasGyro = false;
    _magneticDisturbance = false;
    _linearAccelDisturbance = false;
    _lastMagneticFieldUt = null;
    _lastCompassAccuracyDegrees = null;
    _lastRawCompassHeadingDegrees = null;
    _consecutiveCompassOutliers = 0;
    _lastCompassOutlierHeading = null;
  }

  static double _normalize360(double deg) => ((deg % 360.0) + 360.0) % 360.0;
}
