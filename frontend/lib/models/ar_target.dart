import 'package:latlong2/latlong.dart';

import '../utils/ar_math.dart';
import 'ar_audio_guide.dart';
import 'historical_place.dart';

/// Canlı AR ekranında veya yakınlaşma bildiriminde takip edilen tarihî hedef.
class ArTarget {
  const ArTarget({
    required this.place,
    required this.distanceMeters,
    required this.bearingDegrees,
    required this.isWithinTriggerRadius,
    this.focusCue,
    this.overrideHeightMeters,
    this.overrideDisplayName,
    this.overrideGuideText,
  });

  factory ArTarget.fromJson(Map<String, dynamic> json) {
    final place = HistoricalPlace.fromJson(
      json['place'] as Map<String, dynamic>,
    );
    final distanceMeters = (json['distanceMeters'] as num).toDouble();
    final bearingDegrees = (json['bearingDegrees'] as num).toDouble();
    final isWithinTriggerRadius = json['isWithinTriggerRadius'] as bool? ??
        distanceMeters <= place.arTriggerRadiusMeters;

    return ArTarget(
      place: place,
      distanceMeters: distanceMeters,
      bearingDegrees: bearingDegrees,
      isWithinTriggerRadius: isWithinTriggerRadius,
    );
  }

  factory ArTarget.fromCoordinates({
    required HistoricalPlace place,
    required LatLng userLocation,
  }) {
    final distance = ArMath.calculateDistanceMeters(
      userLocation,
      place.coordinates,
    );
    final bearing = ArMath.calculateBearingDegrees(
      userLocation,
      place.coordinates,
    );
    final triggerRadius =
        place.arTriggerRadiusMeters > 0 ? place.arTriggerRadiusMeters : 150;

    return ArTarget(
      place: place,
      distanceMeters: distance,
      bearingDegrees: bearing,
      isWithinTriggerRadius: distance <= triggerRadius,
    );
  }

  /// Ses zaman çizelgesindeki aktif bir odak noktasından (özel GPS noktası veya kayıtlı başka mekan)
  /// dinamik AR hedefi oluşturur.
  static ArTarget? fromFocusCue({
    required ArFocusCue cue,
    required HistoricalPlace hostPlace,
    required LatLng userLocation,
    List<HistoricalPlace> allPlaces = const [],
  }) {
    HistoricalPlace resolvedPlace = hostPlace;
    LatLng? targetCoords;
    double targetHeight = cue.heightMeters;

    if (cue.targetType == ArFocusTargetType.place &&
        cue.targetPlaceId != null &&
        cue.targetPlaceId!.isNotEmpty) {
      for (final candidate in allPlaces) {
        if (candidate.id == cue.targetPlaceId) {
          resolvedPlace = candidate;
          targetCoords = candidate.coordinates;
          targetHeight = candidate.arHeightMeters;
          break;
        }
      }
    }

    targetCoords ??= cue.coordinates;
    if (targetCoords == null) return null;

    final distance = ArMath.calculateDistanceMeters(userLocation, targetCoords);
    final bearing = ArMath.calculateBearingDegrees(userLocation, targetCoords);
    final triggerRadius = hostPlace.arTriggerRadiusMeters > 0
        ? hostPlace.arTriggerRadiusMeters
        : 150;

    return ArTarget(
      place: resolvedPlace,
      distanceMeters: distance,
      bearingDegrees: bearing,
      isWithinTriggerRadius: distance <= triggerRadius,
      focusCue: cue,
      overrideHeightMeters: targetHeight,
      overrideDisplayName: cue.title.trim().isNotEmpty
          ? cue.title.trim()
          : resolvedPlace.name,
      overrideGuideText: cue.instructionText?.trim().isNotEmpty == true
          ? cue.instructionText!.trim()
          : null,
    );
  }

  final HistoricalPlace place;
  final double distanceMeters;
  final double bearingDegrees;
  final bool isWithinTriggerRadius;
  final ArFocusCue? focusCue;
  final double? overrideHeightMeters;
  final String? overrideDisplayName;
  final String? overrideGuideText;

  bool get isFocusCueOverride => focusCue != null;
  String get displayName => overrideDisplayName ?? place.name;
  String get displayGuide => overrideGuideText ?? place.effectiveArGuide;
  double get effectiveHeightMeters =>
      overrideHeightMeters ?? place.arHeightMeters;

  String get formattedDistance => ArMath.formatDistance(distanceMeters);

  double relativeAngle(double headingDegrees) =>
      ArMath.normalizeRelativeAngle(bearingDegrees, headingDegrees);

  /// Gözlemcinin (~1.5 m) hedef yüksekliğine bakış açısı (derece).
  double elevationAngleDegrees({
    double observerHeightMeters = ArMath.defaultObserverHeightMeters,
  }) =>
      ArMath.calculateElevationAngleDegrees(
        targetHeightMeters: effectiveHeightMeters,
        distanceMeters: distanceMeters,
        observerHeightMeters: observerHeightMeters,
      );

  /// Hedef dikey açısı ile telefonun mevcut eğimi arasındaki fark (`+` yukarı, `-` aşağı).
  double relativePitch(
    double phonePitchDegrees, {
    double observerHeightMeters = ArMath.defaultObserverHeightMeters,
  }) =>
      elevationAngleDegrees(observerHeightMeters: observerHeightMeters) -
      phonePitchDegrees;
}
