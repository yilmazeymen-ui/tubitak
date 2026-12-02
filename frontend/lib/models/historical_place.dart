import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';

import '../config/api_config.dart';
import '../theme/app_theme.dart';

enum PlaceCategory {
  monument('Anıt & Simge', AppColors.primaryBlue),
  clockTower('Saat Kulesi', AppColors.deepBlue),
  mosque('Camii', AppColors.oceanTeal),
  bazaar('Çarşı & Kültür', AppColors.indigo),
  castle('Kale & Müze', AppColors.navy);

  const PlaceCategory(this.label, this.color);

  final String label;
  final Color color;

  static PlaceCategory fromJson(String value) {
    return PlaceCategory.values.firstWhere(
      (e) => e.name.toLowerCase() == value.toLowerCase(),
      orElse: () => PlaceCategory.monument,
    );
  }
}

enum HistoricalEra {
  antiquity('Antik Çağ Mirası'),
  ottoman('Osmanlı Dönemi'),
  republic('Cumhuriyet & Savaş Tarihi');

  const HistoricalEra(this.label);

  final String label;

  static HistoricalEra fromJson(String value) {
    return HistoricalEra.values.firstWhere(
      (e) => e.name.toLowerCase() == value.toLowerCase(),
      orElse: () => HistoricalEra.ottoman,
    );
  }
}

enum PlaceSymbolType {
  trojanHorse('Truva Atı'),
  clockTower('Saat Kulesi'),
  mosque('Camii'),
  bazaar('Çarşı'),
  castle('Kale');

  const PlaceSymbolType(this.label);

  final String label;

  static PlaceSymbolType fromJson(String value) {
    return PlaceSymbolType.values.firstWhere(
      (e) => e.name.toLowerCase() == value.toLowerCase(),
      orElse: () => PlaceSymbolType.trojanHorse,
    );
  }
}

class PlacePhoto {
  const PlacePhoto({
    required this.assetPath,
    required this.caption,
  });

  factory PlacePhoto.fromJson(Map<String, dynamic> json) {
    return PlacePhoto(
      assetPath: json['assetPath'] as String? ?? '',
      caption: json['caption'] as String? ?? '',
    );
  }

  factory PlacePhoto.fromBytes({
    required Uint8List bytes,
    required String caption,
    String mimeType = 'image/jpeg',
  }) {
    final encoded = base64Encode(bytes);
    return PlacePhoto(
      assetPath: 'data:$mimeType;base64,$encoded',
      caption: caption,
    );
  }

  final String assetPath;
  final String caption;

  bool get isDataUri => assetPath.startsWith('data:image/');

  bool get isNetworkImage =>
      assetPath.startsWith('http://') ||
      assetPath.startsWith('https://') ||
      assetPath.startsWith('/uploads/');

  String get resolvedUrl => ApiConfig.resolveMediaUrl(assetPath);

  Uint8List? decodeDataUri() {
    if (!isDataUri) return null;
    final commaIdx = assetPath.indexOf(',');
    if (commaIdx == -1 || commaIdx + 1 >= assetPath.length) return null;
    try {
      return base64Decode(assetPath.substring(commaIdx + 1));
    } catch (_) {
      return null;
    }
  }

  Map<String, dynamic> toJson() => {
        'assetPath': assetPath,
        'caption': caption,
      };
}

class HistoricalPlace {
  const HistoricalPlace({
    required this.id,
    required this.stopNumber,
    required this.name,
    required this.subtitle,
    required this.category,
    required this.era,
    required this.yearLabel,
    required this.coordinates,
    required this.symbolType,
    required this.imageFolder,
    required this.photos,
    required this.summary,
    required this.history,
    required this.culturalNote,
    required this.address,
    required this.sources,
    this.isLocalCustom = false,
  });

  factory HistoricalPlace.fromJson(
    Map<String, dynamic> json, {
    bool? isLocalCustom,
  }) {
    final photosJson = json['photos'] as List<dynamic>? ?? const [];
    final sourcesJson = json['sources'] as List<dynamic>? ?? const [];

    return HistoricalPlace(
      id: json['id'] as String,
      stopNumber: (json['stopNumber'] as num).toInt(),
      name: json['name'] as String,
      subtitle: json['subtitle'] as String? ?? '',
      category: PlaceCategory.fromJson(json['category'] as String? ?? ''),
      era: HistoricalEra.fromJson(json['era'] as String? ?? ''),
      yearLabel: json['yearLabel'] as String? ?? '',
      coordinates: LatLng(
        (json['latitude'] as num).toDouble(),
        (json['longitude'] as num).toDouble(),
      ),
      symbolType: PlaceSymbolType.fromJson(json['symbolType'] as String? ?? ''),
      imageFolder: json['imageFolder'] as String? ?? '',
      photos: photosJson
          .map((item) => PlacePhoto.fromJson(item as Map<String, dynamic>))
          .toList(),
      summary: json['summary'] as String? ?? '',
      history: json['history'] as String? ?? '',
      culturalNote: json['culturalNote'] as String? ?? '',
      address: json['address'] as String? ?? '',
      sources: sourcesJson.map((item) => item.toString()).toList(),
      isLocalCustom:
          isLocalCustom ?? (json['isLocalCustom'] as bool? ?? false),
    );
  }

  final String id;
  final int stopNumber;
  final String name;
  final String subtitle;
  final PlaceCategory category;
  final HistoricalEra era;
  final String yearLabel;
  final LatLng coordinates;
  final PlaceSymbolType symbolType;
  final String imageFolder;
  final List<PlacePhoto> photos;
  final String summary;
  final String history;
  final String culturalNote;
  final String address;
  final List<String> sources;

  /// Kullanıcı tarafından haritada "Konum Ekle" ile yerel olarak eklenen durak.
  final bool isLocalCustom;

  Map<String, dynamic> toJson() => {
        'id': id,
        'stopNumber': stopNumber,
        'name': name,
        'subtitle': subtitle,
        'category': category.name,
        'era': era.name,
        'yearLabel': yearLabel,
        'latitude': coordinates.latitude,
        'longitude': coordinates.longitude,
        'symbolType': symbolType.name,
        'imageFolder': imageFolder,
        'photos': photos.map((p) => p.toJson()).toList(),
        'summary': summary,
        'history': history,
        'culturalNote': culturalNote,
        'address': address,
        'sources': sources,
        'isLocalCustom': isLocalCustom,
      };
}
