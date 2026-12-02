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
}

enum HistoricalEra {
  antiquity('Antik Çağ Mirası'),
  ottoman('Osmanlı Dönemi'),
  republic('Cumhuriyet & Savaş Tarihi');

  const HistoricalEra(this.label);

  final String label;
}

enum PlaceSymbolType {
  trojanHorse,
  clockTower,
  mosque,
  bazaar,
  castle,
}

class PlacePhoto {
  const PlacePhoto({
    required this.assetPath,
    required this.caption,
  });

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
