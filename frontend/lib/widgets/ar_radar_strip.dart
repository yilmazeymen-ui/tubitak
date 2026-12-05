import 'package:flutter/material.dart';

import '../models/ar_target.dart';
import '../theme/app_theme.dart';
import '../utils/ar_math.dart';

/// Üst HUD içinde yer alan 360° ufuk pusulası ve yakın hedef radar şeridi.
///
/// - Kullanıcının baktığı yöne göre `±90°` (180° pencere) pusula ölçeğini kaydırır.
/// - [radarRadiusMeters] içindeki tüm AR duraklarını (ve aktif hedefi) şerit üzerinde
///   renk kodlu işaretçiler olarak gösterir; şerit dışındaki hedefleri sağ/sol kenarda belirtir.
class ArRadarStrip extends StatelessWidget {
  const ArRadarStrip({
    super.key,
    required this.headingDegrees,
    required this.targets,
    this.activeTarget,
    this.radarRadiusMeters = 300.0,
    this.onSelectTarget,
  });

  final double headingDegrees;
  final List<ArTarget> targets;
  final ArTarget? activeTarget;
  final double radarRadiusMeters;
  final ValueChanged<ArTarget>? onSelectTarget;

  static const double _halfSpanDegrees = 90.0;

  List<ArTarget> _visibleRadarTargets() {
    final result = <ArTarget>[];
    final seenIds = <String>{};

    for (final target in targets) {
      final isActive = activeTarget?.place.id == target.place.id;
      if (isActive || target.distanceMeters <= radarRadiusMeters) {
        if (seenIds.add(target.place.id)) {
          result.add(target);
        }
      }
    }
    return result;
  }

