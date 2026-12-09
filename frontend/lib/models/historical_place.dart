import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';

import '../config/api_config.dart';
import '../theme/app_theme.dart';
import 'ar_audio_guide.dart';

enum PlaceCategory {
  mosque('Camiler', AppColors.oceanTeal),
  churchSynagogue('Kilise & Sinagog', AppColors.heritageViolet),
  stateBuilding('Devlet Yapıları', AppColors.deepBlue),
  civilStructure('Sivil Yapılar', AppColors.coastalTeal),
  castle('Kale & Savunma', AppColors.navy),
  bazaar('Çarşı & Ticaret', AppColors.indigo),
  cemetery('Mezarlık & Türbeler', AppColors.stoneSlate),
  monument('Anıt & Meydan', AppColors.primaryBlue);

  const PlaceCategory(this.label, this.color);

  final String label;
  final Color color;

  static PlaceCategory fromJson(String value) {
    final normalized = value.trim().toLowerCase();
    for (final category in PlaceCategory.values) {
      if (category.name.toLowerCase() == normalized) {
        return category;
      }
    }
    return switch (normalized) {
      'cami' || 'camii' || 'camiler' => PlaceCategory.mosque,
      'church' ||
      'synagogue' ||
      'kilise' ||
      'kiliseler' ||
      'sinagog' =>
        PlaceCategory.churchSynagogue,
      'state' ||
      'government' ||
      'publicbuilding' ||
      'devlet' =>
        PlaceCategory.stateBuilding,
      'civil' || 'mansion' || 'konak' || 'sivil' => PlaceCategory.civilStructure,
      'fortress' || 'kale' => PlaceCategory.castle,
      'market' || 'trade' || 'carsi' => PlaceCategory.bazaar,
      'tomb' || 'turbe' || 'shrine' || 'mezarlik' => PlaceCategory.cemetery,
      'clocktower' || 'square' || 'anit' || 'meydan' => PlaceCategory.monument,
      _ => PlaceCategory.monument,
    };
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

enum PhotoPeriod {
  old('Eski', 'Tarihî Arşiv'),
  current('Yeni', 'Günümüz');

  const PhotoPeriod(this.label, this.detailLabel);

  final String label;
  final String detailLabel;
}

enum PhotoPeriodFilter {
  video('Video'),
  all('Tümü'),
  old('Eski'),
  current('Yeni');

  const PhotoPeriodFilter(this.label);

  final String label;
}

class PlaceVideo {
  const PlaceVideo({
    required this.id,
    required this.title,
    required this.videoUrl,
    required this.caption,
    this.durationSeconds,
    this.fileSizeBytes,
    this.contentType,
    this.sortOrder = 1,
  });

  factory PlaceVideo.fromJson(Map<String, dynamic> json) {
    return PlaceVideo(
      id: (json['id'] as num?)?.toInt() ?? 0,
      title: json['title'] as String? ?? '',
      videoUrl: json['videoUrl'] as String? ?? '',
      caption: json['caption'] as String? ?? '',
      durationSeconds: (json['durationSeconds'] as num?)?.toDouble(),
      fileSizeBytes: (json['fileSizeBytes'] as num?)?.toInt(),
      contentType: json['contentType'] as String?,
      sortOrder: (json['sortOrder'] as num?)?.toInt() ?? 1,
    );
  }

  final int id;
  final String title;
  final String videoUrl;
  final String caption;
  final double? durationSeconds;
  final int? fileSizeBytes;
  final String? contentType;
  final int sortOrder;

  String get resolvedUrl => ApiConfig.resolveMediaUrl(videoUrl);

  bool get isDirectPlayable {
    final trimmed = videoUrl.trim().toLowerCase();
    if (trimmed.isEmpty) return false;
    if (trimmed.startsWith('/uploads/')) return true;
    final ct = contentType?.trim().toLowerCase() ?? '';
    if (ct.startsWith('video/')) return true;
    final uri = Uri.tryParse(trimmed);
    final path = uri?.path ?? trimmed;
    return path.endsWith('.mp4') ||
        path.endsWith('.webm') ||
        path.endsWith('.mov') ||
        path.endsWith('.m4v') ||
        path.endsWith('.m3u8');
  }

  String? get formattedDuration {
    final secs = durationSeconds;
    if (secs == null || !secs.isFinite || secs <= 0) return null;
    final totalSeconds = secs.round();
    final hours = totalSeconds ~/ 3600;
    final minutes = (totalSeconds % 3600) ~/ 60;
    final seconds = totalSeconds % 60;
    if (hours > 0) {
      return '$hours:${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
    }
    return '$minutes:${seconds.toString().padLeft(2, '0')}';
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'videoUrl': videoUrl,
        'caption': caption,
        if (durationSeconds != null) 'durationSeconds': durationSeconds,
        if (fileSizeBytes != null) 'fileSizeBytes': fileSizeBytes,
        if (contentType != null) 'contentType': contentType,
        'sortOrder': sortOrder,
      };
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

  static final RegExp _leadingOldTag = RegExp(
    r'^\s*(?:\[(?:eski|arşiv|arsiv)\]|\((?:eski|arşiv|arsiv)\)|eski\s*:)\s*',
    caseSensitive: false,
  );
  static final RegExp _leadingCurrentTag = RegExp(
    r'^\s*(?:\[(?:yeni|günümüz|gunumuz|güncel|guncel)\]|\((?:yeni|günümüz|gunumuz|güncel|guncel)\)|(?:yeni|günümüz|gunumuz)\s*:)\s*',
    caseSensitive: false,
  );
  static final RegExp _modernHintPattern = RegExp(
    r"(?:^|[^a-zçğıöşü0-9])(?:yeni|günümüz|gunumuz|bugün|bugun|bugünü|bugunu|güncel|guncel|(?:201[5-9]|202[0-9])(?:'?(?:lar|ler|li|lı|lu|lü))?)(?:$|[^a-zçğıöşü0-9])",
    caseSensitive: false,
  );
  static final RegExp _historicalHintPattern = RegExp(
    r"(?:^|[^a-zçğıöşü0-9])(?:eski|arşiv|arsiv|osmanlı|osmanli|işgal|isgal|savaş|savas|gravür|gravur|dünü|dunu|1[5-9]\d\d(?:'?(?:lar|ler|li|lı|lu|lü))?)(?:$|[^a-zçğıöşü0-9])",
    caseSensitive: false,
  );

  static String _normalizeTurkishLower(String input) {
    return input.replaceAll('İ', 'i').replaceAll('I', 'ı').toLowerCase();
  }

  /// Uygulama içine gömülü tarihî arşiv görselleri (Eski).
  static const Set<String> _bundledOldAssets = {
    'assets/images/saat_kulesi/1.jpg',
    'assets/images/saat_kulesi/2.jpg',
    'assets/images/yali_camii/1.jpg',
    'assets/images/yali_camii/2.jpg',
    'assets/images/aynali_carsi/1.jpg',
    'assets/images/aynali_carsi/2.jpg',
    'assets/images/cimenlik_kalesi/1.jpg',
  };

  /// Uygulama içine gömülü günümüz görselleri (Yeni).
  static const Set<String> _bundledCurrentAssets = {
    'assets/images/cimenlik_kalesi/2.jpg',
    'assets/images/truva_ati/1.jpg',
    'assets/images/truva_ati/2.jpg',
  };

  /// Açıklama başındaki `[Eski]` / `[Yeni]` etiketlerini görsel metinden temizler.
  static String stripPeriodTag(String caption) {
    return caption
        .replaceFirst(_leadingOldTag, '')
        .replaceFirst(_leadingCurrentTag, '')
        .trim();
  }

  /// Admin veya kullanıcı girişinde açıklamaya dönem etiketi ekler.
  static String applyPeriodTag(String caption, PhotoPeriod period) {
    final clean = stripPeriodTag(caption);
    final tag = period == PhotoPeriod.old ? '[Eski]' : '[Yeni]';
    return clean.isEmpty ? tag : '$tag $clean';
  }

  /// Görselin yol ve açıklamasına göre Eski (Tarihî Arşiv) / Yeni (Günümüz) dönemini belirler.
  static PhotoPeriod resolvePeriod({
    required String assetPath,
    required String caption,
  }) {
    final trimmedCaption = caption.trim();
    final lowerCaption = _normalizeTurkishLower(trimmedCaption);
    if (_leadingOldTag.hasMatch(lowerCaption)) return PhotoPeriod.old;
    if (_leadingCurrentTag.hasMatch(lowerCaption)) return PhotoPeriod.current;

    final normalizedPath = _normalizeTurkishLower(assetPath.trim());
    if (_bundledCurrentAssets.contains(normalizedPath)) {
      return PhotoPeriod.current;
    }
    if (_bundledOldAssets.contains(normalizedPath)) {
      return PhotoPeriod.old;
    }

    final safePathForHints = normalizedPath.startsWith('data:image/')
        ? ''
        : normalizedPath;
    final haystack = '$lowerCaption $safePathForHints';

    final hasModern = _modernHintPattern.hasMatch(haystack);
    final hasHistorical = _historicalHintPattern.hasMatch(haystack);
    if (hasModern && !hasHistorical) return PhotoPeriod.current;
    if (hasHistorical && !hasModern) return PhotoPeriod.old;

    // Sunucudan yüklenen (/uploads/...) veya harici URL görselleri aksi
    // belirtilmedikçe günümüz fotoğrafı kabul edilir.
    if (normalizedPath.startsWith('http://') ||
        normalizedPath.startsWith('https://') ||
        normalizedPath.startsWith('/uploads/') ||
        normalizedPath.startsWith('data:image/')) {
      return PhotoPeriod.current;
    }

    return PhotoPeriod.old;
  }

  final String assetPath;
  final String caption;

  PhotoPeriod get period => resolvePeriod(
        assetPath: assetPath,
        caption: caption,
      );

  String get displayCaption => stripPeriodTag(caption);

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
    this.videos = const [],
    this.isLocalCustom = false,
    this.arEnabled = true,
    this.arTriggerRadiusMeters = 150,
    this.arHeightMeters = 2.0,
    this.arShortGuide,
    this.arAudioTrack,
    this.arAudioAutoPlay = true,
    this.arFocusCues = const [],
  });

