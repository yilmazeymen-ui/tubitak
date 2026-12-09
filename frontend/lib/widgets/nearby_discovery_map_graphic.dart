import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'isometric_city_painter.dart';

/// Ana menüdeki "Yakınınızdaki Tarihî Durakları Görün" bölümü için
/// 2.5D izometrik şehir haritası, kullanıcı konumu,
/// sokakları takip eden yürüyüş rotası ve haritaya saplanan konum pinleri.
class NearbyDiscoveryMapGraphic extends StatefulWidget {
  const NearbyDiscoveryMapGraphic({
    super.key,
    required this.isWide,
  });

  final bool isWide;

  @override
  State<NearbyDiscoveryMapGraphic> createState() =>
      _NearbyDiscoveryMapGraphicState();
}

class _NearbyDiscoveryMapGraphicState extends State<NearbyDiscoveryMapGraphic> {
  // Ana kavşak merkezi (u=0.35, v=0.34) — önü tamamen açık
  static const (double, double) _userGrid = (0.35, 0.34);

  // 4 köşedeki anıtları işaret eden konum pinleri:
  // En tepe -> Truva Atı, En sağ -> Saat Kulesi, En alt -> Camii, En sol -> Çimenlik Kalesi
  static const List<_MapLandmark> _landmarks = [
    _MapLandmark(
      id: 'trojan_horse',
      u: 0.35,
      v: 0.14,
      routePoints: [(0.35, 0.34), (0.35, 0.14)],
      accentColor: Color(0xFF38BDF8),
    ),
    _MapLandmark(
      id: 'clock_tower',
      u: 0.86,
      v: 0.34,
      routePoints: [(0.35, 0.34), (0.86, 0.34)],
      accentColor: Color(0xFFFBBF24),
    ),
    _MapLandmark(
      id: 'yali_mosque',
      u: 0.69,
      v: 0.85,
      routePoints: [(0.35, 0.34), (0.69, 0.34), (0.69, 0.85)],
      accentColor: Color(0xFF2DD4BF),
    ),
    _MapLandmark(
      id: 'cimenlik_castle',
      u: 0.35,
      v: 0.84,
      routePoints: [(0.35, 0.34), (0.35, 0.84)],
      accentColor: Color(0xFFA78BFA),
    ),
  ];

  int _selectedIndex = 0;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final isDark = palette.isDark;
    final accent = isDark ? palette.skyAccent : AppColors.primaryBlue;
    final selected = _landmarks[_selectedIndex];
    final defaultHeight = widget.isWide ? 470.0 : 335.0;

