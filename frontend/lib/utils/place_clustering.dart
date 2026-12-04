import 'dart:math' as math;

import 'package:latlong2/latlong.dart';

import '../models/historical_place.dart';

/// Harita üzerinde yakınlaşma seviyesine göre birleştirilen tekil veya çoklu durak grubu.
class PlaceCluster {
  PlaceCluster({
    required this.places,
    required this.center,
  }) : key = places.length == 1
            ? places.first.id
            : places.map((p) => p.id).join('_');

  final List<HistoricalPlace> places;
  final LatLng center;

  /// Kümedeki durak kimliklerinden bir kez üretilen kararlı anahtar.
  ///
  /// Marker `Key` değerleri için her build'de string birleştirme yapılmasını önler.
  final String key;

  bool get isCluster => places.length > 1;

  HistoricalPlace get singlePlace => places.first;

  /// Küme baloncuğunda yan yana gösterilecek temsili durakları (en fazla 3 adet) seçer.
  ///
  /// Önce küme içindeki farklı sembol türlerini (ör. Truva Atı, Camii, Kale, Saat Kulesi, Çarşı)
  /// öne çıkarır. Eğer kümedeki tüm duraklar aynı sembol türündeyse, çoklu yapıyı
  /// vurgulamak için 2 adet top döndürür.
  List<HistoricalPlace> representativePlaces({int maxIcons = 3}) {
    if (places.length <= 1) return places;

    final distinctBySymbol = <PlaceSymbolType, HistoricalPlace>{};
    for (final place in places) {
      distinctBySymbol.putIfAbsent(place.symbolType, () => place);
    }

    if (distinctBySymbol.length >= 2) {
      return distinctBySymbol.values.take(maxIcons).toList();
    }

    // Tüm duraklar aynı sembol türündeyse 2 üst üste top + "+N" rozeti temiz görünür.
    return places.take(math.min(2, math.min(maxIcons, places.length))).toList();
  }

  /// Kümedeki durakları kapsayan coğrafi sınırlar.
  ({double minLat, double maxLat, double minLng, double maxLng}) get bounds {
    var minLat = places.first.coordinates.latitude;
    var maxLat = minLat;
    var minLng = places.first.coordinates.longitude;
    var maxLng = minLng;
    for (final p in places.skip(1)) {
      if (p.coordinates.latitude < minLat) minLat = p.coordinates.latitude;
      if (p.coordinates.latitude > maxLat) maxLat = p.coordinates.latitude;
      if (p.coordinates.longitude < minLng) minLng = p.coordinates.longitude;
      if (p.coordinates.longitude > maxLng) maxLng = p.coordinates.longitude;
    }
    return (minLat: minLat, maxLat: maxLat, minLng: minLng, maxLng: maxLng);
  }
}

/// Web Mercator ekran pikseli uzaklığına göre deterministik harita kümeleme aracı.
///
/// Sadece [zoom] değerine bağlı çalıştığı için haritayı kaydırırken (pan)
/// kümeler titremez veya yeniden bölünmez; yalnızca yakınlaştırma / uzaklaştırma
/// sırasında pürüzsüz biçimde birleşir veya açılır.
class PlaceClusterer {
  const PlaceClusterer._();

  /// Orta ve uzak seviyelerde iki işaretçinin birleşmesi için piksel eşiği.
  static const double defaultClusterRadiusPx = 86.0;

  /// En yakın sokak seviyesinde (zoom 16.5 -> 18.5) eşiği yumuşakça daraltarak
  /// 20-30 m mesafedeki komşu tarihî yapıların da tamamen ayrışmasını sağlar.
  static double effectiveRadiusForZoom(double zoom) {
    if (zoom <= 16.5) return defaultClusterRadiusPx;
    if (zoom >= 18.5) return 42.0;
    final t = (zoom - 16.5) / 2.0;
    return defaultClusterRadiusPx - (defaultClusterRadiusPx - 42.0) * t;
  }

  static ({double x, double y}) _projectToPixels(LatLng point, double scale) {
    final clampedLat = point.latitude.clamp(-85.05112878, 85.05112878);
    final latRad = clampedLat * math.pi / 180.0;
    final x = ((point.longitude + 180.0) / 360.0) * scale;
    final y = (1.0 -
            math.log(math.tan(latRad) + 1.0 / math.cos(latRad)) / math.pi) /
        2.0 *
        scale;
    return (x: x, y: y);
  }

