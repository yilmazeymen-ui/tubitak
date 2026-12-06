import 'dart:math' as math;

import 'package:latlong2/latlong.dart';

/// Konum tabanlı AR (Location-based AR) için coğrafi ve açısal hesaplamalar.
class ArMath {
  const ArMath._();

  static const double _earthRadiusMeters = 6371000.0;

  /// Telefonun yerden ortalama tutulma (göz/el) yüksekliği (metre).
  static const double defaultObserverHeightMeters = 1.5;

  /// İki WGS84 koordinatı arasındaki Haversine mesafesini metre cinsinden döndürür.
  static double calculateDistanceMeters(LatLng from, LatLng to) {
    final phi1 = _degToRad(from.latitude);
    final phi2 = _degToRad(to.latitude);
    final deltaPhi = _degToRad(to.latitude - from.latitude);
    final deltaLambda = _degToRad(to.longitude - from.longitude);

    final sinHalfPhi = math.sin(deltaPhi / 2.0);
    final sinHalfLambda = math.sin(deltaLambda / 2.0);

    final a = sinHalfPhi * sinHalfPhi +
        math.cos(phi1) * math.cos(phi2) * sinHalfLambda * sinHalfLambda;
    final c =
        2.0 * math.atan2(math.sqrt(a), math.sqrt(math.max(0.0, 1.0 - a)));

    return _earthRadiusMeters * c;
  }

  /// [from] noktasından [to] noktasına olan ilk pusula açısını `[0, 360)` aralığında döndürür.
  /// 0° = Kuzey, 90° = Doğu, 180° = Güney, 270° = Batı.
  static double calculateBearingDegrees(LatLng from, LatLng to) {
    final phi1 = _degToRad(from.latitude);
    final phi2 = _degToRad(to.latitude);
    final deltaLambda = _degToRad(to.longitude - from.longitude);

    final y = math.sin(deltaLambda) * math.cos(phi2);
    final x = math.cos(phi1) * math.sin(phi2) -
        math.sin(phi1) * math.cos(phi2) * math.cos(deltaLambda);

    final degrees = _radToDeg(math.atan2(y, x));
    return (degrees + 360.0) % 360.0;
  }

  /// Cihazın baktığı [headingDegrees] yönüne göre hedefin [targetBearingDegrees]
  /// bağıl açısını `[-180, +180]` aralığında döndürür.
  /// Pozitif değerler hedefin sağda, negatif değerler solda olduğunu gösterir.
  static double normalizeRelativeAngle(
    double targetBearingDegrees,
    double headingDegrees,
  ) {
    var diff = (targetBearingDegrees - headingDegrees) % 360.0;
    if (diff > 180.0) diff -= 360.0;
    if (diff < -180.0) diff += 360.0;
    return diff;
  }

  /// Bağıl açıyı yatay kamera görüş alanına ([horizontalFovDegrees]) göre
  /// normalize ekran konumuna (`-1.0` sol kenar, `0.0` orta, `+1.0` sağ kenar) dönüştürür.
  static double projectHorizontalNormalized(
    double relativeAngleDegrees, {
    double horizontalFovDegrees = 60.0,
  }) {
    final halfFov = horizontalFovDegrees / 2.0;
    if (halfFov <= 0) return 0.0;
    return relativeAngleDegrees / halfFov;
  }

  /// Hedefin yerden yüksekliği ([targetHeightMeters]) ve yatay mesafesine ([distanceMeters])
  /// göre gözlemciden ([observerHeightMeters]) hedefe dikey bakış açısını (`-90..+90` derece) döndürür.
  /// Pozitif değerler hedefin ufuk çizgisinin üstünde olduğunu gösterir.
  static double calculateElevationAngleDegrees({
    required double targetHeightMeters,
    required double distanceMeters,
    double observerHeightMeters = defaultObserverHeightMeters,
  }) {
    final deltaH = targetHeightMeters - observerHeightMeters;
    final safeDistance = math.max(distanceMeters, 0.5);
    return _radToDeg(math.atan2(deltaH, safeDistance));
  }

  /// İvmeölçer `(ax, ay, az)` vektöründen arka kameranın dikey eğim açısını (`pitch`, derece) hesaplar.
  /// - `0°`: Telefon dik, kamera tam ufka bakıyor
  /// - `+90°`: Kamera tam gökyüzüne bakıyor
  /// - `-90°`: Kamera tam zemine bakıyor
  static double calculatePitchFromAccelerometer({
    required double ax,
    required double ay,
    required double az,
  }) {
    final horizontalMagnitude = math.sqrt(ax * ax + ay * ay);
    return _radToDeg(math.atan2(-az, horizontalMagnitude));
  }

  /// Dikey bağıl açıyı (`hedefAçısı - telefonPitch`) dikey kamera görüş alanına
  /// ([verticalFovDegrees]) göre normalize ekran y konumuna çevirir:
  /// `-1.0` üst kenar, `0.0` ekran ortası, `+1.0` alt kenar.
  static double projectVerticalNormalized(
    double relativePitchDegrees, {
    double verticalFovDegrees = 62.0,
  }) {
    final halfFov = verticalFovDegrees / 2.0;
    if (halfFov <= 0) return 0.0;
    return -relativePitchDegrees / halfFov;
  }

  /// Dikey açı farkına göre kısa yönlendirme etiketi döndürür.
  static String verticalInstructionLabel(double relativePitchDegrees) {
    if (relativePitchDegrees > 14.0) {
      return 'Yukarı bakın';
    }
    if (relativePitchDegrees < -14.0) {
      return 'Aşağı bakın';
    }
    return 'Dikey hizalı';
  }

