import 'package:flutter/material.dart';

import '../models/historical_place.dart';

/// Harita pinleri ve kartlarda kullanılan yapıya özel sembol bileşeni.
class PlaceSymbol extends StatelessWidget {
  const PlaceSymbol({
    super.key,
    required this.type,
    this.size = 24,
    this.color = Colors.white,
  });

  final PlaceSymbolType type;
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    switch (type) {
      case PlaceSymbolType.trojanHorse:
        return SizedBox(
          width: size,
          height: size,
          child: CustomPaint(
            painter: _TrojanHorsePainter(color: color),
          ),
        );
      case PlaceSymbolType.clockTower:
        return SizedBox(
          width: size,
          height: size,
          child: CustomPaint(
            painter: _ClockTowerPainter(color: color),
          ),
        );
      case PlaceSymbolType.mosque:
        return Icon(Icons.mosque_rounded, size: size, color: color);
      case PlaceSymbolType.bazaar:
        return Icon(Icons.storefront_rounded, size: size, color: color);
      case PlaceSymbolType.castle:
        return Icon(Icons.castle_rounded, size: size, color: color);
    }
  }
}

/// Truva Atı için özel vektör silüet çizimi.
class _TrojanHorsePainter extends CustomPainter {
  const _TrojanHorsePainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final fillPaint = Paint()
      ..color = color
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;

    final strokePaint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = (w * 0.08).clamp(1.2, 2.6)
      ..strokeCap = StrokeCap.round
      ..isAntiAlias = true;

    // Gövde, boyun ve baş silüeti
    final body = Path()
      // Arka sol bacak üstünden başla
      ..moveTo(w * 0.24, h * 0.56)
      // Sırt hattı
      ..lineTo(w * 0.56, h * 0.52)
      // Boyun ön / ense
      ..lineTo(w * 0.68, h * 0.22)
      // Kulak
      ..lineTo(w * 0.72, h * 0.14)
      ..lineTo(w * 0.77, h * 0.22)
      // Burun
      ..lineTo(w * 0.90, h * 0.30)
      ..lineTo(w * 0.86, h * 0.38)
      ..lineTo(w * 0.74, h * 0.36)
      // Göğüs
      ..lineTo(w * 0.72, h * 0.58)
      // Ön bacaklar
      ..lineTo(w * 0.76, h * 0.78)
      ..lineTo(w * 0.67, h * 0.78)
      ..lineTo(w * 0.62, h * 0.62)
      // Karın altı
      ..lineTo(w * 0.37, h * 0.62)
      // Arka bacaklar
      ..lineTo(w * 0.32, h * 0.78)
      ..lineTo(w * 0.22, h * 0.78)
      ..lineTo(w * 0.24, h * 0.56)
      ..close();

    canvas.drawPath(body, fillPaint);

    // Kuyruk
    final tail = Path()
      ..moveTo(w * 0.24, h * 0.54)
      ..quadraticBezierTo(w * 0.12, h * 0.56, w * 0.14, h * 0.70);
    canvas.drawPath(tail, strokePaint);

    // Kaide (ahşap altlık)
    canvas.drawLine(
      Offset(w * 0.16, h * 0.82),
      Offset(w * 0.84, h * 0.82),
      strokePaint,
    );

    // Tekerlekler (Truva Atı simgesi)
    final wheelRadius = w * 0.065;
    canvas.drawCircle(Offset(w * 0.30, h * 0.89), wheelRadius, fillPaint);
    canvas.drawCircle(Offset(w * 0.70, h * 0.89), wheelRadius, fillPaint);
  }

  @override
  bool shouldRepaint(covariant _TrojanHorsePainter oldDelegate) =>
      oldDelegate.color != color;
}

/// Çanakkale Saat Kulesi için özel vektör çizimi.
class _ClockTowerPainter extends CustomPainter {
  const _ClockTowerPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final fillPaint = Paint()
      ..color = color
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;

    // Sivri kubbe/çatı
    final roof = Path()
      ..moveTo(w * 0.50, h * 0.08)
      ..lineTo(w * 0.34, h * 0.26)
      ..lineTo(w * 0.66, h * 0.26)
      ..close();
    canvas.drawPath(roof, fillPaint);

    // Saat katı ve kule gövdesi (yukarı daralan)
    final tower = Path()
      ..moveTo(w * 0.34, h * 0.28)
      ..lineTo(w * 0.66, h * 0.28)
      ..lineTo(w * 0.72, h * 0.90)
      ..lineTo(w * 0.28, h * 0.90)
      ..close();
    canvas.drawPath(tower, fillPaint);

    // Taban çizgisi
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.22, h * 0.88, w * 0.56, h * 0.07),
        const Radius.circular(2),
      ),
      fillPaint,
    );

    // Saat kadranı kesiti (kontrast)
    final dialCut = Paint()
      ..color = Colors.black.withValues(alpha: 0.28)
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;
    canvas.drawCircle(Offset(w * 0.50, h * 0.44), w * 0.10, dialCut);

    // Akrep / yelkovan
    final hands = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = (w * 0.05).clamp(1.0, 2.0)
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(
      Offset(w * 0.50, h * 0.44),
      Offset(w * 0.50, h * 0.37),
      hands,
    );
    canvas.drawLine(
      Offset(w * 0.50, h * 0.44),
      Offset(w * 0.56, h * 0.44),
      hands,
    );
  }

  @override
  bool shouldRepaint(covariant _ClockTowerPainter oldDelegate) =>
      oldDelegate.color != color;
}
