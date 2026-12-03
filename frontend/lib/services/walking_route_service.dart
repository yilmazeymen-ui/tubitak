import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';

/// Sokak ve yaya yollarını takip eden yürüyüş rotası sonucu.
class WalkingRouteResult {
  const WalkingRouteResult({
    required this.points,
    required this.distanceMeters,
    required this.durationSeconds,
    required this.isStreetSnapped,
  });

  final List<LatLng> points;
  final double distanceMeters;
  final double durationSeconds;

  /// `true` ise gerçek yaya yollarından hesaplanmıştır; `false` ise çevrimdışı yedektir.
  final bool isStreetSnapped;
}

/// OpenStreetMap yaya (foot) yönlendirme servisini kullanarak duraklar arasında
/// binaların üstünden geçmeyen, gerçek sokak ve yürüyüş yollarını izleyen rota üretir.
class WalkingRouteService {
  WalkingRouteService({
    http.Client? client,
    this.timeout = const Duration(seconds: 12),
    List<String>? baseUrls,
  })  : _client = client ?? http.Client(),
        _ownsClient = client == null,
        _baseUrls = baseUrls ??
            const [
              'https://routing.openstreetmap.de/routed-foot/route/v1/foot',
              'https://router.project-osrm.org/route/v1/foot',
            ];

  static const int _maxWaypointsPerRequest = 25;

  final http.Client _client;
  final bool _ownsClient;
  final Duration timeout;
  final List<String> _baseUrls;

  final Map<String, WalkingRouteResult> _cache = {};

  /// Sıralı [waypoints] listesi için önbellek anahtarı oluşturur.
  static String buildCacheKey(List<LatLng> waypoints) {
    return waypoints
        .map(
          (p) =>
              '${p.latitude.toStringAsFixed(5)},${p.longitude.toStringAsFixed(5)}',
        )
        .join(';');
  }

  /// Önbellekte zaten hesaplanmış rota varsa anında döndürür.
  WalkingRouteResult? getCached(List<LatLng> waypoints) {
    if (waypoints.length < 2) return null;
    return _cache[buildCacheKey(waypoints)];
  }

  /// Verilen sıralı duraklar boyunca yaya sokak rotasını hesaplar.
  ///
  /// Sunucuya ulaşılamazsa `isStreetSnapped: false` ile düz bağlantı yedeği döner.
  Future<WalkingRouteResult> fetchWalkingRoute(List<LatLng> waypoints) async {
    if (waypoints.length < 2) {
      return WalkingRouteResult(
        points: List<LatLng>.unmodifiable(waypoints),
        distanceMeters: 0,
        durationSeconds: 0,
        isStreetSnapped: true,
      );
    }

    final key = buildCacheKey(waypoints);
    final cached = _cache[key];
    if (cached != null) return cached;

    try {
      final combinedPoints = <LatLng>[];
      var totalDistance = 0.0;
      var totalDuration = 0.0;

      // 25+ duraklı rotaları sınır noktaları örtüşecek şekilde parçalayarak birleştir.
      var start = 0;
      while (start < waypoints.length - 1) {
        final end = (start + _maxWaypointsPerRequest <= waypoints.length)
            ? start + _maxWaypointsPerRequest
            : waypoints.length;
        final chunk = waypoints.sublist(start, end);

        final chunkResult = await _fetchChunkWithFallback(chunk);
        if (chunkResult == null) {
          return _fallbackStraightRoute(waypoints);
        }

        if (combinedPoints.isEmpty) {
          combinedPoints.addAll(chunkResult.points);
        } else if (chunkResult.points.isNotEmpty) {
          // Önceki parçanın bitiş noktasıyla üst üste binmeyi önle.
          combinedPoints.addAll(chunkResult.points.skip(1));
        }

        totalDistance += chunkResult.distanceMeters;
        totalDuration += chunkResult.durationSeconds;

        if (end >= waypoints.length) break;
        start = end - 1;
      }

      if (combinedPoints.length < 2) {
        return _fallbackStraightRoute(waypoints);
      }

      final result = WalkingRouteResult(
        points: List<LatLng>.unmodifiable(combinedPoints),
        distanceMeters: totalDistance,
        durationSeconds: totalDuration,
        isStreetSnapped: true,
      );
      _cache[key] = result;
      return result;
    } catch (_) {
      return _fallbackStraightRoute(waypoints);
    }
  }

  Future<WalkingRouteResult?> _fetchChunkWithFallback(
    List<LatLng> chunk,
  ) async {
    final coordPath =
        chunk.map((p) => '${p.longitude},${p.latitude}').join(';');

    for (final baseUrl in _baseUrls) {
      final cleanBase = baseUrl.replaceAll(RegExp(r'/+$'), '');
      final uri = Uri.parse(
        '$cleanBase/$coordPath?overview=full&geometries=geojson&steps=false',
      );
      try {
        final response = await _client
            .get(uri, headers: const {'Accept': 'application/json'})
            .timeout(timeout);

        if (response.statusCode != 200) continue;

        final decoded = jsonDecode(utf8.decode(response.bodyBytes));
        if (decoded is! Map<String, dynamic>) continue;
        if (decoded['code'] != 'Ok') continue;

        final routes = decoded['routes'];
        if (routes is! List<dynamic> || routes.isEmpty) continue;

        final firstRoute = routes.first;
        if (firstRoute is! Map<String, dynamic>) continue;

        final geometry = firstRoute['geometry'];
        if (geometry is! Map<String, dynamic>) continue;

        final rawCoords = geometry['coordinates'];
        if (rawCoords is! List<dynamic> || rawCoords.length < 2) continue;

        final points = <LatLng>[];
        for (final item in rawCoords) {
          if (item is List<dynamic> && item.length >= 2) {
            final lng = (item[0] as num?)?.toDouble();
            final lat = (item[1] as num?)?.toDouble();
            if (lat != null && lng != null) {
              points.add(LatLng(lat, lng));
            }
          }
        }

        if (points.length < 2) continue;

        final distance = (firstRoute['distance'] as num?)?.toDouble() ?? 0.0;
        final duration = (firstRoute['duration'] as num?)?.toDouble() ?? 0.0;

        return WalkingRouteResult(
          points: points,
          distanceMeters: distance,
          durationSeconds: duration,
          isStreetSnapped: true,
        );
      } catch (_) {
        // Sıradaki yedek yönlendirme sunucusunu dene.
        continue;
      }
    }

    return null;
  }

  WalkingRouteResult _fallbackStraightRoute(List<LatLng> waypoints) {
    return WalkingRouteResult(
      points: List<LatLng>.unmodifiable(waypoints),
      distanceMeters: 0,
      durationSeconds: 0,
      isStreetSnapped: false,
    );
  }

  void dispose() {
    if (_ownsClient) {
      _client.close();
    }
  }
}
