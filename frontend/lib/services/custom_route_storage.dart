import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// Kullanıcının "Nereleri Görmek İstiyorsun?" bölümünde oluşturduğu kişisel
/// rota durak sırasını yerel depolamada saklar.
class CustomRouteStorage {
  const CustomRouteStorage({
    this.storageKey = defaultStorageKey,
  });

  static const String defaultStorageKey = 'adim_adim_canakkale_custom_route_v1';

  final String storageKey;

  Future<List<String>> loadRoutePlaceIds() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(storageKey);
      if (raw == null || raw.isEmpty) return const [];
      final decoded = jsonDecode(raw);
      if (decoded is! List<dynamic>) return const [];
      return decoded
          .whereType<String>()
          .where((id) => id.trim().isNotEmpty)
          .toList(growable: false);
    } catch (_) {
      return const [];
    }
  }

  Future<void> saveRoutePlaceIds(List<String> placeIds) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (placeIds.isEmpty) {
        await prefs.remove(storageKey);
      } else {
        await prefs.setString(storageKey, jsonEncode(placeIds));
      }
    } catch (_) {
      // Depolama erişim hatasında akış kesilmez.
    }
  }
}
