import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../models/ar_target.dart';
import '../theme/app_theme.dart';
import '../utils/ar_math.dart';

/// Hedef tarihî konuma göre gerçek zamanlı dönen, 3B perspektifli AR yön oku.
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
        : target.place.category.color;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.navy.withValues(alpha: 0.78),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: accentColor.withValues(alpha: isAligned ? 0.95 : 0.65),
          width: isAligned ? 2.0 : 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: accentColor.withValues(alpha: isAligned ? 0.35 : 0.18),
            blurRadius: 18,
            spreadRadius: 1,
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          // 3B zemin perspektifi verilmiş dönen AR ok göstergesi
          SizedBox(
            width: 58,
            height: 58,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Container(
                  width: 54,
                  height: 54,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: accentColor.withValues(alpha: 0.16),
                    border: Border.all(
                      color: accentColor.withValues(alpha: 0.55),
                    ),
                  ),
                ),
                Transform(
                  alignment: Alignment.center,
                  transform: Matrix4.identity()
                    ..setEntry(3, 2, 0.002)
                    ..rotateX(0.45),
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
                      size: 36,
                      color: isAligned
                          ? const Color(0xFF4ADE80)
                          : AppColors.softSky,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 14),
          Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    target.formattedDistance,
                    style: const TextStyle(
                      color: AppColors.white,
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      height: 1.05,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: accentColor.withValues(alpha: 0.25),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      ArMath.cardinalDirectionLabel(target.bearingDegrees),
                      style: const TextStyle(
                        color: AppColors.white,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                instruction,
                style: TextStyle(
                  color: isAligned
                      ? const Color(0xFF86EFAC)
                      : AppColors.softSky,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
