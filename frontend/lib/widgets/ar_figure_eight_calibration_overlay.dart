import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../services/ar_sensor_controller.dart';
import '../theme/app_theme.dart';
import '../utils/ar_math.dart';

/// AR ekranı başlatılmadan önce kamera durumunu doğrulayan ve kullanıcıya
/// pusula kalibrasyonu için animasyonlu "8 çizme" hareketini gösteren ön menü.
enum ArCameraInitStatus { checking, ready, failed }

class ArFigureEightCalibrationOverlay extends StatefulWidget {
  const ArFigureEightCalibrationOverlay({
    super.key,
    required this.sensorController,
    required this.cameraStatus,
    this.cameraErrorMessage,
    required this.onStartAr,
    required this.onRetryCamera,
    required this.onClose,
    this.onContinueWithoutCamera,
    this.targetName,
  });

  final ArSensorController sensorController;
  final ArCameraInitStatus cameraStatus;
  final String? cameraErrorMessage;
  final VoidCallback onStartAr;
  final VoidCallback onRetryCamera;
  final VoidCallback onClose;
  final VoidCallback? onContinueWithoutCamera;
  final String? targetName;

  @override
  State<ArFigureEightCalibrationOverlay> createState() =>
      _ArFigureEightCalibrationOverlayState();
}

