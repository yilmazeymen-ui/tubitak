import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Ana sayfanın üst bölümünden en altına kadar arka planda hafifçe süzülen,
/// dikkat dağıtmayan kesikli yürüyüş yolu katmanı.
class HomeBackgroundPathLayer extends StatelessWidget {
  const HomeBackgroundPathLayer({
    super.key,
    required this.isWide,
    required this.startY,
    required this.child,
  });

  final bool isWide;
  final double startY;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final baseColor =
        palette.isDark ? palette.skyAccent : AppColors.primaryBlue;

    return Stack(
      children: [
        Positioned.fill(
          child: IgnorePointer(
            child: RepaintBoundary(
              child: CustomPaint(
                key: const ValueKey('home_background_path_paint'),
                painter: HomeBackgroundPathPainter(
                  color: baseColor,
                  isDark: palette.isDark,
                  isWide: isWide,
                  startY: startY,
                ),
              ),
            ),
          ),
        ),
        child,
      ],
    );
  }
}

/// Sayfa boyunca 6 büyük ve 6 küçük sinüs/kosinüs dalgasının hem X hem Y ekseninde
/// birleşimiyle hazine haritası gibi yukarı-aşağı kıvrılan kesikli arka plan yol çizicisi.
class HomeBackgroundPathPainter extends CustomPainter {
  const HomeBackgroundPathPainter({
    required this.color,
    required this.isDark,
    required this.isWide,
    required this.startY,
  });

  final Color color;
  final bool isDark;
  final bool isWide;
  final double startY;

  /// Yumuşak sınır sıkıştırması: dalgalar üst üste bindiğinde kenara çarpmadan
  /// (-1, 1) aralığında doğal biçimde kıvrılır.
  static double _tanh(double x) {
    final clamped = x.clamp(-10.0, 10.0);
    final e2x = math.exp(2.0 * clamped);
    return (e2x - 1.0) / (e2x + 1.0);
  }

  /// Başlangıç ve bitiş uçlarında Y sapmasını sıfıra yumuşakça sönümleyen zarf.
  static double _edgeEnvelope(double t, double span) {
    final fade = math.min(260.0, span * 0.16);
    if (fade <= 0) return 0.0;
    final startRatio = (t / fade).clamp(0.0, 1.0);
    final endRatio = ((span - t) / fade).clamp(0.0, 1.0);
    final a = startRatio * startRatio * (3.0 - 2.0 * startRatio);
    final b = endRatio * endRatio * (3.0 - 2.0 * endRatio);
    return math.min(a, b);
  }

