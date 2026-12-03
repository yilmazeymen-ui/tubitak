import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Flutter Web (CanvasKit / Firefox) üzerinde MaterialIcons OTF glif atlası
/// kaynaklı kaybolma / buglanma sorunlarına karşı tamamen vektör (Canvas)
/// olarak çizilen net arayüz ikonları.
enum AppVectorIconType {
  compass,
  pin,
  route,
  flag,
  monument,
  gallery,
  foldedMap,
  homeOutlined,
  allCategories,
  churchSynagogue,
  civilStructure,
  cemetery,
  obeliskMonument,
  chevronUp,
  chevronDown,
  chevronLeft,
  chevronRight,
  personAdd,
  login,
  close,
  badge,
  email,
  lock,
  visibility,
  visibilityOff,
}

class AppVectorIcon extends StatelessWidget {
  const AppVectorIcon({
    super.key,
    required this.type,
    required this.size,
    required this.color,
  });

  final AppVectorIconType type;
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _AppVectorIconPainter(type: type, color: color),
      ),
    );
  }
}

class _AppVectorIconPainter extends CustomPainter {
  const _AppVectorIconPainter({
    required this.type,
    required this.color,
  });

  final AppVectorIconType type;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final s = math.min(size.width, size.height);
    final fill = Paint()
      ..color = color
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(1.5, s * 0.095)
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..isAntiAlias = true;