class _ArFigureEightCalibrationOverlayState
    extends State<ArFigureEightCalibrationOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _animController;

  double? _lastHeading;
  double? _lastPitch;
  double _accumulatedSweepDegrees = 0.0;

  // ~280° toplam yön + eğim hareketi kullanıcıya 8 hareketini yaptığını hissettirir
  static const double _targetSweepDegrees = 280.0;

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2800),
    )..repeat();
    widget.sensorController.addListener(_trackCalibrationMotion);
    _captureInitialAngles();
  }

  void _captureInitialAngles() {
    if (widget.sensorController.hasCompassData) {
      _lastHeading = widget.sensorController.fastHeadingDegrees;
    }
    if (widget.sensorController.hasPitchData) {
      _lastPitch = widget.sensorController.fastPitchDegrees;
    }
  }

  void _trackCalibrationMotion() {
    if (!mounted || _accumulatedSweepDegrees >= _targetSweepDegrees) return;

    var added = 0.0;
    if (widget.sensorController.hasCompassData) {
      final h = widget.sensorController.fastHeadingDegrees;
      if (_lastHeading != null) {
        final dh = ArMath.normalizeRelativeAngle(h, _lastHeading!).abs();
        if (dh >= 0.8 && dh <= 45.0) {
          added += dh;
        }
      }
      _lastHeading = h;
    }
    if (widget.sensorController.hasPitchData) {
      final p = widget.sensorController.fastPitchDegrees;
      if (_lastPitch != null) {
        final dp = (p - _lastPitch!).abs();
        if (dp >= 0.8 && dp <= 45.0) {
          added += dp * 1.2;
        }
      }
      _lastPitch = p;
    }

    if (added > 0.0) {
      setState(() {
        _accumulatedSweepDegrees =
            (_accumulatedSweepDegrees + added).clamp(0.0, _targetSweepDegrees);
      });
    }
  }

  @override
  void dispose() {
    widget.sensorController.removeListener(_trackCalibrationMotion);
    _animController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final progress =
        (_accumulatedSweepDegrees / _targetSweepDegrees).clamp(0.0, 1.0);
    final motionDone = progress >= 1.0;

    return Positioned.fill(
      key: const ValueKey('ar_figure_eight_calibration_overlay'),
      child: Container(
        color: AppColors.navy.withValues(alpha: 0.90),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 380),
                child: Container(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
                  decoration: BoxDecoration(
                    color: const Color(0xFF0E213A).withValues(alpha: 0.96),
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(
                      color: AppColors.softSky.withValues(alpha: 0.25),
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.45),
                        blurRadius: 28,
                        offset: const Offset(0, 12),
                      ),
                    ],
                  ),
                  child: ListenableBuilder(
                    listenable: widget.sensorController,
                    builder: (context, _) {
                      final isDisturbance =
                          widget.sensorController.isMagneticDisturbance;

                      return Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Row(
                            children: [
                              Container(
                                width: 38,
                                height: 38,
                                decoration: BoxDecoration(
                                  color: AppColors.primaryBlue
                                      .withValues(alpha: 0.26),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: const Icon(
                                  Icons.compass_calibration_rounded,
                                  color: AppColors.skyBlue,
                                  size: 21,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text(
                                      'Pusulayı Kalibre Et',
                                      style: TextStyle(
                                        color: AppColors.white,
                                        fontSize: 17,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                    if (widget.targetName != null)
                                      Text(
                                        widget.targetName!,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          color: AppColors.softSky,
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                              IconButton(
                                key: const ValueKey(
                                  'ar_prelaunch_close_button',
                                ),
                                tooltip: 'Kapat',
                                onPressed: widget.onClose,
                                icon: const Icon(
                                  Icons.close_rounded,
                                  color: Colors.white70,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 14),

                          // Animasyonlu 8 çizme gösterimi
                          Container(
                            height: 158,
                            width: double.infinity,
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.26),
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(
                                color: AppColors.skyBlue.withValues(
                                  alpha: motionDone ? 0.55 : 0.22,
                                ),
                              ),
                            ),
                            child: AnimatedBuilder(
                              animation: _animController,
                              builder: (context, _) {
                                return CustomPaint(
                                  key: const ValueKey(
                                    'ar_figure_eight_animation',
                                  ),
                                  painter: _FigureEightPhonePainter(
                                    t: _animController.value,
                                    completed: motionDone,
                                  ),
                                );
                              },
                            ),
                          ),
                          const SizedBox(height: 12),

                          Text(
                            motionDone
                                ? 'Harika! Pusula hareketi algılandı, AR\'ı başlatabilirsiniz.'
                                : 'AR\'ı başlatmadan önce telefonunuzu havada "8" çizer gibi birkaç kez çevirin.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: motionDone
                                  ? const Color(0xFF7DFFA8)
                                  : Colors.white.withValues(alpha: 0.88),
                              fontSize: 13.2,
                              height: 1.38,
                              fontWeight: motionDone
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                            ),
                          ),
                          const SizedBox(height: 10),

                          // Hareket ilerleme çubuğu
                          ClipRRect(
                            borderRadius: BorderRadius.circular(999),
                            child: LinearProgressIndicator(
                              value: progress,
                              minHeight: 6,
                              backgroundColor: Colors.white12,
                              valueColor: AlwaysStoppedAnimation<Color>(
                                motionDone
                                    ? const Color(0xFF2ECC71)
                                    : AppColors.skyBlue,
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),

                          // Kamera hazırlık durumu bandı
                          _CameraReadinessBanner(
                            status: widget.cameraStatus,
                            errorMessage: widget.cameraErrorMessage,
                            gpsAccuracyMeters:
                                widget.sensorController.gpsAccuracyMeters,
                          ),

                          if (isDisturbance) ...[
                            const SizedBox(height: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 8,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFFFF6B6B)
                                    .withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: const Color(0xFFFF6B6B)
                                      .withValues(alpha: 0.45),
                                ),
                              ),
                              child: const Row(
                                children: [
                                  Icon(
                                    Icons.warning_amber_rounded,
                                    color: Color(0xFFFF8585),
                                    size: 17,
                                  ),
                                  SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      'Yakında manyetik parazit algılandı; metal/araçlardan biraz uzaklaşın.',
                                      style: TextStyle(
                                        color: Color(0xFFFFD1D1),
                                        fontSize: 11.5,
                                        height: 1.3,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],

                          const SizedBox(height: 16),

                          // Aksiyon butonları
                          if (widget.cameraStatus ==
                              ArCameraInitStatus.failed) ...[
                            SizedBox(
                              width: double.infinity,
                              child: FilledButton.icon(
                                key: const ValueKey(
                                  'ar_prelaunch_retry_camera_button',
                                ),
                                onPressed: widget.onRetryCamera,
                                style: FilledButton.styleFrom(
                                  backgroundColor: AppColors.primaryBlue,
                                  foregroundColor: AppColors.white,
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 13),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                ),
                                icon: const Icon(
                                  Icons.refresh_rounded,
                                  size: 19,
                                ),
                                label: const Text(
                                  'Kamerayı Tekrar Dene',
                                  style: TextStyle(fontWeight: FontWeight.w700),
                                ),
                              ),
                            ),
                            if (widget.onContinueWithoutCamera != null) ...[
                              const SizedBox(height: 6),
                              TextButton(
                                key: const ValueKey(
                                  'ar_prelaunch_continue_without_camera',
                                ),
                                onPressed: widget.onContinueWithoutCamera,
                                child: const Text(
                                  'Kamerasız Devam Et',
                                  style: TextStyle(
                                    color: AppColors.softSky,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ] else ...[
                            SizedBox(
                              width: double.infinity,
                              child: FilledButton.icon(
                                key: const ValueKey(
                                  'ar_prelaunch_start_button',
                                ),
                                onPressed: widget.cameraStatus ==
                                        ArCameraInitStatus.ready
                                    ? widget.onStartAr
                                    : null,
                                style: FilledButton.styleFrom(
                                  backgroundColor: motionDone
                                      ? const Color(0xFF2ECC71)
                                      : AppColors.primaryBlue,
                                  disabledBackgroundColor:
                                      Colors.white.withValues(alpha: 0.14),
                                  foregroundColor: AppColors.white,
                                  disabledForegroundColor: Colors.white54,
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 13),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                ),
                                icon: widget.cameraStatus ==
                                        ArCameraInitStatus.checking
                                    ? const SizedBox(
                                        width: 16,
                                        height: 16,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: Colors.white70,
                                        ),
                                      )
                                    : const Icon(
                                        Icons.view_in_ar_rounded,
                                        size: 20,
                                      ),
                                label: Text(
                                  widget.cameraStatus ==
                                          ArCameraInitStatus.checking
                                      ? 'Kamera Kontrol Ediliyor...'
                                      : 'AR\'ı Başlat',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 14.5,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ],
                      );
                    },
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CameraReadinessBanner extends StatelessWidget {
  const _CameraReadinessBanner({
    required this.status,
    this.errorMessage,
    this.gpsAccuracyMeters,
  });

  final ArCameraInitStatus status;
  final String? errorMessage;
  final double? gpsAccuracyMeters;

  @override
  Widget build(BuildContext context) {
    final Color color = switch (status) {
      ArCameraInitStatus.checking => AppColors.skyBlue,
      ArCameraInitStatus.ready => const Color(0xFF2ECC71),
      ArCameraInitStatus.failed => const Color(0xFFFF6B6B),
    };

    final gpsSuffix = gpsAccuracyMeters != null
        ? ' • GPS ±${gpsAccuracyMeters!.round()} m'
        : ' • GPS bekleniyor';

    final String label = switch (status) {
      ArCameraInitStatus.checking => 'Kamera kontrol ediliyor$gpsSuffix',
      ArCameraInitStatus.ready => 'Kamera hazır$gpsSuffix',
      ArCameraInitStatus.failed =>
        errorMessage ?? 'Kamera açılamadı veya izin verilmedi.',
    };

    final IconData icon = switch (status) {
      ArCameraInitStatus.checking => Icons.videocam_outlined,
      ArCameraInitStatus.ready => Icons.check_circle_rounded,
      ArCameraInitStatus.failed => Icons.videocam_off_rounded,
    };

    return Container(
      key: const ValueKey('ar_prelaunch_camera_status'),
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.38)),
      ),
      child: Row(
        children: [
          Icon(icon, color: color, size: 17),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.90),
                fontSize: 11.8,
                fontWeight: FontWeight.w600,
                height: 1.25,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Google ARCore / Sceneform `HandMotionView` tarzında, elinde telefon tutan
/// bir elin havada yatay 8 (∞) çizme hareketini pürüzsüz vektör animasyonuyla çizer.
class _FigureEightPhonePainter extends CustomPainter {
  const _FigureEightPhonePainter({
    required this.t,
    required this.completed,
  });

  final double t;
  final bool completed;

  Offset _pointOnFigureEight(Size size, double phaseRad) {
    final cx = size.width / 2.0;
    final cy = size.height / 2.0 - 4.0;
    final rx = math.min(size.width * 0.31, 98.0);
    final ry = math.min(size.height * 0.25, 36.0);
    // Lissajous 1:2 eğrisi: yatay "8" / sonsuzluk (∞) yörüngesi
    final x = cx + rx * math.sin(phaseRad);
    final y = cy + ry * math.sin(2.0 * phaseRad);
    return Offset(x, y);
  }

  void _drawDashedFigureEightTrack(Canvas canvas, Size size) {
    const totalSegments = 48;
    final dashPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.22)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round;

    for (var i = 0; i < totalSegments; i += 2) {
      final p0 = _pointOnFigureEight(
        size,
        (i / totalSegments) * 2.0 * math.pi,
      );
      final p1 = _pointOnFigureEight(
        size,
        ((i + 1.15) / totalSegments) * 2.0 * math.pi,
      );
      canvas.drawLine(p0, p1, dashPaint);
    }

    // Yörünge yönünü gösteren iki küçük ok ucu (sağ üst ve sol alt kanat)
    for (final arrowPhase in const [0.78, 3.92]) {
      final p = _pointOnFigureEight(size, arrowPhase);
      final ahead = _pointOnFigureEight(size, arrowPhase + 0.08);
      final angle = math.atan2(ahead.dy - p.dy, ahead.dx - p.dx);
      canvas.save();
      canvas.translate(p.dx, p.dy);
      canvas.rotate(angle);
      final arrowPath = Path()
        ..moveTo(5, 0)
        ..lineTo(-3.5, -4)
        ..lineTo(-3.5, 4)
        ..close();
      canvas.drawPath(
        arrowPath,
        Paint()..color = Colors.white.withValues(alpha: 0.32),
      );
      canvas.restore();
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    final accent =
        completed ? const Color(0xFF2ECC71) : AppColors.skyBlue;

    // 1. Kesikli 8 (∞) kılavuz yörüngesi ve yön okları
    _drawDashedFigureEightTrack(canvas, size);

    // 2. Hareket izi (parlayan kuyruk)
    final currentPhase = t * 2.0 * math.pi;
    const trailSteps = 26;
    const trailArc = 1.35;
    for (var i = 0; i < trailSteps; i++) {
      final f0 = i / trailSteps;
      final f1 = (i + 1) / trailSteps;
      final p0 = _pointOnFigureEight(
        size,
        currentPhase - trailArc * (1.0 - f0),
      );
      final p1 = _pointOnFigureEight(
        size,
        currentPhase - trailArc * (1.0 - f1),
      );
      final trailPaint = Paint()
        ..color = accent.withValues(alpha: 0.06 + 0.62 * f1)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0 + 2.8 * f1
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(p0, p1, trailPaint);
    }

    // 3. ARCore / Sceneform tarzı el + telefon silüeti
    final pos = _pointOnFigureEight(size, currentPhase);
    // Bilek çevirme hissi: sağ/sol kanatlarda hafif yana yatma + derinlik ölçeği
    final wristTilt = 0.30 * math.sin(currentPhase);
    final depthScale = 0.94 + 0.08 * math.cos(currentPhase);
    // 3B çevirme hissi için hafif yatay perspektif daralması
    final perspectiveX = 0.88 + 0.12 * math.cos(currentPhase * 2.0).abs();

    canvas.save();
    canvas.translate(pos.dx, pos.dy);
    canvas.scale(depthScale * perspectiveX, depthScale);
    canvas.rotate(wristTilt);

    // Yumuşak arka parlama
    canvas.drawCircle(
      const Offset(0, 4),
      26,
      Paint()
        ..color = accent.withValues(alpha: 0.22)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12),
    );

    final strokeWhite = Paint()
      ..color = Colors.white.withValues(alpha: 0.95)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.1
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round;

    final handFill = Paint()..color = const Color(0xFFEAF4FF);
    final handShadow = Paint()..color = const Color(0xFFBBD3EC);

    // 3a. Arka parmak uçları (telefonun sol kenarından hafifçe tutan 3 parmak)
    for (var i = 0; i < 3; i++) {
      final fingerY = -8.0 + i * 7.5;
      final fingerRect = RRect.fromRectAndRadius(
        Rect.fromLTWH(-18.5, fingerY, 7.5, 5.4),
        const Radius.circular(2.7),
      );
      canvas.drawRRect(fingerRect, handShadow);
      canvas.drawRRect(
        fingerRect,
        Paint()
          ..color = const Color(0xFF0E213A)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.0,
      );
    }

    // 3b. Telefon gövdesi
    final phoneRect = Rect.fromCenter(
      center: const Offset(-1, -3),
      width: 28,
      height: 46,
    );
    final phoneRRect = RRect.fromRectAndRadius(
      phoneRect,
      const Radius.circular(6.5),
    );
    canvas.drawRRect(phoneRRect, Paint()..color = const Color(0xFF132C4E));
    canvas.drawRRect(phoneRRect, strokeWhite);

    // Telefon ekranı + ince AR hedef artısı
    final screenRRect = RRect.fromRectAndRadius(
      Rect.fromCenter(center: const Offset(-1, -4), width: 22, height: 34),
      const Radius.circular(3.5),
    );
    canvas.drawRRect(
      screenRRect,
      Paint()..color = accent.withValues(alpha: 0.34),
    );
    final reticlePaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.72)
      ..strokeWidth = 1.2
      ..strokeCap = StrokeCap.round;
    canvas.drawCircle(const Offset(-1, -4), 4.0, reticlePaint..style = PaintingStyle.stroke);

    // Ahize çizgisi
    canvas.drawLine(
      const Offset(-5, -23.5),
      const Offset(3, -23.5),
      Paint()
        ..color = Colors.white70
        ..strokeWidth = 1.4
        ..strokeCap = StrokeCap.round,
    );

    // 3c. Sağ taraftan telefonu kavrayan el (avuç + bilek + başparmak)
    final palmPath = Path()
      ..moveTo(11, -6)
      ..quadraticBezierTo(19, -5, 20, 4)
      ..lineTo(20, 17)
      ..quadraticBezierTo(20, 26, 12, 29)
      ..lineTo(10, 35)
      ..lineTo(-2, 35)
      ..lineTo(-3, 27)
      ..quadraticBezierTo(-8, 25, -9, 20)
      ..lineTo(9, 20)
      ..quadraticBezierTo(13, 19, 13, 14)
      ..lineTo(13, 2)
      ..close();

    canvas.drawPath(palmPath, handFill);
    canvas.drawPath(
      palmPath,
      Paint()
        ..color = const Color(0xFF0E213A)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..strokeJoin = StrokeJoin.round,
    );

    // Başparmak (telefonun sağ-ön kenarına uzanan)
    final thumbPath = Path()
      ..moveTo(14, 1)
      ..quadraticBezierTo(7, -1, 5, 4.5)
      ..quadraticBezierTo(4.5, 9.5, 11.5, 10.5)
      ..lineTo(15, 9)
      ..close();
    canvas.drawPath(thumbPath, handFill);
    canvas.drawPath(
      thumbPath,
      Paint()
        ..color = const Color(0xFF0E213A)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.3
        ..strokeJoin = StrokeJoin.round,
    );

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _FigureEightPhonePainter oldDelegate) =>
      oldDelegate.t != t || oldDelegate.completed != completed;
}
