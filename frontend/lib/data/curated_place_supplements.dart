import '../models/historical_place.dart';

class _PlaceSupplement {
  const _PlaceSupplement({
    this.photos = const [],
    this.sources = const [],
    this.categoryOverride,
  });

  final List<PlacePhoto> photos;
  final List<String> sources;

  /// Sunucuda henüz genel `monument` kategorisinde kayıtlı durakları yeni
  /// kategori yapısına eşler. Sunucudan farklı bir kategori atanırsa sunucu
  /// değeri korunur.
  final PlaceCategory? categoryOverride;
}

/// Sunucu veritabanında henüz eklenmemiş olan doğrulanmış yerel Eski/Yeni
/// görselleri, kaynak bağlantılarını ve kategori eşlemelerini mevcut duraklara uygular.
///
/// Aynı görsel yolu veya kaynak sunucudan zaten geliyorsa tekrar eklenmez.
class CuratedPlaceSupplements {
  const CuratedPlaceSupplements._();

  static const Map<String, _PlaceSupplement> _byPlaceId = {
    'saat_kulesi': _PlaceSupplement(
      photos: [
        PlacePhoto(
          assetPath: 'assets/images/saat_kulesi/yeni_1.jpg',
          caption: '[Yeni] Çanakkale Saat Kulesi günümüz görünümü',
        ),
      ],
      sources: [
        'Görsel Kaynağı: https://selgideranilarkalir.com/tag/canakkale-fatih-camii/',
      ],
    ),
    'fatih_camii': _PlaceSupplement(
      photos: [
        PlacePhoto(
          assetPath: 'assets/images/fatih_camii/yeni_1.jpg',
          caption: '[Yeni] Çanakkale Fatih Camii ve Haziresi günümüz görünümü',
        ),
        PlacePhoto(
          assetPath: 'assets/images/fatih_camii/eski_1.jpg',
          caption:
              '[Eski] Savaş yıllarında Büyük Cami Sokak ve Fatih Camii Haziresi',
        ),
        PlacePhoto(
          assetPath: 'assets/images/fatih_camii/eski_2.jpg',
          caption: '[Eski] 1930-40\'larda Fatih Camii minaresinden görünüm',
        ),
      ],
      sources: [
        'Görsel Kaynağı: https://www.canakkaleharbi.com/2020/04/30/canakkale-fatih-cami-ve-haziresi/',
      ],
    ),
    'ermeni_kilisesi': _PlaceSupplement(
      categoryOverride: PlaceCategory.churchSynagogue,
    ),
    'mekor_hayim_sinagogu': _PlaceSupplement(
      categoryOverride: PlaceCategory.churchSynagogue,
    ),
    'madam_hettie_konagi': _PlaceSupplement(
      categoryOverride: PlaceCategory.civilStructure,
    ),
    'yesilbas_dede_turbesi': _PlaceSupplement(
      categoryOverride: PlaceCategory.cemetery,
    ),
  };

  static HistoricalPlace apply(HistoricalPlace place) {
    final supplement = _byPlaceId[place.id];
    if (supplement == null) return place;

    final effectiveCategory =
        supplement.categoryOverride != null &&
                place.category == PlaceCategory.monument
            ? supplement.categoryOverride!
            : place.category;

    final existingPaths =
        place.photos.map((p) => p.assetPath.trim().toLowerCase()).toSet();
    final mergedPhotos = List<PlacePhoto>.from(place.photos);
    for (final extra in supplement.photos) {
      if (!existingPaths.contains(extra.assetPath.trim().toLowerCase())) {
        mergedPhotos.add(extra);
      }
    }

    final existingSources =
        place.sources.map((s) => s.trim().toLowerCase()).toSet();
    final mergedSources = List<String>.from(place.sources);
    for (final source in supplement.sources) {
      if (!existingSources.contains(source.trim().toLowerCase())) {
        mergedSources.add(source);
      }
    }

    if (effectiveCategory == place.category &&
        mergedPhotos.length == place.photos.length &&
        mergedSources.length == place.sources.length) {
      return place;
    }

    return HistoricalPlace(
      id: place.id,
      stopNumber: place.stopNumber,
      name: place.name,
      subtitle: place.subtitle,
      category: effectiveCategory,
      era: place.era,
      yearLabel: place.yearLabel,
      coordinates: place.coordinates,
      symbolType: place.symbolType,
      imageFolder: place.imageFolder,
      photos: mergedPhotos,
      summary: place.summary,
      history: place.history,
      culturalNote: place.culturalNote,
      address: place.address,
      sources: mergedSources,
      isLocalCustom: place.isLocalCustom,
    );
  }
}
