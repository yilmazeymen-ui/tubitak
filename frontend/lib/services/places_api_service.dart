import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';

import '../config/api_config.dart';
import '../models/ar_target.dart';
import '../models/historical_place.dart';
import 'places_cache_storage.dart';

class PlacesApiException implements Exception {
  const PlacesApiException(this.message);

  final String message;

  @override
  String toString() => message;
}

class PlacesApiService {
  PlacesApiService({
    String? baseUrl,
    http.Client? client,
    this.timeout = const Duration(seconds: 10),
    PlacesCacheStorage? cacheStorage,
    this.enableOfflineCache = true,
  })  : baseUrl = baseUrl ?? ApiConfig.baseUrl,
        _client = client ?? http.Client(),
        _ownsClient = client == null,
        _cacheStorage = cacheStorage ?? const PlacesCacheStorage();

  final String baseUrl;
  final http.Client _client;
  final bool _ownsClient;
  final Duration timeout;
  final PlacesCacheStorage _cacheStorage;
  final bool enableOfflineCache;

  bool _lastFetchFromCache = false;
  DateTime? _lastCachedAtUtc;

  /// Son `fetchPlaces` / `fetchNearbyArPlaces` çağrısının çevrimdışı önbellekten
  /// karşılanıp karşılanmadığını bildirir.
  bool get lastFetchFromCache => _lastFetchFromCache;

  /// Önbellekten dönen verinin kaydedilme zamanı (UTC).
  DateTime? get lastCachedAtUtc => _lastCachedAtUtc;

  Future<CachedPlacesSnapshot?> readCachedPlaces() => _cacheStorage.load();

  Future<List<HistoricalPlace>> fetchPlaces() async {
    final uri = Uri.parse('$baseUrl/api/places');
    try {
      final response = await _client
          .get(uri, headers: const {'Accept': 'application/json'})
          .timeout(timeout);

      if (response.statusCode != 200) {
        throw PlacesApiException(
          'Sunucudan beklenmeyen yanıt alındı (HTTP ${response.statusCode}).',
        );
      }

      final decoded = jsonDecode(utf8.decode(response.bodyBytes));
      if (decoded is! List<dynamic>) {
        throw const PlacesApiException('Sunucu yanıt formatı geçersiz.');
      }

      final serverPlaces = decoded
          .map(
            (item) => HistoricalPlace.fromJson(item as Map<String, dynamic>),
          )
          .toList()
        ..sort((a, b) => a.stopNumber.compareTo(b.stopNumber));

      _lastFetchFromCache = false;
      _lastCachedAtUtc = DateTime.now().toUtc();
      if (enableOfflineCache && serverPlaces.isNotEmpty) {
        await _cacheStorage.save(serverPlaces, nowUtc: _lastCachedAtUtc);
      }

      return serverPlaces;
    } on PlacesApiException {
      final fallback = await _tryLoadCachedPlaces();
      if (fallback != null) return fallback;
      rethrow;
    } on TimeoutException {
      final fallback = await _tryLoadCachedPlaces();
      if (fallback != null) return fallback;
      throw const PlacesApiException(
        'Sunucuya bağlanırken zaman aşımı oluştu. Backend sunucusunun çalıştığından emin olun.',
      );
    } on Exception {
      final fallback = await _tryLoadCachedPlaces();
      if (fallback != null) return fallback;
      throw PlacesApiException(
        'Sunucuya ($baseUrl) bağlanılamadı. Backend API\'nin çalıştığından emin olun.',
      );
    }
  }

  Future<List<ArTarget>> fetchNearbyArPlaces({
    required double lat,
    required double lng,
    double radiusMeters = 500,
    int limit = 10,
  }) async {
    final uri = Uri.parse('$baseUrl/api/places/nearby-ar').replace(
      queryParameters: {
        'lat': lat.toStringAsFixed(6),
        'lng': lng.toStringAsFixed(6),
        'radiusMeters': radiusMeters.toStringAsFixed(0),
        'limit': limit.toString(),
      },
    );

    try {
      final response = await _client
          .get(uri, headers: const {'Accept': 'application/json'})
          .timeout(timeout);

      if (response.statusCode != 200) {
        throw PlacesApiException(
          'Yakındaki AR noktaları alınamadı (HTTP ${response.statusCode}).',
        );
      }

      final decoded = jsonDecode(utf8.decode(response.bodyBytes));
      if (decoded is! List<dynamic>) {
        throw const PlacesApiException('AR sunucu yanıt formatı geçersiz.');
      }

      _lastFetchFromCache = false;
      return decoded
          .map((item) => ArTarget.fromJson(item as Map<String, dynamic>))
          .toList(growable: false);
    } on PlacesApiException {
      final fallback = await _tryComputeCachedNearbyAr(
        lat: lat,
        lng: lng,
        radiusMeters: radiusMeters,
        limit: limit,
      );
      if (fallback != null) return fallback;
      rethrow;
    } on TimeoutException {
      final fallback = await _tryComputeCachedNearbyAr(
        lat: lat,
        lng: lng,
        radiusMeters: radiusMeters,
        limit: limit,
      );
      if (fallback != null) return fallback;
      throw const PlacesApiException(
        'AR noktaları yüklenirken zaman aşımı oluştu.',
      );
    } on Exception {
      final fallback = await _tryComputeCachedNearbyAr(
        lat: lat,
        lng: lng,
        radiusMeters: radiusMeters,
        limit: limit,
      );
      if (fallback != null) return fallback;
      throw PlacesApiException(
        'AR servisine ($baseUrl) bağlanılamadı.',
      );
    }
  }

  Future<List<HistoricalPlace>?> _tryLoadCachedPlaces() async {
    if (!enableOfflineCache) return null;
    final snapshot = await _cacheStorage.load();
    if (snapshot == null || snapshot.places.isEmpty) return null;
    _lastFetchFromCache = true;
    _lastCachedAtUtc = snapshot.cachedAtUtc;
    return snapshot.places;
  }

  Future<List<ArTarget>?> _tryComputeCachedNearbyAr({
    required double lat,
    required double lng,
    required double radiusMeters,
    required int limit,
  }) async {
    final cached = await _tryLoadCachedPlaces();
    if (cached == null) return null;

    final origin = LatLng(lat, lng);
    final computed = cached
        .where((place) => place.arEnabled)
        .map(
          (place) => ArTarget.fromCoordinates(
            place: place,
            userLocation: origin,
          ),
        )
        .where((target) => target.distanceMeters <= radiusMeters)
        .toList()
      ..sort((a, b) => a.distanceMeters.compareTo(b.distanceMeters));

    return computed.take(limit).toList(growable: false);
  }

  void dispose() {
    if (_ownsClient) {
      _client.close();
    }
  }
}
