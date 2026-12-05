import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/historical_place.dart';

/// Cihazda önbelleklenen son tarihî durak listesi ve güncellenme zamanı.
class CachedPlacesSnapshot {
  const CachedPlacesSnapshot({
    required this.places,
    required this.cachedAtUtc,
  });

  final List<HistoricalPlace> places;
  final DateTime cachedAtUtc;
}

/// Sunucudan alınan son tarihî durak ve AR verilerini cihazda saklayarak
/// internet bağlantısı kesildiğinde (kale içi, sahil, Gelibolu vb.) uygulamanın
/// kesintisiz açılmasını sağlayan çevrimdışı önbellek katmanı.
class PlacesCacheStorage {
  const PlacesCacheStorage({
    this.storageKey = defaultStorageKey,
  });

  static const String defaultStorageKey = 'adim_adim_canakkale_places_cache_v1';

  final String storageKey;

  Future<CachedPlacesSnapshot?> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(storageKey);
      if (raw == null || raw.isEmpty) return null;

      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return null;

      final rawPlaces = decoded['places'];
      if (rawPlaces is! List<dynamic>) return null;

      final places = rawPlaces
          .whereType<Map<String, dynamic>>()
          .map(
            (item) => HistoricalPlace.fromJson(item, isLocalCustom: false),
          )
          .toList()
        ..sort((a, b) => a.stopNumber.compareTo(b.stopNumber));

      if (places.isEmpty) return null;

      final cachedAt =
          DateTime.tryParse(decoded['cachedAtUtc'] as String? ?? '')?.toUtc() ??
              DateTime.now().toUtc();

      return CachedPlacesSnapshot(
        places: List<HistoricalPlace>.unmodifiable(places),
        cachedAtUtc: cachedAt,
      );
    } catch (_) {
      return null;
    }
  }

  Future<void> save(
    List<HistoricalPlace> places, {
    DateTime? nowUtc,
  }) async {
    if (places.isEmpty) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final payload = jsonEncode({
        'cachedAtUtc': (nowUtc ?? DateTime.now().toUtc()).toIso8601String(),
        'places': places.map((p) => p.toJson()).toList(growable: false),
      });
      await prefs.setString(storageKey, payload);
    } catch (_) {
      // Depolama kotası veya erişim hatasında ana akış etkilenmez.
    }
  }

  Future<void> clear() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(storageKey);
    } catch (_) {
      // Sessiz geç.
    }
  }
}
