import 'dart:async';
import 'dart:math' as math;

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../models/ar_target.dart';
import '../../models/historical_place.dart';
import '../../services/ar_sensor_controller.dart';
import '../../theme/app_theme.dart';
import '../../utils/ar_math.dart';
import '../../widgets/ar_direction_arrow.dart';
import '../../widgets/ar_time_window_overlay.dart';

/// Canlı kamera görüntüsü üzerinde konum ve pusula tabanlı AR tanıtım ekranı.
///
/// - Fiziksel mobil cihazda canlı arka kamera + GPS + pusula ile çalışır.
/// - Kamera/sensör erişimi olmayan veya deneme amaçlı açılan durumlarda
///   simülasyon arka planı ve yön/mesafe kaydırıcılarıyla kesintisiz çalışır.
class ArCameraScreen extends StatefulWidget {
  const ArCameraScreen({
    super.key,
    required this.places,
    this.initialPlace,
    this.simulationMode = false,
    this.initialSimulatedDistanceMeters = 45.0,
    this.enableHardwareCamera = true,
  });

  final List<HistoricalPlace> places;
  final HistoricalPlace? initialPlace;
  final bool simulationMode;
  final double initialSimulatedDistanceMeters;

  /// Widget testlerinde donanım kamerasını başlatmamak için `false` verilebilir.
  final bool enableHardwareCamera;

  @override
  State<ArCameraScreen> createState() => _ArCameraScreenState();
}

class _ArCameraScreenState extends State<ArCameraScreen> {
  late final ArSensorController _sensorController;

  CameraController? _cameraController;
  bool _cameraReady = false;
  String? _cameraStatusNote;

  bool _showTimeWindow = false;
  double _timeWindowOpacity = 0.48;
  late bool _showSimulationPanel;

  static const double _horizontalFovDegrees = 62.0;

  @override
  void initState() {
    super.initState();
    _showSimulationPanel = widget.simulationMode;
    _sensorController = ArSensorController(
      places: widget.places,
      initialSimulationMode: widget.simulationMode,
      initialTargetPlaceId: widget.initialPlace?.id,
    );

    if (widget.simulationMode && widget.places.isNotEmpty) {
      final target = widget.initialPlace ?? widget.places.first;
      _sensorController.simulateNearPlace(
        target,
        distanceMeters: widget.initialSimulatedDistanceMeters,
      );
    } else {
      unawaited(_sensorController.startSensors());
    }

    if (widget.enableHardwareCamera) {
      unawaited(_initCamera());
    } else {
      _cameraStatusNote = 'Simülasyon kamera arka planı aktif';
    }
  }

  Future<void> _initCamera() async {
    // Masaüstü Linux/Windows/macOS ortamlarında genellikle camera eklentisi desteklenmez.
    final isMobileOrWeb = kIsWeb ||
        defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS;
    if (!isMobileOrWeb) {
      if (!mounted) return;
      setState(() {
        _cameraReady = false;
        _cameraStatusNote =
            'Masaüstü önizleme modu — canlı kamera Android/iOS cihazlarda açılır.';
      });
      return;
    }

    try {
      final cameras = await availableCameras();
      if (cameras.isEmpty) {
        if (!mounted) return;
        setState(() {
          _cameraReady = false;
          _cameraStatusNote =
              'Kamera bulunamadı — simülasyon arka planı kullanılıyor.';
        });
        return;
      }

      final backCamera = cameras.firstWhere(
        (c) => c.lensDirection == CameraLensDirection.back,
        orElse: () => cameras.first,
      );

      final controller = CameraController(
        backCamera,
        ResolutionPreset.medium,
        enableAudio: false,
      );
      await controller.initialize();
      if (!mounted) {
        await controller.dispose();
        return;
      }
      setState(() {
        _cameraController = controller;
        _cameraReady = true;
        _cameraStatusNote = null;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _cameraReady = false;
        _cameraStatusNote =
            'Kamera izni verilmedi veya açılamadı — simülasyon arka planı aktif.';
      });
    }
  }