  @override
  Widget build(BuildContext context) {
    final radarTargets = _visibleRadarTargets();
    final nearbyCount = targets
        .where((t) => t.distanceMeters <= radarRadiusMeters)
        .length;
    final normalizedHeading = ((headingDegrees % 360.0) + 360.0) % 360.0;
    final cardinal = ArMath.cardinalDirectionLabel(normalizedHeading);

    return Container(
      key: const ValueKey('ar_radar_strip'),
      height: 54,
      decoration: BoxDecoration(
        color: AppColors.navy.withValues(alpha: 0.74),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: AppColors.softSky.withValues(alpha: 0.35),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.28),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth;
          final height = constraints.maxHeight;

          return Stack(
            children: [
              // 1. Pusula derece çizgileri ve K/D/G/B yön etiketleri
              Positioned.fill(
                child: CustomPaint(
                  painter: _CompassTapePainter(
                    headingDegrees: normalizedHeading,
                    halfSpanDegrees: _halfSpanDegrees,
                  ),
                ),
              ),

              // 2. Yakın hedeflerin radar noktaları (dokunularak seçilebilir)
              for (final target in radarTargets)
                _buildRadarBlip(
                  target: target,
                  width: width,
                  height: height,
                  isActive: activeTarget?.place.id == target.place.id,
                ),

              // 3. Orta bakış çizgisi ve derece etiketi
              Positioned(
                left: width / 2 - 28,
                top: 2,
                width: 56,
                child: IgnorePointer(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 1.5,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.primaryBlue.withValues(alpha: 0.92),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          '${normalizedHeading.round()}° $cardinal',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: AppColors.white,
                            fontSize: 9.5,
                            fontWeight: FontWeight.w800,
                            height: 1.1,
                          ),
                        ),
                      ),
                      const SizedBox(height: 1),
                      Container(
                        width: 2,
                        height: 6,
                        color: AppColors.white.withValues(alpha: 0.9),
                      ),
                    ],
                  ),
                ),
              ),

              // 4. Sağ üst köşede yakın durak sayacı
              if (nearbyCount > 0)
                Positioned(
                  right: 8,
                  top: 4,
                  child: IgnorePointer(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 1.5,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.deepBlue.withValues(alpha: 0.86),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: AppColors.softSky.withValues(alpha: 0.35),
                        ),
                      ),
                      child: Text(
                        '$nearbyCount durak',
                        style: const TextStyle(
                          color: AppColors.softSky,
                          fontSize: 9,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildRadarBlip({
    required ArTarget target,
    required double width,
    required double height,
    required bool isActive,
  }) {
    final rel = target.relativeAngle(headingDegrees);
    final isOutOfTape = rel.abs() > _halfSpanDegrees;
    final clampedNorm = (rel / _halfSpanDegrees).clamp(-1.0, 1.0);
    const horizontalPadding = 12.0;
    final usableWidth = (width - horizontalPadding * 2).clamp(1.0, width);
    final x = horizontalPadding + ((clampedNorm + 1.0) / 2.0) * usableWidth;

    final scale = ArMath.distanceScaleFactor(
      target.distanceMeters,
      farMeters: radarRadiusMeters,
      minScale: 0.72,
      maxScale: 1.0,
    );
    final dotSize = isActive ? 13.0 : (9.5 * scale).clamp(7.0, 10.5);
    final dotColor = target.place.category.color;

    return Positioned(
      left: x - 14,
      top: height - 25,
      width: 28,
      height: 24,
      child: Tooltip(
        message: '${target.place.name} • ${target.formattedDistance}',
        child: GestureDetector(
          key: ValueKey('ar_radar_blip_${target.place.id}'),
          behavior: HitTestBehavior.opaque,
          onTap: onSelectTarget == null ? null : () => onSelectTarget!(target),
          child: Center(
            child: Container(
              width: dotSize,
              height: dotSize,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: isOutOfTape
                    ? dotColor.withValues(alpha: 0.55)
                    : dotColor,
                border: Border.all(
                  color: isActive
                      ? AppColors.white
                      : AppColors.white.withValues(alpha: 0.75),
                  width: isActive ? 2.2 : 1.2,
                ),
                boxShadow: isActive
                    ? [
                        BoxShadow(
                          color: dotColor.withValues(alpha: 0.9),
                          blurRadius: 8,
                          spreadRadius: 1,
                        ),
                      ]
                    : null,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CompassTapePainter extends CustomPainter {
  const _CompassTapePainter({
    required this.headingDegrees,
    required this.halfSpanDegrees,
  });

  final double headingDegrees;
  final double halfSpanDegrees;

  static const Map<int, String> _cardinals = {
    0: 'K',
    45: 'KD',
    90: 'D',
    135: 'GD',
    180: 'G',
    225: 'GB',
    270: 'B',
    315: 'KB',
  };

  @override
  void paint(Canvas canvas, Size size) {
    final pxPerDegree = size.width / (halfSpanDegrees * 2.0);
    final centerX = size.width / 2.0;

    final minorTickPaint = Paint()
      ..color = AppColors.softSky.withValues(alpha: 0.28)
      ..strokeWidth = 1.0;
    final majorTickPaint = Paint()
      ..color = AppColors.softSky.withValues(alpha: 0.65)
      ..strokeWidth = 1.4;

    // 15° aralıklarla ufuk pusula çizgilerini çiz
    final startDeg = (headingDegrees - halfSpanDegrees - 15).floor();
    final endDeg = (headingDegrees + halfSpanDegrees + 15).ceil();
    final firstTick = startDeg - (startDeg % 15);

    for (var deg = firstTick; deg <= endDeg; deg += 15) {
      final wrapped = ((deg % 360) + 360) % 360;
      final rel = ArMath.normalizeRelativeAngle(
        wrapped.toDouble(),
        headingDegrees,
      );
      if (rel.abs() > halfSpanDegrees + 2) continue;

      final x = centerX + rel * pxPerDegree;
      final label = _cardinals[wrapped];
      final isNorth = wrapped == 0;
      final isMajor = label != null;

      canvas.drawLine(
        Offset(x, size.height - (isMajor ? 10 : 6)),
        Offset(x, size.height - 2),
        isMajor ? majorTickPaint : minorTickPaint,
      );

      if (label != null) {
        final textPainter = TextPainter(
          text: TextSpan(
            text: label,
            style: TextStyle(
              color: isNorth
                  ? const Color(0xFF4ADE80)
                  : AppColors.white.withValues(alpha: 0.78),
              fontSize: isNorth ? 10.5 : 9.5,
              fontWeight: isNorth ? FontWeight.w900 : FontWeight.w700,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();

        textPainter.paint(
          canvas,
          Offset(x - textPainter.width / 2.0, size.height - 24),
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _CompassTapePainter oldDelegate) =>
      oldDelegate.headingDegrees != headingDegrees ||
      oldDelegate.halfSpanDegrees != halfSpanDegrees;
}
