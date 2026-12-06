import 'package:flutter/material.dart';

import '../models/ar_target.dart';
import '../theme/app_theme.dart';
import '../utils/ar_math.dart';

/// Canlı AR kamera görünümünde [nearbyRadiusMeters] içindeki tüm ikincil hedefleri
/// mesafeye göre ölçeklenen dokunulabilir pin'ler olarak gösterir.
///
/// Bir pin'e dokunulduğunda [onSelectTarget] çağrılarak o durak aktif hedef yapılır.
class ArMultiTargetLayer extends StatelessWidget {
  const ArMultiTargetLayer({
    super.key,
    required this.targets,
    required this.activeTargetId,
    required this.headingDegrees,
    required this.pitchDegrees,
    this.rollDegrees = 0.0,
    required this.horizontalFovDegrees,
    required this.verticalFovDegrees,
    required this.onSelectTarget,
    this.nearbyRadiusMeters = 300.0,
  });

  final List<ArTarget> targets;
  final String? activeTargetId;
  final double headingDegrees;
  final double pitchDegrees;
  final double rollDegrees;
  final double horizontalFovDegrees;
  final double verticalFovDegrees;
  final ValueChanged<ArTarget> onSelectTarget;
  final double nearbyRadiusMeters;

  @override
  Widget build(BuildContext context) {
    // İkincil hedefleri yakındaki mesafeyle sınırla ve uzaktan yakına sırala
    // (böylece daha yakın pin'ler üstte çizilir).
    final secondaryTargets = targets
        .where(
          (t) =>
              t.place.id != activeTargetId &&
              t.distanceMeters <= nearbyRadiusMeters,
        )
        .toList()
      ..sort((a, b) => b.distanceMeters.compareTo(a.distanceMeters));

    if (secondaryTargets.isEmpty) {
      return const SizedBox.shrink();
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final height = constraints.maxHeight;
        final pinWidgets = <Widget>[];

        for (final target in secondaryTargets) {
          final relAngle = target.relativeAngle(headingDegrees);
          final relPitch = target.relativePitch(pitchDegrees);
          final projected = ArMath.projectToScreenNormalized(
            relativeYawDegrees: relAngle,
            relativePitchDegrees: relPitch,
            rollDegrees: rollDegrees,
            horizontalFovDegrees: horizontalFovDegrees,
            verticalFovDegrees: verticalFovDegrees,
          );
          final normX = projected.x;
          final normY = projected.y;

          if (projected.isBehindCamera || normX.abs() > 1.05 || normY.abs() > 1.05) {
            continue;
          }

          final scale = ArMath.distanceScaleFactor(
            target.distanceMeters,
            farMeters: nearbyRadiusMeters,
          );
          final opacity = (0.62 + 0.36 * ((scale - 0.64) / 0.41))
              .clamp(0.62, 0.96)
              .toDouble();

          final rawX = (width / 2.0) + normX * (width * 0.50);
          final rawY = (height * 0.50) + normY * (height * 0.50);

          final pinX = rawX.clamp(48.0, width - 48.0).toDouble();
          final pinY = rawY.clamp(124.0, height - 180.0).toDouble();

          pinWidgets.add(
            Positioned(
              left: pinX - 78,
              top: pinY - 34,
              width: 156,
              child: Opacity(
                opacity: opacity,
                child: Transform.scale(
                  scale: scale,
                  alignment: Alignment.bottomCenter,
                  child: _SecondaryArPin(
                    key: ValueKey('ar_pin_${target.place.id}'),
                    target: target,
                    onTap: () => onSelectTarget(target),
                  ),
                ),
              ),
            ),
          );
        }

        if (pinWidgets.isEmpty) {
          return const SizedBox.shrink();
        }

        return Stack(children: pinWidgets);
      },
    );
  }
}

class _SecondaryArPin extends StatelessWidget {
  const _SecondaryArPin({
    super.key,
    required this.target,
    required this.onTap,
  });

  final ArTarget target;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final dotColor = target.place.category.color;

    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: AppColors.navy.withValues(alpha: 0.78),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: dotColor.withValues(alpha: 0.8),
                width: 1.2,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.3),
                  blurRadius: 8,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: dotColor,
                  ),
                ),
                const SizedBox(width: 6),
                Flexible(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        target.place.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppColors.white,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          height: 1.1,
                        ),
                      ),
                      Text(
                        target.formattedDistance,
                        style: const TextStyle(
                          color: AppColors.softSky,
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                          height: 1.15,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Container(
            width: 1.6,
            height: 8,
            color: AppColors.softSky.withValues(alpha: 0.65),
          ),
          Container(
            width: 12,
            height: 12,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: dotColor,
              border: Border.all(color: AppColors.white, width: 1.8),
              boxShadow: [
                BoxShadow(
                  color: dotColor.withValues(alpha: 0.7),
                  blurRadius: 8,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
