import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

class _RoadsideLandmark {
  const _RoadsideLandmark({
    required this.depth,
    required this.side,
    required this.scale,
    required this.offsetFactor,
  });

  /// Yol boyunca derinlik: 0.0 (ufuk) -> 1.0 (ön plan).
  final double depth;

  /// -1.0 yolun solu, +1.0 yolun sağı.
  final double side;

  /// Perspektife göre pin ölçeği.
  final double scale;

  /// Yol kenarından yatay uzaklık çarpanı.
  final double offsetFactor;
}

/// Ana menüdeki "Rehberli Yürüyüş Rotası" bölümü için
/// uzaklara doğru uzanan perspektif yol ve yolun sağında/solunda
/// yer alan sade, düz landmark konum pinleri.
class GuidedRouteMapPreview extends StatefulWidget {
  const GuidedRouteMapPreview({
    super.key,
    required this.isWide,
  });

  final bool isWide;

  @override
  State<GuidedRouteMapPreview> createState() => _GuidedRouteMapPreviewState();
}

class _GuidedRouteMapPreviewState extends State<GuidedRouteMapPreview> {
  static const List<_RoadsideLandmark> _landmarks = [
    _RoadsideLandmark(depth: 0.27, side: -1.0, scale: 0.56, offsetFactor: 0.045),
    _RoadsideLandmark(depth: 0.42, side: 1.0, scale: 0.68, offsetFactor: 0.052),
    _RoadsideLandmark(depth: 0.57, side: -1.0, scale: 0.80, offsetFactor: 0.056),
    _RoadsideLandmark(depth: 0.71, side: 1.0, scale: 0.94, offsetFactor: 0.058),
    _RoadsideLandmark(depth: 0.85, side: -1.0, scale: 1.08, offsetFactor: 0.054),
  ];

  int _activeIndex = 3;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final isDark = palette.isDark;
    final accent = isDark ? palette.skyAccent : AppColors.primaryBlue;
    final defaultHeight = widget.isWide ? 470.0 : 335.0;

