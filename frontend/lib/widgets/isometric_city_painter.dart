import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// 2:1 izometrik (2.5D) harita projeksiyonu.
/// `(u, v)` değerleri `[0.0, 1.0]` aralığında harita düzlemini, `z` ise dikey yüksekliği temsil eder.
class IsoProjection {
  IsoProjection({
    required this.origin,
    required this.halfW,
    required this.halfH,
  });

  factory IsoProjection.forSize(Size size, {double verticalShift = 0.02}) {
    final halfW = math.min(size.width * 0.495, size.height * 0.90);
    final halfH = halfW * 0.50;
    final origin = Offset(
      size.width * 0.50,
      size.height * (0.50 + verticalShift) - halfH,
    );
    return IsoProjection(origin: origin, halfW: halfW, halfH: halfH);
  }

  final Offset origin;
  final double halfW;
  final double halfH;

  Offset project(double u, double v, [double z = 0]) {
    return Offset(
      origin.dx + (u - v) * halfW,
      origin.dy + (u + v) * halfH - z,
    );
  }
}

class _IsoBuilding {
  const _IsoBuilding({
    required this.u0,
    required this.v0,
    required this.u1,
    required this.v1,
    required this.heightFactor,
    this.floors = 3,
    this.cols = 3,
    this.isAccentRoof = false,
  });

  final double u0;
  final double v0;
  final double u1;
  final double v1;
  final double heightFactor;
  final int floors;
  final int cols;
  final bool isAccentRoof;

  double get depthKey => (u0 + u1) * 0.5 + (v0 + v1) * 0.5;
}

class _IsoTree {
  const _IsoTree(this.u, this.v, [this.scale = 1.0]);

  final double u;
  final double v;
  final double scale;

  double get depthKey => u + v;
}

/// 2.5D izometrik şehir tabanı, yol ağı, kıyı şeridi, parklar, ağaçlar ve
/// 3 boyutlu binaları derinlik sırasıyla (painter's algorithm) çizer.
///
/// Yollar:
/// - `u ∈ [0.30, 0.40]` (merkez `u = 0.35`)
/// - `u ∈ [0.64, 0.74]` (merkez `u = 0.69`)
/// - `v ∈ [0.29, 0.39]` (merkez `v = 0.34`)
/// - `v ∈ [0.66, 0.76]` (merkez `v = 0.71`)
class IsometricCityLayer {
  const IsometricCityLayer({
    required this.isDark,
    required this.accent,
  });

  final bool isDark;
  final Color accent;

  // Binalar kavşaklardan ve yol merkezlerinden geriye çekilerek yerleştirildi.
  // 4 köşe anıt parseli:
  // - En tepe (0.17..0.28, 0.05..0.24): Truva Atı
  // - En sol  (0.15..0.29, 0.78..0.95): Çimenlik Kalesi
  // - En sağ  (0.78..0.95, 0.06..0.24): Çanakkale Saat Kulesi
  // - En alt  (0.78..0.95, 0.79..0.95): Osmanlı Camii
  static const List<_IsoBuilding> _buildings = [
    // Kuzey-orta blok (u: 0.44..0.60, v: 0.05..0.24)
    _IsoBuilding(u0: 0.44, v0: 0.06, u1: 0.52, v1: 0.14, heightFactor: 0.21, floors: 4, cols: 3),
    _IsoBuilding(u0: 0.54, v0: 0.08, u1: 0.61, v1: 0.16, heightFactor: 0.15, floors: 3, cols: 2),
    _IsoBuilding(u0: 0.46, v0: 0.17, u1: 0.55, v1: 0.24, heightFactor: 0.13, floors: 2, cols: 3),

    // Batı-orta blok (u: 0.18..0.27, v: 0.44..0.61)
    _IsoBuilding(u0: 0.18, v0: 0.44, u1: 0.26, v1: 0.53, heightFactor: 0.16, floors: 3, cols: 2),
    _IsoBuilding(u0: 0.18, v0: 0.55, u1: 0.26, v1: 0.62, heightFactor: 0.12, floors: 2, cols: 2),

    // Merkez blok (u: 0.45..0.60, v: 0.44..0.61)
    _IsoBuilding(u0: 0.46, v0: 0.45, u1: 0.54, v1: 0.53, heightFactor: 0.16, floors: 3, cols: 3),
    _IsoBuilding(u0: 0.55, v0: 0.46, u1: 0.61, v1: 0.53, heightFactor: 0.12, floors: 2, cols: 2),
    _IsoBuilding(u0: 0.47, v0: 0.55, u1: 0.55, v1: 0.62, heightFactor: 0.12, floors: 2, cols: 3, isAccentRoof: true),

    // Doğu-orta blok (u: 0.78..0.95, v: 0.44..0.61)
    _IsoBuilding(u0: 0.79, v0: 0.44, u1: 0.88, v1: 0.53, heightFactor: 0.18, floors: 3, cols: 3),
    _IsoBuilding(u0: 0.89, v0: 0.47, u1: 0.96, v1: 0.56, heightFactor: 0.13, floors: 2, cols: 2),
    _IsoBuilding(u0: 0.79, v0: 0.55, u1: 0.87, v1: 0.62, heightFactor: 0.13, floors: 2, cols: 2, isAccentRoof: true),

    // Güney-orta blok (u: 0.45..0.60, v: 0.81..0.93)
    _IsoBuilding(u0: 0.46, v0: 0.82, u1: 0.55, v1: 0.90, heightFactor: 0.14, floors: 2, cols: 3),
    _IsoBuilding(u0: 0.56, v0: 0.83, u1: 0.62, v1: 0.91, heightFactor: 0.11, floors: 2, cols: 2),
  ];

  static const List<_IsoTree> _trees = [
    _IsoTree(0.58, 0.21, 0.90),
    _IsoTree(0.80, 0.22, 0.90),
    _IsoTree(0.92, 0.23, 0.85),
    _IsoTree(0.58, 0.58, 0.95),
    _IsoTree(0.91, 0.60, 0.90),
  ];

  /// Taban plakası, kıyı, yol ağı ve parkları çizer.
  void paintBase(Canvas canvas, IsoProjection iso) {
    final slabThickness = (iso.halfH * 0.12).clamp(9.0, 15.0);

    // 1. Plaka altı yumuşak ortam gölgesi
    final shadowPath = _diamond(iso, 0, 0, 1, 1, -slabThickness - 6);
    canvas.drawPath(
      shadowPath,
      Paint()
        ..color = Colors.black.withValues(alpha: isDark ? 0.42 : 0.14)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 14),
    );

    // 2. Plaka yan kalınlık duvarları
    final pL = iso.project(0, 1);
    final pB = iso.project(1, 1);
    final pR = iso.project(1, 0);
    final pLB = iso.project(0, 1, -slabThickness);
    final pBB = iso.project(1, 1, -slabThickness);
    final pRB = iso.project(1, 0, -slabThickness);

    final leftWall = Path()
      ..moveTo(pL.dx, pL.dy)
      ..lineTo(pB.dx, pB.dy)
      ..lineTo(pBB.dx, pBB.dy)
      ..lineTo(pLB.dx, pLB.dy)
      ..close();
    canvas.drawPath(
      leftWall,
      Paint()
        ..color = isDark ? const Color(0xFF0B3829) : const Color(0xFF9ACBB5),
    );

    final rightWall = Path()
      ..moveTo(pB.dx, pB.dy)
      ..lineTo(pR.dx, pR.dy)
      ..lineTo(pRB.dx, pRB.dy)
      ..lineTo(pBB.dx, pBB.dy)
      ..close();
    canvas.drawPath(
      rightWall,
      Paint()
        ..color = isDark ? const Color(0xFF06231A) : const Color(0xFF7CB29B),
    );

    // 3. Üst kara düzlemi
    final topGround = _diamond(iso, 0, 0, 1, 1);
    canvas.drawPath(
      topGround,
      Paint()
        ..color = isDark ? const Color(0xFF0E3529) : const Color(0xFFDFF4E9),
    );

    // 4. Sol kenarda Çanakkale Boğazı su şeridi (u: 0.0 -> 0.14)
    final waterQuad = _diamond(iso, 0.0, 0.0, 0.14, 1.0);
    canvas.drawPath(
      waterQuad,
      Paint()
        ..color = isDark ? const Color(0xFF06211D) : const Color(0xFFB5E3DD),
    );

    // 5. Yeşil park alanları
    final parkPaint = Paint()
      ..color = isDark ? const Color(0xFF134836) : const Color(0xFFB7E6CB);
    final parkRects = [
      (0.17, 0.18, 0.28, 0.27),
      (0.56, 0.55, 0.62, 0.63),
      (0.17, 0.79, 0.28, 0.94),
      (0.88, 0.57, 0.96, 0.64),
    ];
    for (final (u0, v0, u1, v1) in parkRects) {
      canvas.drawPath(_diamond(iso, u0, v0, u1, v1), parkPaint);
    }