  @override
  void dispose() {
    _cameraController?.dispose();
    _sensorController.dispose();
    super.dispose();
  }

  void _openFullPlaceDetails(HistoricalPlace place) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.navy,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        return DraggableScrollableSheet(
          initialChildSize: 0.62,
          minChildSize: 0.4,
          maxChildSize: 0.9,
          expand: false,
          builder: (_, scrollController) {
            return ListView(
              controller: scrollController,
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
              children: [
                Center(
                  child: Container(
                    width: 44,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.white24,
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: place.category.color.withValues(alpha: 0.25),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: place.category.color.withValues(alpha: 0.6),
                        ),
                      ),
                      child: Text(
                        '${place.era.label} • ${place.yearLabel}',
                        style: const TextStyle(
                          color: AppColors.softSky,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  place.name,
                  style: const TextStyle(
                    color: AppColors.white,
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                if (place.subtitle.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    place.subtitle,
                    style: const TextStyle(
                      color: AppColors.softSky,
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                _DetailSection(title: 'Özet', body: place.summary),
                if (place.history.isNotEmpty)
                  _DetailSection(title: 'Tarihçe', body: place.history),
                if (place.culturalNote.isNotEmpty)
                  _DetailSection(
                    title: 'Kültürel Not',
                    body: place.culturalNote,
                  ),
                if (place.address.isNotEmpty)
                  _DetailSection(title: 'Adres', body: place.address),
              ],
            );
          },
        );
      },
    );
  }

  void _openTargetPicker(List<ArTarget> targets, ArTarget? active) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.navy,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: ListView.separated(
            shrinkWrap: true,
            padding: const EdgeInsets.all(16),
            itemCount: targets.length,
            separatorBuilder: (_, _) => const Divider(color: Colors.white12),
            itemBuilder: (_, index) {
              final item = targets[index];
              final selected = active?.place.id == item.place.id;
              return ListTile(
                leading: CircleAvatar(
                  backgroundColor:
                      item.place.category.color.withValues(alpha: 0.25),
                  child: Text(
                    '${item.place.stopNumber}',
                    style: const TextStyle(
                      color: AppColors.white,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                title: Text(
                  item.place.name,
                  style: const TextStyle(
                    color: AppColors.white,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                subtitle: Text(
                  '${item.formattedDistance} • ${ArMath.cardinalDirectionLabel(item.bearingDegrees)}',
                  style: const TextStyle(color: AppColors.softSky),
                ),
                trailing: selected
                    ? const Icon(
                        Icons.check_circle_rounded,
                        color: Color(0xFF4ADE80),
                      )
                    : null,
                onTap: () {
                  _sensorController.selectTarget(item.place.id);
                  if (_sensorController.simulationMode) {
                    _sensorController.simulateNearPlace(
                      item.place,
                      distanceMeters: item.distanceMeters > 0
                          ? item.distanceMeters.clamp(15.0, 120.0)
                          : 45.0,
                    );
                  }
                  Navigator.of(sheetContext).pop();
                },
              );
            },
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF071326),
      body: ListenableBuilder(
        listenable: _sensorController,
        builder: (context, _) {
          final target = _sensorController.activeTarget;
          final heading = _sensorController.headingDegrees;
          final archivePhoto = target?.place.historicalOverlayPhoto;

          return Stack(
            fit: StackFit.expand,
            children: [
              // 1. Arka Plan: Canlı Kamera veya Simülasyon HUD Görünümü
              if (_cameraReady && _cameraController != null)
                FittedBox(
                  fit: BoxFit.cover,
                  child: SizedBox(
                    width: _cameraController!.value.previewSize?.height ?? 720,
                    height: _cameraController!.value.previewSize?.width ?? 1280,
                    child: CameraPreview(_cameraController!),
                  ),
                )
              else
                _SimulatedCameraBackdrop(
                  headingDegrees: heading,
                  statusNote: _cameraStatusNote,
                ),

              // 2. Zaman Penceresi (Eski arşiv fotoğrafı yarı şeffaf bindirme)
              if (_showTimeWindow && archivePhoto != null)
                ArTimeWindowOverlay(
                  photo: archivePhoto,
                  opacity: _timeWindowOpacity,
                  onOpacityChanged: (val) =>
                      setState(() => _timeWindowOpacity = val),
                  onClose: () => setState(() => _showTimeWindow = false),
                ),

              // 3. Konuma Sabitlenmiş AR Bilgi Kartı (Yatay FOV projeksiyonu)
              if (target != null)
                _ArAnchoredPlaceCard(
                  target: target,
                  headingDegrees: heading,
                  horizontalFovDegrees: _horizontalFovDegrees,
                  onOpenDetails: () => _openFullPlaceDetails(target.place),
                ),

              // 4. Üst Kontrol Barı + Pusula Şeridi
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: SafeArea(
                  bottom: false,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          children: [
                            _HudCircleButton(
                              icon: Icons.arrow_back_rounded,
                              tooltip: 'Geri Dön',
                              onPressed: () => Navigator.of(context).pop(),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: _CompassHeaderPill(
                                headingDegrees: heading,
                                targetName: target?.place.name ?? 'Durak yok',
                                isSimulated: _sensorController.simulationMode,
                                onTapTarget: _sensorController.targets.length > 1
                                    ? () => _openTargetPicker(
                                          _sensorController.targets,
                                          target,
                                        )
                                    : null,
                              ),
                            ),
                            const SizedBox(width: 10),
                            _HudCircleButton(
                              icon: _showSimulationPanel
                                  ? Icons.tune_rounded
                                  : Icons.science_outlined,
                              tooltip: 'Simülasyon Kontrolleri',
                              active: _showSimulationPanel,
                              onPressed: () => setState(
                                () => _showSimulationPanel =
                                    !_showSimulationPanel,
                              ),
                            ),
                          ],
                        ),
                        if (_sensorController.statusMessage != null) ...[
                          const SizedBox(height: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.navy.withValues(alpha: 0.72),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              _sensorController.statusMessage!,
                              style: const TextStyle(
                                color: AppColors.softSky,
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),

              // 5. Alt Bölüm: Simülasyon Kaydırıcıları + Dinamik Yön Oku + Aksiyonlar
              Positioned(
                left: 14,
                right: 14,
                bottom: 0,
                child: SafeArea(
                  top: false,
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (_showSimulationPanel && target != null) ...[
                          _SimulationControlsCard(
                            headingDegrees: heading,
                            distanceMeters: target.distanceMeters,
                            targetBearingDegrees: target.bearingDegrees,
                            onHeadingChanged:
                                _sensorController.setSimulatedHeading,
                            onDistanceChanged: _sensorController
                                .setSimulatedDistanceToActiveTarget,
                            onAlignToTarget: () => _sensorController
                                .setSimulatedHeading(target.bearingDegrees),
                          ),
                          const SizedBox(height: 10),
                        ],
                        if (target != null)
                          ArDirectionArrow(
                            target: target,
                            headingDegrees: heading,
                          ),
                        const SizedBox(height: 10),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            if (archivePhoto != null)
                              _ArBottomActionChip(
                                key: const ValueKey('ar_time_window_toggle'),
                                icon: Icons.history_rounded,
                                label: _showTimeWindow
                                    ? 'Zaman Penceresi Açık'
                                    : 'Zaman Penceresi',
                                active: _showTimeWindow,
                                onTap: () => setState(
                                  () => _showTimeWindow = !_showTimeWindow,
                                ),
                              ),
                            if (archivePhoto != null && target != null)
                              const SizedBox(width: 8),
                            if (target != null)
                              _ArBottomActionChip(
                                key: const ValueKey('ar_details_button'),
                                icon: Icons.menu_book_rounded,
                                label: 'Tarihçe',
                                active: false,
                                onTap: () =>
                                    _openFullPlaceDetails(target.place),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _ArAnchoredPlaceCard extends StatelessWidget {
  const _ArAnchoredPlaceCard({
    required this.target,
    required this.headingDegrees,
    required this.horizontalFovDegrees,
    required this.onOpenDetails,
  });

  final ArTarget target;
  final double headingDegrees;
  final double horizontalFovDegrees;
  final VoidCallback onOpenDetails;

  @override
  Widget build(BuildContext context) {
    final relativeAngle = target.relativeAngle(headingDegrees);
    final normalizedX = ArMath.projectHorizontalNormalized(
      relativeAngle,
      horizontalFovDegrees: horizontalFovDegrees,
    );
    final inView = normalizedX.abs() <= 1.08;

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final height = constraints.maxHeight;

        if (!inView) {
          final isRight = relativeAngle > 0;
          return Align(
            alignment: isRight ? Alignment.centerRight : Alignment.centerLeft,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: AppColors.navy.withValues(alpha: 0.82),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: AppColors.softSky.withValues(alpha: 0.55),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (!isRight)
                      const Icon(
                        Icons.chevron_left_rounded,
                        color: AppColors.softSky,
                      ),
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          target.place.name,
                          style: const TextStyle(
                            color: AppColors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          '${target.formattedDistance} • ${relativeAngle.abs().round()}°',
                          style: const TextStyle(
                            color: AppColors.softSky,
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                    if (isRight)
                      const Icon(
                        Icons.chevron_right_rounded,
                        color: AppColors.softSky,
                      ),
                  ],
                ),
              ),
            ),
          );
        }

        final cardWidth = math.min(286.0, width - 32.0);
        final centerX = (width / 2.0) + normalizedX * (width * 0.42);
        final left = (centerX - cardWidth / 2.0)
            .clamp(16.0, math.max(16.0, width - cardWidth - 16.0))
            .toDouble();
        final top = (height * 0.24)
            .clamp(112.0, math.max(112.0, height * 0.36))
            .toDouble();

        return Stack(
          children: [
            AnimatedPositioned(
              duration: const Duration(milliseconds: 120),
              curve: Curves.easeOut,
              left: left,
              top: top,
              width: cardWidth,
              child: GestureDetector(
                onTap: onOpenDetails,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: AppColors.navy.withValues(alpha: 0.84),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: target.place.category.color
                              .withValues(alpha: 0.85),
                          width: 1.5,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.38),
                            blurRadius: 18,
                            offset: const Offset(0, 8),
                          ),
                        ],
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: target.place.category.color
                                      .withValues(alpha: 0.28),
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                  '${target.place.yearLabel} • ${target.formattedDistance}',
                                  style: const TextStyle(
                                    color: AppColors.softSky,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              const Spacer(),
                              const Icon(
                                Icons.view_in_ar_rounded,
                                color: AppColors.softSky,
                                size: 18,
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(
                            target.place.name,
                            style: const TextStyle(
                              color: AppColors.white,
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            target.place.effectiveArGuide,
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: AppColors.white.withValues(alpha: 0.88),
                              fontSize: 12.5,
                              height: 1.35,
                            ),
                          ),
                          const SizedBox(height: 8),
                          const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Flexible(
                                child: Text(
                                  'Tam tarihçe için dokunun',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: AppColors.softSky,
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              SizedBox(width: 4),
                              Icon(
                                Icons.arrow_forward_rounded,
                                color: AppColors.softSky,
                                size: 14,
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    // AR pin bağlantı çizgisi + hedef noktası
                    Container(
                      width: 2,
                      height: 22,
                      color: AppColors.softSky.withValues(alpha: 0.75),
                    ),
                    Container(
                      width: 14,
                      height: 14,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: target.place.category.color,
                        border: Border.all(color: AppColors.white, width: 2.5),
                        boxShadow: [
                          BoxShadow(
                            color: target.place.category.color
                                .withValues(alpha: 0.7),
                            blurRadius: 10,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _SimulatedCameraBackdrop extends StatelessWidget {
  const _SimulatedCameraBackdrop({
    required this.headingDegrees,
    this.statusNote,
  });

  final double headingDegrees;
  final String? statusNote;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [
            Color(0xFF0A192F),
            Color(0xFF102A4C),
            Color(0xFF0B1F3A),
          ],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          CustomPaint(
            painter: _ArHudGridPainter(headingDegrees: headingDegrees),
          ),
          if (statusNote != null)
            Align(
              alignment: const Alignment(0, -0.58),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Text(
                  statusNote!,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: AppColors.softSky.withValues(alpha: 0.68),
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _ArHudGridPainter extends CustomPainter {
  const _ArHudGridPainter({required this.headingDegrees});

  final double headingDegrees;

  @override
  void paint(Canvas canvas, Size size) {
    final horizonY = size.height * 0.56;
    final linePaint = Paint()
      ..color = AppColors.softSky.withValues(alpha: 0.12)
      ..strokeWidth = 1.0;

    // Ufuk çizgisi
    canvas.drawLine(
      Offset(0, horizonY),
      Offset(size.width, horizonY),
      Paint()
        ..color = AppColors.softSky.withValues(alpha: 0.25)
        ..strokeWidth = 1.4,
    );

    // Yatay perspektif çizgileri
    for (var i = 1; i <= 5; i++) {
      final t = i / 5.0;
      final y = horizonY + (size.height - horizonY) * (t * t);
      canvas.drawLine(Offset(0, y), Offset(size.width, y), linePaint);
    }

    // Pusula açısına göre kayan dikey referans çizgileri
    final shift = ((headingDegrees % 30.0) / 30.0) * 60.0;
    for (var x = -60.0; x <= size.width + 60.0; x += 60.0) {
      final px = x - shift;
      canvas.drawLine(
        Offset(px, horizonY - 12),
        Offset(px, horizonY + 12),
        linePaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _ArHudGridPainter oldDelegate) =>
      oldDelegate.headingDegrees != headingDegrees;
}

class _CompassHeaderPill extends StatelessWidget {
  const _CompassHeaderPill({
    required this.headingDegrees,
    required this.targetName,
    required this.isSimulated,
    this.onTapTarget,
  });

  final double headingDegrees;
  final String targetName;
  final bool isSimulated;
  final VoidCallback? onTapTarget;

  @override
  Widget build(BuildContext context) {
    final cardinal = ArMath.cardinalDirectionLabel(headingDegrees);
    return GestureDetector(
      onTap: onTapTarget,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: AppColors.navy.withValues(alpha: 0.78),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: AppColors.softSky.withValues(alpha: 0.4),
          ),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: AppColors.primaryBlue.withValues(alpha: 0.35),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                '${headingDegrees.round()}° $cardinal',
                style: const TextStyle(
                  color: AppColors.white,
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    targetName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppColors.white,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    isSimulated ? 'Simülasyon Modu' : 'Canlı AR Rehber',
                    style: const TextStyle(
                      color: AppColors.softSky,
                      fontSize: 10.5,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
            if (onTapTarget != null)
              const Icon(
                Icons.swap_horiz_rounded,
                color: AppColors.softSky,
                size: 18,
              ),
          ],
        ),
      ),
    );
  }
}

class _SimulationControlsCard extends StatelessWidget {
  const _SimulationControlsCard({
    required this.headingDegrees,
    required this.distanceMeters,
    required this.targetBearingDegrees,
    required this.onHeadingChanged,
    required this.onDistanceChanged,
    required this.onAlignToTarget,
  });

  final double headingDegrees;
  final double distanceMeters;
  final double targetBearingDegrees;
  final ValueChanged<double> onHeadingChanged;
  final ValueChanged<double> onDistanceChanged;
  final VoidCallback onAlignToTarget;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 8),
      decoration: BoxDecoration(
        color: AppColors.navy.withValues(alpha: 0.86),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: AppColors.softSky.withValues(alpha: 0.4),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              const Icon(
                Icons.explore_rounded,
                color: AppColors.softSky,
                size: 16,
              ),
              const SizedBox(width: 6),
              const Text(
                'AR Simülasyon Kontrolleri',
                style: TextStyle(
                  color: AppColors.white,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const Spacer(),
              TextButton(
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  minimumSize: const Size(0, 28),
                  foregroundColor: const Color(0xFF4ADE80),
                ),
                onPressed: onAlignToTarget,
                child: const Text(
                  'Hedefe Çevir',
                  style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
          Row(
            children: [
              const SizedBox(
                width: 58,
                child: Text(
                  'Pusula',
                  style: TextStyle(color: AppColors.softSky, fontSize: 11),
                ),
              ),
              Expanded(
                child: Slider(
                  key: const ValueKey('ar_sim_heading_slider'),
                  value: headingDegrees.clamp(0.0, 359.0),
                  min: 0,
                  max: 359,
                  activeColor: AppColors.primaryBlue,
                  inactiveColor: Colors.white24,
                  onChanged: onHeadingChanged,
                ),
              ),
              SizedBox(
                width: 44,
                child: Text(
                  '${headingDegrees.round()}°',
                  textAlign: TextAlign.end,
                  style: const TextStyle(
                    color: AppColors.white,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          Row(
            children: [
              const SizedBox(
                width: 58,
                child: Text(
                  'Mesafe',
                  style: TextStyle(color: AppColors.softSky, fontSize: 11),
                ),
              ),
              Expanded(
                child: Slider(
                  key: const ValueKey('ar_sim_distance_slider'),
                  value: distanceMeters.clamp(5.0, 300.0),
                  min: 5,
                  max: 300,
                  activeColor: const Color(0xFF38BDF8),
                  inactiveColor: Colors.white24,
                  onChanged: onDistanceChanged,
                ),
              ),
              SizedBox(
                width: 44,
                child: Text(
                  '${distanceMeters.round()}m',
                  textAlign: TextAlign.end,
                  style: const TextStyle(
                    color: AppColors.white,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _HudCircleButton extends StatelessWidget {
  const _HudCircleButton({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.active = false,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;
  final bool active;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(999),
        child: Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: active
                ? AppColors.primaryBlue
                : AppColors.navy.withValues(alpha: 0.78),
            border: Border.all(
              color: AppColors.softSky.withValues(alpha: 0.45),
            ),
          ),
          child: Icon(icon, color: AppColors.white, size: 20),
        ),
      ),
    );
  }
}

class _ArBottomActionChip extends StatelessWidget {
  const _ArBottomActionChip({
    super.key,
    required this.icon,
    required this.label,
    required this.active,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(999),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
        decoration: BoxDecoration(
          color: active
              ? AppColors.primaryBlue
              : AppColors.navy.withValues(alpha: 0.8),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: active
                ? AppColors.white.withValues(alpha: 0.7)
                : AppColors.softSky.withValues(alpha: 0.4),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: AppColors.white, size: 16),
            const SizedBox(width: 6),
            Text(
              label,
              style: const TextStyle(
                color: AppColors.white,
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DetailSection extends StatelessWidget {
  const _DetailSection({required this.title, required this.body});

  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              color: AppColors.softSky,
              fontSize: 12,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.4,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            body,
            style: TextStyle(
              color: AppColors.white.withValues(alpha: 0.9),
              fontSize: 14,
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }
}
