import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../config/api_config.dart';
import '../models/ar_target.dart';
import '../models/historical_place.dart';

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
  })  : baseUrl = baseUrl ?? ApiConfig.baseUrl,
        _client = client ?? http.Client(),
        _ownsClient = client == null;

  final String baseUrl;
  final http.Client _client;
  final bool _ownsClient;
  final Duration timeout;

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

      return serverPlaces;
    } on PlacesApiException {
      rethrow;
    } on TimeoutException {
      throw const PlacesApiException(
        'Sunucuya bağlanırken zaman aşımı oluştu. Backend sunucusunun çalıştığından emin olun.',
      );
    } on Exception {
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

      return decoded
          .map((item) => ArTarget.fromJson(item as Map<String, dynamic>))
          .toList(growable: false);
    } on PlacesApiException {
      rethrow;
    } on TimeoutException {
      throw const PlacesApiException(
        'AR noktaları yüklenirken zaman aşımı oluştu.',
      );
    } on Exception {
      throw PlacesApiException(
        'AR servisine ($baseUrl) bağlanılamadı.',
      );
    }
  }

  void dispose() {
    if (_ownsClient) {
      _client.close();
    }
  }
}
