import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';

import '../config/api_config.dart';

enum ArFocusTargetType {
  customPoint('Özel Harita Noktası'),
  place('Kayıtlı Mekan');

  const ArFocusTargetType(this.label);

  final String label;

  static ArFocusTargetType fromJson(String? raw) {
    if (raw != null && raw.trim().toLowerCase() == 'place') {
      return ArFocusTargetType.place;
    }
    return ArFocusTargetType.customPoint;
  }

  String toJsonValue() =>
      this == ArFocusTargetType.place ? 'place' : 'customPoint';
}

class ArAudioTrack {
  const ArAudioTrack({
    required this.id,
    required this.title,
    this.description,
    required this.audioUrl,
    this.durationSeconds,
    this.fileSizeBytes,
    this.contentType,
    this.createdAtUtc,
    this.assignedPlaceCount = 0,
  });

  factory ArAudioTrack.fromJson(Map<String, dynamic> json) {
    return ArAudioTrack(
      id: (json['id'] as num?)?.toInt() ?? 0,
      title: json['title'] as String? ?? '',
      description: json['description'] as String?,
      audioUrl: json['audioUrl'] as String? ?? '',
      durationSeconds: (json['durationSeconds'] as num?)?.toDouble(),
      fileSizeBytes: (json['fileSizeBytes'] as num?)?.toInt(),
      contentType: json['contentType'] as String?,
      createdAtUtc: json['createdAtUtc'] != null
          ? DateTime.tryParse(json['createdAtUtc'].toString())
          : null,
      assignedPlaceCount: (json['assignedPlaceCount'] as num?)?.toInt() ?? 0,
    );
  }

  final int id;
  final String title;
  final String? description;
  final String audioUrl;
  final double? durationSeconds;
  final int? fileSizeBytes;
  final String? contentType;
  final DateTime? createdAtUtc;
  final int assignedPlaceCount;

  String resolvedAudioUrl({String? customBaseUrl}) =>
      ApiConfig.resolveMediaUrl(audioUrl, customBaseUrl: customBaseUrl);

  String get formattedDuration {
    final seconds = durationSeconds;
    if (seconds == null || seconds <= 0) return '--:--';
    return formatAudioSeconds(seconds);
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        if (description != null) 'description': description,
        'audioUrl': audioUrl,
        if (durationSeconds != null) 'durationSeconds': durationSeconds,
        if (fileSizeBytes != null) 'fileSizeBytes': fileSizeBytes,
        if (contentType != null) 'contentType': contentType,
        if (createdAtUtc != null)
          'createdAtUtc': createdAtUtc!.toUtc().toIso8601String(),
        'assignedPlaceCount': assignedPlaceCount,
      };
}

class ArFocusCue {
  const ArFocusCue({
    this.id = 0,
    required this.startSeconds,
    this.endSeconds,
    required this.title,
    this.instructionText,
    this.targetType = ArFocusTargetType.customPoint,
    this.targetPlaceId,
    this.targetPlaceName,
    this.latitude,
    this.longitude,
    this.heightMeters = 2.0,
    this.accentColorHex,
    this.sortOrder = 0,
  });

  factory ArFocusCue.fromJson(Map<String, dynamic> json) {
    return ArFocusCue(
      id: (json['id'] as num?)?.toInt() ?? 0,
      startSeconds: (json['startSeconds'] as num?)?.toDouble() ?? 0.0,
      endSeconds: (json['endSeconds'] as num?)?.toDouble(),
      title: json['title'] as String? ?? '',
      instructionText: json['instructionText'] as String?,
      targetType: ArFocusTargetType.fromJson(json['targetType'] as String?),
      targetPlaceId: json['targetPlaceId'] as String?,
      targetPlaceName: json['targetPlaceName'] as String?,
      latitude: (json['latitude'] as num?)?.toDouble(),
      longitude: (json['longitude'] as num?)?.toDouble(),
      heightMeters: (json['heightMeters'] as num?)?.toDouble() ?? 2.0,
      accentColorHex: json['accentColorHex'] as String?,
      sortOrder: (json['sortOrder'] as num?)?.toInt() ?? 0,
    );
  }