  /// Verilen noktadan belirli bir [bearingDegrees] ve [distanceMeters] uzaklıkta
  /// yeni bir koordinat üretir (Simülasyon modu için kullanılır).
  static LatLng offsetPoint(
    LatLng origin, {
    required double distanceMeters,
    required double bearingDegrees,
  }) {
    final angularDistance = distanceMeters / _earthRadiusMeters;
    final bearingRad = _degToRad(bearingDegrees);
    final lat1 = _degToRad(origin.latitude);
    final lon1 = _degToRad(origin.longitude);

    final lat2 = math.asin(
      math.sin(lat1) * math.cos(angularDistance) +
          math.cos(lat1) * math.sin(angularDistance) * math.cos(bearingRad),
    );
    final lon2 = lon1 +
        math.atan2(
          math.sin(bearingRad) * math.sin(angularDistance) * math.cos(lat1),
          math.cos(angularDistance) - math.sin(lat1) * math.sin(lat2),
        );

    return LatLng(_radToDeg(lat2), _radToDeg(lon2));
  }

  /// Pusula açısını Türkçe ana/ara yön etiketine çevirir.
  static String cardinalDirectionLabel(double degrees) {
    final normalized = ((degrees % 360.0) + 360.0) % 360.0;
    const labels = ['K', 'KD', 'D', 'GD', 'G', 'GB', 'B', 'KB'];
    final index = ((normalized + 22.5) ~/ 45.0) % 8;
    return labels[index];
  }

  /// Bağıl açıya göre kullanıcıya gösterilecek kısa yönlendirme talimatını döndürür.
  static String turnInstructionLabel(double relativeAngleDegrees) {
    final absAngle = relativeAngleDegrees.abs();
    if (absAngle <= 12.0) {
      return 'Tam karşınızda';
    }
    if (absAngle <= 40.0) {
      return relativeAngleDegrees > 0 ? 'Hafif sağa dönün' : 'Hafif sola dönün';
    }
    if (absAngle <= 135.0) {
      return relativeAngleDegrees > 0 ? 'Sağa dönün' : 'Sola dönün';
    }
    return 'Arkanızda — geri dönün';
  }

  /// Mesafeyi okunaklı Türkçe metne çevirir (`42 m`, `1,2 km`).
  static String formatDistance(double distanceMeters) {
    if (distanceMeters < 1000.0) {
      return '${distanceMeters.round()} m';
    }
    final km = distanceMeters / 1000.0;
    return '${km.toStringAsFixed(km >= 10 ? 0 : 1).replaceAll('.', ',')} km';
  }

  /// Çoklu AR pin görünümünde mesafeye göre ölçek katsayısı üretir.
  /// Yakın hedefler daha büyük ([maxScale]), uzak hedefler daha küçük ([minScale]) görünür.
  static double distanceScaleFactor(
    double distanceMeters, {
    double nearMeters = 15.0,
    double farMeters = 300.0,
    double minScale = 0.64,
    double maxScale = 1.05,
  }) {
    if (farMeters <= nearMeters) return maxScale;
    final t = ((distanceMeters - nearMeters) / (farMeters - nearMeters))
        .clamp(0.0, 1.0)
        .toDouble();
    return maxScale - (maxScale - minScale) * t;
  }

  /// Hedefin [distanceMeters] uzaklığına göre iğne deliği (pinhole) perspektif
  /// ölçek katsayısını `[minScale, maxScale]` aralığında döndürür.
  /// Yakın hedeflerde değer büyür (çerçeve genişler), uzak hedeflerde küçülür.
  static double projectDepthScale(
    double distanceMeters, {
    double referenceDistanceMeters = 2.5,
    double minScale = 0.035,
    double maxScale = 0.88,
  }) {
    if (distanceMeters <= 0 || !distanceMeters.isFinite) return maxScale;
    if (referenceDistanceMeters <= 0) return minScale;
    final raw = referenceDistanceMeters / distanceMeters;
    return raw.clamp(minScale, maxScale).toDouble();
  }

  /// Kamera referans düzlemi ([referenceDistanceMeters]) ile [targetDistanceMeters]
  /// arasına yerleştirilecek fiziksel derinlik geçidi mesafelerini (metre) üretir.
  /// - `0..50 m` arası: her `5 m`
  /// - `50..200 m` arası: her `25 m`
  /// - `200 m` üzeri: her `50 m` (en fazla [maxGates] geçit)
  static List<double> generateDepthGateDistances(
    double targetDistanceMeters, {
    double referenceDistanceMeters = 2.5,
    int maxGates = 16,
  }) {
    if (!targetDistanceMeters.isFinite ||
        targetDistanceMeters <= referenceDistanceMeters ||
        maxGates <= 0) {
      return const [];
    }

    final gates = <double>[];
    var current = 5.0;
    while (current < targetDistanceMeters - 0.5 && gates.length < maxGates) {
      if (current > referenceDistanceMeters) {
        gates.add(current);
      }
      if (current < 50.0) {
        current += 5.0;
      } else if (current < 200.0) {
        current += 25.0;
      } else {
        current += 50.0;
      }
    }
    return gates;
  }

  static double _degToRad(double degrees) => degrees * (math.pi / 180.0);
  static double _radToDeg(double radians) => radians * (180.0 / math.pi);
}
