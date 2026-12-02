import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/historical_place.dart';

/// Haritadan "Konum Ekle" ile eklenen özel durakları tarayıcı/cihaz belleğinde saklar.
class LocalPlacesStorage {
  const LocalPlacesStorage();

  static const String _storageKey = 'adim_adim_canakkale_custom_places_v1';

  Future<List<HistoricalPlace>> loadCustomPlaces() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_storageKey);
      if (raw == null || raw.isEmpty) return const [];

      final decoded = jsonDecode(raw);
      if (decoded is! List<dynamic>) return const [];

      return decoded
          .whereType<Map<String, dynamic>>()
          .map((item) => HistoricalPlace.fromJson(item, isLocalCustom: true))
          .toList();
    } catch (_) {
      return const [];
    }
  }

  Future<void> saveCustomPlaces(List<HistoricalPlace> places) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final encoded = jsonEncode(places.map((p) => p.toJson()).toList());
      await prefs.setString(_storageKey, encoded);
    } catch (_) {
      // Depolama kota/erişim hatasında uygulama çalışmaya devam eder.
    }
  }
}
