import 'package:latlong2/latlong.dart';

import '../utils/ar_math.dart';
import 'historical_place.dart';

/// Canlı AR ekranında veya yakınlaşma bildiriminde takip edilen tarihî hedef.
class ArTarget {
  const ArTarget({
    required this.place,
    required this.distanceMeters,
    required this.bearingDegrees,
    required this.isWithinTriggerRadius,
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

  final HistoricalPlace place;
  final double distanceMeters;
  final double bearingDegrees;
  final bool isWithinTriggerRadius;

  String get formattedDistance => ArMath.formatDistance(distanceMeters);

  double relativeAngle(double headingDegrees) =>
      ArMath.normalizeRelativeAngle(bearingDegrees, headingDegrees);
}
