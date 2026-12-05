import 'dart:math' as math;

import 'package:latlong2/latlong.dart';

/// Konum tabanlı AR (Location-based AR) için coğrafi ve açısal hesaplamalar.
class ArMath {
  const ArMath._();

  static const double _earthRadiusMeters = 6371000.0;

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

  static double _degToRad(double degrees) => degrees * (math.pi / 180.0);
  static double _radToDeg(double radians) => radians * (180.0 / math.pi);
}