  static double _squaredDist(double x1, double y1, double x2, double y2) {
    final dx = x1 - x2;
    final dy = y1 - y2;
    return dx * dx + dy * dy;
  }

  static List<PlaceCluster> cluster({
    required List<HistoricalPlace> places,
    required double zoom,
    double? clusterRadiusPx,
  }) {
    if (places.isEmpty) return const [];
    if (places.length == 1) {
      return [
        PlaceCluster(places: [places.first], center: places.first.coordinates),
      ];
    }

    final radius = clusterRadiusPx ?? effectiveRadiusForZoom(zoom);
    final radiusSq = radius * radius;
    final scale = 256.0 * math.pow(2.0, zoom);
    final buckets = <_ClusterBucket>[];

    for (final place in places) {
      final px = _projectToPixels(place.coordinates, scale);
      _ClusterBucket? nearest;
      var nearestDistSq = double.infinity;

      for (final bucket in buckets) {
        final distSq = _squaredDist(px.x, px.y, bucket.centerX, bucket.centerY);
        if (distSq <= radiusSq && distSq < nearestDistSq) {
          nearest = bucket;
          nearestDistSq = distSq;
        }
      }

      if (nearest != null) {
        nearest.add(place, px.x, px.y);
      } else {
        buckets.add(_ClusterBucket(place, px.x, px.y));
      }
    }

    // İkinci geçiş: Ağırlık merkezi kayarak birbirine çok yaklaşan komşu kümeleri birleştir.
    //
    // Sonuç, "ilk birleşebilir (i, j) çiftini bul, birleştir, baştan başla"
    // yaklaşımıyla birebir aynıdır; ancak her birleşmeden sonra tüm listeyi
    // yeniden taramak yerine yalnızca merkezi değişen kümeyi yeniden kontrol eder.
    final mergeRadiusSq = (radius * 0.85) * (radius * 0.85);
    bool canMerge(int a, int b) =>
        _squaredDist(
          buckets[a].centerX,
          buckets[a].centerY,
          buckets[b].centerX,
          buckets[b].centerY,
        ) <=
        mergeRadiusSq;

    var i = 0;
    while (i < buckets.length) {
      var merged = false;
      for (var j = i + 1; j < buckets.length; j++) {
        if (canMerge(i, j)) {
          buckets[i].mergeFrom(buckets.removeAt(j));
          merged = true;
          break;
        }
      }
      if (!merged) {
        i++;
        continue;
      }

      // Merkezi kayan küme, kendinden önceki kümelerden biriyle artık
      // birleşebilir hale gelmiş olabilir (diğer önceki çiftler değişmedi).
      var target = i;
      while (true) {
        var found = -1;
        for (var a = 0; a < target; a++) {
          if (canMerge(a, target)) {
            found = a;
            break;
          }
        }
        if (found < 0) break;
        buckets[found].mergeFrom(buckets.removeAt(target));
        target = found;
      }
      i = target;
    }

    return buckets.map((b) => b.toCluster()).toList(growable: false);
  }
}

class _ClusterBucket {
  _ClusterBucket(HistoricalPlace first, double x, double y)
      : places = [first],
        sumX = x,
        sumY = y,
        sumLat = first.coordinates.latitude,
        sumLng = first.coordinates.longitude;

  final List<HistoricalPlace> places;
  double sumX;
  double sumY;
  double sumLat;
  double sumLng;

  double get centerX => sumX / places.length;
  double get centerY => sumY / places.length;

  void add(HistoricalPlace place, double x, double y) {
    places.add(place);
    sumX += x;
    sumY += y;
    sumLat += place.coordinates.latitude;
    sumLng += place.coordinates.longitude;
  }

  void mergeFrom(_ClusterBucket other) {
    places.addAll(other.places);
    sumX += other.sumX;
    sumY += other.sumY;
    sumLat += other.sumLat;
    sumLng += other.sumLng;
  }

  PlaceCluster toCluster() {
    places.sort((a, b) => a.stopNumber.compareTo(b.stopNumber));
    return PlaceCluster(
      places: List.unmodifiable(places),
      center: LatLng(sumLat / places.length, sumLng / places.length),
    );
  }
}