  factory HistoricalPlace.fromJson(
    Map<String, dynamic> json, {
    bool? isLocalCustom,
  }) {
    final photosJson = json['photos'] as List<dynamic>? ?? const [];
    final videosJson = json['videos'] as List<dynamic>? ?? const [];
    final sourcesJson = json['sources'] as List<dynamic>? ?? const [];
    final arTrackJson = json['arAudioTrack'] as Map<String, dynamic>?;
    final arCuesJson = json['arFocusCues'] as List<dynamic>? ?? const [];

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
      videos: videosJson
          .map((item) => PlaceVideo.fromJson(item as Map<String, dynamic>))
          .toList(),
      summary: json['summary'] as String? ?? '',
      history: json['history'] as String? ?? '',
      culturalNote: json['culturalNote'] as String? ?? '',
      address: json['address'] as String? ?? '',
      sources: sourcesJson.map((item) => item.toString()).toList(),
      isLocalCustom:
          isLocalCustom ?? (json['isLocalCustom'] as bool? ?? false),
      arEnabled: json['arEnabled'] as bool? ?? true,
      arTriggerRadiusMeters:
          (json['arTriggerRadiusMeters'] as num?)?.toInt() ?? 150,
      arHeightMeters: (json['arHeightMeters'] as num?)?.toDouble() ?? 2.0,
      arShortGuide: json['arShortGuide'] as String?,
      arAudioTrack:
          arTrackJson == null ? null : ArAudioTrack.fromJson(arTrackJson),
      arAudioAutoPlay: json['arAudioAutoPlay'] as bool? ?? true,
      arFocusCues: arCuesJson
          .map((item) => ArFocusCue.fromJson(item as Map<String, dynamic>))
          .toList(),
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
  final List<PlaceVideo> videos;
  final String summary;
  final String history;
  final String culturalNote;
  final String address;
  final List<String> sources;

  /// Kullanıcı tarafından haritada "Konum Ekle" ile yerel olarak eklenen durak.
  final bool isLocalCustom;

  /// AR kamera tanıtımının bu konum için etkin olup olmadığı.
  final bool arEnabled;

  /// Kullanıcının "AR Kamerayı Aç" bildirimi alacağı yaklaşma mesafesi (metre).
  final int arTriggerRadiusMeters;

  /// Konumun yerden hedef yüksekliği (metre). Dikey AR açısı hesabında kullanılır.
  final double arHeightMeters;

  /// AR kamerası üzerinde gösterilecek kısa rehber metni (boşsa summary kullanılır).
  final String? arShortGuide;

  /// Hedefe yaklaşınca otomatik başlatılabilecek AR ses rehberi.
  final ArAudioTrack? arAudioTrack;

  /// Tetikleme yarıçapına girildiğinde ses kaydının otomatik başlayıp başlamayacağı.
  final bool arAudioAutoPlay;

  /// Ses kaydının belirli saniyelerinde AR odağını kaydıran zaman çizelgesi noktaları.
  final List<ArFocusCue> arFocusCues;

  String get effectiveArGuide {
    final trimmed = arShortGuide?.trim() ?? '';
    return trimmed.isNotEmpty ? trimmed : summary;
  }

  /// "Zaman Penceresi" katmanı için tarihî arşiv fotoğrafı (yoksa ilk fotoğraf).
  PlacePhoto? get historicalOverlayPhoto {
    final gallery = timeWindowPhotos;
    return gallery.isNotEmpty ? gallery.first : null;
  }

  /// "Zaman Penceresi" galerisi için tarihî arşiv fotoğrafları listesi.
  /// Eski (arşiv) fotoğrafı yoksa mevcut tüm fotoğrafları döndürür.
  List<PlacePhoto> get timeWindowPhotos {
    final oldPhotos =
        photos.where((photo) => photo.period == PhotoPeriod.old).toList();
    if (oldPhotos.isNotEmpty) {
      return oldPhotos;
    }
    return List<PlacePhoto>.unmodifiable(photos);
  }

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
        if (videos.isNotEmpty)
          'videos': videos.map((v) => v.toJson()).toList(),
        'summary': summary,
        'history': history,
        'culturalNote': culturalNote,
        'address': address,
        'sources': sources,
        'isLocalCustom': isLocalCustom,
        'arEnabled': arEnabled,
        'arTriggerRadiusMeters': arTriggerRadiusMeters,
        'arHeightMeters': arHeightMeters,
        if (arShortGuide != null) 'arShortGuide': arShortGuide,
        if (arAudioTrack != null) 'arAudioTrack': arAudioTrack!.toJson(),
        'arAudioAutoPlay': arAudioAutoPlay,
        if (arFocusCues.isNotEmpty)
          'arFocusCues': arFocusCues.map((c) => c.toJson()).toList(),
      };
}