  final int id;
  final double startSeconds;
  final double? endSeconds;
  final String title;
  final String? instructionText;
  final ArFocusTargetType targetType;
  final String? targetPlaceId;
  final String? targetPlaceName;
  final double? latitude;
  final double? longitude;
  final double heightMeters;
  final String? accentColorHex;
  final int sortOrder;

  LatLng? get coordinates =>
      latitude != null && longitude != null ? LatLng(latitude!, longitude!) : null;

  Color get accentColor => parseCueAccentColor(accentColorHex);

  ArFocusCue copyWith({
    int? id,
    double? startSeconds,
    double? endSeconds,
    bool clearEndSeconds = false,
    String? title,
    String? instructionText,
    bool clearInstructionText = false,
    ArFocusTargetType? targetType,
    String? targetPlaceId,
    bool clearTargetPlaceId = false,
    String? targetPlaceName,
    bool clearTargetPlaceName = false,
    double? latitude,
    double? longitude,
    double? heightMeters,
    String? accentColorHex,
    int? sortOrder,
  }) {
    return ArFocusCue(
      id: id ?? this.id,
      startSeconds: startSeconds ?? this.startSeconds,
      endSeconds: clearEndSeconds ? null : (endSeconds ?? this.endSeconds),
      title: title ?? this.title,
      instructionText: clearInstructionText
          ? null
          : (instructionText ?? this.instructionText),
      targetType: targetType ?? this.targetType,
      targetPlaceId:
          clearTargetPlaceId ? null : (targetPlaceId ?? this.targetPlaceId),
      targetPlaceName: clearTargetPlaceName
          ? null
          : (targetPlaceName ?? this.targetPlaceName),
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      heightMeters: heightMeters ?? this.heightMeters,
      accentColorHex: accentColorHex ?? this.accentColorHex,
      sortOrder: sortOrder ?? this.sortOrder,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'startSeconds': startSeconds,
        if (endSeconds != null) 'endSeconds': endSeconds,
        'title': title,
        if (instructionText != null) 'instructionText': instructionText,
        'targetType': targetType.toJsonValue(),
        if (targetPlaceId != null) 'targetPlaceId': targetPlaceId,
        if (targetPlaceName != null) 'targetPlaceName': targetPlaceName,
        if (latitude != null) 'latitude': latitude,
        if (longitude != null) 'longitude': longitude,
        'heightMeters': heightMeters,
        if (accentColorHex != null) 'accentColorHex': accentColorHex,
        'sortOrder': sortOrder,
      };

  Map<String, dynamic> toSaveInputJson() => {
        'startSeconds': startSeconds,
        'endSeconds': endSeconds,
        'title': title.trim(),
        'instructionText': instructionText?.trim().isEmpty == true
            ? null
            : instructionText?.trim(),
        'targetType': targetType.toJsonValue(),
        'targetPlaceId': targetType == ArFocusTargetType.place
            ? targetPlaceId
            : null,
        'latitude': latitude,
        'longitude': longitude,
        'heightMeters': heightMeters,
        'accentColorHex': accentColorHex,
      };
}

class AdminArPlaceGuide {
  const AdminArPlaceGuide({
    required this.placeId,
    required this.placeName,
    required this.placeLatitude,
    required this.placeLongitude,
    required this.arEnabled,
    required this.arTriggerRadiusMeters,
    required this.arHeightMeters,
    this.arShortGuide,
    this.arAudioTrackId,
    required this.arAudioAutoPlay,
    this.arAudioTrack,
    required this.focusCues,
  });

