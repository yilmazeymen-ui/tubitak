import 'package:flutter/material.dart';

import '../models/historical_place.dart';

/// Harita pinleri, sembol şeridi ve detay kartlarında kullanılan
/// profesyonel mimari vektör sembol bileşeni.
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
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: switch (type) {
          PlaceSymbolType.trojanHorse => _TrojanHorsePainter(color: color),
          PlaceSymbolType.clockTower => _ClockTowerPainter(color: color),
          PlaceSymbolType.mosque => _MosquePainter(color: color),
          PlaceSymbolType.bazaar => _BazaarPainter(color: color),
          PlaceSymbolType.castle => _CastlePainter(color: color),
        },
      ),
    );
  }
}

/// 1. Truva Atı — yumuşak Bézier kıvrımlı, tekerlekli kaideli profesyonel silüet.
class _TrojanHorsePainter extends CustomPainter {
  const _TrojanHorsePainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final fill = Paint()
      ..color = color
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;

    final softDetail = Paint()
      ..color = color.withValues(alpha: 0.45)
      ..style = PaintingStyle.stroke
      ..strokeWidth = (w * 0.055).clamp(1.0, 2.0)
      ..strokeCap = StrokeCap.round
      ..isAntiAlias = true;

    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = (w * 0.068).clamp(1.2, 2.4)
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..isAntiAlias = true;

    // Zarif kavisli at gövdesi, boyun ve baş
    final horse = Path()
      ..moveTo(w * 0.22, h * 0.50)
      // Sırt eğrisi
      ..quadraticBezierTo(w * 0.39, h * 0.48, w * 0.53, h * 0.45)
      // Dik ve güçlü boyun / yele hattı
      ..cubicTo(w * 0.56, h * 0.32, w * 0.62, h * 0.20, w * 0.69, h * 0.14)
      // Kulak
      ..lineTo(w * 0.72, h * 0.09)
      ..lineTo(w * 0.76, h * 0.17)
      // Alın ve burun ucu
      ..quadraticBezierTo(w * 0.85, h * 0.20, w * 0.89, h * 0.28)
      ..quadraticBezierTo(w * 0.90, h * 0.34, w * 0.84, h * 0.36)
      // Çene altı
      ..lineTo(w * 0.75, h * 0.34)
      // Göğüs eğrisi
      ..quadraticBezierTo(w * 0.73, h * 0.47, w * 0.72, h * 0.56)
      // Ön bacak
      ..lineTo(w * 0.75, h * 0.77)
      ..lineTo(w * 0.66, h * 0.77)
      ..lineTo(w * 0.61, h * 0.60)
      // Karın altı
      ..quadraticBezierTo(w * 0.48, h * 0.61, w * 0.37, h * 0.60)
      // Arka bacak
      ..lineTo(w * 0.32, h * 0.77)
      ..lineTo(w * 0.23, h * 0.77)
      ..lineTo(w * 0.26, h * 0.58)
      ..quadraticBezierTo(w * 0.22, h * 0.55, w * 0.22, h * 0.50)
      ..close();

    canvas.drawPath(horse, fill);

    // Kuyruk kıvrımı
    final tail = Path()
      ..moveTo(w * 0.23, h * 0.50)
      ..cubicTo(w * 0.12, h * 0.51, w * 0.10, h * 0.61, w * 0.14, h * 0.69);
    canvas.drawPath(tail, stroke);

    // Yele çizgisi (ince derinlik vurgusu)
    final mane = Path()
      ..moveTo(w * 0.56, h * 0.40)
      ..quadraticBezierTo(w * 0.58, h * 0.27, w * 0.66, h * 0.17);
    canvas.drawPath(mane, softDetail);

    // Tekerlekli ahşap kaide
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.15, h * 0.77, w * 0.70, h * 0.065),
        Radius.circular(w * 0.03),
      ),
      fill,
    );

    final wheelR = w * 0.062;
    canvas.drawCircle(Offset(w * 0.29, h * 0.89), wheelR, fill);
    canvas.drawCircle(Offset(w * 0.71, h * 0.89), wheelR, fill);
  }

  @override
  bool shouldRepaint(covariant _TrojanHorsePainter oldDelegate) =>
      oldDelegate.color != color;
}

/// 2. Çanakkale Saat Kulesi — kademeli Osmanlı taş kulesi, saat kadranı ve çeşme kemeri.
class _ClockTowerPainter extends CustomPainter {
  const _ClockTowerPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final fill = Paint()
      ..color = color
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;

    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = (w * 0.06).clamp(1.1, 2.2)
      ..strokeCap = StrokeCap.round
      ..isAntiAlias = true;

