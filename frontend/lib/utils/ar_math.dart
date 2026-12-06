import 'dart:math' as math;

import 'package:latlong2/latlong.dart';

/// İğne deliği (pinhole) perspektif projeksiyonunun normalize ekran sonucu.
/// - `x`: `-1.0` sol kenar, `0.0` orta, `+1.0` sağ kenar
/// - `y`: `-1.0` üst kenar, `0.0` orta, `+1.0` alt kenar
class ArScreenProjection {
  const ArScreenProjection({
    required this.x,
    required this.y,
    required this.isBehindCamera,
  });

  final double x;
  final double y;
  final bool isBehindCamera;
}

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

  /// İvmeölçer `(ax, ay, az)` vektöründen telefonun yana eğim açısını (`roll`, derece) hesaplar.
  /// - `0°`: Telefon dik ve yere paralel
  /// - Pozitif: Telefon saat yönünde (sağa) yatırılmış
  /// - Negatif: Telefon saat yönünün tersine (sola) yatırılmış
  /// Telefon neredeyse yatayken (gökyüzüne/zemine tam bakarken) roll belirsizleştiği için
  /// dikey bileşen azaldıkça 0°'ye yumuşakça sönümlenir.
  static double calculateRollFromAccelerometer({
    required double ax,
    required double ay,
    required double az,
  }) {
    final xyMag = math.sqrt(ax * ax + ay * ay);
    final totalMag = math.sqrt(ax * ax + ay * ay + az * az);
    if (totalMag < 1e-3 || xyMag < 1e-3) return 0.0;

    final rawRoll = _radToDeg(math.atan2(-ax, ay.abs() < 1e-3 ? 1e-3 : ay));
    // Telefon tam yukarı/aşağı bakarken (xyMag/totalMag -> 0) roll açısını sönümle
    final verticalTrust = ((xyMag / totalMag) - 0.15).clamp(0.0, 1.0) / 0.85;
    return (rawRoll * verticalTrust).clamp(-60.0, 60.0).toDouble();
  }

  /// Kamera sensörünün uzun kenar FOV'u, önizleme akışının en-boy oranı (kırpma) ve
  /// `BoxFit.cover` ile ekrana sığdırma kırpmasını hesaba katarak dikey (portre) ekranda
  /// gerçekten görünen yatay/dikey FOV değerlerini (derece) döndürür.
  static ({double horizontal, double vertical}) computeVisibleCameraFov({
    required double screenWidth,
    required double screenHeight,
    required double previewLongSide,
    required double previewShortSide,
    double sensorLongSideFovDegrees = 66.0,
    double sensorAspect = 4.0 / 3.0,
    double fovScale = 1.0,
  }) {
    final safeScale = fovScale.clamp(0.7, 1.4).toDouble();
    final safeW = screenWidth > 1.0 ? screenWidth : 390.0;
    final safeH = screenHeight > 1.0 ? screenHeight : 844.0;
    final longSide = math.max(previewLongSide, previewShortSide);
    final shortSide = math.min(previewLongSide, previewShortSide);
    if (longSide <= 0 || shortSide <= 0) {
      return (
        horizontal: (50.0 * safeScale).clamp(20.0, 110.0),
        vertical: (62.0 * safeScale).clamp(25.0, 120.0),
      );
    }

    final baseLongFov = (sensorLongSideFovDegrees * safeScale).clamp(25.0, 120.0);
    final tL0 = math.tan(_degToRad(baseLongFov / 2.0));
    final tS0 = tL0 / sensorAspect;

    final previewAspect = longSide / shortSide;
    final double tLPreview;
    final double tSPreview;
    if (previewAspect >= sensorAspect) {
      tLPreview = tL0;
      tSPreview = tL0 / previewAspect;
    } else {
      tSPreview = tS0;
      tLPreview = tS0 * previewAspect;
    }

    // Dikey (portre) ekranda önizleme genişliği = shortSide, yüksekliği = longSide.
    // BoxFit.cover ölçeği: s = max(W / shortSide, H / longSide).
    final coverScale = math.max(safeW / shortSide, safeH / longSide);
    final renderedWidth = shortSide * coverScale;
    final renderedHeight = longSide * coverScale;

    final tanHalfH = tSPreview * (safeW / renderedWidth);
    final tanHalfV = tLPreview * (safeH / renderedHeight);

    final visibleH = (2.0 * _radToDeg(math.atan(tanHalfH))).clamp(18.0, 120.0);
    final visibleV = (2.0 * _radToDeg(math.atan(tanHalfV))).clamp(24.0, 130.0);
    return (horizontal: visibleH, vertical: visibleV);
  }

  /// Verilen WGS84 koordinatı için yaklaşık manyetik sapma açısını (derece) döndürür.
  /// Pozitif değer Doğu sapmasını (True North = Magnetic North + declination) gösterir.
  /// 2026 Kuzey Manyetik Kutup konumu (~85.8°K, 138.0°D) tabanlı küresel yaklaşımdır.
  static double estimateMagneticDeclinationDegrees(LatLng location) {
    const poleLatRad = 85.8 * (math.pi / 180.0);
    const poleLonRad = 138.0 * (math.pi / 180.0);

    final latRad = _degToRad(location.latitude);
    final lonRad = _degToRad(location.longitude);
    final dLon = poleLonRad - lonRad;

    final y = math.cos(poleLatRad) * math.sin(dLon);
    final x = math.cos(latRad) * math.sin(poleLatRad) -
        math.sin(latRad) * math.cos(poleLatRad) * math.cos(dLon);
    if (x.abs() < 1e-9 && y.abs() < 1e-9) return 0.0;
    return _radToDeg(math.atan2(y, x));
  }

  /// İğne deliği (pinhole) tanjant projeksiyonu + telefon yana eğim (`rollDegrees`) telafisi.
  /// Gerçek kamera optiğine uygun olarak özellikle ekran kenarlarındaki açısal bozulmayı giderir.
  static ArScreenProjection projectToScreenNormalized({
    required double relativeYawDegrees,
    required double relativePitchDegrees,
    double rollDegrees = 0.0,
    double horizontalFovDegrees = 50.0,
    double verticalFovDegrees = 62.0,
  }) {
    final halfH = (horizontalFovDegrees / 2.0).clamp(5.0, 85.0);
    final halfV = (verticalFovDegrees / 2.0).clamp(5.0, 85.0);
    final isBehind = relativeYawDegrees.abs() > 85.0;

    final tanHalfH = math.tan(_degToRad(halfH));
    final tanHalfV = math.tan(_degToRad(halfV));

    double normX;
    if (isBehind) {
      // Kameranın arkasındaysa yön işaretini koruyarak ekran dışında bırak
      normX = (relativeYawDegrees >= 0 ? 1.0 : -1.0) *
          (relativeYawDegrees.abs() / halfH);
    } else {
      normX = math.tan(_degToRad(relativeYawDegrees)) / tanHalfH;
    }

    final clampedPitch = relativePitchDegrees.clamp(-84.0, 84.0).toDouble();
    final normY = -math.tan(_degToRad(clampedPitch)) / tanHalfV;

    if (rollDegrees.abs() < 0.25 || isBehind) {
      return ArScreenProjection(
        x: normX,
        y: normY,
        isBehindCamera: isBehind,
      );
    }

    // Telefon saat yönünde (+roll) eğildiğinde sahne ekranda ters yönde (-roll) döner.
    final rollRad = _degToRad(rollDegrees);
    final cosR = math.cos(rollRad);
    final sinR = math.sin(rollRad);
    final rotX = normX * cosR + normY * sinR;
    final rotY = -normX * sinR + normY * cosR;

    return ArScreenProjection(
      x: rotX,
      y: rotY,
      isBehindCamera: isBehind,
    );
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