    // 6. İzometrik yol ağı (geniş ve net ana caddeler)
    final roadColor =
        isDark ? const Color(0xFF071E17) : const Color(0xFF6B8A7E);
    final roadPaint = Paint()..color = roadColor;

    // v boyunca uzanan 2 cadde (u: 0.30..0.40 ve 0.64..0.74)
    canvas.drawPath(_diamond(iso, 0.30, 0.0, 0.40, 1.0), roadPaint);
    canvas.drawPath(_diamond(iso, 0.64, 0.0, 0.74, 1.0), roadPaint);

    // u boyunca uzanan 2 cadde (v: 0.29..0.39 ve 0.66..0.76)
    canvas.drawPath(_diamond(iso, 0.14, 0.29, 1.0, 0.39), roadPaint);
    canvas.drawPath(_diamond(iso, 0.14, 0.66, 1.0, 0.76), roadPaint);

    // Şerit kesikli çizgileri
    final lanePaint = Paint()
      ..color = isDark
          ? const Color(0xFF1F634C).withValues(alpha: 0.65)
          : AppColors.white.withValues(alpha: 0.58)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;

    _drawDashedIsoLine(canvas, iso, 0.35, 0.02, 0.35, 0.98, lanePaint);
    _drawDashedIsoLine(canvas, iso, 0.69, 0.02, 0.69, 0.98, lanePaint);
    _drawDashedIsoLine(canvas, iso, 0.16, 0.34, 0.98, 0.34, lanePaint);
    _drawDashedIsoLine(canvas, iso, 0.16, 0.71, 0.98, 0.71, lanePaint);
  }

  /// 3D binaları, 4 köşedeki tarihî anıtları (Truva Atı, Çimenlik Kalesi,
  /// Saat Kulesi, Camii) ve ağaçları arkadan öne doğru (derinlik sırasıyla) çizer.
  void paintStructures(Canvas canvas, IsoProjection iso) {
    final items = <({double depth, VoidCallback draw})>[
      (
        depth: 0.22 + 0.15,
        draw: () => _drawTrojanHorse(canvas, iso, 0.22, 0.15),
      ),
      (
        depth: 0.86 + 0.15,
        draw: () => _drawClockTower(canvas, iso, 0.86, 0.15),
      ),
      (
        depth: 0.22 + 0.86,
        draw: () => _drawCimenlikCastle(canvas, iso, 0.15, 0.78, 0.29, 0.95),
      ),
      (
        depth: 0.86 + 0.86,
        draw: () => _drawMosque(canvas, iso, 0.85, 0.86),
      ),
      for (final b in _buildings)
        (
          depth: b.depthKey,
          draw: () => _drawBuilding(canvas, iso, b),
        ),
      for (final t in _trees)
        (
          depth: t.depthKey,
          draw: () => _drawTree(canvas, iso, t),
        ),
    ]..sort((a, b) => a.depth.compareTo(b.depth));

    for (final item in items) {
      item.draw();
    }
  }

  /// 2.5D tam izometrik Truva Atı — gerçek Çanakkale Truva Atı'nın kavisli
  /// yan profili `(v, z)` düzleminden `u` ekseni boyunca 3 boyutlu olarak
  /// uzatılarak (extrusion) çizilir; hem birebir 2:1 izometrik açıdadır hem de
  /// zarif boyun, dikey eğimli burun ve ahşap gövde formunu korur.
  void _drawTrojanHorse(Canvas canvas, IsoProjection iso, double cu, double cv) {
    final hScale = iso.halfH;

    final woodTop =
        isDark ? const Color(0xFF309675) : const Color(0xFFEAF7F1);
    final woodFront =
        isDark ? const Color(0xFF24765B) : const Color(0xFFC3E6D6);
    final woodSide =
        isDark ? const Color(0xFF17523F) : const Color(0xFF98CCB6);
    final woodDark =
        isDark ? const Color(0xFF0C3126) : const Color(0xFF72AC94);
    final ropeColor =
        isDark ? const Color(0xFF5EEAD4) : const Color(0xFF059669);
    final edgeColor = isDark
        ? accent.withValues(alpha: 0.32)
        : AppColors.navy.withValues(alpha: 0.18);

    Offset pt(double du, double dv, double dz) =>
        iso.project(cu + du, cv + dv, dz * hScale);

    void drawIsoBox(
      double u0,
      double v0,
      double z0,
      double u1,
      double v1,
      double z1, {
      required Color top,
      required Color left,
      required Color right,
      Color? stroke,
    }) {
      final bL = pt(u0, v1, z0);
      final bB = pt(u1, v1, z0);
      final bR = pt(u1, v0, z0);
      final tT = pt(u0, v0, z1);
      final tR = pt(u1, v0, z1);
      final tB = pt(u1, v1, z1);
      final tL = pt(u0, v1, z1);

      canvas.drawPath(
        Path()
          ..moveTo(bL.dx, bL.dy)
          ..lineTo(bB.dx, bB.dy)
          ..lineTo(tB.dx, tB.dy)
          ..lineTo(tL.dx, tL.dy)
          ..close(),
        Paint()..color = left,
      );
      canvas.drawPath(
        Path()
          ..moveTo(bB.dx, bB.dy)
          ..lineTo(bR.dx, bR.dy)
          ..lineTo(tR.dx, tR.dy)
          ..lineTo(tB.dx, tB.dy)
          ..close(),
        Paint()..color = right,
      );
      final topFace = Path()
        ..moveTo(tT.dx, tT.dy)
        ..lineTo(tR.dx, tR.dy)
        ..lineTo(tB.dx, tB.dy)
        ..lineTo(tL.dx, tL.dy)
        ..close();
      canvas.drawPath(topFace, Paint()..color = top);
      if (stroke != null) {
        canvas.drawPath(
          topFace,
          Paint()
            ..color = stroke
            ..style = PaintingStyle.stroke
            ..strokeWidth = 0.65,
        );
      }
    }

    // 1. Zemin gölgesi ve Kordon kaidesi
    canvas.drawPath(
      _diamond(iso, cu - 0.042, cv - 0.068, cu + 0.056, cv + 0.066),
      Paint()..color = Colors.black.withValues(alpha: isDark ? 0.36 : 0.16),
    );
    drawIsoBox(
      -0.044,
      -0.066,
      0.0,
      0.044,
      0.066,
      0.016,
      top: isDark ? const Color(0xFF1F6951) : const Color(0xFFE7F6EF),
      left: isDark ? const Color(0xFF154E3C) : const Color(0xFFC2E4D4),
      right: isDark ? const Color(0xFF0E372A) : const Color(0xFF9ACBB5),
      stroke: edgeColor,
    );

    // 2. Dört ahşap direk bacak (arkadan öne derinlik sırasıyla)
    void drawIsoLeg(double u0, double v0, double u1, double v1, bool isFront) {
      drawIsoBox(
        u0 - 0.003,
        v0 - 0.003,
        0.016,
        u1 + 0.003,
        v1 + 0.003,
        0.036,
        top: woodFront,
        left: isFront ? woodFront : woodSide,
        right: woodDark,
      );
      drawIsoBox(
        u0,
        v0,
        0.036,
        u1,
        v1,
        0.155,
        top: woodTop,
        left: isFront ? woodFront : woodSide,
        right: isFront ? woodSide : woodDark,
      );
      final ropePaint = Paint()
        ..color = ropeColor.withValues(alpha: isDark ? 0.58 : 0.74)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.3
        ..strokeJoin = StrokeJoin.round;
      for (final rz in [0.068, 0.106]) {
        final pL = pt(u0, v1, rz);
        final pB = pt(u1, v1, rz);
        final pR = pt(u1, v0, rz);
        canvas.drawPath(
          Path()
            ..moveTo(pL.dx, pL.dy)
            ..lineTo(pB.dx, pB.dy)
            ..lineTo(pR.dx, pR.dy),
          ropePaint,
        );
      }
    }

    // Arka bacaklar (-v) ve ön bacaklar (+v)
    drawIsoLeg(-0.022, -0.048, -0.007, -0.031, false);
    drawIsoLeg(0.007, -0.048, 0.022, -0.031, false);
    drawIsoLeg(-0.022, 0.024, -0.007, 0.041, true);
    drawIsoLeg(0.007, 0.024, 0.022, 0.041, true);

    // 3. Heykelsi 3D izometrik Truva Atı gövde-boyun-baş profili (v, z, halfT)
    // Gövde tam kalınlıkta (0.022), boyun ve yüz yukarı/buruna doğru doğal şekilde incelir.
    const profile = <(double, double, double)>[
      (-0.074, 0.145, 0.007), // 0: kuyruk ucu
      (-0.058, 0.214, 0.014), // 1: kuyruk kökü
      (-0.042, 0.232, 0.021), // 2: sağrı
      (-0.008, 0.234, 0.022), // 3: sırt ortası
      (0.014, 0.244, 0.021), // 4: cidago / boyun kökü
      (0.024, 0.288, 0.017), // 5: boyun arkası alt
      (0.036, 0.340, 0.014), // 6: boyun arkası orta
      (0.052, 0.382, 0.012), // 7: ense tepesi
      (0.064, 0.408, 0.011), // 8: kulak / tepelik ucu
      (0.072, 0.382, 0.011), // 9: alın üstü
      (0.090, 0.326, 0.0095), // 10: burun sırtı
      (0.098, 0.294, 0.008), // 11: burun ucu (ince ve aşağı eğimli)
      (0.086, 0.282, 0.0085), // 12: çene ucu
      (0.068, 0.308, 0.0115), // 13: çene altı / boğaz girintisi
      (0.056, 0.256, 0.017), // 14: göğüs üstü
      (0.054, 0.198, 0.021), // 15: göğüs kavisi
      (0.040, 0.148, 0.021), // 16: göğüs altı (ön bacak birleşimi)
      (0.008, 0.144, 0.022), // 17: karın ortası
      (-0.036, 0.148, 0.021), // 18: arka bacak birleşimi
      (-0.054, 0.172, 0.018), // 19: arka kalça
    ];

    const bodyHalfT = 0.022;
    const headHalfT = 0.011;
    const muzzleHalfT = 0.0085;

    // 3a. Arka yüz (u = -halfT)
    final farPath = Path()
      ..moveTo(
        pt(-profile.first.$3, profile.first.$1, profile.first.$2).dx,
        pt(-profile.first.$3, profile.first.$1, profile.first.$2).dy,
      );
    for (var i = 1; i < profile.length; i++) {
      final p = pt(-profile[i].$3, profile[i].$1, profile[i].$2);
      farPath.lineTo(p.dx, p.dy);
    }
    farPath.close();
    canvas.drawPath(farPath, Paint()..color = woodDark);

    // 3b. 3D kalınlık şeritleri (sırt, yele, incelen kafa/burun ve göğüs şeritleri)
    for (var i = 0; i < profile.length; i++) {
      final a = profile[i];
      final b = profile[(i + 1) % profile.length];
      final dv = b.$1 - a.$1;
      final dz = b.$2 - a.$2;

      final facesUp = dv > 0 && dz >= -0.02;
      final facesFront = dz < 0 && dv >= -0.03 && i >= 8 && i <= 16;
      if (!facesUp && !facesFront) continue;

      final p0 = pt(-a.$3, a.$1, a.$2);
      final p1 = pt(-b.$3, b.$1, b.$2);
      final p2 = pt(b.$3, b.$1, b.$2);
      final p3 = pt(a.$3, a.$1, a.$2);

      final quad = Path()
        ..moveTo(p0.dx, p0.dy)
        ..lineTo(p1.dx, p1.dy)
        ..lineTo(p2.dx, p2.dy)
        ..lineTo(p3.dx, p3.dy)
        ..close();

      final stripColor = (i >= 1 && i <= 8) ? woodTop : woodFront;
      canvas.drawPath(quad, Paint()..color = stripColor);
    }

    // 3c. Yakın yan yüz (u = +halfT) — incelen boyun ve yüzle tam yan profil
    final nearPath = Path()
      ..moveTo(
        pt(profile.first.$3, profile.first.$1, profile.first.$2).dx,
        pt(profile.first.$3, profile.first.$1, profile.first.$2).dy,
      );
    for (var i = 1; i < profile.length; i++) {
      final p = pt(profile[i].$3, profile[i].$1, profile[i].$2);
      nearPath.lineTo(p.dx, p.dy);
    }
    nearPath.close();
    canvas.drawPath(nearPath, Paint()..color = woodSide);

    // 3d. Yan yüz içinde kırpılmış ahşap kalas kaburgaları ve yele/baş detayı
    canvas.save();
    canvas.clipPath(nearPath);

    final ribPaint = Paint()
      ..color = isDark
          ? const Color(0xFF071E17).withValues(alpha: 0.62)
          : const Color(0xFF1E5644).withValues(alpha: 0.38)
      ..strokeWidth = 0.9;

    // Gövde dikey kalas çizgileri
    for (final rv in [-0.042, -0.024, -0.006, 0.012, 0.030]) {
      canvas.drawLine(
        pt(bodyHalfT, rv, 0.144),
        pt(bodyHalfT, rv + 0.004, 0.242),
        ribPaint,
      );
    }
    // Boyun yatay kalas kıvrımları
    for (final rz in [0.270, 0.300, 0.330, 0.358]) {
      canvas.drawLine(
        pt(0.015, 0.018, rz),
        pt(0.013, 0.072, rz - 0.014),
        ribPaint,
      );
    }
    // Yan yüzde koyu göz yarığı
    canvas.drawCircle(
      pt(headHalfT, 0.068, 0.356),
      (iso.halfW * 0.0055).clamp(1.1, 1.8),
      Paint()..color = isDark ? const Color(0xFF061B15) : const Color(0xFF1E5644),
    );
    canvas.restore();

    // 3e. Sırt detayları: enine ahşap kaburga çizgileri + omurga sırt kirişi + eyer/kapak çıkıntısı
    final backRibPaint = Paint()
      ..color = isDark
          ? const Color(0xFF0A2E23).withValues(alpha: 0.68)
          : const Color(0xFF1E5644).withValues(alpha: 0.32)
      ..strokeWidth = 0.9;
    for (final rv in [-0.042, -0.024, -0.006, 0.012]) {
      final rz = rv < -0.02 ? 0.232 : (rv < 0.005 ? 0.235 : 0.241);
      canvas.drawLine(
        pt(-bodyHalfT + 0.001, rv, rz),
        pt(bodyHalfT - 0.001, rv, rz),
        backRibPaint,
      );
    }
    // Sırt ortası ahşap omurga kirişi ve kapak detayı
    drawIsoBox(
      -0.007,
      -0.046,
      0.233,
      0.007,
      0.014,
      0.244,
      top: ropeColor.withValues(alpha: isDark ? 0.48 : 0.62),
      left: woodFront,
      right: woodSide,
    );
    // Sağrı üstü küçük ahşap eyer/kapak çıkıntısı
    drawIsoBox(
      -0.014,
      -0.044,
      0.232,
      0.014,
      -0.026,
      0.250,
      top: woodTop,
      left: woodFront,
      right: woodSide,
    );

    // 3f. Boyun sırtı dişli ahşap yele parçaları
    for (var i = 0; i < 4; i++) {
      final t = i / 3;
      final mv = 0.020 + t * 0.030;
      final mz = 0.268 + t * 0.104;
      drawIsoBox(
        -0.0045,
        mv - 0.005,
        mz,
        0.0045,
        mv + 0.005,
        mz + 0.017,
        top: ropeColor.withValues(alpha: isDark ? 0.68 : 0.78),
        left: woodTop,
        right: woodFront,
      );
    }

    // 3g. İnceltilmiş yüz detayları: iki ayrı sivri kulak, dikey kalas çizgileri, burun halatı ve göğüs kalkanı
    for (final earU in [-headHalfT + 0.0025, headHalfT - 0.0025]) {
      final earBaseL = pt(earU - 0.003, 0.058, 0.396);
      final earBaseR = pt(earU + 0.003, 0.066, 0.396);
      final earTip = pt(earU, 0.062, 0.424);
      canvas.drawPath(
        Path()
          ..moveTo(earBaseL.dx, earBaseL.dy)
          ..lineTo(earTip.dx, earTip.dy)
          ..lineTo(earBaseR.dx, earBaseR.dy)
          ..close(),
        Paint()..color = woodTop,
      );
    }

    // Yüzdeki dikey ahşap kalas dikişleri (inceltilmiş yüze göre 2-3 ince çizgi)
    final facePlankPaint = Paint()
      ..color = isDark
          ? const Color(0xFF071E17).withValues(alpha: 0.62)
          : const Color(0xFF1E5644).withValues(alpha: 0.34)
      ..strokeWidth = 0.8;
    for (final ratio in [-0.45, 0.0, 0.45]) {
      canvas.drawLine(
        pt(headHalfT * ratio, 0.068, 0.390),
        pt(muzzleHalfT * ratio, 0.096, 0.296),
        facePlankPaint,
      );
    }

    // Burun ve çene etrafını saran yatay dizgin/halat bandı
    final bridlePaint = Paint()
      ..color = ropeColor.withValues(alpha: isDark ? 0.72 : 0.82)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.15
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(
      Path()
        ..moveTo(
          pt(-muzzleHalfT, 0.088, 0.318).dx,
          pt(-muzzleHalfT, 0.088, 0.318).dy,
        )
        ..lineTo(
          pt(muzzleHalfT, 0.088, 0.318).dx,
          pt(muzzleHalfT, 0.088, 0.318).dy,
        )
        ..lineTo(
          pt(headHalfT, 0.066, 0.340).dx,
          pt(headHalfT, 0.066, 0.340).dy,
        ),
      bridlePaint,
    );

    // Ön göğüs kalkanı dikey kalas ve V-halat detayı
    canvas.drawLine(
      pt(0.0, 0.056, 0.252),
      pt(0.0, 0.044, 0.156),
      facePlankPaint,
    );
    canvas.drawPath(
      Path()
        ..moveTo(
          pt(-0.016, 0.056, 0.244).dx,
          pt(-0.016, 0.056, 0.244).dy,
        )
        ..lineTo(pt(0.0, 0.054, 0.194).dx, pt(0.0, 0.054, 0.194).dy)
        ..lineTo(
          pt(0.016, 0.056, 0.244).dx,
          pt(0.016, 0.056, 0.244).dy,
        ),
      Paint()
        ..color = ropeColor.withValues(alpha: isDark ? 0.45 : 0.58)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0,
    );
  }

  /// 2.5D izometrik Çimenlik Kalesi (Boğaz kıyısında yuvarlak burçlu, mazgallı
  /// kalın dış surlar, kemerli kale kapısı ve ortada mazgallı İç Kale).
  void _drawCimenlikCastle(
    Canvas canvas,
    IsoProjection iso,
    double u0,
    double v0,
    double u1,
    double v1,
  ) {
    final wallH = iso.halfH * 0.082;
    final wallThick = 0.014;
    final towerH = iso.halfH * 0.112;
    final towerR = (iso.halfW * 0.023).clamp(4.0, 6.0);

    final topTone =
        isDark ? const Color(0xFF288265) : const Color(0xFFECF8F2);
    final parapetDark =
        isDark ? const Color(0xFF16523F) : const Color(0xFFD0ECE0);
    final leftWall =
        isDark ? const Color(0xFF1D624C) : const Color(0xFFC5E5D6);
    final rightWall =
        isDark ? const Color(0xFF114132) : const Color(0xFF9ACBB5);
    final courtyardColor =
        isDark ? const Color(0xFF134635) : const Color(0xFFB7E4CE);
    final slitColor =
        isDark ? const Color(0xFF071E17) : const Color(0xFF1E4D3E);
    final edgeColor = isDark
        ? accent.withValues(alpha: 0.30)
        : AppColors.navy.withValues(alpha: 0.20);

    // 1. Binalarla aynı yönde sağ-alt izometrik düşen gölge
    final gR = iso.project(u1, v0);
    final gB = iso.project(u1, v1);
    final shadowShift = wallH * 0.42;
    canvas.drawPath(
      Path()
        ..moveTo(gR.dx, gR.dy)
        ..lineTo(gR.dx + shadowShift, gR.dy + shadowShift * 0.45)
        ..lineTo(gB.dx + shadowShift, gB.dy + shadowShift * 0.45)
        ..lineTo(gB.dx, gB.dy)
        ..close(),
      Paint()..color = Colors.black.withValues(alpha: isDark ? 0.34 : 0.14),
    );

    // 2. Kale avlusu zemini
    canvas.drawPath(
      _diamond(iso, u0, v0, u1, v1),
      Paint()..color = courtyardColor,
    );

    // Kalın 3D izometrik sur duvarı yardımcı fonksiyonu
    void drawThickWall(double wu0, double wv0, double wu1, double wv1) {
      final pL = iso.project(wu0, wv1);
      final pB = iso.project(wu1, wv1);
      final pR = iso.project(wu1, wv0);
      final tT = iso.project(wu0, wv0, wallH);
      final tR = iso.project(wu1, wv0, wallH);
      final tB = iso.project(wu1, wv1, wallH);
      final tL = iso.project(wu0, wv1, wallH);

      canvas.drawPath(
        Path()
          ..moveTo(pL.dx, pL.dy)
          ..lineTo(pB.dx, pB.dy)
          ..lineTo(tB.dx, tB.dy)
          ..lineTo(tL.dx, tL.dy)
          ..close(),
        Paint()..color = leftWall,
      );
      canvas.drawPath(
        Path()
          ..moveTo(pB.dx, pB.dy)
          ..lineTo(pR.dx, pR.dy)
          ..lineTo(tR.dx, tR.dy)
          ..lineTo(tB.dx, tB.dy)
          ..close(),
        Paint()..color = rightWall,
      );
      canvas.drawPath(
        Path()
          ..moveTo(tT.dx, tT.dy)
          ..lineTo(tR.dx, tR.dy)
          ..lineTo(tB.dx, tB.dy)
          ..lineTo(tL.dx, tL.dy)
          ..close(),
        Paint()..color = topTone,
      );
    }

    // 3. Arka köşe burcu ve arka kalın dış surlar
    _drawRoundBastion(
      canvas,
      iso.project(u0, v0),
      towerR,
      towerH,
      topTone,
      leftWall,
      rightWall,
      edgeColor,
    );
    drawThickWall(u0, v0, u1, v0 + wallThick);
    drawThickWall(u0, v0, u0 + wallThick, v1);

    // 4. Ortadaki yüksek dikdörtgen İç Kale (Keep) — mazgallı çatı ve ok yarıklarıyla
    final ku0 = u0 + (u1 - u0) * 0.25;
    final kv0 = v0 + (v1 - v0) * 0.25;
    final ku1 = u0 + (u1 - u0) * 0.73;
    final kv1 = v0 + (v1 - v0) * 0.71;
    final keepH = iso.halfH * 0.165;

    final kR = iso.project(ku1, kv0);
    final kB = iso.project(ku1, kv1);
    final kL = iso.project(ku0, kv1);
    final kTT = iso.project(ku0, kv0, keepH);
    final kTR = iso.project(ku1, kv0, keepH);
    final kTB = iso.project(ku1, kv1, keepH);
    final kTL = iso.project(ku0, kv1, keepH);

    // İç kale gölgesi (avluya düşen)
    final kShift = keepH * 0.20;
    canvas.drawPath(
      Path()
        ..moveTo(kR.dx, kR.dy)
        ..lineTo(kR.dx + kShift, kR.dy + kShift * 0.45)
        ..lineTo(kB.dx + kShift, kB.dy + kShift * 0.45)
        ..lineTo(kB.dx, kB.dy)
        ..close(),
      Paint()..color = Colors.black.withValues(alpha: isDark ? 0.30 : 0.14),
    );

    canvas.drawPath(
      Path()
        ..moveTo(kL.dx, kL.dy)
        ..lineTo(kB.dx, kB.dy)
        ..lineTo(kTB.dx, kTB.dy)
        ..lineTo(kTL.dx, kTL.dy)
        ..close(),
      Paint()..color = leftWall,
    );
    canvas.drawPath(
      Path()
        ..moveTo(kB.dx, kB.dy)
        ..lineTo(kR.dx, kR.dy)
        ..lineTo(kTR.dx, kTR.dy)
        ..lineTo(kTB.dx, kTB.dy)
        ..close(),
      Paint()..color = rightWall,
    );

    // İç kale çatısı ve içe gömülü teras (kale siperi hissi)
    final keepRoof = Path()
      ..moveTo(kTT.dx, kTT.dy)
      ..lineTo(kTR.dx, kTR.dy)
      ..lineTo(kTB.dx, kTB.dy)
      ..lineTo(kTL.dx, kTL.dy)
      ..close();
    canvas.drawPath(keepRoof, Paint()..color = topTone);
    canvas.drawPath(
      _diamond(
        iso,
        ku0 + 0.009,
        kv0 + 0.009,
        ku1 - 0.009,
        kv1 - 0.009,
        keepH,
      ),
      Paint()..color = parapetDark,
    );
    canvas.drawPath(
      keepRoof,
      Paint()
        ..color = edgeColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.8,
    );

    // İç kale duvarlarında dar mazgal / ok yarıkları
    final slitPaint = Paint()
      ..color = slitColor
      ..strokeWidth = 1.3
      ..strokeCap = StrokeCap.round;
    for (final t in [0.30, 0.55, 0.78]) {
      final lu = ku0 + (ku1 - ku0) * t;
      canvas.drawLine(
        iso.project(lu, kv1, keepH * 0.58),
        iso.project(lu, kv1, keepH * 0.74),
        slitPaint,
      );
      final rv = kv0 + (kv1 - kv0) * t;
      canvas.drawLine(
        iso.project(ku1, rv, keepH * 0.58),
        iso.project(ku1, rv, keepH * 0.74),
        slitPaint,
      );
    }

    // 5. Ön kalın dış surlar (v = v1 ve u = u1)
    drawThickWall(u0, v1 - wallThick, u1, v1);
    drawThickWall(u1 - wallThick, v0, u1, v1);

    // Ön-sağ surda kemerli kale kapısı
    final gateBase = iso.project(u1, v0 + (v1 - v0) * 0.72);
    canvas.drawRRect(
      RRect.fromRectAndCorners(
        Rect.fromCenter(
          center: Offset(gateBase.dx, gateBase.dy - wallH * 0.34),
          width: towerR * 0.95,
          height: wallH * 0.62,
        ),
        topLeft: Radius.circular(towerR * 0.5),
        topRight: Radius.circular(towerR * 0.5),
      ),
      Paint()..color = slitColor,
    );

    // 6. Yan ve ön köşe burçları (surlardan SONRA çizilir, böylece surlar burçları kesmez)
    _drawRoundBastion(
      canvas,
      iso.project(u0, v1),
      towerR,
      towerH,
      topTone,
      leftWall,
      rightWall,
      edgeColor,
    );
    _drawRoundBastion(
      canvas,
      iso.project(u1, v0),
      towerR,
      towerH,
      topTone,
      leftWall,
      rightWall,
      edgeColor,
    );
    _drawRoundBastion(
      canvas,
      iso.project((u0 + u1) * 0.5, v1),
      towerR * 0.88,
      towerH * 0.92,
      topTone,
      leftWall,
      rightWall,
      edgeColor,
    );
    _drawRoundBastion(
      canvas,
      iso.project(u1, v0 + (v1 - v0) * 0.42),
      towerR * 0.88,
      towerH * 0.92,
      topTone,
      leftWall,
      rightWall,
      edgeColor,
    );
    _drawRoundBastion(
      canvas,
      iso.project(u1, v1),
      towerR * 1.04,
      towerH * 1.04,
      topTone,
      leftWall,
      rightWall,
      edgeColor,
    );
  }

  void _drawRoundBastion(
    Canvas canvas,
    Offset base,
    double r,
    double h,
    Color topColor,
    Color leftColor,
    Color rightColor,
    Color edgeColor,
  ) {
    final ry = r * 0.50;
    final cylinderRect = Rect.fromLTWH(base.dx - r, base.dy - h, r * 2, h);
    final cylShader = LinearGradient(
      colors: [leftColor, rightColor],
      stops: const [0.32, 0.82],
    ).createShader(cylinderRect);

    // Silindirik burç gövdesi + pürüzsüz yuvarlak taban (kesik gölge yok)
    final bodyPath = Path()
      ..moveTo(base.dx - r, base.dy - h)
      ..lineTo(base.dx - r, base.dy)
      ..arcToPoint(
        Offset(base.dx + r, base.dy),
        radius: Radius.elliptical(r, ry),
        clockwise: false,
      )
      ..lineTo(base.dx + r, base.dy - h)
      ..close();
    canvas.drawPath(bodyPath, Paint()..shader = cylShader);

    // Burç üst dairesel terası
    final topRect = Rect.fromCenter(
      center: Offset(base.dx, base.dy - h),
      width: r * 2,
      height: r,
    );
    canvas.drawOval(topRect, Paint()..color = topColor);
    canvas.drawOval(
      topRect,
      Paint()
        ..color = edgeColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.65,
    );
  }

  /// 2.5D izometrik Osmanlı Camii (kare harim, silindirik kasnak, pürüzsüz 3D
  /// gölgeli kubbe, düzenli kemerli pencereler ve köşeye oturan şerefeli minare).
  void _drawMosque(Canvas canvas, IsoProjection iso, double cu, double cv) {
    final base = iso.project(cu, cv);
    final cx = base.dx;
    final baseY = base.dy;
    final unit = (iso.halfW * 0.11).clamp(18.0, 28.0);
    final bodyH = (iso.halfH * 0.20).clamp(20.0, 30.0);
    final rx = unit * 0.90;

    final topTone =
        isDark ? const Color(0xFF288265) : const Color(0xFFF3FBF7);
    final leftWall =
        isDark ? const Color(0xFF1E664F) : const Color(0xFFCDE9DC);
    final rightWall =
        isDark ? const Color(0xFF124535) : const Color(0xFFA1CEBA);
    final domeLight =
        isDark ? const Color(0xFF34D399) : const Color(0xFF10B981);
    final domeMid =
        isDark ? const Color(0xFF1F7A5C) : const Color(0xFF059669);
    final domeShade =
        isDark ? const Color(0xFF104232) : const Color(0xFF046C4E);
    final windowColor =
        isDark ? const Color(0xFF071E17) : const Color(0xFF1E4D3E);
    final edgeHighlight = isDark
        ? accent.withValues(alpha: 0.36)
        : AppColors.navy.withValues(alpha: 0.18);

    // 1. Harim + minare için tek parça birleşik izometrik düşen gölge
    final shadowPaint = Paint()
      ..color = Colors.black.withValues(alpha: isDark ? 0.34 : 0.14);
    final ry = rx * 0.50;
    final gR = Offset(cx + rx, baseY);
    final gB = Offset(cx, baseY + ry);
    final shadowShift = bodyH * 0.30;

    // 2. Minare koordinatları — caminin sağ-arka köşesine zeminden oturur
    final mx = cx + rx * 0.96;
    final my = baseY - rx * 0.20;
    final minW = (unit * 0.155).clamp(2.8, 4.4);
    final minBaseH = bodyH * 0.62;
    final minShaftTopY = my - bodyH * 2.15;

    final minRx = minW * 1.45;
    final minShadowShift = bodyH * 0.55;
    final minR = Offset(mx + minRx, my);

    // Tek birleşik gölge poligonu (harim + minare arası boşluksuz)
    canvas.drawPath(
      Path()
        ..moveTo(minR.dx, minR.dy)
        ..lineTo(minR.dx + minShadowShift, minR.dy + minShadowShift * 0.45)
        ..lineTo(gR.dx + minShadowShift * 0.72, gR.dy + minShadowShift * 0.36)
        ..lineTo(gR.dx + shadowShift, gR.dy + shadowShift * 0.45)
        ..lineTo(gB.dx + shadowShift, gB.dy + shadowShift * 0.45)
        ..lineTo(gB.dx, gB.dy)
        ..lineTo(gR.dx, gR.dy)
        ..close(),
      shadowPaint,
    );

    // Minare taş kaidesi (zemine sağlam oturur)
    _drawTowerPrism(
      canvas,
      cx: mx,
      baseY: my,
      rx: minW * 1.45,
      height: minBaseH,
      topColor: topTone,
      leftColor: leftWall,
      rightColor: rightWall,
    );

    // 3. Ana kare harim gövdesi
    _drawTowerPrism(
      canvas,
      cx: cx,
      baseY: baseY,
      rx: rx,
      height: bodyH,
      topColor: topTone,
      leftColor: leftWall,
      rightColor: rightWall,
      edgeColor: edgeHighlight,
    );

    // İki cephede simetrik, temiz kemerli camii pencereleri (2'şer adet)
    final winPaint = Paint()..color = windowColor;
    for (final side in [-1.0, 1.0]) {
      for (final slot in [0.32, 0.68]) {
        final wx = cx + side * rx * slot;
        final wy = baseY + (1 - slot) * rx * 0.46 - bodyH * 0.45;
        canvas.drawRRect(
          RRect.fromRectAndCorners(
            Rect.fromCenter(
              center: Offset(wx, wy),
              width: rx * 0.15,
              height: bodyH * 0.40,
            ),
            topLeft: Radius.circular(rx * 0.09),
            topRight: Radius.circular(rx * 0.09),
          ),
          winPaint,
        );
      }
    }

    // 4. Silindirik kubbe kasnağı + pürüzsüz 3D gölgeli yarım küre kubbe
    final roofCenterY = baseY - bodyH;
    final drumR = rx * 0.66;
    final drumH = bodyH * 0.24;
    final drumBottomY = roofCenterY + drumR * 0.08;
    final drumTopY = drumBottomY - drumH;

    // Silindirik kasnak gövdesi (sol aydınlık, sağ gölgeli)
    final drumRect = Rect.fromLTWH(cx - drumR, drumTopY, drumR * 2, drumH);
    canvas.drawRect(
      drumRect,
      Paint()
        ..shader = LinearGradient(
          colors: [leftWall, rightWall],
          stops: const [0.35, 0.85],
        ).createShader(drumRect),
    );
    // Kasnak alt elips kenarı
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(cx, drumBottomY),
        width: drumR * 2,
        height: drumR * 0.92,
      ),
      Paint()
        ..shader = LinearGradient(
          colors: [leftWall, rightWall],
          stops: const [0.35, 0.85],
        ).createShader(
          Rect.fromCenter(
            center: Offset(cx, drumBottomY),
            width: drumR * 2,
            height: drumR * 0.92,
          ),
        ),
    );
    // Kasnak üzerindeki küçük pencere noktaları
    for (final dx in [-drumR * 0.56, 0.0, drumR * 0.56]) {
      final dyOffset = (dx == 0.0) ? drumR * 0.18 : drumR * 0.06;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset(cx + dx, drumTopY + drumH * 0.55 + dyOffset),
            width: drumR * 0.14,
            height: drumH * 0.46,
          ),
          const Radius.circular(1.5),
        ),
        winPaint,
      );
    }

    // Kubbe (alt kenarı 2:1 izometrik elipsle kasnağa tam oturur, keskin bölünme yok)
    final domeW = drumR * 2.04;
    final domeRx = domeW * 0.5;
    final domeRy = domeRx * 0.46;
    final domeH = bodyH * 0.74;
    final domePath = Path()
      ..moveTo(cx - domeRx, drumTopY)
      ..cubicTo(
        cx - domeRx,
        drumTopY - domeH * 0.95,
        cx - domeRx * 0.30,
        drumTopY - domeH,
        cx,
        drumTopY - domeH,
      )
      ..cubicTo(
        cx + domeRx * 0.30,
        drumTopY - domeH,
        cx + domeRx,
        drumTopY - domeH * 0.95,
        cx + domeRx,
        drumTopY,
      )
      ..arcToPoint(
        Offset(cx - domeRx, drumTopY),
        radius: Radius.elliptical(domeRx, domeRy),
        clockwise: true,
      )
      ..close();

    final domeBounds = Rect.fromLTRB(
      cx - domeRx,
      drumTopY - domeH,
      cx + domeRx,
      drumTopY + domeRy,
    );
    canvas.drawPath(
      domePath,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-0.42, -0.45),
          radius: 1.05,
          colors: [domeLight, domeMid, domeShade],
          stops: const [0.0, 0.55, 1.0],
        ).createShader(domeBounds),
    );

    // Kubbe alemi
    canvas.drawLine(
      Offset(cx, drumTopY - domeH),
      Offset(cx, drumTopY - domeH - 5.5),
      Paint()
        ..color = topTone
        ..strokeWidth = 1.35
        ..strokeCap = StrokeCap.round,
    );

    // 5. Minare gövdesi, izometrik elips şerefe ve iki tonlu kurşun külah
    final shaftBottomY = my - minBaseH + minW * 0.4;
    final shaftRect = Rect.fromLTRB(
      mx - minW,
      minShaftTopY,
      mx + minW,
      shaftBottomY,
    );
    canvas.drawRect(
      shaftRect,
      Paint()
        ..shader = LinearGradient(
          colors: [leftWall, rightWall],
          stops: const [0.45, 0.75],
        ).createShader(shaftRect),
    );

    // İzometrik elips şerefe (balkon halkası)
    final serefeY = my - bodyH * 1.72;
    final serefeW = minW * 3.1;
    final serefeH = minW * 1.45;
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(mx, serefeY + 1.5),
        width: serefeW,
        height: serefeH,
      ),
      Paint()..color = rightWall,
    );
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(mx, serefeY),
        width: serefeW,
        height: serefeH,
      ),
      Paint()..color = topTone,
    );

    // İki tonlu sivri kurşun külah
    final kulahTopY = minShaftTopY - bodyH * 0.58;
    final kulahLeft = Path()
      ..moveTo(mx - minW * 1.05, minShaftTopY)
      ..lineTo(mx, kulahTopY)
      ..lineTo(mx, minShaftTopY + minW * 0.42)
      ..close();
    canvas.drawPath(kulahLeft, Paint()..color = domeLight);

    final kulahRight = Path()
      ..moveTo(mx, kulahTopY)
      ..lineTo(mx + minW * 1.05, minShaftTopY)
      ..lineTo(mx, minShaftTopY + minW * 0.42)
      ..close();
    canvas.drawPath(kulahRight, Paint()..color = domeMid);

    // Minare alemi
    canvas.drawLine(
      Offset(mx, kulahTopY),
      Offset(mx, kulahTopY - 4.0),
      Paint()
        ..color = topTone
        ..strokeWidth = 1.2
        ..strokeCap = StrokeCap.round,
    );
  }

  /// 2.5D izometrik Çanakkale Saat Kulesi (gerçek 5 katlı mimari:
  /// 1. Geniş kemerli zemin kat + korkuluklu balkon,
  /// 2. Büyük kemerli pencereli 2. kat + geniş korniş,
  /// 3. Sivri küçük pencereli 3. kat,
  /// 4. Büyük yuvarlak saat kadranlı 4. kat,
  /// 5. Çokgen çan köşkü + sivri soğan/dilimli kubbe).
  void _drawClockTower(Canvas canvas, IsoProjection iso, double cu, double cv) {
    final base = iso.project(cu, cv);
    final cx = base.dx;
    final baseY = base.dy;
    final unit = (iso.halfW * 0.092).clamp(15.0, 23.0);
    final totalH = (iso.halfH * 0.62).clamp(58.0, 86.0);

    // Zemin gölgesi
    final groundShadow = Path()
      ..moveTo(cx, baseY + unit * 0.48)
      ..lineTo(cx + unit * 1.35, baseY - unit * 0.04)
      ..lineTo(cx + unit * 0.85, baseY - unit * 0.38)
      ..lineTo(cx - unit * 0.56, baseY + unit * 0.10)
      ..close();
    canvas.drawPath(
      groundShadow,
      Paint()..color = Colors.black.withValues(alpha: isDark ? 0.44 : 0.18),
    );

    // Haritanın zümrüt renk temasıyla tam uyumlu anıtsal palet
    final topTone =
        isDark ? const Color(0xFF288265) : const Color(0xFFF3FBF7);
    final leftWall =
        isDark ? const Color(0xFF1E664F) : const Color(0xFFCDE9DC);
    final rightWall =
        isDark ? const Color(0xFF124535) : const Color(0xFFA1CEBA);
    final corniceTop =
        isDark ? const Color(0xFF319A78) : const Color(0xFFFFFFFF);
    final corniceLeft =
        isDark ? const Color(0xFF24755B) : const Color(0xFFB5DEC9);
    final corniceRight =
        isDark ? const Color(0xFF16503E) : const Color(0xFF8ABBA4);
    final recessColor =
        isDark ? const Color(0xFF071E17) : const Color(0xFF1E4D3E);
    final trimHighlight = isDark
        ? accent.withValues(alpha: 0.42)
        : AppColors.navy.withValues(alpha: 0.22);

    // --- 1. KAT: Geniş zemin kat (kemerli giriş + yan yuvarlak çeşme deliği) ---
    final floor1Rx = unit * 0.68;
    final floor1H = totalH * 0.23;
    _drawTowerPrism(
      canvas,
      cx: cx,
      baseY: baseY,
      rx: floor1Rx,
      height: floor1H,
      topColor: topTone,
      leftColor: leftWall,
      rightColor: rightWall,
      edgeColor: trimHighlight,
    );

    // Sağ-ön yüzde büyük yuvarlak kemerli kapı
    final doorCenter = Offset(cx + floor1Rx * 0.48, baseY - floor1H * 0.30);
    canvas.drawRRect(
      RRect.fromRectAndCorners(
        Rect.fromCenter(
          center: doorCenter,
          width: floor1Rx * 0.40,
          height: floor1H * 0.62,
        ),
        topLeft: Radius.circular(floor1Rx * 0.22),
        topRight: Radius.circular(floor1Rx * 0.22),
      ),
      Paint()..color = recessColor,
    );
    // Sol-ön yüzde küçük yuvarlak çeşme / pencere açıklığı
    canvas.drawCircle(
      Offset(cx - floor1Rx * 0.48, baseY - floor1H * 0.44),
      floor1Rx * 0.11,
      Paint()..color = recessColor,
    );

    // --- 1. KAT ÜSTÜ: Çıkıntılı Balkon Tablası ve Korkuluk ---
    final balconyY = baseY - floor1H;
    final balconyRx = unit * 0.78;
    final balconyH = totalH * 0.042;
    _drawTowerPrism(
      canvas,
      cx: cx,
      baseY: balconyY,
      rx: balconyRx,
      height: balconyH,
      topColor: corniceTop,
      leftColor: corniceLeft,
      rightColor: corniceRight,
      edgeColor: trimHighlight,
    );

    // Balkon korkuluğu (ince zümrüt tırabzan)
    final railY = balconyY - balconyH;
    final railH = totalH * 0.052;
    final railRy = balconyRx * 0.50;
    final railPaint = Paint()
      ..color = isDark
          ? accent.withValues(alpha: 0.62)
          : AppColors.deepBlue.withValues(alpha: 0.58)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0
      ..strokeJoin = StrokeJoin.round;

    final railTopPath = Path()
      ..moveTo(cx - balconyRx, railY - railH)
      ..lineTo(cx, railY + railRy - railH)
      ..lineTo(cx + balconyRx, railY - railH);
    canvas.drawPath(railTopPath, railPaint);
    // Köşe ve ara dikmeler
    for (final t in [0.0, 0.35, 0.7, 1.0]) {
      final lx = cx - balconyRx * (1 - t);
      final ly = railY + railRy * t;
      canvas.drawLine(Offset(lx, ly), Offset(lx, ly - railH), railPaint);
      final rxPos = cx + balconyRx * t;
      final ryPos = railY + railRy * (1 - t);
      canvas.drawLine(
        Offset(rxPos, ryPos),
        Offset(rxPos, ryPos - railH),
        railPaint,
      );
    }

    // --- 2. KAT: Büyük kemerli pencereli kat ---
    final floor2Y = balconyY - balconyH;
    final floor2Rx = unit * 0.56;
    final floor2H = totalH * 0.21;
    _drawTowerPrism(
      canvas,
      cx: cx,
      baseY: floor2Y,
      rx: floor2Rx,
      height: floor2H,
      topColor: topTone,
      leftColor: leftWall,
      rightColor: rightWall,
      edgeColor: trimHighlight,
    );

    // İki yüzde de uzun kemerli pencereler
    for (final dir in [-1.0, 1.0]) {
      canvas.drawRRect(
        RRect.fromRectAndCorners(
          Rect.fromCenter(
            center: Offset(
              cx + dir * floor2Rx * 0.46,
              floor2Y - floor2H * 0.42,
            ),
            width: floor2Rx * 0.26,
            height: floor2H * 0.58,
          ),
          topLeft: Radius.circular(floor2Rx * 0.14),
          topRight: Radius.circular(floor2Rx * 0.14),
        ),
        Paint()..color = recessColor,
      );
    }

    // 2. kat üstü geniş korniş
    final cornice2Y = floor2Y - floor2H;
    final cornice2H = totalH * 0.036;
    _drawTowerPrism(
      canvas,
      cx: cx,
      baseY: cornice2Y,
      rx: floor2Rx * 1.12,
      height: cornice2H,
      topColor: corniceTop,
      leftColor: corniceLeft,
      rightColor: corniceRight,
    );

    // --- 3. KAT: Küçük sivri pencereli ara kat ---
    final floor3Y = cornice2Y - cornice2H;
    final floor3Rx = unit * 0.48;
    final floor3H = totalH * 0.14;
    _drawTowerPrism(
      canvas,
      cx: cx,
      baseY: floor3Y,
      rx: floor3Rx,
      height: floor3H,
      topColor: topTone,
      leftColor: leftWall,
      rightColor: rightWall,
      edgeColor: trimHighlight,
    );

    for (final dir in [-1.0, 1.0]) {
      canvas.drawRRect(
        RRect.fromRectAndCorners(
          Rect.fromCenter(
            center: Offset(
              cx + dir * floor3Rx * 0.46,
              floor3Y - floor3H * 0.46,
            ),
            width: floor3Rx * 0.20,
            height: floor3H * 0.46,
          ),
          topLeft: Radius.circular(floor3Rx * 0.12),
          topRight: Radius.circular(floor3Rx * 0.12),
        ),
        Paint()..color = recessColor,
      );
    }

    // --- 4. KAT: Saat Kadranı Katı ---
    final floor4Y = floor3Y - floor3H;
    final floor4Rx = unit * 0.47;
    final floor4H = totalH * 0.155;
    _drawTowerPrism(
      canvas,
      cx: cx,
      baseY: floor4Y,
      rx: floor4Rx,
      height: floor4H,
      topColor: topTone,
      leftColor: leftWall,
      rightColor: rightWall,
      edgeColor: trimHighlight,
    );

    _drawClockDial(
      canvas,
      center: Offset(cx - floor4Rx * 0.48, floor4Y - floor4H * 0.46),
      rx: floor4Rx * 0.30,
      ry: floor4Rx * 0.34,
      tilt: 0.28,
    );
    _drawClockDial(
      canvas,
      center: Offset(cx + floor4Rx * 0.48, floor4Y - floor4H * 0.46),
      rx: floor4Rx * 0.30,
      ry: floor4Rx * 0.34,
      tilt: -0.28,
    );

    // 4. kat üstü çıkıntılı çatı kornişi
    final cornice4Y = floor4Y - floor4H;
    final cornice4H = totalH * 0.032;
    _drawTowerPrism(
      canvas,
      cx: cx,
      baseY: cornice4Y,
      rx: floor4Rx * 1.12,
      height: cornice4H,
      topColor: corniceTop,
      leftColor: corniceLeft,
      rightColor: corniceRight,
    );

    // --- 5. KAT: Çokgen Çan Köşkü (pencereli fener katı) ---
    final lanternY = cornice4Y - cornice4H;
    final lanternRx = unit * 0.33;
    final lanternH = totalH * 0.105;
    _drawTowerPrism(
      canvas,
      cx: cx,
      baseY: lanternY,
      rx: lanternRx,
      height: lanternH,
      topColor: topTone,
      leftColor: leftWall,
      rightColor: rightWall,
    );

    // Çan köşkü geniş dikey pencere açıklıkları
    for (final dir in [-1.0, 1.0]) {
      canvas.drawRect(
        Rect.fromCenter(
          center: Offset(
            cx + dir * lanternRx * 0.46,
            lanternY - lanternH * 0.46,
          ),
          width: lanternRx * 0.42,
          height: lanternH * 0.62,
        ),
        Paint()..color = recessColor,
      );
    }

    // --- TEPE: Çanakkale Saat Kulesi'nin karakteristik sivri ogee kubbesi ---
    final domeBaseY = lanternY - lanternH;
    final domeHalfW = lanternRx * 1.08;
    final domeH = totalH * 0.13;

    final domeLeft = Path()
      ..moveTo(cx - domeHalfW, domeBaseY)
      ..cubicTo(
        cx - domeHalfW * 0.95,
        domeBaseY - domeH * 0.58,
        cx - domeHalfW * 0.22,
        domeBaseY - domeH * 0.72,
        cx,
        domeBaseY - domeH,
      )
      ..lineTo(cx, domeBaseY + domeHalfW * 0.42)
      ..close();
    canvas.drawPath(domeLeft, Paint()..color = corniceTop);

    final domeRight = Path()
      ..moveTo(cx, domeBaseY - domeH)
      ..cubicTo(
        cx + domeHalfW * 0.22,
        domeBaseY - domeH * 0.72,
        cx + domeHalfW * 0.95,
        domeBaseY - domeH * 0.58,
        cx + domeHalfW,
        domeBaseY,
      )
      ..lineTo(cx, domeBaseY + domeHalfW * 0.42)
      ..close();
    canvas.drawPath(domeRight, Paint()..color = corniceRight);

    // Kubbe orta sırt çizgisi
    canvas.drawLine(
      Offset(cx, domeBaseY - domeH),
      Offset(cx, domeBaseY + domeHalfW * 0.42),
      Paint()
        ..color = trimHighlight
        ..strokeWidth = 0.85,
    );
  }

  void _drawClockDial(
    Canvas canvas, {
    required Offset center,
    required double rx,
    required double ry,
    required double tilt,
  }) {
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.transform(
      (Matrix4.identity()..setEntry(1, 0, tilt)).storage,
    );
    canvas.drawOval(
      Rect.fromCenter(center: Offset.zero, width: rx * 2, height: ry * 2),
      Paint()
        ..color = isDark ? const Color(0xFFA7F3D0) : const Color(0xFFF3FBF7),
    );
    canvas.drawOval(
      Rect.fromCenter(center: Offset.zero, width: rx * 2, height: ry * 2),
      Paint()
        ..color = const Color(0xFF06291F)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.85,
    );
    final handPaint = Paint()
      ..color = const Color(0xFF06291F)
      ..strokeWidth = 0.95
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(Offset.zero, Offset(-rx * 0.40, -ry * 0.35), handPaint);
    canvas.drawLine(Offset.zero, Offset(rx * 0.50, -ry * 0.42), handPaint);
    canvas.restore();
  }

  void _drawTowerPrism(
    Canvas canvas, {
    required double cx,
    required double baseY,
    required double rx,
    required double height,
    required Color topColor,
    required Color leftColor,
    required Color rightColor,
    Color? edgeColor,
  }) {
    final ry = rx * 0.50;
    final gL = Offset(cx - rx, baseY);
    final gB = Offset(cx, baseY + ry);
    final gR = Offset(cx + rx, baseY);

    final tT = Offset(cx, baseY - ry - height);
    final tR = Offset(cx + rx, baseY - height);
    final tB = Offset(cx, baseY + ry - height);
    final tL = Offset(cx - rx, baseY - height);

    final leftFace = Path()
      ..moveTo(gL.dx, gL.dy)
      ..lineTo(gB.dx, gB.dy)
      ..lineTo(tB.dx, tB.dy)
      ..lineTo(tL.dx, tL.dy)
      ..close();
    canvas.drawPath(leftFace, Paint()..color = leftColor);

    final rightFace = Path()
      ..moveTo(gB.dx, gB.dy)
      ..lineTo(gR.dx, gR.dy)
      ..lineTo(tR.dx, tR.dy)
      ..lineTo(tB.dx, tB.dy)
      ..close();
    canvas.drawPath(rightFace, Paint()..color = rightColor);

    final topFace = Path()
      ..moveTo(tT.dx, tT.dy)
      ..lineTo(tR.dx, tR.dy)
      ..lineTo(tB.dx, tB.dy)
      ..lineTo(tL.dx, tL.dy)
      ..close();
    canvas.drawPath(topFace, Paint()..color = topColor);

    if (edgeColor != null) {
      canvas.drawPath(
        topFace,
        Paint()
          ..color = edgeColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.65,
      );
    }
  }

  void _drawBuilding(Canvas canvas, IsoProjection iso, _IsoBuilding b) {
    final h = iso.halfH * b.heightFactor;

    final gR = iso.project(b.u1, b.v0);
    final gB = iso.project(b.u1, b.v1);
    final gL = iso.project(b.u0, b.v1);

    final tT = iso.project(b.u0, b.v0, h);
    final tR = iso.project(b.u1, b.v0, h);
    final tB = iso.project(b.u1, b.v1, h);
    final tL = iso.project(b.u0, b.v1, h);

    // Hafif zemin gölgesi
    final shadowShift = h * 0.22;
    final shadowPath = Path()
      ..moveTo(gR.dx, gR.dy)
      ..lineTo(gR.dx + shadowShift, gR.dy + shadowShift * 0.45)
      ..lineTo(gB.dx + shadowShift, gB.dy + shadowShift * 0.45)
      ..lineTo(gB.dx, gB.dy)
      ..close();
    canvas.drawPath(
      shadowPath,
      Paint()..color = Colors.black.withValues(alpha: isDark ? 0.34 : 0.14),
    );

    final roofColor = b.isAccentRoof
        ? (isDark ? const Color(0xFF1F6E55) : const Color(0xFFD6F3E7))
        : (isDark ? const Color(0xFF1A5A46) : const Color(0xFFF6FCF9));
    final leftWallColor = b.isAccentRoof
        ? (isDark ? const Color(0xFF15513E) : const Color(0xFFB3E3CF))
        : (isDark ? const Color(0xFF124234) : const Color(0xFFD5EBE0));
    final rightWallColor = b.isAccentRoof
        ? (isDark ? const Color(0xFF0E3A2C) : const Color(0xFF8ECBB4))
        : (isDark ? const Color(0xFF0B2D23) : const Color(0xFFB3D7C7));

    final leftFace = Path()
      ..moveTo(gL.dx, gL.dy)
      ..lineTo(gB.dx, gB.dy)
      ..lineTo(tB.dx, tB.dy)
      ..lineTo(tL.dx, tL.dy)
      ..close();
    canvas.drawPath(leftFace, Paint()..color = leftWallColor);

    final rightFace = Path()
      ..moveTo(gB.dx, gB.dy)
      ..lineTo(gR.dx, gR.dy)
      ..lineTo(tR.dx, tR.dy)
      ..lineTo(tB.dx, tB.dy)
      ..close();
    canvas.drawPath(rightFace, Paint()..color = rightWallColor);

    final roofFace = Path()
      ..moveTo(tT.dx, tT.dy)
      ..lineTo(tR.dx, tR.dy)
      ..lineTo(tB.dx, tB.dy)
      ..lineTo(tL.dx, tL.dy)
      ..close();
    canvas.drawPath(roofFace, Paint()..color = roofColor);

    final edgePaint = Paint()
      ..color = isDark
          ? accent.withValues(alpha: 0.22)
          : AppColors.navy.withValues(alpha: 0.14)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.7;
    canvas.drawPath(roofFace, edgePaint);

    // Cephe pencereleri
    final windowColor = isDark
        ? accent.withValues(alpha: 0.34)
        : AppColors.navy.withValues(alpha: 0.24);
    final winPaint = Paint()..color = windowColor;

    for (var f = 0; f < b.floors; f++) {
      final z0 = h * (0.18 + (f / b.floors) * 0.70);
      final z1 = z0 + h * (0.38 / b.floors);
      for (var c = 0; c < b.cols; c++) {
        final t0 = 0.16 + (c / b.cols) * 0.68;
        final t1 = t0 + (0.42 / b.cols);

        final lu0 = b.u0 + (b.u1 - b.u0) * t0;
        final lu1 = b.u0 + (b.u1 - b.u0) * t1;
        final lw = Path()
          ..moveTo(iso.project(lu0, b.v1, z0).dx, iso.project(lu0, b.v1, z0).dy)
          ..lineTo(iso.project(lu1, b.v1, z0).dx, iso.project(lu1, b.v1, z0).dy)
          ..lineTo(iso.project(lu1, b.v1, z1).dx, iso.project(lu1, b.v1, z1).dy)
          ..lineTo(iso.project(lu0, b.v1, z1).dx, iso.project(lu0, b.v1, z1).dy)
          ..close();
        canvas.drawPath(lw, winPaint);

        final rv0 = b.v0 + (b.v1 - b.v0) * t0;
        final rv1 = b.v0 + (b.v1 - b.v0) * t1;
        final rw = Path()
          ..moveTo(iso.project(b.u1, rv0, z0).dx, iso.project(b.u1, rv0, z0).dy)
          ..lineTo(iso.project(b.u1, rv1, z0).dx, iso.project(b.u1, rv1, z0).dy)
          ..lineTo(iso.project(b.u1, rv1, z1).dx, iso.project(b.u1, rv1, z1).dy)
          ..lineTo(iso.project(b.u1, rv0, z1).dx, iso.project(b.u1, rv0, z1).dy)
          ..close();
        canvas.drawPath(rw, winPaint);
      }
    }
  }

  void _drawTree(Canvas canvas, IsoProjection iso, _IsoTree tree) {
    final base = iso.project(tree.u, tree.v);
    final r = (iso.halfW * 0.025 * tree.scale).clamp(3.6, 7.0);

    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(base.dx + 1.5, base.dy + 0.5),
        width: r * 2.1,
        height: r * 1.0,
      ),
      Paint()..color = Colors.black.withValues(alpha: isDark ? 0.32 : 0.16),
    );

    canvas.drawLine(
      base,
      Offset(base.dx, base.dy - r * 1.1),
      Paint()
        ..color = isDark ? const Color(0xFF0A261E) : const Color(0xFF5C4B3B)
        ..strokeWidth = 1.6
        ..strokeCap = StrokeCap.round,
    );

    final crownCenter = Offset(base.dx, base.dy - r * 1.5);
    canvas.drawCircle(
      crownCenter,
      r,
      Paint()
        ..color = isDark ? const Color(0xFF156E4E) : const Color(0xFF10B981),
    );
    canvas.drawCircle(
      Offset(crownCenter.dx - r * 0.25, crownCenter.dy - r * 0.25),
      r * 0.45,
      Paint()
        ..color = isDark
            ? const Color(0xFF34D399).withValues(alpha: 0.65)
            : const Color(0xFF6EE7B7).withValues(alpha: 0.85),
    );
  }

  Path _diamond(
    IsoProjection iso,
    double u0,
    double v0,
    double u1,
    double v1, [
    double z = 0,
  ]) {
    final p0 = iso.project(u0, v0, z);
    final p1 = iso.project(u1, v0, z);
    final p2 = iso.project(u1, v1, z);
    final p3 = iso.project(u0, v1, z);
    return Path()
      ..moveTo(p0.dx, p0.dy)
      ..lineTo(p1.dx, p1.dy)
      ..lineTo(p2.dx, p2.dy)
      ..lineTo(p3.dx, p3.dy)
      ..close();
  }

  void _drawDashedIsoLine(
    Canvas canvas,
    IsoProjection iso,
    double u0,
    double v0,
    double u1,
    double v1,
    Paint paint,
  ) {
    final a = iso.project(u0, v0);
    final b = iso.project(u1, v1);
    final path = Path()
      ..moveTo(a.dx, a.dy)
      ..lineTo(b.dx, b.dy);
    const dashLen = 5.5;
    const gapLen = 5.5;
    for (final metric in path.computeMetrics()) {
      var d = 0.0;
      while (d < metric.length) {
        final next = math.min(d + dashLen, metric.length);
        canvas.drawPath(metric.extractPath(d, next), paint);
        d += dashLen + gapLen;
      }
    }
  }
}
