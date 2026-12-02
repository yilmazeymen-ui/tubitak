import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';

import '../theme/app_theme.dart';

enum PlaceCategory {
  monument('Anıt & Simge', AppColors.troyCrimson),
  clockTower('Saat Kulesi', AppColors.antiqueGold),
  mosque('Camii', AppColors.oliveGreen),
  bazaar('Çarşı & Kültür', AppColors.bronze),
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
  trojanHorse,
  clockTower,
  mosque,
  bazaar,
  castle;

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

  final String assetPath;
  final String caption;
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
  });

  factory HistoricalPlace.fromJson(Map<String, dynamic> json) {
    final photosJson = json['photos'] as List<dynamic>? ?? const [];
    final sourcesJson = json['sources'] as List<dynamic>? ?? const [];

    return HistoricalPlace(
      id: json['id'] as String,
      stopNumber: (json['stopNumber'] as num).toInt(),
      name: json['name'] as String,
      subtitle: json['subtitle'] as String,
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
}