    // Alem (tepe ucu)
    canvas.drawLine(
      Offset(w * 0.50, h * 0.05),
      Offset(w * 0.50, h * 0.14),
      stroke,
    );

    // Sivri kubbe çatı
    final roof = Path()
      ..moveTo(w * 0.50, h * 0.12)
      ..lineTo(w * 0.32, h * 0.27)
      ..lineTo(w * 0.68, h * 0.27)
      ..close();
    canvas.drawPath(roof, fill);

    // Saçak silmesi
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.28, h * 0.26, w * 0.44, h * 0.045),
        Radius.circular(w * 0.02),
      ),
      fill,
    );

    // Kule gövdesi (saat kadranı + kemerli çeşme oyuklu)
    final bodyOuter = Path()
      ..moveTo(w * 0.34, h * 0.31)
      ..lineTo(w * 0.66, h * 0.31)
      ..lineTo(w * 0.72, h * 0.86)
      ..lineTo(w * 0.28, h * 0.86)
      ..close();

    final dialHole = Path()
      ..addOval(
        Rect.fromCircle(center: Offset(w * 0.50, h * 0.45), radius: w * 0.10),
      );

    final archHole = Path()
      ..moveTo(w * 0.43, h * 0.86)
      ..lineTo(w * 0.43, h * 0.72)
      ..arcToPoint(
        Offset(w * 0.57, h * 0.72),
        radius: Radius.circular(w * 0.07),
      )
      ..lineTo(w * 0.57, h * 0.86)
      ..close();

    final sculptedBody = Path.combine(
      PathOperation.difference,
      Path.combine(PathOperation.difference, bodyOuter, dialHole),
      archHole,
    );
    canvas.drawPath(sculptedBody, fill);

    // Akrep & yelkovan
    final handPaint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = (w * 0.055).clamp(1.0, 2.0)
      ..strokeCap = StrokeCap.round
      ..isAntiAlias = true;
    canvas.drawLine(
      Offset(w * 0.50, h * 0.45),
      Offset(w * 0.50, h * 0.39),
      handPaint,
    );
    canvas.drawLine(
      Offset(w * 0.50, h * 0.45),
      Offset(w * 0.55, h * 0.47),
      handPaint,
    );

    // Kat silmesi & kaide
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.21, h * 0.86, w * 0.58, h * 0.075),
        Radius.circular(w * 0.03),
      ),
      fill,
    );
  }

  @override
  bool shouldRepaint(covariant _ClockTowerPainter oldDelegate) =>
      oldDelegate.color != color;
}

/// 3. Yalı Camii — zarif merkezi kubbe, iki ince şerefeli minare ve kemerli giriş.
class _MosquePainter extends CustomPainter {
  const _MosquePainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final fill = Paint()
      ..color = color
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;

    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = (w * 0.055).clamp(1.0, 2.0)
      ..strokeCap = StrokeCap.round
      ..isAntiAlias = true;

    // Alem
    canvas.drawLine(
      Offset(w * 0.50, h * 0.14),
      Offset(w * 0.50, h * 0.24),
      stroke,
    );

    // Ana kubbe + harim gövdesi
    final mainStructure = Path()
      ..moveTo(w * 0.26, h * 0.52)
      ..quadraticBezierTo(w * 0.28, h * 0.24, w * 0.50, h * 0.23)
      ..quadraticBezierTo(w * 0.72, h * 0.24, w * 0.74, h * 0.52)
      ..lineTo(w * 0.76, h * 0.54)
      ..lineTo(w * 0.76, h * 0.88)
      ..lineTo(w * 0.24, h * 0.88)
      ..lineTo(w * 0.24, h * 0.54)
      ..close();

    // Kemerli kapı oyuğu
    final doorHole = Path()
      ..moveTo(w * 0.43, h * 0.88)
      ..lineTo(w * 0.43, h * 0.70)
      ..arcToPoint(
        Offset(w * 0.57, h * 0.70),
        radius: Radius.circular(w * 0.07),
      )
      ..lineTo(w * 0.57, h * 0.88)
      ..close();

    canvas.drawPath(
      Path.combine(PathOperation.difference, mainStructure, doorHole),
      fill,
    );

    // Sol ve sağ zarif minareler
    for (final cx in [0.15, 0.85]) {
      final minaret = Path()
        ..moveTo(w * cx, h * 0.16)
        ..lineTo(w * (cx - 0.045), h * 0.30)
        ..lineTo(w * (cx - 0.045), h * 0.88)
        ..lineTo(w * (cx + 0.045), h * 0.88)
        ..lineTo(w * (cx + 0.045), h * 0.30)
        ..close();
      canvas.drawPath(minaret, fill);

      // Şerefe çıkıntısı
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(w * (cx - 0.065), h * 0.34, w * 0.13, h * 0.04),
          Radius.circular(w * 0.02),
        ),
        fill,
      );
    }

    // Zemin çizgisi
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.08, h * 0.87, w * 0.84, h * 0.06),
        Radius.circular(w * 0.03),
      ),
      fill,
    );
  }

  @override
  bool shouldRepaint(covariant _MosquePainter oldDelegate) =>
      oldDelegate.color != color;
}