    switch (type) {
      case AppVectorIconType.compass:
        _drawCompass(canvas, s, fill, stroke);
      case AppVectorIconType.pin:
        _drawPin(canvas, s, fill);
      case AppVectorIconType.route:
        _drawRoute(canvas, s, fill, stroke);
      case AppVectorIconType.flag:
        _drawFlag(canvas, s, fill, stroke);
      case AppVectorIconType.monument:
        _drawMonument(canvas, s, fill);
      case AppVectorIconType.gallery:
        _drawGallery(canvas, s, fill, stroke);
      case AppVectorIconType.foldedMap:
        _drawFoldedMap(canvas, s, stroke);
      case AppVectorIconType.homeOutlined:
        _drawHomeOutlined(canvas, s, stroke);
      case AppVectorIconType.allCategories:
        _drawAllCategories(canvas, s, fill);
      case AppVectorIconType.churchSynagogue:
        _drawChurchSynagogue(canvas, s, fill, stroke);
      case AppVectorIconType.civilStructure:
        _drawCivilStructure(canvas, s, fill);
      case AppVectorIconType.cemetery:
        _drawCemetery(canvas, s, fill);
      case AppVectorIconType.obeliskMonument:
        _drawObeliskMonument(canvas, s, fill);
      case AppVectorIconType.chevronUp:
        _drawChevron(canvas, s, stroke, direction: 0);
      case AppVectorIconType.chevronDown:
        _drawChevron(canvas, s, stroke, direction: 1);
      case AppVectorIconType.chevronLeft:
        _drawChevron(canvas, s, stroke, direction: 2);
      case AppVectorIconType.chevronRight:
        _drawChevron(canvas, s, stroke, direction: 3);
      case AppVectorIconType.personAdd:
        _drawPersonAdd(canvas, s, fill, stroke);
      case AppVectorIconType.login:
        _drawLogin(canvas, s, stroke);
      case AppVectorIconType.close:
        _drawClose(canvas, s, stroke);
      case AppVectorIconType.badge:
        _drawBadge(canvas, s, fill, stroke);
      case AppVectorIconType.email:
        _drawEmail(canvas, s, stroke);
      case AppVectorIconType.lock:
        _drawLock(canvas, s, fill, stroke);
      case AppVectorIconType.visibility:
        _drawVisibility(canvas, s, fill, stroke, hidden: false);
      case AppVectorIconType.visibilityOff:
        _drawVisibility(canvas, s, fill, stroke, hidden: true);
    }
  }

  void _drawCompass(Canvas canvas, double s, Paint fill, Paint stroke) {
    final c = Offset(s * 0.5, s * 0.5);
    final r = s * 0.42;
    canvas.drawCircle(c, r, stroke);

    // Pusula iğnesi (kuzeydoğu-güneybatı yönlü elmas)
    final needle = Path()
      ..moveTo(s * 0.70, s * 0.30)
      ..lineTo(s * 0.56, s * 0.56)
      ..lineTo(s * 0.30, s * 0.70)
      ..lineTo(s * 0.44, s * 0.44)
      ..close();
    canvas.drawPath(needle, fill);

    // Merkez nokta boşluğu hissi için ufak vurgu halkası
    canvas.drawCircle(
      c,
      s * 0.055,
      Paint()
        ..color = Colors.black.withValues(alpha: 0.22)
        ..style = PaintingStyle.fill
        ..isAntiAlias = true,
    );
  }

  void _drawPin(Canvas canvas, double s, Paint fill) {
    final path = Path()
      ..moveTo(s * 0.5, s * 0.90)
      ..cubicTo(s * 0.24, s * 0.62, s * 0.16, s * 0.50, s * 0.16, s * 0.37)
      ..arcToPoint(
        Offset(s * 0.84, s * 0.37),
        radius: Radius.circular(s * 0.34),
      )
      ..cubicTo(s * 0.84, s * 0.50, s * 0.76, s * 0.62, s * 0.5, s * 0.90)
      ..close();
    canvas.drawPath(path, fill);

    canvas.drawCircle(
      Offset(s * 0.5, s * 0.38),
      s * 0.13,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.fill
        ..isAntiAlias = true,
    );
  }

  void _drawRoute(Canvas canvas, double s, Paint fill, Paint stroke) {
    // Başlangıç ve bitiş durak noktaları
    canvas.drawCircle(Offset(s * 0.24, s * 0.76), s * 0.11, fill);
    canvas.drawCircle(Offset(s * 0.76, s * 0.24), s * 0.11, stroke);
    canvas.drawCircle(Offset(s * 0.76, s * 0.24), s * 0.055, fill);

    // Kıvrımlı rota çizgisi
    final routePath = Path()
      ..moveTo(s * 0.24, s * 0.65)
      ..lineTo(s * 0.24, s * 0.42)
      ..cubicTo(s * 0.24, s * 0.24, s * 0.50, s * 0.24, s * 0.50, s * 0.44)
      ..lineTo(s * 0.50, s * 0.58)
      ..cubicTo(s * 0.50, s * 0.76, s * 0.76, s * 0.76, s * 0.76, s * 0.58)
      ..lineTo(s * 0.76, s * 0.35);
    canvas.drawPath(routePath, stroke);
  }

  void _drawFlag(Canvas canvas, double s, Paint fill, Paint stroke) {
    // Direk
    canvas.drawLine(
      Offset(s * 0.26, s * 0.16),
      Offset(s * 0.26, s * 0.86),
      stroke..strokeWidth = math.max(1.4, s * 0.13),
    );
    // Bayrak gövdesi
    final flag = Path()
      ..moveTo(s * 0.28, s * 0.18)
      ..lineTo(s * 0.80, s * 0.26)
      ..lineTo(s * 0.68, s * 0.41)
      ..lineTo(s * 0.80, s * 0.56)
      ..lineTo(s * 0.28, s * 0.56)
      ..close();
    canvas.drawPath(flag, fill);
  }

  void _drawMonument(Canvas canvas, double s, Paint fill) {
    // Üçgen alınlık (tarihî yapı çatısı)
    final roof = Path()
      ..moveTo(s * 0.50, s * 0.12)
      ..lineTo(s * 0.88, s * 0.32)
      ..lineTo(s * 0.12, s * 0.32)
      ..close();
    canvas.drawPath(roof, fill);

    // Üst korniş
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(s * 0.14, s * 0.35, s * 0.72, s * 0.06),
        Radius.circular(s * 0.02),
      ),
      fill,
    );

    // 3 sütun
    for (final x in [0.20, 0.45, 0.70]) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(s * x, s * 0.44, s * 0.10, s * 0.30),
          Radius.circular(s * 0.02),
        ),
        fill,
      );
    }

    // Alt basamaklı kaide
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(s * 0.12, s * 0.78, s * 0.76, s * 0.10),
        Radius.circular(s * 0.03),
      ),
      fill,
    );
  }

  void _drawGallery(Canvas canvas, double s, Paint fill, Paint stroke) {
    // Arka kart köşesi
    final back = Path()
      ..moveTo(s * 0.16, s * 0.32)
      ..lineTo(s * 0.16, s * 0.84)
      ..lineTo(s * 0.68, s * 0.84);
    canvas.drawPath(back, stroke..strokeWidth = math.max(1.2, s * 0.11));

    // Ön fotoğraf karesi
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(s * 0.30, s * 0.16, s * 0.54, s * 0.54),
        Radius.circular(s * 0.10),
      ),
      fill,
    );
  }

  void _drawFoldedMap(Canvas canvas, double s, Paint stroke) {
    final mapStroke = stroke..strokeWidth = math.max(1.4, s * 0.095);
    final outline = Path()
      ..moveTo(s * 0.12, s * 0.24)
      ..lineTo(s * 0.38, s * 0.14)
      ..lineTo(s * 0.64, s * 0.24)
      ..lineTo(s * 0.88, s * 0.14)
      ..lineTo(s * 0.88, s * 0.76)
      ..lineTo(s * 0.64, s * 0.86)
      ..lineTo(s * 0.38, s * 0.76)
      ..lineTo(s * 0.12, s * 0.86)
      ..close();
    canvas.drawPath(outline, mapStroke);
    canvas.drawLine(Offset(s * 0.38, s * 0.14), Offset(s * 0.38, s * 0.76), mapStroke);
    canvas.drawLine(Offset(s * 0.64, s * 0.24), Offset(s * 0.64, s * 0.86), mapStroke);
  }

  void _drawHomeOutlined(Canvas canvas, double s, Paint stroke) {
    final homeStroke = stroke..strokeWidth = math.max(1.8, s * 0.095);
    final house = Path()
      ..moveTo(s * 0.16, s * 0.48)
      ..lineTo(s * 0.50, s * 0.18)
      ..lineTo(s * 0.84, s * 0.48)
      ..lineTo(s * 0.84, s * 0.82)
      ..lineTo(s * 0.60, s * 0.82)
      ..lineTo(s * 0.60, s * 0.58)
      ..lineTo(s * 0.40, s * 0.58)
      ..lineTo(s * 0.40, s * 0.82)
      ..lineTo(s * 0.16, s * 0.82)
      ..close();
    canvas.drawPath(house, homeStroke);
  }

  void _drawAllCategories(Canvas canvas, double s, Paint fill) {
    final r = Radius.circular(s * 0.07);
    const size = 0.30;
    const gap = 0.16;
    const start = 0.12;
    for (final row in [0, 1]) {
      for (final col in [0, 1]) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(
              s * (start + col * (size + gap)),
              s * (start + row * (size + gap)),
              s * size,
              s * size,
            ),
            r,
          ),
          fill,
        );
      }
    }
  }

  void _drawChurchSynagogue(Canvas canvas, double s, Paint fill, Paint stroke) {
    // Çan kulesi / üst çatı ucu
    final thinStroke = stroke..strokeWidth = math.max(1.2, s * 0.075);
    canvas.drawLine(
      Offset(s * 0.50, s * 0.10),
      Offset(s * 0.50, s * 0.28),
      thinStroke,
    );
    canvas.drawLine(
      Offset(s * 0.42, s * 0.18),
      Offset(s * 0.58, s * 0.18),
      thinStroke,
    );

    // Üçgen alınlık ve ana ibadethane gövdesi
    final facade = Path()
      ..moveTo(s * 0.50, s * 0.24)
      ..lineTo(s * 0.80, s * 0.46)
      ..lineTo(s * 0.80, s * 0.86)
      ..lineTo(s * 0.20, s * 0.86)
      ..lineTo(s * 0.20, s * 0.46)
      ..close();

    // Kemerli giriş kapısı oyuğu
    final archDoor = Path()
      ..moveTo(s * 0.41, s * 0.86)
      ..lineTo(s * 0.41, s * 0.65)
      ..arcToPoint(
        Offset(s * 0.59, s * 0.65),
        radius: Radius.circular(s * 0.09),
      )
      ..lineTo(s * 0.59, s * 0.86)
      ..close();

    // Üst gül pencere oyuğu
    final roseWindow = Path()
      ..addOval(
        Rect.fromCircle(center: Offset(s * 0.50, s * 0.48), radius: s * 0.065),
      );

    final sculpted = Path.combine(
      PathOperation.difference,
      Path.combine(PathOperation.difference, facade, archDoor),
      roseWindow,
    );
    canvas.drawPath(sculpted, fill);

    // Alt kaide
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(s * 0.12, s * 0.85, s * 0.76, s * 0.07),
        Radius.circular(s * 0.03),
      ),
      fill,
    );
  }

  void _drawCivilStructure(Canvas canvas, double s, Paint fill) {
    // Tarihî konak kırma çatısı
    final roof = Path()
      ..moveTo(s * 0.10, s * 0.40)
      ..lineTo(s * 0.26, s * 0.20)
      ..lineTo(s * 0.74, s * 0.20)
      ..lineTo(s * 0.90, s * 0.40)
      ..close();
    canvas.drawPath(roof, fill);

    // İki katlı konak gövdesi (pencere ve kapı oyuklu)
    final body = Path()
      ..addRect(Rect.fromLTWH(s * 0.17, s * 0.42, s * 0.66, s * 0.44));

    final cutouts = Path()
      // Üst kat 3 pencere
      ..addRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(s * 0.24, s * 0.49, s * 0.12, s * 0.13),
          Radius.circular(s * 0.02),
        ),
      )
      ..addRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(s * 0.44, s * 0.49, s * 0.12, s * 0.13),
          Radius.circular(s * 0.02),
        ),
      )
      ..addRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(s * 0.64, s * 0.49, s * 0.12, s * 0.13),
          Radius.circular(s * 0.02),
        ),
      )
      // Alt kat kemerli kapı
      ..addRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(s * 0.43, s * 0.69, s * 0.14, s * 0.17),
          Radius.circular(s * 0.03),
        ),
      );

    canvas.drawPath(
      Path.combine(PathOperation.difference, body, cutouts),
      fill,
    );

    // Zemin çizgisi
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(s * 0.12, s * 0.85, s * 0.76, s * 0.065),
        Radius.circular(s * 0.03),
      ),
      fill,
    );
  }

  void _drawCemetery(Canvas canvas, double s, Paint fill) {
    // Sol yanda servi ağacı silüeti
    final cypress = Path()
      ..moveTo(s * 0.22, s * 0.18)
      ..quadraticBezierTo(s * 0.32, s * 0.48, s * 0.27, s * 0.74)
      ..lineTo(s * 0.24, s * 0.74)
      ..lineTo(s * 0.24, s * 0.84)
      ..lineTo(s * 0.20, s * 0.84)
      ..lineTo(s * 0.20, s * 0.74)
      ..lineTo(s * 0.17, s * 0.74)
      ..quadraticBezierTo(s * 0.12, s * 0.48, s * 0.22, s * 0.18)
      ..close();
    canvas.drawPath(cypress, fill);

    // Sağda kubbeli türbe / kemerli tarihî mezar taşı
    final tomb = Path()
      ..moveTo(s * 0.40, s * 0.84)
      ..lineTo(s * 0.40, s * 0.44)
      ..quadraticBezierTo(s * 0.40, s * 0.24, s * 0.62, s * 0.24)
      ..quadraticBezierTo(s * 0.84, s * 0.24, s * 0.84, s * 0.44)
      ..lineTo(s * 0.84, s * 0.84)
      ..close();

    final innerArch = Path()
      ..moveTo(s * 0.52, s * 0.84)
      ..lineTo(s * 0.52, s * 0.58)
      ..arcToPoint(
        Offset(s * 0.72, s * 0.58),
        radius: Radius.circular(s * 0.10),
      )
      ..lineTo(s * 0.72, s * 0.84)
      ..close();

    canvas.drawPath(
      Path.combine(PathOperation.difference, tomb, innerArch),
      fill,
    );

    // Zemin çizgisi
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(s * 0.12, s * 0.83, s * 0.78, s * 0.07),
        Radius.circular(s * 0.03),
      ),
      fill,
    );
  }

  void _drawObeliskMonument(Canvas canvas, double s, Paint fill) {
    // Dikilitaş / anıt gövdesi
    final shaft = Path()
      ..moveTo(s * 0.50, s * 0.10)
      ..lineTo(s * 0.60, s * 0.24)
      ..lineTo(s * 0.64, s * 0.72)
      ..lineTo(s * 0.36, s * 0.72)
      ..lineTo(s * 0.40, s * 0.24)
      ..close();
    canvas.drawPath(shaft, fill);

    // İki basamaklı anıt kaidesi
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(s * 0.26, s * 0.74, s * 0.48, s * 0.08),
        Radius.circular(s * 0.025),
      ),
      fill,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(s * 0.16, s * 0.83, s * 0.68, s * 0.08),
        Radius.circular(s * 0.03),
      ),
      fill,
    );
  }

  // direction: 0=up, 1=down, 2=left, 3=right
  void _drawChevron(Canvas canvas, double s, Paint stroke,
      {required int direction}) {
    final chevronStroke = stroke..strokeWidth = math.max(1.8, s * 0.13);
    final path = Path();
    switch (direction) {
      case 0:
        path
          ..moveTo(s * 0.22, s * 0.64)
          ..lineTo(s * 0.50, s * 0.36)
          ..lineTo(s * 0.78, s * 0.64);
      case 1:
        path
          ..moveTo(s * 0.22, s * 0.38)
          ..lineTo(s * 0.50, s * 0.66)
          ..lineTo(s * 0.78, s * 0.38);
      case 2:
        path
          ..moveTo(s * 0.64, s * 0.22)
          ..lineTo(s * 0.36, s * 0.50)
          ..lineTo(s * 0.64, s * 0.78);
      case 3:
      default:
        path
          ..moveTo(s * 0.36, s * 0.22)
          ..lineTo(s * 0.64, s * 0.50)
          ..lineTo(s * 0.36, s * 0.78);
    }
    canvas.drawPath(path, chevronStroke);
  }

  void _drawPersonAdd(Canvas canvas, double s, Paint fill, Paint stroke) {
    // Baş
    canvas.drawCircle(Offset(s * 0.39, s * 0.33), s * 0.145, fill);

    // Omuz / gövde
    final body = Path()
      ..moveTo(s * 0.13, s * 0.80)
      ..quadraticBezierTo(s * 0.13, s * 0.55, s * 0.39, s * 0.55)
      ..quadraticBezierTo(s * 0.65, s * 0.55, s * 0.65, s * 0.80)
      ..close();
    canvas.drawPath(body, fill);

    // Sağdaki + işareti
    final plusStroke = Paint()
      ..color = stroke.color
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(1.8, s * 0.105)
      ..strokeCap = StrokeCap.round
      ..isAntiAlias = true;
    canvas.drawLine(
      Offset(s * 0.76, s * 0.36),
      Offset(s * 0.76, s * 0.60),
      plusStroke,
    );
    canvas.drawLine(
      Offset(s * 0.64, s * 0.48),
      Offset(s * 0.88, s * 0.48),
      plusStroke,
    );
  }

  void _drawLogin(Canvas canvas, double s, Paint stroke) {
    final p = Paint()
      ..color = stroke.color
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(1.7, s * 0.095)
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..isAntiAlias = true;

    // Sağ kapı çerçevesi
    final frame = Path()
      ..moveTo(s * 0.48, s * 0.18)
      ..lineTo(s * 0.78, s * 0.18)
      ..lineTo(s * 0.78, s * 0.82)
      ..lineTo(s * 0.48, s * 0.82);
    canvas.drawPath(frame, p);

    // İçeri giren ok
    canvas.drawLine(Offset(s * 0.18, s * 0.50), Offset(s * 0.58, s * 0.50), p);
    final arrow = Path()
      ..moveTo(s * 0.44, s * 0.35)
      ..lineTo(s * 0.60, s * 0.50)
      ..lineTo(s * 0.44, s * 0.65);
    canvas.drawPath(arrow, p);
  }

  void _drawClose(Canvas canvas, double s, Paint stroke) {
    final p = Paint()
      ..color = stroke.color
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(1.8, s * 0.11)
      ..strokeCap = StrokeCap.round
      ..isAntiAlias = true;
    canvas.drawLine(Offset(s * 0.24, s * 0.24), Offset(s * 0.76, s * 0.76), p);
    canvas.drawLine(Offset(s * 0.76, s * 0.24), Offset(s * 0.24, s * 0.76), p);
  }

  void _drawBadge(Canvas canvas, double s, Paint fill, Paint stroke) {
    final p = Paint()
      ..color = stroke.color
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(1.5, s * 0.085)
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..isAntiAlias = true;

    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(s * 0.14, s * 0.22, s * 0.72, s * 0.56),
        Radius.circular(s * 0.10),
      ),
      p,
    );
    canvas.drawCircle(Offset(s * 0.34, s * 0.44), s * 0.075, fill);
    final shoulders = Path()
      ..moveTo(s * 0.23, s * 0.65)
      ..quadraticBezierTo(s * 0.23, s * 0.55, s * 0.34, s * 0.55)
      ..quadraticBezierTo(s * 0.45, s * 0.55, s * 0.45, s * 0.65);
    canvas.drawPath(shoulders, p);
    canvas.drawLine(Offset(s * 0.54, s * 0.42), Offset(s * 0.74, s * 0.42), p);
    canvas.drawLine(Offset(s * 0.54, s * 0.56), Offset(s * 0.70, s * 0.56), p);
  }

  void _drawEmail(Canvas canvas, double s, Paint stroke) {
    final p = Paint()
      ..color = stroke.color
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(1.5, s * 0.085)
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..isAntiAlias = true;

    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(s * 0.14, s * 0.24, s * 0.72, s * 0.52),
        Radius.circular(s * 0.09),
      ),
      p,
    );
    final flap = Path()
      ..moveTo(s * 0.16, s * 0.28)
      ..lineTo(s * 0.50, s * 0.54)
      ..lineTo(s * 0.84, s * 0.28);
    canvas.drawPath(flap, p);
  }

  void _drawLock(Canvas canvas, double s, Paint fill, Paint stroke) {
    final p = Paint()
      ..color = stroke.color
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(1.5, s * 0.085)
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..isAntiAlias = true;

    final shackle = Path()
      ..moveTo(s * 0.33, s * 0.42)
      ..lineTo(s * 0.33, s * 0.30)
      ..arcToPoint(
        Offset(s * 0.67, s * 0.30),
        radius: Radius.circular(s * 0.17),
      )
      ..lineTo(s * 0.67, s * 0.42);
    canvas.drawPath(shackle, p);

    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(s * 0.22, s * 0.42, s * 0.56, s * 0.40),
        Radius.circular(s * 0.09),
      ),
      p,
    );
    canvas.drawCircle(Offset(s * 0.50, s * 0.62), s * 0.055, fill);
  }

  void _drawVisibility(
    Canvas canvas,
    double s,
    Paint fill,
    Paint stroke, {
    required bool hidden,
  }) {
    final p = Paint()
      ..color = stroke.color
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(1.5, s * 0.085)
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..isAntiAlias = true;

    final eye = Path()
      ..moveTo(s * 0.12, s * 0.50)
      ..quadraticBezierTo(s * 0.50, s * 0.18, s * 0.88, s * 0.50)
      ..quadraticBezierTo(s * 0.50, s * 0.82, s * 0.12, s * 0.50);
    canvas.drawPath(eye, p);
    canvas.drawCircle(Offset(s * 0.50, s * 0.50), s * 0.10, fill);

    if (hidden) {
      canvas.drawLine(
        Offset(s * 0.20, s * 0.80),
        Offset(s * 0.80, s * 0.20),
        p,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _AppVectorIconPainter oldDelegate) =>
      oldDelegate.type != type || oldDelegate.color != color;
}