  factory AdminArPlaceGuide.fromJson(Map<String, dynamic> json) {
    final cuesJson = json['focusCues'] as List<dynamic>? ?? const [];
    final trackJson = json['arAudioTrack'] as Map<String, dynamic>?;
    return AdminArPlaceGuide(
      placeId: json['placeId'] as String? ?? '',
      placeName: json['placeName'] as String? ?? '',
      placeLatitude: (json['placeLatitude'] as num?)?.toDouble() ?? 40.1494,
      placeLongitude: (json['placeLongitude'] as num?)?.toDouble() ?? 26.4036,
      arEnabled: json['arEnabled'] as bool? ?? true,
      arTriggerRadiusMeters:
          (json['arTriggerRadiusMeters'] as num?)?.toInt() ?? 150,
      arHeightMeters: (json['arHeightMeters'] as num?)?.toDouble() ?? 2.0,
      arShortGuide: json['arShortGuide'] as String?,
      arAudioTrackId: (json['arAudioTrackId'] as num?)?.toInt(),
      arAudioAutoPlay: json['arAudioAutoPlay'] as bool? ?? true,
      arAudioTrack:
          trackJson == null ? null : ArAudioTrack.fromJson(trackJson),
      focusCues: cuesJson
          .map((e) => ArFocusCue.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }

  final String placeId;
  final String placeName;
  final double placeLatitude;
  final double placeLongitude;
  final bool arEnabled;
  final int arTriggerRadiusMeters;
  final double arHeightMeters;
  final String? arShortGuide;
  final int? arAudioTrackId;
  final bool arAudioAutoPlay;
  final ArAudioTrack? arAudioTrack;
  final List<ArFocusCue> focusCues;
}

/// Verilen ses oynatma saniyesinde aktif olan odak noktasını deterministik olarak bulur.
///
/// Kurallar:
/// - `cues` `startSeconds` değerine göre artan sırada değerlendirilir.
/// - `startSeconds <= positionSeconds` koşulunu sağlayan en son cue adaydır.
/// - Eğer adayın `endSeconds` değeri tanımlıysa ve `positionSeconds >= endSeconds` ise
///   aktif odak biter (`null` döner ve AR ana mekana döner).
ArFocusCue? resolveActiveFocusCue(
  List<ArFocusCue> cues,
  double positionSeconds,
) {
  if (cues.isEmpty || positionSeconds < 0) return null;

  final sorted = List<ArFocusCue>.from(cues)
    ..sort((a, b) {
      final cmp = a.startSeconds.compareTo(b.startSeconds);
      return cmp != 0 ? cmp : a.sortOrder.compareTo(b.sortOrder);
    });

  ArFocusCue? candidate;
  for (final cue in sorted) {
    if (cue.startSeconds <= positionSeconds + 0.05) {
      candidate = cue;
    } else {
      break;
    }
  }

  if (candidate == null) return null;
  if (candidate.endSeconds != null && positionSeconds >= candidate.endSeconds!) {
    return null;
  }
  return candidate;
}

String formatAudioSeconds(double seconds) {
  if (seconds.isNaN || seconds.isInfinite || seconds < 0) return '00:00';
  final totalSeconds = seconds.floor();
  final mins = totalSeconds ~/ 60;
  final secs = totalSeconds % 60;
  return '${mins.toString().padLeft(2, '0')}:${secs.toString().padLeft(2, '0')}';
}

const List<String> arFocusCuePresetColors = [
  '#F59E0B', // Kehribar
  '#38BDF8', // Gökyüzü
  '#10B981', // Zümrüt
  '#EC4899', // Pembe
  '#A855F7', // Mor
  '#EF4444', // Mercan
];

Color parseCueAccentColor(String? hex) {
  if (hex == null || hex.trim().isEmpty) {
    return const Color(0xFFF59E0B);
  }
  final cleaned = hex.trim().replaceFirst('#', '');
  if (cleaned.length == 6) {
    final value = int.tryParse('FF$cleaned', radix: 16);
    if (value != null) return Color(value);
  } else if (cleaned.length == 8) {
    final value = int.tryParse(cleaned, radix: 16);
    if (value != null) return Color(value);
  }
  return const Color(0xFFF59E0B);
}
