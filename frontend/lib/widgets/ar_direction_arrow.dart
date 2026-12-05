import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../models/ar_target.dart';
import '../theme/app_theme.dart';
import '../utils/ar_math.dart';

/// Hedef tarihî konuma göre gerçek zamanlı dönen sade AR yön pusulası.
class ArDirectionArrow extends StatelessWidget {
  const ArDirectionArrow({
    super.key,
    required this.target,
    required this.headingDegrees,
  });

  final ArTarget target;
  final double headingDegrees;

  @override
  Widget build(BuildContext context) {
    final relativeAngle = target.relativeAngle(headingDegrees);
    final isAligned = relativeAngle.abs() <= 15.0;
    final instruction = ArMath.turnInstructionLabel(relativeAngle);
    final accentColor = isAligned
        ? const Color(0xFF22C55E)
        : (target.isFocusCueOverride
            ? target.focusCue!.accentColor
            : target.place.category.color);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.navy.withValues(alpha: 0.76),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: accentColor.withValues(alpha: isAligned ? 0.95 : 0.6),
          width: isAligned ? 1.8 : 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: accentColor.withValues(alpha: isAligned ? 0.3 : 0.14),
            blurRadius: 14,
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: 44,
            height: 44,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: accentColor.withValues(alpha: 0.18),
                  ),
                ),
                Transform(
                  alignment: Alignment.center,
                  transform: Matrix4.identity()
                    ..setEntry(3, 2, 0.002)
                    ..rotateX(0.42),
                  child: TweenAnimationBuilder<double>(
                    tween: Tween<double>(
                      end: relativeAngle * (math.pi / 180.0),
                    ),
                    duration: const Duration(milliseconds: 160),
                    curve: Curves.easeOutCubic,
                    builder: (context, angleRad, child) {
                      return Transform.rotate(
                        angle: angleRad,
                        child: child,
                      );
                    },
                    child: Icon(
                      Icons.navigation_rounded,
                      size: 28,
                      color: isAligned
                          ? const Color(0xFF4ADE80)
                          : AppColors.softSky,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                target.formattedDistance,
                style: const TextStyle(
                  color: AppColors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  height: 1.05,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                instruction,
                style: TextStyle(
                  color: isAligned
                      ? const Color(0xFF86EFAC)
                      : AppColors.softSky,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(width: 6),
        ],
      ),
    );
  }
}