    return LayoutBuilder(
      key: const ValueKey('guided_route_map_preview'),
      builder: (context, constraints) {
        final effectiveHeight = constraints.hasBoundedHeight
            ? constraints.maxHeight
            : defaultHeight;

        return SizedBox(
          height: effectiveHeight,
          width: double.infinity,
          child: Builder(
            builder: (context) {
              final size = Size(constraints.maxWidth, effectiveHeight);
              final geometry = _PerspectiveRoadGeometry(size);

              final landmarkAnchors = [
                for (final lm in _landmarks)
                  geometry.landmarkAnchor(
                    depth: lm.depth,
                    side: lm.side,
                    offsetFactor: lm.offsetFactor,
                  ),
              ];

              return Stack(
                clipBehavior: Clip.none,
                children: [
                  Positioned.fill(
                    child: RepaintBoundary(
                      child: CustomPaint(
                        painter: _PerspectiveRoadPainter(
                          isDark: isDark,
                          accent: accent,
                          geometry: geometry,
                          landmarkAnchors: landmarkAnchors,
                          landmarks: _landmarks,
                          activeIndex: _activeIndex,
                        ),
                      ),
                    ),
                  ),
                  for (var i = 0; i < _landmarks.length; i++)
                    _buildFlatLandmarkPin(
                      index: i,
                      landmark: _landmarks[i],
                      anchor: landmarkAnchors[i],
                      isActive: i == _activeIndex,
                      isDark: isDark,
                      accent: accent,
                    ),
                ],
              );
            },
          ),
        );
      },
    );
  }

  Widget _buildFlatLandmarkPin({
    required int index,
    required _RoadsideLandmark landmark,
    required Offset anchor,
    required bool isActive,
    required bool isDark,
    required Color accent,
  }) {
    final baseWidth = widget.isWide ? 36.0 : 30.0;
    final baseHeight = widget.isWide ? 46.0 : 38.0;
    final pinWidth = baseWidth * landmark.scale;
    final pinHeight = baseHeight * landmark.scale;

    // Uzaktaki pinler hafifçe daha yumuşak görünerek derinlik hissi verir
    final depthOpacity = (0.64 + 0.36 * landmark.depth).clamp(0.0, 1.0);

    final pinFill = isActive
        ? accent
        : (isDark
            ? const Color(0xFF1F7A5C).withValues(alpha: depthOpacity)
            : AppColors.navy.withValues(alpha: 0.72 * depthOpacity));

    return Positioned(
      left: anchor.dx - pinWidth / 2,
      top: anchor.dy - pinHeight,
      width: pinWidth,
      height: pinHeight + 8,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) {
          if (_activeIndex != index) {
            setState(() => _activeIndex = index);
          }
        },
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () {
            setState(() => _activeIndex = index);
          },
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.topCenter,
            children: [
              // Zemin gölgesi
              Positioned(
                top: pinHeight - 2.5,
                child: Container(
                  width: (isActive ? 18.0 : 13.0) * landmark.scale,
                  height: (isActive ? 6.0 : 4.2) * landmark.scale,
                  decoration: BoxDecoration(
                    color: (isActive ? accent : Colors.black).withValues(
                      alpha: isActive ? 0.34 : (isDark ? 0.36 : 0.16),
                    ),
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
              AnimatedScale(
                scale: isActive ? 1.12 : 1.0,
                alignment: Alignment.bottomCenter,
                duration: const Duration(milliseconds: 190),
                curve: Curves.easeOutCubic,
                child: SizedBox(
                  width: pinWidth,
                  height: pinHeight,
                  child: CustomPaint(
                    painter: _FlatLandmarkPinPainter(
                      fillColor: pinFill,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Perspektif kıvrımlı yolun eksen, genişlik ve kenar geometrisini hesaplar.
class _PerspectiveRoadGeometry {
  const _PerspectiveRoadGeometry(this.size);

  final Size size;

  double get horizonY => size.height * 0.15;
  double get bottomY => size.height * 0.94;

  /// Perspektif derinlik eğrisi: ufukta yavaş, ön planda hızlı ilerler.
  double _projectDepth(double t) => math.pow(t.clamp(0.0, 1.0), 1.78).toDouble();

  Offset centerAt(double t) {
    final p = _projectDepth(t);
    final y = horizonY + (bottomY - horizonY) * p;
    final sway = math.sin(t * math.pi * 1.85 + 0.20) * (0.10 + 0.90 * p);
    final x = size.width * 0.50 + size.width * 0.155 * sway;
    return Offset(x, y);
  }

  double halfWidthAt(double t) {
    final minHalf = size.width * 0.004;
    final maxHalf = size.width * 0.195;
    final factor = math.pow(t.clamp(0.0, 1.0), 1.88).toDouble();
    return minHalf + (maxHalf - minHalf) * factor;
  }

  Offset leftEdgeAt(double t) {
    final c = centerAt(t);
    return Offset(c.dx - halfWidthAt(t), c.dy);
  }

  Offset rightEdgeAt(double t) {
    final c = centerAt(t);
    return Offset(c.dx + halfWidthAt(t), c.dy);
  }

  Offset landmarkAnchor({
    required double depth,
    required double side,
    required double offsetFactor,
  }) {
    final c = centerAt(depth);
    final hw = halfWidthAt(depth);
    final clearance = hw + size.width * offsetFactor;
    return Offset(c.dx + side * clearance, c.dy);
  }
}

/// Düz, sade ve simgesiz klasik konum pini (ortasında yalnızca sade dairesel boşluk).
class _FlatLandmarkPinPainter extends CustomPainter {
  const _FlatLandmarkPinPainter({
    required this.fillColor,
  });

  final Color fillColor;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final r = w * 0.44;
    final cx = w / 2;
    final cy = r + 1.0;

    final pinPath = Path()
      ..fillType = PathFillType.evenOdd
      ..moveTo(cx, h - 1.0)
      ..cubicTo(
        cx - r * 0.38,
        h - r * 0.62,
        cx - r,
        cy + r * 0.54,
        cx - r,
        cy,
      )
      ..arcToPoint(
        Offset(cx + r, cy),
        radius: Radius.circular(r),
        clockwise: true,
      )
      ..cubicTo(
        cx + r,
        cy + r * 0.54,
        cx + r * 0.38,
        h - r * 0.62,
        cx,
        h - 1.0,
      )
      ..close()
      ..addOval(Rect.fromCircle(center: Offset(cx, cy), radius: r * 0.38));

    canvas.drawPath(
      pinPath,
      Paint()
        ..color = fillColor
        ..style = PaintingStyle.fill
        ..isAntiAlias = true,
    );
  }

  @override
  bool shouldRepaint(covariant _FlatLandmarkPinPainter oldDelegate) {
    return oldDelegate.fillColor != fillColor;
  }
}

class _PerspectiveRoadPainter extends CustomPainter {
  const _PerspectiveRoadPainter({
    required this.isDark,
    required this.accent,
    required this.geometry,
    required this.landmarkAnchors,
    required this.landmarks,
    required this.activeIndex,
  });

  final bool isDark;
  final Color accent;
  final _PerspectiveRoadGeometry geometry;
  final List<Offset> landmarkAnchors;
  final List<_RoadsideLandmark> landmarks;
  final int activeIndex;

  @override
  void paint(Canvas canvas, Size size) {
    _drawHorizonAtmosphere(canvas, size);
    _drawRoadSurface(canvas, size);
    _drawRoadEdges(canvas, size);
    _drawPerspectiveCenterDashes(canvas);
    _drawActiveLandmarkGlow(canvas);
  }

  void _drawHorizonAtmosphere(Canvas canvas, Size size) {
    final vanishingPoint = geometry.centerAt(0.0);

    // İki yana doğru kaybolan ince ufuk çizgisi
    final horizonLeft = Offset(size.width * 0.06, vanishingPoint.dy);
    final horizonRight = Offset(size.width * 0.94, vanishingPoint.dy);
    canvas.drawLine(
      horizonLeft,
      horizonRight,
      Paint()
        ..shader = LinearGradient(
          colors: [
            accent.withValues(alpha: 0.0),
            accent.withValues(alpha: isDark ? 0.24 : 0.22),
            accent.withValues(alpha: isDark ? 0.34 : 0.28),
            accent.withValues(alpha: isDark ? 0.24 : 0.22),
            accent.withValues(alpha: 0.0),
          ],
          stops: const [0.0, 0.26, 0.50, 0.74, 1.0],
        ).createShader(Rect.fromPoints(horizonLeft, horizonRight))
        ..strokeWidth = 1.2
        ..strokeCap = StrokeCap.round,
    );
  }

  void _drawRoadSurface(Canvas canvas, Size size) {
    const steps = 64;
    final roadPath = Path();
    final firstLeft = geometry.leftEdgeAt(0.0);
    roadPath.moveTo(firstLeft.dx, firstLeft.dy);

    for (var i = 1; i <= steps; i++) {
      final t = i / steps;
      final pt = geometry.leftEdgeAt(t);
      roadPath.lineTo(pt.dx, pt.dy);
    }
    for (var i = steps; i >= 0; i--) {
      final t = i / steps;
      final pt = geometry.rightEdgeAt(t);
      roadPath.lineTo(pt.dx, pt.dy);
    }
    roadPath.close();

    final bounds = Rect.fromLTRB(
      0,
      geometry.horizonY,
      size.width,
      geometry.bottomY,
    );

    final roadFill = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: isDark
            ? [
                const Color(0xFF0E4534).withValues(alpha: 0.0),
                const Color(0xFF0E4534).withValues(alpha: 0.55),
                const Color(0xFF0C382B).withValues(alpha: 0.85),
                const Color(0xFF092A20).withValues(alpha: 0.0),
              ]
            : [
                AppColors.navy.withValues(alpha: 0.0),
                AppColors.navy.withValues(alpha: 0.10),
                AppColors.navy.withValues(alpha: 0.16),
                AppColors.navy.withValues(alpha: 0.0),
              ],
        stops: const [0.0, 0.18, 0.82, 1.0],
      ).createShader(bounds)
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;

    canvas.drawPath(roadPath, roadFill);
  }

  void _drawRoadEdges(Canvas canvas, Size size) {
    const segments = 48;
    for (var i = 0; i < segments; i++) {
      final t0 = i / segments;
      final t1 = (i + 1) / segments;
      final tMid = (t0 + t1) * 0.5;

      // Ufukta ve en alt kenarda yumuşak geçiş
      final fadeIn = (tMid / 0.18).clamp(0.0, 1.0);
      final fadeOut = ((1.0 - tMid) / 0.14).clamp(0.0, 1.0);
      final alpha =
          (isDark ? 0.58 : 0.46) * fadeIn * fadeOut * (0.35 + 0.65 * tMid);
      if (alpha <= 0.005) continue;

      final strokeWidth = 0.8 + 1.9 * math.pow(tMid, 1.4).toDouble();
      final edgePaint = Paint()
        ..color = accent.withValues(alpha: alpha)
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.round
        ..isAntiAlias = true;

      canvas.drawLine(
        geometry.leftEdgeAt(t0),
        geometry.leftEdgeAt(t1),
        edgePaint,
      );
      canvas.drawLine(
        geometry.rightEdgeAt(t0),
        geometry.rightEdgeAt(t1),
        edgePaint,
      );
    }
  }

  void _drawPerspectiveCenterDashes(Canvas canvas) {
    // Perspektifte derinliğe göre büyüyen orta şerit kesikli çizgileri
    const dashCount = 12;
    for (var i = 0; i < dashCount; i++) {
      final tStart = 0.08 + (i / dashCount) * 0.84;
      final dashSpan = (0.022 + 0.026 * tStart);
      final tEnd = math.min(tStart + dashSpan, 0.94);
      final tMid = (tStart + tEnd) * 0.5;

      final fadeIn = ((tMid - 0.06) / 0.16).clamp(0.0, 1.0);
      final fadeOut = ((0.96 - tMid) / 0.12).clamp(0.0, 1.0);
      final alpha = (isDark ? 0.82 : 0.78) * fadeIn * fadeOut;
      if (alpha <= 0.01) continue;

      final p0 = geometry.centerAt(tStart);
      final p1 = geometry.centerAt(tEnd);
      final width = 1.0 + 3.0 * math.pow(tMid, 1.65).toDouble();

      canvas.drawLine(
        p0,
        p1,
        Paint()
          ..color = (isDark ? const Color(0xFF5EEAD4) : accent)
              .withValues(alpha: alpha)
          ..strokeWidth = width
          ..strokeCap = StrokeCap.round
          ..isAntiAlias = true,
      );
    }
  }

  void _drawActiveLandmarkGlow(Canvas canvas) {
    if (activeIndex < 0 || activeIndex >= landmarkAnchors.length) return;
    final anchor = landmarkAnchors[activeIndex];
    final scale = landmarks[activeIndex].scale;

    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(anchor.dx, anchor.dy + 1.0),
        width: 30.0 * scale,
        height: 11.0 * scale,
      ),
      Paint()..color = accent.withValues(alpha: isDark ? 0.24 : 0.18),
    );
  }

  @override
  bool shouldRepaint(covariant _PerspectiveRoadPainter oldDelegate) {
    return oldDelegate.isDark != isDark ||
        oldDelegate.accent != accent ||
        oldDelegate.activeIndex != activeIndex ||
        oldDelegate.geometry.size != geometry.size;
  }
}