/// 4. Aynalı Çarşı — tarihî kemerli çarşı kapısı ve asılı fener detayı.
class _BazaarPainter extends CustomPainter {
  const _BazaarPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final fill = Paint()
      ..color = color
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;

    // Tarihî bedesten üst alınlığı ve duvarı
    final facade = Path()
      ..moveTo(w * 0.14, h * 0.34)
      ..quadraticBezierTo(w * 0.50, h * 0.12, w * 0.86, h * 0.34)
      ..lineTo(w * 0.86, h * 0.87)
      ..lineTo(w * 0.14, h * 0.87)
      ..close();

    // Büyük kemerli çarşı geçidi oyuğu
    final grandArch = Path()
      ..moveTo(w * 0.32, h * 0.87)
      ..lineTo(w * 0.32, h * 0.56)
      ..arcToPoint(
        Offset(w * 0.68, h * 0.56),
        radius: Radius.circular(w * 0.18),
      )
      ..lineTo(w * 0.68, h * 0.87)
      ..close();

    canvas.drawPath(
      Path.combine(PathOperation.difference, facade, grandArch),
      fill,
    );

    // Kemer içi asılı tarihî fener silüeti
    final lanternPaint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = (w * 0.05).clamp(1.0, 2.0)
      ..strokeCap = StrokeCap.round
      ..isAntiAlias = true;
    canvas.drawLine(
      Offset(w * 0.50, h * 0.39),
      Offset(w * 0.50, h * 0.53),
      lanternPaint,
    );
    canvas.drawCircle(Offset(w * 0.50, h * 0.58), w * 0.065, fill);

    // Alt basamak
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.10, h * 0.86, w * 0.80, h * 0.07),
        Radius.circular(w * 0.03),
      ),
      fill,
    );
  }

  @override
  bool shouldRepaint(covariant _BazaarPainter oldDelegate) =>
      oldDelegate.color != color;
}

/// 5. Çimenlik Kalesi — mazgallı burçlar, iç kale kulesi ve kemerli sur kapısı.
class _CastlePainter extends CustomPainter {
  const _CastlePainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final fill = Paint()
      ..color = color
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;

    // Mazgallı kale gövdesi (orta yüksek burç + iki yan kule)
    final fortress = Path()
      // Sol kule mazgalları
      ..moveTo(w * 0.12, h * 0.34)
      ..lineTo(w * 0.20, h * 0.34)
      ..lineTo(w * 0.20, h * 0.42)
      ..lineTo(w * 0.27, h * 0.42)
      ..lineTo(w * 0.27, h * 0.34)
      ..lineTo(w * 0.34, h * 0.34)
      // Orta yüksek iç kale (Kale-i Sultaniye)
      ..lineTo(w * 0.34, h * 0.20)
      ..lineTo(w * 0.43, h * 0.20)
      ..lineTo(w * 0.43, h * 0.28)
      ..lineTo(w * 0.57, h * 0.28)
      ..lineTo(w * 0.57, h * 0.20)
      ..lineTo(w * 0.66, h * 0.20)
      // Sağ kule mazgalları
      ..lineTo(w * 0.66, h * 0.34)
      ..lineTo(w * 0.73, h * 0.34)
      ..lineTo(w * 0.73, h * 0.42)
      ..lineTo(w * 0.80, h * 0.42)
      ..lineTo(w * 0.80, h * 0.34)
      ..lineTo(w * 0.88, h * 0.34)
      ..lineTo(w * 0.88, h * 0.86)
      ..lineTo(w * 0.12, h * 0.86)
      ..close();

    // Kemerli kale kapısı oyuğu
    final gate = Path()
      ..moveTo(w * 0.41, h * 0.86)
      ..lineTo(w * 0.41, h * 0.65)
      ..arcToPoint(
        Offset(w * 0.59, h * 0.65),
        radius: Radius.circular(w * 0.09),
      )
      ..lineTo(w * 0.59, h * 0.86)
      ..close();

    canvas.drawPath(
      Path.combine(PathOperation.difference, fortress, gate),
      fill,
    );

    // Alt kaide
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.08, h * 0.85, w * 0.84, h * 0.07),
        Radius.circular(w * 0.03),
      ),
      fill,
    );
  }

  @override
  bool shouldRepaint(covariant _CastlePainter oldDelegate) =>
      oldDelegate.color != color;
}
