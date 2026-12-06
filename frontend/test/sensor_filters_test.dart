import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:frontend/utils/ar_math.dart';
import 'package:frontend/utils/sensor_filters.dart';
import 'package:latlong2/latlong.dart';

void main() {
  group('GpsKalmanFilter', () {
    test('smooths stationary GPS wander and improves estimated accuracy', () {
      final filter = GpsKalmanFilter(maxAccuracyMeters: 35.0);
      const truePoint = LatLng(40.149612, 26.402049);
      final t0 = DateTime(2026, 12, 6, 12, 0, 0);

      final first = filter.update(
        GpsMeasurement(
          latitude: truePoint.latitude,
          longitude: truePoint.longitude,
          accuracyMeters: 12.0,
          timestamp: t0,
          speedMps: 0.0,
        ),
      );
      expect(first.accepted, isTrue);

      // 8 m kuzeye ve güneye salınan gürültülü ölçümler
      final northNoise = ArMath.offsetPoint(
        truePoint,
        distanceMeters: 8.0,
        bearingDegrees: 0,
      );
      final second = filter.update(
        GpsMeasurement(
          latitude: northNoise.latitude,
          longitude: northNoise.longitude,
          accuracyMeters: 12.0,
          timestamp: t0.add(const Duration(seconds: 1)),
          speedMps: 0.0,
        ),
      );

      expect(second.accepted, isTrue);
      // Kalman filtresi sabit dururken 8 m'lik gürültünün tamamına zıplamamalı
      final driftMeters = ArMath.calculateDistanceMeters(
        truePoint,
        second.location,
      );
      expect(driftMeters, lessThan(4.5));
      expect(second.accuracyMeters, lessThan(12.0));
    });

    test('rejects low-accuracy fixes and impossible teleport jumps, then recovers on consistent fixes', () {
      final filter = GpsKalmanFilter(maxAccuracyMeters: 30.0);
      const start = LatLng(40.149612, 26.402049);
      final t0 = DateTime(2026, 12, 6, 12, 0, 0);

      filter.update(
        GpsMeasurement(
          latitude: start.latitude,
          longitude: start.longitude,
          accuracyMeters: 8.0,
          timestamp: t0,
        ),
      );

      // Düşük doğruluklu ölçüm reddedilmeli
      final badAcc = filter.update(
        GpsMeasurement(
          latitude: start.latitude + 0.001,
          longitude: start.longitude,
          accuracyMeters: 55.0,
          timestamp: t0.add(const Duration(seconds: 1)),
        ),
      );
      expect(badAcc.accepted, isFalse);

      // 1 saniyede 250 m ışınlanma reddedilmeli
      final farPoint = ArMath.offsetPoint(
        start,
        distanceMeters: 250.0,
        bearingDegrees: 90,
      );
      final teleport1 = filter.update(
        GpsMeasurement(
          latitude: farPoint.latitude,
          longitude: farPoint.longitude,
          accuracyMeters: 8.0,
          timestamp: t0.add(const Duration(seconds: 2)),
        ),
      );
      expect(teleport1.accepted, isFalse);
      expect(
        ArMath.calculateDistanceMeters(start, teleport1.location),
        lessThan(1.0),
      );

      // Aynı yeni noktadan ikinci tutarlı ölçüm gelirse filtre kendini yeni konuma sıfırlamalı
      final teleport2 = filter.update(
        GpsMeasurement(
          latitude: farPoint.latitude,
          longitude: farPoint.longitude,
          accuracyMeters: 8.0,
          timestamp: t0.add(const Duration(seconds: 3)),
        ),
      );
      expect(teleport2.accepted, isTrue);
      expect(
        ArMath.calculateDistanceMeters(farPoint, teleport2.location),
        lessThan(1.0),
      );
    });
  });

  group('ComplementaryOrientationFilter', () {
    test('tracks pitch smoothly with gyroscope and resists walking-step linear acceleration spikes', () {
      final filter = ComplementaryOrientationFilter();
      // Başlangıç: telefon dik (0° pitch)
      filter.onAccelerometer(ax: 0.0, ay: 9.80665, az: 0.0);
      expect(filter.pitchDegrees, closeTo(0.0, 0.1));

      // Jiroskopla 0.1 s boyunca +1 rad/s yukarı eğim (~+5.73°)
      filter.onGyroscope(gx: 1.0, gy: 0.0, gz: 0.0, dtSeconds: 0.1);
      final afterGyro = filter.pitchDegrees;
      expect(afterGyro, closeTo(5.73, 0.2));

      // Yürüyüş adımı sarsıntısı: yüksek doğrusal ivme (gMag ≈ 15 m/s², ham açı ~45° gibi görünse de)
      filter.onAccelerometer(ax: 0.0, ay: 10.6, az: -10.6);
      // Sarsıntı reddi sayesinde pitch 45°'ye zıplamamalı
      expect((filter.pitchDegrees - afterGyro).abs(), lessThan(1.0));
      expect(filter.isLinearAccelDisturbance, isTrue);
    });

    test('integrates yaw from gyroscope and suppresses magnetic disturbance spikes', () {
      final filter = ComplementaryOrientationFilter();
      filter.onCompass(headingDegrees: 100.0, accuracyDegrees: 5.0);
      expect(filter.headingDegrees, closeTo(100.0, 0.1));

      // Sağa dönüş (heading+): gy < 0
      filter.onGyroscope(
        gx: 0.0,
        gy: -math.pi / 18.0, // -10 deg/s
        gz: 0.0,
        dtSeconds: 0.2, // +2°
      );
      expect(filter.headingDegrees, closeTo(102.0, 0.2));

      // Metal/araç kaynaklı manyetik parazit (120 µT)
      filter.onMagnetometer(mx: 120.0, my: 0.0, mz: 0.0);
      expect(filter.isMagneticDisturbance, isTrue);

      // Parazit altında pusula 170°'ye sıçrasa bile jiroskop yönü korunmalı
      filter.onCompass(headingDegrees: 170.0, accuracyDegrees: 5.0);
      expect(filter.headingDegrees, closeTo(102.0, 1.5));
    });

    test('retains rotated heading when compass reports matching rotated bearing (no drift back to 0°)', () {
      final filter = ComplementaryOrientationFilter();
      filter.onCompass(headingDegrees: 5.0, accuracyDegrees: 15.0);

      // Jiroskopla 40° sağa dön (heading -> ~45°)
      for (var i = 0; i < 20; i++) {
        filter.onGyroscope(
          gx: 0.0,
          gy: -2.0 * (math.pi / 180.0) / 0.02, // -2 deg per 20ms
          gz: 0.0,
          dtSeconds: 0.02,
        );
      }
      expect(filter.headingDegrees, closeTo(45.0, 0.5));

      // Pusula 1 saniye boyunca (30 örnek) gerçek 45° yönünü bildirir
      for (var i = 0; i < 30; i++) {
        filter.onCompass(headingDegrees: 45.0, accuracyDegrees: 30.0);
      }
      expect(filter.headingDegrees, closeTo(45.0, 1.0));
    });

    test('ignores compass flip at high pitch (>40°) when gyroscope is active', () {
      final filter = ComplementaryOrientationFilter();
      filter.onCompass(headingDegrees: 90.0, accuracyDegrees: 15.0);
      filter.onAccelerometer(ax: 0.0, ay: 4.9, az: -8.5); // ~60° yukarı bakış
      filter.onGyroscope(gx: 0.0, gy: 0.0, gz: 0.0, dtSeconds: 0.02);

      // Android 45° üstünde 180° eksen atlaması yapsa bile heading korunmalı
      for (var i = 0; i < 20; i++) {
        filter.onCompass(headingDegrees: 270.0, accuracyDegrees: 15.0);
      }
      expect(filter.headingDegrees, closeTo(90.0, 0.5));
    });

    test('consistency gate rejects single >60° compass spike and realigns after 15 consistent samples', () {
      final filter = ComplementaryOrientationFilter();
      filter.onCompass(headingDegrees: 100.0, accuracyDegrees: 15.0);
      filter.onGyroscope(gx: 0.0, gy: 0.0, gz: 0.0, dtSeconds: 0.02);

      // Tekil 120° sıçrama reddedilmeli
      filter.onCompass(headingDegrees: 220.0, accuracyDegrees: 15.0);
      expect(filter.headingDegrees, closeTo(100.0, 0.1));

      // Ardışık 14 tutarlı örnek daha (toplam 15) geldiğinde yeni yöne hizalanmalı
      for (var i = 0; i < 14; i++) {
        filter.onCompass(headingDegrees: 220.0, accuracyDegrees: 15.0);
      }
      expect(filter.headingDegrees, closeTo(220.0, 0.5));
    });

    test('treats Android MEDIUM accuracy (30) as acceptable and LOW (45) as poor', () {
      final filterMed = ComplementaryOrientationFilter();
      filterMed.onCompass(headingDegrees: 100.0, accuracyDegrees: 15.0);
      filterMed.onGyroscope(gx: 0.0, gy: 0.0, gz: 0.0, dtSeconds: 0.02);
      filterMed.onCompass(headingDegrees: 130.0, accuracyDegrees: 30.0);

      final filterLow = ComplementaryOrientationFilter();
      filterLow.onCompass(headingDegrees: 100.0, accuracyDegrees: 15.0);
      filterLow.onGyroscope(gx: 0.0, gy: 0.0, gz: 0.0, dtSeconds: 0.02);
      filterLow.onCompass(headingDegrees: 130.0, accuracyDegrees: 45.0);

      // MEDIUM (30) normal alpha (0.02 -> +0.6°), LOW (45) düşük alpha (0.005 -> +0.15°)
      expect(filterMed.headingDegrees - 100.0, greaterThan(0.4));
      expect(filterLow.headingDegrees - 100.0, lessThan(0.25));
    });
  });

  group('ArMath Enhanced Projection & Declination', () {
    test('estimates realistic eastward magnetic declination for Canakkale', () {
      const canakkale = LatLng(40.1553, 26.4142);
      final declination = ArMath.estimateMagneticDeclinationDegrees(canakkale);
      // 2026'da Çanakkale manyetik sapması doğuya doğru ~+4.5°..+6.5° aralığındadır
      expect(declination, greaterThan(4.0));
      expect(declination, lessThan(7.0));
    });

    test('computes pinhole tangent projection and compensates phone roll', () {
      // Tam ortada (0°, 0°) -> (0, 0)
      final center = ArMath.projectToScreenNormalized(
        relativeYawDegrees: 0,
        relativePitchDegrees: 0,
        rollDegrees: 15,
        horizontalFovDegrees: 60,
        verticalFovDegrees: 60,
      );
      expect(center.x, closeTo(0.0, 0.001));
      expect(center.y, closeTo(0.0, 0.001));
      expect(center.isBehindCamera, isFalse);

      // Sağ kenar (+30°, hFOV=60°) -> x = +1.0
      final edge = ArMath.projectToScreenNormalized(
        relativeYawDegrees: 30,
        relativePitchDegrees: 0,
        rollDegrees: 0,
        horizontalFovDegrees: 60,
        verticalFovDegrees: 60,
      );
      expect(edge.x, closeTo(1.0, 0.001));
      expect(edge.y, closeTo(0.0, 0.001));

      // +90° roll: sağdaki hedef ekranın üstüne (-y) dönmeli
      final rolled = ArMath.projectToScreenNormalized(
        relativeYawDegrees: 30,
        relativePitchDegrees: 0,
        rollDegrees: 90,
        horizontalFovDegrees: 60,
        verticalFovDegrees: 60,
      );
      expect(rolled.x, closeTo(0.0, 0.01));
      expect(rolled.y, closeTo(-1.0, 0.01));

      // Kamera arkasında (135°)
      final behind = ArMath.projectToScreenNormalized(
        relativeYawDegrees: 135,
        relativePitchDegrees: 0,
      );
      expect(behind.isBehindCamera, isTrue);
      expect(behind.x, greaterThan(1.0));
    });

    test('calculates accelerometer roll with clockwise-positive sign and damps near zenith', () {
      expect(
        ArMath.calculateRollFromAccelerometer(ax: 0, ay: 9.8, az: 0),
        closeTo(0.0, 0.1),
      );
      // Telefon saat yönünde (+45°) yatırıldığında ax = -g*sin(45°) < 0
      expect(
        ArMath.calculateRollFromAccelerometer(ax: -7.0, ay: 7.0, az: 0),
        closeTo(45.0, 0.5),
      );
      // Saat yönünün tersine (-45°) yatırıldığında ax > 0
      expect(
        ArMath.calculateRollFromAccelerometer(ax: 7.0, ay: 7.0, az: 0),
        closeTo(-45.0, 0.5),
      );
      // Telefon tamamen gökyüzüne bakarken roll 0'a sönümlenmeli
      expect(
        ArMath.calculateRollFromAccelerometer(ax: 0.5, ay: 0.5, az: -9.8),
        closeTo(0.0, 0.1),
      );
    });
  });

  group('ArMath Visible Camera FOV', () {
    test('computes cropped horizontal FOV for tall portrait screen with 4:3 preview', () {
      final fov = ArMath.computeVisibleCameraFov(
        screenWidth: 390,
        screenHeight: 844,
        previewLongSide: 640,
        previewShortSide: 480,
      );

      // 390x844 ekranda 4:3 önizleme yanlardan kırpıldığı için yatay FOV ~33°, dikey ~66°
      expect(fov.horizontal, closeTo(33.0, 2.0));
      expect(fov.vertical, closeTo(66.0, 2.0));

      // Hedef hFOV/2 açısındayken tam sağ kenara (x = 1.0) düşmeli
      final edge = ArMath.projectToScreenNormalized(
        relativeYawDegrees: fov.horizontal / 2.0,
        relativePitchDegrees: 0,
        horizontalFovDegrees: fov.horizontal,
        verticalFovDegrees: fov.vertical,
      );
      expect(edge.x, closeTo(1.0, 0.001));
    });

    test('scales both horizontal and vertical FOV monotonically with fovScale', () {
      final base = ArMath.computeVisibleCameraFov(
        screenWidth: 390,
        screenHeight: 844,
        previewLongSide: 640,
        previewShortSide: 480,
        fovScale: 1.0,
      );
      final wider = ArMath.computeVisibleCameraFov(
        screenWidth: 390,
        screenHeight: 844,
        previewLongSide: 640,
        previewShortSide: 480,
        fovScale: 1.2,
      );

      expect(wider.horizontal, greaterThan(base.horizontal));
      expect(wider.vertical, greaterThan(base.vertical));
    });
  });
}