  /// X ve Y eksenlerinde 6 büyük + 6 küçük sin/cos dalgasının parametrik birleşimi:
  /// yol yalnızca aşağı inmez; hazine haritası gibi yer yer yukarı doğru da kıvrılır.
  Offset _samplePoint(double t, double span, double width, double topY) {
    final s = isWide ? t : t * 1.16;

    // --- X ekseni: 6 büyük + 6 küçük sin/cos dalgası ---
    final largeX =
        0.36 * math.sin(s * 0.00145 + 0.40) +
        0.30 * math.cos(s * 0.00235 + 1.85) +
        0.24 * math.sin(s * 0.00360 + 4.10) +
        0.20 * math.cos(s * 0.00495 + 0.95) +
        0.17 * math.sin(s * 0.00640 + 2.70) +
        0.14 * math.cos(s * 0.00810 + 5.20);

    final smallX =
        0.115 * math.sin(s * 0.0116 + 1.15) +
        0.095 * math.cos(s * 0.0149 + 3.40) +
        0.075 * math.sin(s * 0.0185 + 0.65) +
        0.060 * math.cos(s * 0.0221 + 4.80) +
        0.046 * math.sin(s * 0.0258 + 2.25) +
        0.036 * math.cos(s * 0.0295 + 5.65);

    final normX = _tanh((largeX + smallX) * 1.45);
    final maxHalfSwing = isWide ? 0.42 : 0.41;
    final x = width * (0.50 + normX * maxHalfSwing);

    // --- Y ekseni: 6 büyük + 6 küçük sin/cos dalgası (yukarı tırmanışlı kavisler) ---
    final largeY =
        112.0 * math.sin(s * 0.00210 + 0.70) +
        96.0 * math.cos(s * 0.00340 + 2.40) +
        84.0 * math.sin(s * 0.00510 + 4.50) +
        72.0 * math.cos(s * 0.00720 + 1.25) +
        60.0 * math.sin(s * 0.00950 + 3.10) +
        50.0 * math.cos(s * 0.01220 + 5.45);

    final smallY =
        36.0 * math.sin(s * 0.0156 + 0.90) +
        29.0 * math.cos(s * 0.0193 + 3.75) +
        23.0 * math.sin(s * 0.0234 + 1.95) +
        18.0 * math.cos(s * 0.0278 + 5.10) +
        13.0 * math.sin(s * 0.0324 + 2.60) +
        9.0 * math.cos(s * 0.0372 + 4.30);

    final yScale = isWide ? 0.82 : 0.62;
    final env = _edgeEnvelope(t, span);
    final rawY = topY + t + (largeY + smallY) * yScale * env;
    final y = rawY.clamp(topY, topY + span);

    return Offset(x, y);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    if (w <= 0 || h <= startY + 120) return;

    final topY = startY.clamp(0.0, h);
    final bottomY = (h - (isWide ? 36.0 : 28.0)).clamp(topY + 80.0, h);
    final span = bottomY - topY;

    // Eğriyi sık adımlarla örnekleyip orta nokta kuadratik eğrileriyle pürüzsüzleştir
    const stepT = 10.0;
    final steps = math.max(16, (span / stepT).ceil());
    final dt = span / steps;

    final points = List<Offset>.generate(steps + 1, (i) {
      return _samplePoint(dt * i, span, w, topY);
    });

    final path = Path()..moveTo(points.first.dx, points.first.dy);
    for (var i = 1; i < points.length - 1; i++) {
      final curr = points[i];
      final next = points[i + 1];
      final midX = (curr.dx + next.dx) * 0.5;
      final midY = (curr.dy + next.dy) * 0.5;
      path.quadraticBezierTo(curr.dx, curr.dy, midX, midY);
    }
    path.lineTo(points.last.dx, points.last.dy);

    final metrics = path.computeMetrics().toList(growable: false);
    if (metrics.isEmpty) return;
    final metric = metrics.first;
    final totalLength = metric.length;
    if (totalLength <= 40) return;

    // Yol boyunca doğal aralıklarla küçük durak noktaları (başlangıç, ara noktalar, bitiş)
    final waypoints = <Offset>[points.first];
    final dotSpacing = isWide ? 660.0 : 480.0;
    var cursor = dotSpacing * 0.82;
    var dotIdx = 0;
    while (cursor < totalLength - dotSpacing * 0.55) {
      final tangent = metric.getTangentForOffset(cursor);
      if (tangent != null) {
        waypoints.add(tangent.position);
      }
      // Noktalar arası mesafeyi hafifçe değiştirerek tekdüzelikten kaçın
      final factor = (dotIdx % 3 == 0)
          ? 1.18
          : (dotIdx % 3 == 1 ? 0.86 : 1.04);
      cursor += dotSpacing * factor;
      dotIdx++;
    }
    waypoints.add(points.last);

    final baseAlpha = isDark ? 0.16 : 0.14;
    final dashPaint = Paint()
      ..color = color.withValues(alpha: baseAlpha)
      ..style = PaintingStyle.stroke
      ..strokeWidth = isWide ? 3.5 : 2.8
      ..strokeCap = StrokeCap.round;

    final dashLength = isWide ? 14.5 : 11.5;
    final dashGap = isWide ? 12.0 : 10.0;
    final dotClearance = isWide ? 15.0 : 12.0;
    final dotClearanceSq = dotClearance * dotClearance;

    bool isNearWaypoint(Offset pt) {
      for (final wp in waypoints) {
        final dx = pt.dx - wp.dx;
        final dy = pt.dy - wp.dy;
        if (dx * dx + dy * dy < dotClearanceSq) {
          return true;
        }
      }
      return false;
    }

    var distance = dotClearance;
    final endLimit = math.max(dotClearance, totalLength - dotClearance);
    while (distance < endLimit) {
      final next = math.min(distance + dashLength, endLimit);
      final mid = (distance + next) * 0.5;
      final tangent = metric.getTangentForOffset(mid);
      if (tangent != null && !isNearWaypoint(tangent.position)) {
        canvas.drawPath(metric.extractPath(distance, next), dashPaint);
      }
      distance += dashLength + dashGap;
    }

    // Küçük ve hafif durak noktaları
    final dotFillPaint = Paint()
      ..color = color.withValues(alpha: (baseAlpha * 1.2).clamp(0.0, 1.0))
      ..style = PaintingStyle.fill;

    final dotHaloPaint = Paint()
      ..color = color.withValues(alpha: baseAlpha * 0.55)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.3;

    final dotRadius = isWide ? 4.8 : 3.8;
    final haloRadius = isWide ? 9.4 : 7.4;

    for (final wp in waypoints) {
      canvas.drawCircle(wp, haloRadius, dotHaloPaint);
      canvas.drawCircle(wp, dotRadius, dotFillPaint);
    }
  }

  @override
  bool shouldRepaint(covariant HomeBackgroundPathPainter oldDelegate) {
    return oldDelegate.color != color ||
        oldDelegate.isDark != isDark ||
        oldDelegate.isWide != isWide ||
        oldDelegate.startY != startY;
  }
}