    return LayoutBuilder(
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
              final iso = IsoProjection.forSize(size, verticalShift: 0.02);
              final userOffset = iso.project(_userGrid.$1, _userGrid.$2);

              final sortedIndices = List<int>.generate(
                _landmarks.length,
                (i) => i,
              )..sort(
                  (a, b) => (_landmarks[a].u + _landmarks[a].v)
                      .compareTo(_landmarks[b].u + _landmarks[b].v),
                );

              return Stack(
                clipBehavior: Clip.none,
                children: [
                  // 1. 2.5D izometrik şehir, Saat Kulesi ve sokak rotası
                  Positioned.fill(
                    child: RepaintBoundary(
                      child: CustomPaint(
                        painter: _NearbyIsoMapPainter(
                          isDark: isDark,
                          accent: accent,
                          iso: iso,
                          selectedLandmark: selected,
                        ),
                      ),
                    ),
                  ),

                  // 2. Kavşaktaki kullanıcı konum noktası
                  Positioned(
                    left: userOffset.dx - 15,
                    top: userOffset.dy - 15,
                    child: IgnorePointer(
                      child: _UserLocationDot(
                        isDark: isDark,
                        accent: accent,
                      ),
                    ),
                  ),

                  // 3. Harita noktalarına doğrudan işaret eden konum pinleri
                  for (final i in sortedIndices)
                    _buildLandmarkPin(
                      index: i,
                      landmark: _landmarks[i],
                      anchor: iso.project(_landmarks[i].u, _landmarks[i].v),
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

  Widget _buildLandmarkPin({
    required int index,
    required _MapLandmark landmark,
    required Offset anchor,
    required bool isDark,
    required Color accent,
  }) {
    final isSelected = index == _selectedIndex;
    final pinWidth = widget.isWide ? 30.0 : 25.0;
    final pinHeight = widget.isWide ? 40.0 : 34.0;

    final pinColor = isSelected
        ? accent
        : (isDark
            ? landmark.accentColor
            : Color.lerp(landmark.accentColor, AppColors.navy, 0.25)!);

    return Positioned(
      left: anchor.dx - (pinWidth / 2),
      top: anchor.dy - pinHeight,
      width: pinWidth,
      height: pinHeight + 8,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) {
          if (_selectedIndex != index) {
            setState(() => _selectedIndex = index);
          }
        },
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () {
            if (_selectedIndex != index) {
              setState(() => _selectedIndex = index);
            }
          },
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.topCenter,
            children: [
              Positioned(
                top: pinHeight - 3.5,
                child: Container(
                  width: isSelected ? 16 : 11,
                  height: isSelected ? 6.5 : 4.5,
                  decoration: BoxDecoration(
                    color: (isSelected ? pinColor : Colors.black)
                        .withValues(alpha: isSelected ? 0.36 : 0.34),
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
              AnimatedScale(
                scale: isSelected ? 1.16 : 1.0,
                alignment: Alignment.bottomCenter,
                duration: const Duration(milliseconds: 200),
                curve: Curves.easeOutCubic,
                child: SizedBox(
                  width: pinWidth,
                  height: pinHeight,
                  child: CustomPaint(
                    painter: _AnchoredMapPinPainter(
                      fillColor: pinColor,
                      strokeColor: isSelected
                          ? AppColors.white
                          : (isDark
                              ? const Color(0xFF041D15)
                              : AppColors.white),
                      innerDotColor: isSelected
                          ? AppColors.white
                          : (isDark
                              ? const Color(0xFF041D15)
                              : AppColors.white),
                      glowColor: isSelected
                          ? pinColor.withValues(alpha: 0.45)
                          : Colors.black.withValues(alpha: 0.30),
                      isSelected: isSelected,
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

class _MapLandmark {
  const _MapLandmark({
    required this.id,
    required this.u,
    required this.v,
    required this.routePoints,
    required this.accentColor,
  });

  final String id;
  final double u;
  final double v;
  final List<(double, double)> routePoints;
  final Color accentColor;
}

class _AnchoredMapPinPainter extends CustomPainter {
  const _AnchoredMapPinPainter({
    required this.fillColor,
    required this.strokeColor,
    required this.innerDotColor,
    required this.glowColor,
    required this.isSelected,
  });

  final Color fillColor;
  final Color strokeColor;
  final Color innerDotColor;
  final Color glowColor;
  final bool isSelected;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final r = w * 0.44;
    final cx = w / 2;
    final cy = r + 1.5;

    final pinPath = Path()
      ..moveTo(cx, h - 1.0)
      ..cubicTo(
        cx - r * 0.34,
        h - r * 0.72,
        cx - r,
        cy + r * 0.56,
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
        cy + r * 0.56,
        cx + r * 0.34,
        h - r * 0.72,
        cx,
        h - 1.0,
      )
      ..close();

    canvas.drawShadow(pinPath, glowColor, isSelected ? 7.0 : 4.0, false);

    canvas.drawPath(
      pinPath,
      Paint()
        ..color = fillColor
        ..style = PaintingStyle.fill
        ..isAntiAlias = true,
    );

    canvas.drawPath(
      pinPath,
      Paint()
        ..color = strokeColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = isSelected ? 1.8 : 1.3
        ..strokeJoin = StrokeJoin.round
        ..isAntiAlias = true,
    );

    canvas.drawCircle(
      Offset(cx, cy),
      r * 0.36,
      Paint()
        ..color = innerDotColor
        ..style = PaintingStyle.fill
        ..isAntiAlias = true,
    );
  }

  @override
  bool shouldRepaint(covariant _AnchoredMapPinPainter oldDelegate) {
    return oldDelegate.fillColor != fillColor ||
        oldDelegate.strokeColor != strokeColor ||
        oldDelegate.innerDotColor != innerDotColor ||
        oldDelegate.glowColor != glowColor ||
        oldDelegate.isSelected != isSelected;
  }
}

class _UserLocationDot extends StatelessWidget {
  const _UserLocationDot({
    required this.isDark,
    required this.accent,
  });

  final bool isDark;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 30,
      height: 30,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Container(
            width: 28,
            height: 15,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              color: accent.withValues(alpha: isDark ? 0.28 : 0.22),
              border: Border.all(
                color: accent.withValues(alpha: isDark ? 0.58 : 0.48),
                width: 1.0,
              ),
            ),
          ),
          Container(
            width: 13,
            height: 13,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: isDark ? AppColors.white : AppColors.primaryBlue,
              border: Border.all(
                color: isDark ? accent : AppColors.white,
                width: 2.2,
              ),
              boxShadow: [
                BoxShadow(
                  color: accent.withValues(alpha: 0.55),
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

class _NearbyIsoMapPainter extends CustomPainter {
  const _NearbyIsoMapPainter({
    required this.isDark,
    required this.accent,
    required this.iso,
    required this.selectedLandmark,
  });

  final bool isDark;
  final Color accent;
  final IsoProjection iso;
  final _MapLandmark selectedLandmark;

  @override
  void paint(Canvas canvas, Size size) {
    final city = IsometricCityLayer(isDark: isDark, accent: accent);

    // 1. 2.5D taban, kıyı ve izometrik yollar
    city.paintBase(canvas, iso);

    // 2. Seçili durağa sokakları takip eden kesikli rota
    _drawWalkingRoute(canvas);

    // 3. 3D binalar, Saat Kulesi ve ağaçlar
    city.paintStructures(canvas, iso);
  }

  void _drawWalkingRoute(Canvas canvas) {
    final pts = [
      for (final (u, v) in selectedLandmark.routePoints) iso.project(u, v),
    ];
    if (pts.length < 2) return;

    final routePath = Path()..moveTo(pts.first.dx, pts.first.dy);
    for (var i = 1; i < pts.length; i++) {
      routePath.lineTo(pts[i].dx, pts[i].dy);
    }

    canvas.drawPath(
      routePath,
      Paint()
        ..color = accent.withValues(alpha: isDark ? 0.28 : 0.22)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 7.5
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );

    final dashPaint = Paint()
      ..color = isDark ? const Color(0xFF5EEAD4) : AppColors.primaryBlue
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.8
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    _drawDashedPath(canvas, routePath, dashPaint, dashLength: 7.0, gapLength: 5.0);
  }

  void _drawDashedPath(
    Canvas canvas,
    Path path,
    Paint paint, {
    required double dashLength,
    required double gapLength,
  }) {
    for (final metric in path.computeMetrics()) {
      var distance = 0.0;
      while (distance < metric.length) {
        final next = math.min(distance + dashLength, metric.length);
        canvas.drawPath(metric.extractPath(distance, next), paint);
        distance += dashLength + gapLength;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _NearbyIsoMapPainter oldDelegate) {
    return oldDelegate.isDark != isDark ||
        oldDelegate.accent != accent ||
        oldDelegate.selectedLandmark.id != selectedLandmark.id;
  }
}
