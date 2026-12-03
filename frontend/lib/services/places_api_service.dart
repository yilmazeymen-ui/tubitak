import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../config/api_config.dart';
import '../data/curated_place_supplements.dart';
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

      return decoded
          .map(
            (item) => CuratedPlaceSupplements.apply(
              HistoricalPlace.fromJson(item as Map<String, dynamic>),
            ),
          )
          .toList();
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

  void dispose() {
    if (_ownsClient) {
      _client.close();
    }
  }
}
