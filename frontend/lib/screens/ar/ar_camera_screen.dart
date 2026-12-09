import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../models/ar_audio_guide.dart';
import '../../models/ar_target.dart';
import '../../models/historical_place.dart';
import '../../services/ar_audio_guide_controller.dart';
import '../../services/ar_sensor_controller.dart';
import '../../theme/app_theme.dart';
import '../../utils/ar_math.dart';
import '../../widgets/ar_calibration_sheet.dart';
import '../../widgets/ar_direction_arrow.dart';
import '../../widgets/ar_figure_eight_calibration_overlay.dart';
import '../../widgets/ar_multi_target_layer.dart';

/// Canlı kamera görüntüsü üzerinde konum ve pusula tabanlı AR tanıtım ekranı.
///
/// - Fiziksel mobil cihazda canlı arka kamera + GPS + pusula ile çalışır.
/// - Kamera/sensör erişimi olmayan veya deneme amaçlı açılan durumlarda
///   simülasyon arka planı ve yön/mesafe kaydırıcılarıyla kesintisiz çalışır.
/// - Uygulama yaşam döngüsünü (`WidgetsBindingObserver`) dinleyerek arka planda
///   kamerayı ve sensörleri güvenle duraklatır, dönüşte yeniden başlatır.
class ArCameraScreen extends StatefulWidget {
  const ArCameraScreen({
    super.key,
    required this.places,
    this.initialPlace,
    this.simulationMode = false,
    this.initialSimulatedDistanceMeters = 45.0,
    this.nearbyPinRadiusMeters = 300.0,
    this.enableHardwareCamera = true,
    this.showPreLaunchCalibration,
    this.initialGpsAccuracyMeters,
    this.showDebugTools,
    this.audioPlaybackAdapter,
    this.sensorController,
  });

  final List<HistoricalPlace> places;
  final HistoricalPlace? initialPlace;
  final bool simulationMode;
  final double initialSimulatedDistanceMeters;

  /// Çoklu AR pinleri ve radar şeridinde gösterilecek maksimum yakınlık yarıçapı (metre).
  final double nearbyPinRadiusMeters;

  /// Widget testlerinde donanım kamerasını başlatmamak için `false` verilebilir.
  final bool enableHardwareCamera;

  /// AR başlamadan önce animasyonlu "8 çizme" pusula kalibrasyonu menüsünün gösterilip
  /// gösterilmeyeceği. Varsayılan (`null`): canlı modda GPS doğruluğu yetersizse gösterilir,
  /// GPS zaten iyiyse (<= 12 m) doğrudan AR başlar.
  final bool? showPreLaunchCalibration;

  /// Harita sekmesinden bilinen son GPS doğruluk yarıçapı (metre).
  final double? initialGpsAccuracyMeters;

  /// Hata ayıklama çizgisi/butonlarının görünüp görünmeyeceği (varsayılan: simulationMode).
  final bool? showDebugTools;

  /// Widget testlerinde ses oynatıcıyı enjekte etmek için opsiyonel adaptör.
  final ArAudioPlaybackAdapter? audioPlaybackAdapter;

  /// İsteğe bağlı harici sensör denetleyicisi (özellikle yaşam döngüsü testleri için).
  final ArSensorController? sensorController;

  @override
  State<ArCameraScreen> createState() => _ArCameraScreenState();
}

class _ArCameraScreenState extends State<ArCameraScreen>
    with WidgetsBindingObserver {
  late final ArSensorController _sensorController;
  late final bool _ownsSensorController;
  late final ArAudioGuideController _audioGuideController;

  CameraController? _cameraController;
  bool _cameraReady = false;
  bool _isCameraInitializing = false;
  late ArCameraInitStatus _cameraInitStatus;
  late bool _showPreLaunchCalibration;
  bool _allowNarrationWithoutCamera = false;
  int _cameraEpoch = 0;
  String? _cameraStatusNote;

  late bool _showDebugCornerLines;
  late bool _showSimulationPanel;

  bool get _debugToolsEnabled => widget.showDebugTools ?? widget.simulationMode;

  static const double _fallbackHorizontalFovDegrees = 50.0;
  static const double _fallbackVerticalFovDegrees = 62.0;

  ({double horizontal, double vertical}) _resolveVisibleFov(Size viewportSize) {
    final fovScale = _sensorController.fovScale;
    final previewSize =
        _cameraReady ? _cameraController?.value.previewSize : null;
    if (previewSize != null &&
        previewSize.width > 0 &&
        previewSize.height > 0) {
      return ArMath.computeVisibleCameraFov(
        screenWidth: viewportSize.width,
        screenHeight: viewportSize.height,
        previewLongSide: previewSize.width,
        previewShortSide: previewSize.height,
        fovScale: fovScale,
      );
    }
    return (
      horizontal: (_fallbackHorizontalFovDegrees * fovScale).clamp(20.0, 110.0),
      vertical: (_fallbackVerticalFovDegrees * fovScale).clamp(25.0, 120.0),
    );
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _showSimulationPanel = false;
    _showDebugCornerLines = _debugToolsEnabled;
    _cameraInitStatus = widget.enableHardwareCamera
        ? ArCameraInitStatus.checking
        : ArCameraInitStatus.ready;
    _audioGuideController = ArAudioGuideController(
      adapter: widget.audioPlaybackAdapter,
    );
    _ownsSensorController = widget.sensorController == null;
    _sensorController = widget.sensorController ??
        ArSensorController(
          places: widget.places,
          initialSimulationMode: widget.simulationMode,
          initialGpsAccuracyMeters: widget.initialGpsAccuracyMeters,
          initialTargetPlaceId: widget.initialPlace?.id,
        );
    _showPreLaunchCalibration = widget.showPreLaunchCalibration ??
        (!widget.simulationMode &&
            widget.enableHardwareCamera &&
            !_sensorController.isAccuracySufficientForDirectStart);
    _sensorController.addListener(_onSensorUpdated);

    if (_ownsSensorController) {
      if (widget.simulationMode && widget.places.isNotEmpty) {
        final target = widget.initialPlace ?? widget.places.first;
        _sensorController.simulateNearPlace(
          target,
          distanceMeters: widget.initialSimulatedDistanceMeters,
        );
      } else {
        unawaited(_sensorController.loadSavedCalibration());
        unawaited(_sensorController.startSensors());
      }
    }

    if (widget.enableHardwareCamera) {
      unawaited(_initCamera(fromInitState: true));
    } else {
      _cameraStatusNote = 'Simülasyon kamera arka planı aktif';
    }

    _onSensorUpdated();
  }

  /// Sesli anlatım yalnızca kamera doğrulandığında (veya kullanıcı kamerasız devamı
  /// seçtiğinde) ve 8 çizme ön kalibrasyon menüsü tamamlandığında başlatılır.
  bool get _isCameraVerifiedForNarration =>
      !widget.enableHardwareCamera ||
      _cameraReady ||
      _allowNarrationWithoutCamera;

  bool get _isArExperienceReady =>
      !_showPreLaunchCalibration && _isCameraVerifiedForNarration;

  void _maybeAutoDismissCalibration() {
    if (widget.showPreLaunchCalibration != null) return;
    if (!_showPreLaunchCalibration) return;
    if (!_isCameraVerifiedForNarration) return;
    if (!_sensorController.isAccuracySufficientForDirectStart) return;
    if (mounted) {
      setState(() {
        _showPreLaunchCalibration = false;
      });
    } else {
      _showPreLaunchCalibration = false;
    }
  }

  void _onSensorUpdated() {
    _maybeAutoDismissCalibration();
    if (!_isArExperienceReady) return;
    _audioGuideController.onProximityUpdated(_sensorController.activeTarget);
  }

  void _completePreLaunchCalibration() {
    if (!_showPreLaunchCalibration) return;
    setState(() {
      _showPreLaunchCalibration = false;
    });
    _onSensorUpdated();
  }

  void _continueWithoutCamera() {
    setState(() {
      _allowNarrationWithoutCamera = true;
      _showPreLaunchCalibration = false;
    });
    _onSensorUpdated();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.inactive:
      case AppLifecycleState.paused:
      case AppLifecycleState.hidden:
      case AppLifecycleState.detached:
        _sensorController.pauseSensors();
        unawaited(_releaseCamera());
      case AppLifecycleState.resumed:
        unawaited(_sensorController.resumeSensors());
        if (widget.enableHardwareCamera &&
            _cameraController == null &&
            !_isCameraInitializing) {
          unawaited(_initCamera());
        }
    }
  }

  Future<void> _releaseCamera() async {
    _cameraEpoch++;
    final controller = _cameraController;
    _cameraController = null;
    _isCameraInitializing = false;
    if (mounted && _cameraReady) {
      setState(() {
        _cameraReady = false;
      });
    } else {
      _cameraReady = false;
    }
    if (controller != null) {
      try {
        await controller.dispose();
      } catch (_) {
        // Arka plana geçişte kamera zaten serbest bırakılmış olabilir.
      }
    }
  }

  Future<void> _initCamera({bool fromInitState = false}) async {
    // Masaüstü Linux/Windows/macOS ortamlarında genellikle camera eklentisi desteklenmez.
    final isMobileOrWeb = kIsWeb ||
        defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS;
    if (!isMobileOrWeb) {
      if (fromInitState) {
        _cameraReady = false;
        _cameraInitStatus = ArCameraInitStatus.failed;
        _showPreLaunchCalibration = true;
        _cameraStatusNote =
            'Masaüstü önizleme modu — canlı kamera Android/iOS cihazlarda açılır.';
      } else if (mounted) {
        setState(() {
          _cameraReady = false;
          _cameraInitStatus = ArCameraInitStatus.failed;
          _showPreLaunchCalibration = true;
          _cameraStatusNote =
              'Masaüstü önizleme modu — canlı kamera Android/iOS cihazlarda açılır.';
        });
      }
      return;
    }

    final epoch = ++_cameraEpoch;
    _isCameraInitializing = true;
    if (!fromInitState && mounted) {
      setState(() {
        _cameraInitStatus = ArCameraInitStatus.checking;
        _cameraStatusNote = null;
      });
    } else {
      _cameraInitStatus = ArCameraInitStatus.checking;
      _cameraStatusNote = null;
    }

    try {
      final cameras = await availableCameras();
      if (!mounted || epoch != _cameraEpoch) {
        _isCameraInitializing = false;
        return;
      }
      if (cameras.isEmpty) {
        _isCameraInitializing = false;
        setState(() {
          _cameraReady = false;
          _cameraInitStatus = ArCameraInitStatus.failed;
          _showPreLaunchCalibration = true;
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
      if (!mounted || epoch != _cameraEpoch) {
        await controller.dispose();
        _isCameraInitializing = false;
        return;
      }
      _isCameraInitializing = false;
      setState(() {
        _cameraController = controller;
        _cameraReady = true;
        _cameraInitStatus = ArCameraInitStatus.ready;
        _cameraStatusNote = null;
      });
      _onSensorUpdated();
    } catch (_) {
      _isCameraInitializing = false;
      if (!mounted || epoch != _cameraEpoch) return;
      setState(() {
        _cameraReady = false;
        _cameraInitStatus = ArCameraInitStatus.failed;
        _showPreLaunchCalibration = true;
        _cameraStatusNote =
            'Kamera izni verilmedi veya açılamadı.';
      });
    }
  }

  @override
  void dispose() {
    _sensorController.removeListener(_onSensorUpdated);
    _audioGuideController.dispose();
    WidgetsBinding.instance.removeObserver(this);
    _cameraEpoch++;
    _cameraController?.dispose();
    _cameraController = null;
    if (_ownsSensorController) {
      _sensorController.dispose();
    }
    super.dispose();
  }

  void _selectTargetInPlace(ArTarget target) {
    _sensorController.selectTarget(target.place.id);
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

  void _openCalibrationMenu(ArTarget? target) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.navy.withValues(alpha: 0.94),
      barrierColor: Colors.black.withValues(alpha: 0.25),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => ArCalibrationSheet(
        sensorController: _sensorController,
        activeTarget: target,
      ),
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
                  _selectTargetInPlace(item);
                  if (_sensorController.simulationMode &&
                      item.distanceMeters > widget.nearbyPinRadiusMeters) {
                    _sensorController.simulateNearPlace(
                      item.place,
                      distanceMeters: 45.0,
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
        listenable: Listenable.merge([_sensorController, _audioGuideController]),
        builder: (context, _) {
          final baseTarget = _sensorController.activeTarget;
          final activeCue = _audioGuideController.activeFocusCue;
          final userLoc = _sensorController.userLocation;
          final ArTarget? target =
              (baseTarget != null && activeCue != null && userLoc != null)
                  ? (ArTarget.fromFocusCue(
                        cue: activeCue,
                        hostPlace: baseTarget.place,
                        userLocation: userLoc,
                        allPlaces: widget.places,
                      ) ??
                      baseTarget)
                  : baseTarget;
          final targets = _sensorController.targets;
          final heading = _sensorController.headingDegrees;
          final pitch = _sensorController.pitchDegrees;
          final fastHeading = _sensorController.fastHeadingDegrees;
          final fastPitch = _sensorController.fastPitchDegrees;
          final roll = _sensorController.rollDegrees;

          return LayoutBuilder(
            builder: (context, constraints) {
              final visibleFov = _resolveVisibleFov(
                Size(constraints.maxWidth, constraints.maxHeight),
              );
              final horizontalFovDegrees = visibleFov.horizontal;
              final verticalFovDegrees = visibleFov.vertical;

              return Stack(
                fit: StackFit.expand,
                children: [
                  // 1. Arka Plan: Canlı Kamera veya Simülasyon HUD Görünümü
                  if (_cameraReady && _cameraController != null)
                    FittedBox(
                      fit: BoxFit.cover,
                      child: SizedBox(
                        width:
                            _cameraController!.value.previewSize?.height ?? 720,
                        height:
                            _cameraController!.value.previewSize?.width ?? 1280,
                        child: CameraPreview(_cameraController!),
                      ),
                    )
                  else
                    _SimulatedCameraBackdrop(
                      headingDegrees: heading,
                      pitchDegrees: pitch,
                      statusNote: _cameraStatusNote,
                    ),

                  // 2. Yakındaki Tüm İkincil AR Hedef Pin'leri (Mesafeye göre ölçeklenir)
                  if (targets.length > 1)
                    ArMultiTargetLayer(
                      targets: targets,
                      activeTargetId: target?.place.id,
                      headingDegrees: fastHeading,
                      pitchDegrees: fastPitch,
                      rollDegrees: roll,
                      horizontalFovDegrees: horizontalFovDegrees,
                      verticalFovDegrees: verticalFovDegrees,
                      nearbyRadiusMeters: widget.nearbyPinRadiusMeters,
                      onSelectTarget: _selectTargetInPlace,
                    ),

                  // 2b. Hata ayıklama: ekran köşelerinden hedefin 3D izdüşüm konumuna çizgiler
                  if (_showDebugCornerLines && target != null)
                    Positioned.fill(
                      child: IgnorePointer(
                        child: CustomPaint(
                          key: const ValueKey('ar_debug_corner_lines'),
                          painter: _ArDebugCornerLinesPainter(
                            target: target,
                            headingDegrees: fastHeading,
                            pitchDegrees: fastPitch,
                            rollDegrees: roll,
                            horizontalFovDegrees: horizontalFovDegrees,
                            verticalFovDegrees: verticalFovDegrees,
                          ),
                        ),
                      ),
                    ),

                  // 3. Aktif Hedefin Konuma Sabitlenmiş AR Bilgi Kartı (fade geçişli)
                  _ArAnchoredPlaceCard(
                    target: target,
                    pinHeadingDegrees: fastHeading,
                    pinPitchDegrees: fastPitch,
                    cardHeadingDegrees: heading,
                    cardPitchDegrees: pitch,
                    rollDegrees: roll,
                    horizontalFovDegrees: horizontalFovDegrees,
                    verticalFovDegrees: verticalFovDegrees,
                    onOpenDetails: target == null
                        ? null
                        : () => _openFullPlaceDetails(target.place),
                  ),

                  // 4. Sade Üst Bar
                  Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    child: SafeArea(
                      bottom: false,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                        child: Row(
                          children: [
                            _HudCircleButton(
                              icon: Icons.arrow_back_rounded,
                              tooltip: 'Geri Dön',
                              onPressed: () => Navigator.of(context).pop(),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: _CompassHeaderPill(
                                targetName:
                                    baseTarget?.place.name ?? 'Durak yok',
                                onTapTarget: targets.length > 1
                                    ? () =>
                                        _openTargetPicker(targets, baseTarget)
                                    : null,
                              ),
                            ),
                            const SizedBox(width: 10),
                            _HudCircleButton(
                              key: const ValueKey('ar_calibration_button'),
                              icon: Icons.compass_calibration_rounded,
                              tooltip: 'AR Kalibrasyon',
                              active: _sensorController.hasCalibrationOffset,
                              onPressed: () => _openCalibrationMenu(target),
                            ),
                            if (_debugToolsEnabled) ...[
                              const SizedBox(width: 10),
                              _HudCircleButton(
                                key: const ValueKey('ar_debug_lines_toggle'),
                                icon: Icons.bug_report_rounded,
                                tooltip: 'Hata Ayıklama Çizgileri',
                                active: _showDebugCornerLines,
                                onPressed: () => setState(
                                  () => _showDebugCornerLines =
                                      !_showDebugCornerLines,
                                ),
                              ),
                            ],
                            if (widget.simulationMode) ...[
                              const SizedBox(width: 10),
                              _HudCircleButton(
                                key: const ValueKey('ar_sim_panel_toggle'),
                                icon: Icons.tune_rounded,
                                tooltip: 'Simülasyon Kontrolleri',
                                active: _showSimulationPanel,
                                onPressed: () => setState(
                                  () => _showSimulationPanel =
                                      !_showSimulationPanel,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),

                  // 5. Alt Bölüm: Simülasyon Kontrolleri + Yön Pusulası (üstte) + Ses Rehberi (altta)
                  Positioned(
                    left: 14,
                    right: 14,
                    bottom: 0,
                    child: SafeArea(
                      top: false,
                      child: Padding(
                        padding: const EdgeInsets.only(bottom: 14),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (_showSimulationPanel && target != null) ...[
                              _SimulationControlsCard(
                                headingDegrees: heading,
                                pitchDegrees: pitch,
                                distanceMeters: baseTarget?.distanceMeters ??
                                    target.distanceMeters,
                                targetBearingDegrees: target.bearingDegrees,
                                onHeadingChanged:
                                    _sensorController.setSimulatedHeading,
                                onPitchChanged:
                                    _sensorController.setSimulatedPitch,
                                onDistanceChanged: _sensorController
                                    .setSimulatedDistanceToActiveTarget,
                                onAlignToTarget: () {
                                  _sensorController.setSimulatedHeading(
                                    target.bearingDegrees,
                                  );
                                  _sensorController.setSimulatedPitch(
                                    target.elevationAngleDegrees(),
                                  );
                                },
                              ),
                              const SizedBox(height: 10),
                            ],
                            if (target != null)
                              ArDirectionArrow(
                                target: target,
                                headingDegrees: heading,
                              ),
                            if (_audioGuideController.hasAudioGuide) ...[
                              if (target != null) const SizedBox(height: 10),
                              _ArAudioGuideBar(
                                key: const ValueKey('ar_audio_guide_bar'),
                                controller: _audioGuideController,
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),

                  // 5b. Debug sensör HUD'u (yalnızca AR Test Menüsü / debug araçları açıkken)
                  if (_debugToolsEnabled)
                    Positioned(
                      left: 12,
                      top: 118,
                      child: IgnorePointer(
                        child: _ArSensorDebugHud(
                          sensorController: _sensorController,
                          horizontalFovDegrees: horizontalFovDegrees,
                          verticalFovDegrees: verticalFovDegrees,
                        ),
                      ),
                    ),

                  // 6. AR Başlatma Öncesi "8 Çizme" Pusula Kalibrasyonu ve Kamera Doğrulama Menüsü
                  if (_showPreLaunchCalibration)
                    ArFigureEightCalibrationOverlay(
                      sensorController: _sensorController,
                      cameraStatus: _cameraInitStatus,
                      cameraErrorMessage: _cameraStatusNote,
                      targetName: target?.displayName,
                      onStartAr: _completePreLaunchCalibration,
                      onRetryCamera: () => unawaited(_initCamera()),
                      onContinueWithoutCamera: _continueWithoutCamera,
                      onClose: () => Navigator.of(context).maybePop(),
                    ),
                ],
              );
            },
          );
        },
      ),
    );
  }
}

class _ArSensorDebugHud extends StatelessWidget {
  const _ArSensorDebugHud({
    required this.sensorController,
    required this.horizontalFovDegrees,
    required this.verticalFovDegrees,
  });

  final ArSensorController sensorController;
  final double horizontalFovDegrees;
  final double verticalFovDegrees;

  @override
  Widget build(BuildContext context) {
    final rawCompass = sensorController.rawCompassHeadingDegrees;
    final fusedH = sensorController.fastHeadingDegrees;
    final pitch = sensorController.fastPitchDegrees;
    final roll = sensorController.rollDegrees;
    final gpsAcc = sensorController.gpsAccuracyMeters;
    final gyroLabel = sensorController.isGyroscopeActive ? 'GYRO' : 'NO-GYRO';
    final rawLabel = rawCompass != null ? '${rawCompass.toStringAsFixed(1)}°' : '--';
    final gpsLabel = gpsAcc != null ? '±${gpsAcc.round()}m' : '--';

    return Container(
      key: const ValueKey('ar_sensor_debug_hud'),
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.62),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
      ),
      child: Text(
        'Ham: $rawLabel  Füz: ${fusedH.toStringAsFixed(1)}°  ($gyroLabel)\n'
        'P: ${pitch.toStringAsFixed(1)}°  R: ${roll.toStringAsFixed(1)}°  GPS: $gpsLabel\n'
        'FOV: ${horizontalFovDegrees.toStringAsFixed(1)}°×${verticalFovDegrees.toStringAsFixed(1)}° (${sensorController.fovScale.toStringAsFixed(2)}×)',
        style: const TextStyle(
          color: Color(0xFFD8F3FF),
          fontSize: 10.5,
          height: 1.3,
          fontFeatures: [ui.FontFeature.tabularFigures()],
        ),
      ),
    );
  }
}

class _ArAnchoredPlaceCard extends StatefulWidget {
  const _ArAnchoredPlaceCard({
    required this.target,
    required this.pinHeadingDegrees,
    required this.pinPitchDegrees,
    required this.cardHeadingDegrees,
    required this.cardPitchDegrees,
    this.rollDegrees = 0.0,
    required this.horizontalFovDegrees,
    required this.verticalFovDegrees,
    required this.onOpenDetails,
  });

  final ArTarget? target;
  final double pinHeadingDegrees;
  final double pinPitchDegrees;
  final double cardHeadingDegrees;
  final double cardPitchDegrees;
  final double rollDegrees;
  final double horizontalFovDegrees;
  final double verticalFovDegrees;
  final VoidCallback? onOpenDetails;

  @override
  State<_ArAnchoredPlaceCard> createState() => _ArAnchoredPlaceCardState();
}

class _ArAnchoredPlaceCardState extends State<_ArAnchoredPlaceCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _entryController;
  late final Animation<double> _entryOpacity;

  @override
  void initState() {
    super.initState();
    _entryController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 280),
    );
    _entryOpacity = CurvedAnimation(
      parent: _entryController,
      curve: Curves.easeOutCubic,
    );
    _entryController.forward();
  }

  @override
  void dispose() {
    _entryController.dispose();
    super.dispose();
  }

  String _targetIdentityKey(ArTarget? target) {
    if (target == null) return 'none';
    final cue = target.focusCue;
    if (cue != null) {
      return 'cue_${cue.id}_${cue.startSeconds}_${cue.title}';
    }
    return 'place_${target.place.id}';
  }

  @override
  Widget build(BuildContext context) {
    final target = widget.target;
    final Widget activeChild;

    if (target == null) {
      activeChild = const SizedBox.shrink(
        key: ValueKey('ar_focus_none'),
      );
    } else {
      final relativeAngle = target.relativeAngle(widget.pinHeadingDegrees);
      final relativePitch = target.relativePitch(widget.pinPitchDegrees);
      final pinProjection = ArMath.projectToScreenNormalized(
        relativeYawDegrees: relativeAngle,
        relativePitchDegrees: relativePitch,
        rollDegrees: widget.rollDegrees,
        horizontalFovDegrees: widget.horizontalFovDegrees,
        verticalFovDegrees: widget.verticalFovDegrees,
      );
      final normalizedX = pinProjection.x;
      final normalizedY = pinProjection.y;

      final cardProjection = ArMath.projectToScreenNormalized(
        relativeYawDegrees: target.relativeAngle(widget.cardHeadingDegrees),
        relativePitchDegrees: target.relativePitch(widget.cardPitchDegrees),
        rollDegrees: widget.rollDegrees,
        horizontalFovDegrees: widget.horizontalFovDegrees,
        verticalFovDegrees: widget.verticalFovDegrees,
      );
      final cardNormalizedX = cardProjection.x;
      final cardNormalizedY = cardProjection.y;

      final inHorizontalView =
          !pinProjection.isBehindCamera && normalizedX.abs() <= 1.08;
      final inVerticalView = normalizedY.abs() <= 1.08;

      final viewMode = !inHorizontalView
          ? (relativeAngle > 0 ? 'off_right' : 'off_left')
          : !inVerticalView
              ? (relativePitch > 0 ? 'off_top' : 'off_bottom')
              : 'in_view';
      final contentKey = ValueKey(
        'ar_focus_${_targetIdentityKey(target)}_$viewMode',
      );

      activeChild = KeyedSubtree(
        key: contentKey,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;
            final height = constraints.maxHeight;

            if (!inHorizontalView) {
              final isRight = relativeAngle > 0;
              return Align(
                alignment:
                    isRight ? Alignment.centerRight : Alignment.centerLeft,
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
                              target.displayName,
                              style: const TextStyle(
                                color: AppColors.white,
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            Text(
                              target.formattedDistance,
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

            if (!inVerticalView) {
              final isAbove = relativePitch > 0;
              return Align(
                alignment:
                    isAbove ? Alignment.topCenter : Alignment.bottomCenter,
                child: Padding(
                  padding: EdgeInsets.only(
                    top: isAbove ? 136 : 0,
                    bottom: isAbove ? 0 : 196,
                  ),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.navy.withValues(alpha: 0.85),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: AppColors.softSky.withValues(alpha: 0.6),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          isAbove
                              ? Icons.keyboard_arrow_up_rounded
                              : Icons.keyboard_arrow_down_rounded,
                          color: AppColors.softSky,
                          size: 20,
                        ),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            '${ArMath.verticalInstructionLabel(relativePitch)} • ${target.displayName}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: AppColors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }

            // 1. Nokta (pin) ekranın tamamında seri sensörle serbestçe hareket eder.
            final pinX = (width / 2.0) + normalizedX * (width * 0.50);
            final pinY = (height * 0.50) + normalizedY * (height * 0.50);

            // 2. Metin kutusu ağır yumuşatmalı açılarla ve kenarlarda kısıtlı hareket eder.
            final smoothX = (width / 2.0) + cardNormalizedX * (width * 0.50);
            final smoothY = (height * 0.50) + cardNormalizedY * (height * 0.50);
            final cardWidth = math.min(264.0, width - 36.0);
            const estimatedCardHeight = 86.0;
            final cardLeft = (smoothX - cardWidth / 2.0)
                .clamp(18.0, math.max(18.0, width - cardWidth - 18.0))
                .toDouble();
            final cardTop = (smoothY - estimatedCardHeight - 28.0)
                .clamp(132.0, math.max(132.0, height - 255.0))
                .toDouble();

            final anchorX = cardLeft + cardWidth / 2.0;
            final anchorY = cardTop + estimatedCardHeight;
            final dotColor = target.isFocusCueOverride
                ? target.focusCue!.accentColor
                : target.place.category.color;

            return Stack(
              children: [
                // Metin kutusunun altından serbest noktaya uzanan dinamik bağlantı çizgisi
                Positioned.fill(
                  child: IgnorePointer(
                    child: CustomPaint(
                      painter: _ArTetherLinePainter(
                        start: Offset(anchorX, anchorY),
                        end: Offset(pinX, pinY),
                        color: AppColors.softSky.withValues(alpha: 0.72),
                      ),
                    ),
                  ),
                ),

                // Serbest hareket eden hedef noktası (pin)
                Positioned(
                  left: pinX - 9,
                  top: pinY - 9,
                  child: IgnorePointer(
                    child: Container(
                      width: 18,
                      height: 18,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: dotColor,
                        border: Border.all(color: AppColors.white, width: 2.5),
                        boxShadow: [
                          BoxShadow(
                            color: dotColor.withValues(alpha: 0.75),
                            blurRadius: 12,
                            spreadRadius: 1,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),

                // Kenarlarda kısıtlı kalan, her zaman okunaklı metin kutusu
                Positioned(
                  left: cardLeft,
                  top: cardTop,
                  width: cardWidth,
                  child: GestureDetector(
                    onTap: widget.onOpenDetails,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 11,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.navy.withValues(alpha: 0.84),
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: dotColor.withValues(alpha: 0.85),
                          width: 1.5,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.36),
                            blurRadius: 16,
                            offset: const Offset(0, 6),
                          ),
                        ],
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (target.isFocusCueOverride) ...[
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.center_focus_strong_rounded,
                                  size: 13,
                                  color: dotColor,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  'SESLİ REHBER ODAĞI',
                                  style: TextStyle(
                                    color: dotColor,
                                    fontSize: 10,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 0.6,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 3),
                          ],
                          Text(
                            target.displayName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: AppColors.white,
                              fontSize: 15.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            target.displayGuide,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: AppColors.white.withValues(alpha: 0.88),
                              fontSize: 12,
                              height: 1.32,
                            ),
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

    return FadeTransition(
      opacity: _entryOpacity,
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 300),
        reverseDuration: const Duration(milliseconds: 240),
        switchInCurve: Curves.easeOutCubic,
        switchOutCurve: Curves.easeInCubic,
        layoutBuilder: (currentChild, previousChildren) => Stack(
          fit: StackFit.expand,
          children: [
            for (final prev in previousChildren) IgnorePointer(child: prev),
            ?currentChild,
          ],
        ),
        transitionBuilder: (child, animation) => FadeTransition(
          opacity: animation,
          child: child,
        ),
        child: activeChild,
      ),
    );
  }
}

class _ArTetherLinePainter extends CustomPainter {
  const _ArTetherLinePainter({
    required this.start,
    required this.end,
    required this.color,
  });

  final Offset start;
  final Offset end;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(start, end, paint);
  }

  @override
  bool shouldRepaint(covariant _ArTetherLinePainter oldDelegate) =>
      oldDelegate.start != start ||
      oldDelegate.end != end ||
      oldDelegate.color != color;
}

/// Hata ayıklama amaçlı: ekranın 4 köşesinden hedefin 3D ortamdaki konumuna
/// mesafeyi görsel olarak (perspektif çerçeve + derinlik geçitleri + renk geçişi)
/// gösteren 3B derinlik koridoru çizer.
class _ArDebugCornerLinesPainter extends CustomPainter {
  const _ArDebugCornerLinesPainter({
    required this.target,
    required this.headingDegrees,
    required this.pitchDegrees,
    this.rollDegrees = 0.0,
    required this.horizontalFovDegrees,
    required this.verticalFovDegrees,
  });

  final ArTarget target;
  final double headingDegrees;
  final double pitchDegrees;
  final double rollDegrees;
  final double horizontalFovDegrees;
  final double verticalFovDegrees;

  static Color _colorForDistance(double distanceMeters, bool isBehindCamera) {
    if (isBehindCamera) {
      return const Color(0xFFFF6B6B);
    }
    const nearColor = Color(0xFF00FF88); // <= 15 m: yakın (parlak yeşil)
    const midColor = Color(0xFF00E5FF); // ~80 m: orta (camgöbeği)
    const farColor = Color(0xFFFFB300); // >= 220 m: uzak (kehribar)

    if (distanceMeters <= 15.0) return nearColor;
    if (distanceMeters <= 80.0) {
      final t = ((distanceMeters - 15.0) / 65.0).clamp(0.0, 1.0);
      return Color.lerp(nearColor, midColor, t)!;
    }
    final t = ((distanceMeters - 80.0) / 140.0).clamp(0.0, 1.0);
    return Color.lerp(midColor, farColor, t)!;
  }

  static Path _rectPathFromCorners(List<Offset> corners) {
    return Path()
      ..moveTo(corners[0].dx, corners[0].dy)
      ..lineTo(corners[1].dx, corners[1].dy)
      ..lineTo(corners[2].dx, corners[2].dy)
      ..lineTo(corners[3].dx, corners[3].dy)
      ..close();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final relativeAngle = target.relativeAngle(headingDegrees);
    final relativePitch = target.relativePitch(pitchDegrees);
    final projection = ArMath.projectToScreenNormalized(
      relativeYawDegrees: relativeAngle,
      relativePitchDegrees: relativePitch,
      rollDegrees: rollDegrees,
      horizontalFovDegrees: horizontalFovDegrees,
      verticalFovDegrees: verticalFovDegrees,
    );
    final normalizedX = projection.x;
    final normalizedY = projection.y;

    final targetOffset = Offset(
      (size.width / 2.0) + normalizedX * (size.width * 0.50),
      (size.height * 0.50) + normalizedY * (size.height * 0.50),
    );
    if (!targetOffset.dx.isFinite || !targetOffset.dy.isFinite) {
      return;
    }

    final distanceMeters = target.distanceMeters;
    final isBehindCamera = relativeAngle.abs() > 90.0;
    final baseColor = _colorForDistance(distanceMeters, isBehindCamera);
    final behindFactor = isBehindCamera ? 0.55 : 1.0;

    // Saat yönünde ekran köşeleri: Sol-Üst, Sağ-Üst, Sağ-Alt, Sol-Alt
    final screenCorners = <Offset>[
      Offset.zero,
      Offset(size.width, 0),
      Offset(size.width, size.height),
      Offset(0, size.height),
    ];

    final targetScale = ArMath.projectDepthScale(distanceMeters);
    final targetFrameCorners = <Offset>[
      for (final corner in screenCorners)
        Offset.lerp(targetOffset, corner, targetScale)!,
    ];

    // 1. Ara derinlik geçitleri (ekrandan hedefe uzanan perspektif tünel halkaları)
    final gateDistances = ArMath.generateDepthGateDistances(distanceMeters);
    for (var i = 0; i < gateDistances.length; i++) {
      final gateDistance = gateDistances[i];
      final gateScale = ArMath.projectDepthScale(gateDistance);
      if (gateScale <= targetScale + 0.008) continue;

      final gateCorners = <Offset>[
        for (final corner in screenCorners)
          Offset.lerp(targetOffset, corner, gateScale)!,
      ];
      final depthProgress =
          (gateDistance / math.max(distanceMeters, 1.0)).clamp(0.0, 1.0);
      final gateAlpha =
          (0.14 + (1.0 - depthProgress) * 0.34) * behindFactor;
      final gateStroke = 0.9 + (1.0 - depthProgress) * 0.9;

      final gatePaint = Paint()
        ..color = baseColor.withValues(alpha: gateAlpha)
        ..style = PaintingStyle.stroke
        ..strokeWidth = gateStroke;

      canvas.drawPath(_rectPathFromCorners(gateCorners), gatePaint);
    }

    // 2. Ekranın 4 köşesinden hedef çerçevesinin 4 köşesine uzanan perspektif raylar
    final railShadowPaint = Paint()
      ..color = Colors.black.withValues(alpha: 0.42 * behindFactor)
      ..strokeWidth = 3.2
      ..strokeCap = StrokeCap.round;

    final railPaint = Paint()
      ..color = baseColor.withValues(alpha: 0.85 * behindFactor)
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round;

    for (var i = 0; i < 4; i++) {
      canvas.drawLine(screenCorners[i], targetFrameCorners[i], railShadowPaint);
      canvas.drawLine(screenCorners[i], targetFrameCorners[i], railPaint);
    }

    // 3. Hedefin kendi 3D derinliğindeki perspektif çerçevesi
    final targetFramePath = _rectPathFromCorners(targetFrameCorners);
    final targetFrameShadowPaint = Paint()
      ..color = Colors.black.withValues(alpha: 0.48 * behindFactor)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4.0
      ..strokeJoin = StrokeJoin.round;
    final targetFramePaint = Paint()
      ..color = baseColor.withValues(alpha: 0.95 * behindFactor)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2
      ..strokeJoin = StrokeJoin.round;

    canvas.drawPath(targetFramePath, targetFrameShadowPaint);
    canvas.drawPath(targetFramePath, targetFramePaint);

    // 4. Hedef merkezinde sade nişangâh
    final crossRadius = (10.0 + targetScale * 10.0).clamp(9.0, 18.0);
    final ringPaint = Paint()
      ..color = baseColor.withValues(alpha: 0.88 * behindFactor)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6;

    canvas.drawCircle(targetOffset, crossRadius, ringPaint);
    canvas.drawLine(
      Offset(targetOffset.dx - crossRadius - 4, targetOffset.dy),
      Offset(targetOffset.dx + crossRadius + 4, targetOffset.dy),
      railPaint,
    );
    canvas.drawLine(
      Offset(targetOffset.dx, targetOffset.dy - crossRadius - 4),
      Offset(targetOffset.dx, targetOffset.dy + crossRadius + 4),
      railPaint,
    );
  }

  @override
  bool shouldRepaint(covariant _ArDebugCornerLinesPainter oldDelegate) =>
      oldDelegate.target.place.id != target.place.id ||
      oldDelegate.target.bearingDegrees != target.bearingDegrees ||
      oldDelegate.target.distanceMeters != target.distanceMeters ||
      oldDelegate.headingDegrees != headingDegrees ||
      oldDelegate.pitchDegrees != pitchDegrees ||
      oldDelegate.rollDegrees != rollDegrees ||
      oldDelegate.horizontalFovDegrees != horizontalFovDegrees ||
      oldDelegate.verticalFovDegrees != verticalFovDegrees;
}

class _SimulatedCameraBackdrop extends StatelessWidget {
  const _SimulatedCameraBackdrop({
    required this.headingDegrees,
    required this.pitchDegrees,
    this.statusNote,
  });

  final double headingDegrees;
  final double pitchDegrees;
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
            painter: _ArHudGridPainter(
              headingDegrees: headingDegrees,
              pitchDegrees: pitchDegrees,
            ),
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
  const _ArHudGridPainter({
    required this.headingDegrees,
    required this.pitchDegrees,
  });

  final double headingDegrees;
  final double pitchDegrees;

  @override
  void paint(Canvas canvas, Size size) {
    final pitchOffsetPx = (pitchDegrees / 45.0) * (size.height * 0.22);
    final horizonY = (size.height * 0.56 + pitchOffsetPx)
        .clamp(size.height * 0.2, size.height * 0.85)
        .toDouble();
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
      oldDelegate.headingDegrees != headingDegrees ||
      oldDelegate.pitchDegrees != pitchDegrees;
}

class _CompassHeaderPill extends StatelessWidget {
  const _CompassHeaderPill({
    required this.targetName,
    this.onTapTarget,
  });

  final String targetName;
  final VoidCallback? onTapTarget;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTapTarget,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: AppColors.navy.withValues(alpha: 0.72),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: AppColors.softSky.withValues(alpha: 0.35),
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Flexible(
              child: Text(
                targetName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: AppColors.white,
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            if (onTapTarget != null) ...[
              const SizedBox(width: 6),
              const Icon(
                Icons.swap_horiz_rounded,
                color: AppColors.softSky,
                size: 18,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _SimulationControlsCard extends StatelessWidget {
  const _SimulationControlsCard({
    required this.headingDegrees,
    required this.pitchDegrees,
    required this.distanceMeters,
    required this.targetBearingDegrees,
    required this.onHeadingChanged,
    required this.onPitchChanged,
    required this.onDistanceChanged,
    required this.onAlignToTarget,
  });

  final double headingDegrees;
  final double pitchDegrees;
  final double distanceMeters;
  final double targetBearingDegrees;
  final ValueChanged<double> onHeadingChanged;
  final ValueChanged<double> onPitchChanged;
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
                  'Eğim',
                  style: TextStyle(color: AppColors.softSky, fontSize: 11),
                ),
              ),
              Expanded(
                child: Slider(
                  key: const ValueKey('ar_sim_pitch_slider'),
                  value: pitchDegrees.clamp(-45.0, 60.0),
                  min: -45,
                  max: 60,
                  activeColor: const Color(0xFF818CF8),
                  inactiveColor: Colors.white24,
                  onChanged: onPitchChanged,
                ),
              ),
              SizedBox(
                width: 44,
                child: Text(
                  '${pitchDegrees >= 0 ? '+' : ''}${pitchDegrees.round()}°',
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
    super.key,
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

class _ArAudioGuideBar extends StatelessWidget {
  const _ArAudioGuideBar({
    super.key,
    required this.controller,
  });

  final ArAudioGuideController controller;

  @override
  Widget build(BuildContext context) {
    final track = controller.track;
    if (track == null) return const SizedBox.shrink();

    final duration = controller.durationSeconds;
    final position = controller.positionSeconds;
    final cues = controller.cues;
    final activeCue = controller.activeFocusCue;
    final progress = duration > 0 ? (position / duration).clamp(0.0, 1.0) : 0.0;

    return Container(
      padding: const EdgeInsets.fromLTRB(12, 9, 12, 10),
      decoration: BoxDecoration(
        color: AppColors.navy.withValues(alpha: 0.86),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: AppColors.softSky.withValues(alpha: 0.35),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.3),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              InkWell(
                onTap: controller.isLoading ? null : controller.togglePlayPause,
                borderRadius: BorderRadius.circular(999),
                child: Container(
                  width: 36,
                  height: 36,
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(
                      colors: [AppColors.skyBlue, AppColors.primaryBlue],
                    ),
                  ),
                  child: controller.isLoading
                      ? const Padding(
                          padding: EdgeInsets.all(9),
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : Icon(
                          controller.isPlaying
                              ? Icons.pause_rounded
                              : Icons.play_arrow_rounded,
                          color: Colors.white,
                          size: 22,
                        ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      track.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.white,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      controller.errorMessage ??
                          '${formatAudioSeconds(position)} / ${duration > 0 ? formatAudioSeconds(duration) : '--:--'}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: controller.errorMessage != null
                            ? const Color(0xFFFCA5A5)
                            : AppColors.softSky,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
              if (cues.isNotEmpty)
                IconButton(
                  tooltip: controller.focusSyncEnabled
                      ? 'Otomatik odak takibi açık'
                      : 'Otomatik odak takibini aç',
                  onPressed: () => controller
                      .setFocusSyncEnabled(!controller.focusSyncEnabled),
                  icon: Icon(
                    controller.focusSyncEnabled
                        ? Icons.center_focus_strong_rounded
                        : Icons.center_focus_weak_rounded,
                    color: controller.focusSyncEnabled
                        ? const Color(0xFFFBBF24)
                        : Colors.white54,
                    size: 19,
                  ),
                  visualDensity: VisualDensity.compact,
                ),
              IconButton(
                tooltip: controller.isMuted ? 'Sesi Aç' : 'Sessize Al',
                onPressed: controller.toggleMute,
                icon: Icon(
                  controller.isMuted
                      ? Icons.volume_off_rounded
                      : Icons.volume_up_rounded,
                  color: AppColors.softSky,
                  size: 19,
                ),
                visualDensity: VisualDensity.compact,
              ),
            ],
          ),
          const SizedBox(height: 6),
          LayoutBuilder(
            builder: (context, constraints) {
              final barWidth = constraints.maxWidth;
              return GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapDown: (details) {
                  if (duration <= 0 || barWidth <= 0) return;
                  final ratio =
                      (details.localPosition.dx / barWidth).clamp(0.0, 1.0);
                  controller.seekTo(ratio * duration);
                },
                child: SizedBox(
                  height: 20,
                  child: Stack(
                    alignment: Alignment.centerLeft,
                    children: [
                      Container(
                        height: 5,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(999),
                        ),
                      ),
                      FractionallySizedBox(
                        widthFactor: progress,
                        child: Container(
                          height: 5,
                          decoration: BoxDecoration(
                            color: AppColors.skyBlue,
                            borderRadius: BorderRadius.circular(999),
                          ),
                        ),
                      ),
                      if (duration > 0)
                        for (final cue in cues)
                          Positioned(
                            left: ((cue.startSeconds / duration)
                                        .clamp(0.0, 1.0) *
                                    (barWidth - 10))
                                .toDouble(),
                            child: GestureDetector(
                              onTap: () => controller.jumpToCue(cue),
                              child: Tooltip(
                                message:
                                    '${formatAudioSeconds(cue.startSeconds)} • ${cue.title}',
                                child: Container(
                                  width: activeCue?.id == cue.id &&
                                          activeCue?.startSeconds ==
                                              cue.startSeconds
                                      ? 12
                                      : 9,
                                  height: activeCue?.id == cue.id &&
                                          activeCue?.startSeconds ==
                                              cue.startSeconds
                                      ? 12
                                      : 9,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: cue.accentColor,
                                    border: Border.all(
                                      color: Colors.white,
                                      width: 1.5,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                    ],
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}
