import 'package:flutter/material.dart';

import '../models/ar_target.dart';
import '../services/ar_sensor_controller.dart';
import '../theme/app_theme.dart';

/// AR kamera görünümünde pusula ve dikey eğim hizalaması için sade kalibrasyon menüsü.
class ArCalibrationSheet extends StatelessWidget {
  const ArCalibrationSheet({
    super.key,
    required this.sensorController,
    this.activeTarget,
  });

  final ArSensorController sensorController;
  final ArTarget? activeTarget;

  String _formatOffset(double value) {
    final rounded = value.round();
    if (rounded > 0) return '+$rounded°';
    return '$rounded°';
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: sensorController,
      builder: (context, _) {
        final headingOffset = sensorController.headingOffsetDegrees;
        final pitchOffset = sensorController.pitchOffsetDegrees;
        final fovScale = sensorController.fovScale;
        final clampedHeadingSlider = headingOffset.clamp(-60.0, 60.0).toDouble();
        final clampedPitchSlider = pitchOffset.clamp(-25.0, 25.0).toDouble();
        final clampedFovSlider = fovScale.clamp(0.7, 1.4).toDouble();
        final target = activeTarget ?? sensorController.activeTarget;

        return SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(18, 12, 18, 18),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.white24,
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: AppColors.primaryBlue.withValues(alpha: 0.25),
                        borderRadius: BorderRadius.circular(11),
                      ),
                      child: const Icon(
                        Icons.compass_calibration_rounded,
                        color: AppColors.skyBlue,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 10),
                    const Expanded(
                      child: Text(
                        'AR Kalibrasyon',
                        style: TextStyle(
                          color: AppColors.white,
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    TextButton(
                      key: const ValueKey('ar_calibration_reset_button'),
                      onPressed: sensorController.hasCalibrationOffset
                          ? () => sensorController.resetCalibration()
                          : null,
                      child: Text(
                        'Sıfırla',
                        style: TextStyle(
                          color: sensorController.hasCalibrationOffset
                              ? AppColors.skyBlue
                              : Colors.white38,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                if (!sensorController.simulationMode) ...[
                  _SensorDiagnosticsCard(sensorController: sensorController),
                  const SizedBox(height: 10),
                ],
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.07),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.12),
                    ),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.screen_rotation_rounded,
                        color: AppColors.softSky,
                        size: 18,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Pusula sapıyorsa telefonu havada "8" çizer gibi çevirin veya kamerayı esere doğrultup hizalayın.',
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.86),
                            fontSize: 12.5,
                            height: 1.35,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                if (target != null) ...[
                  const SizedBox(height: 14),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      key: const ValueKey('ar_calibration_align_button'),
                      onPressed: () {
                        sensorController.alignCalibrationToTarget(target);
                      },
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.primaryBlue,
                        foregroundColor: AppColors.white,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      icon: const Icon(
                        Icons.center_focus_strong_rounded,
                        size: 19,
                      ),
                      label: Text(
                        'Kamerayı "${target.displayName}" Üzerine Hizala',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 14),
                _CalibrationSliderRow(
                  sliderKey: const ValueKey('ar_calibration_heading_slider'),
                  label: 'Yatay Hizalama',
                  valueLabel: _formatOffset(headingOffset),
                  value: clampedHeadingSlider,
                  min: -60.0,
                  max: 60.0,
                  onChanged: (v) => sensorController.setCalibrationOffsets(
                    headingOffsetDegrees: v,
                  ),
                ),
                const SizedBox(height: 6),
                _CalibrationSliderRow(
                  sliderKey: const ValueKey('ar_calibration_pitch_slider'),
                  label: 'Dikey Hizalama',
                  valueLabel: _formatOffset(pitchOffset),
                  value: clampedPitchSlider,
                  min: -25.0,
                  max: 25.0,
                  onChanged: (v) => sensorController.setCalibrationOffsets(
                    pitchOffsetDegrees: v,
                  ),
                ),
                const SizedBox(height: 6),
                _CalibrationSliderRow(
                  sliderKey: const ValueKey('ar_calibration_fov_slider'),
                  label: 'Görüş Alanı (Ölçek)',
                  valueLabel: '${clampedFovSlider.toStringAsFixed(2)}×',
                  value: clampedFovSlider,
                  min: 0.7,
                  max: 1.4,
                  onChanged: (v) => sensorController.setCalibrationOffsets(
                    fovScale: v,
                  ),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton(
                    key: const ValueKey('ar_calibration_done_button'),
                    onPressed: () => Navigator.of(context).pop(),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.white,
                      side: BorderSide(
                        color: Colors.white.withValues(alpha: 0.24),
                      ),
                      padding: const EdgeInsets.symmetric(vertical: 11),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: const Text(
                      'Tamam',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _CalibrationSliderRow extends StatelessWidget {
  const _CalibrationSliderRow({
    required this.sliderKey,
    required this.label,
    required this.valueLabel,
    required this.value,
    required this.min,
    required this.max,
    required this.onChanged,
  });

  final Key sliderKey;
  final String label;
  final String valueLabel;
  final double value;
  final double min;
  final double max;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Text(
              label,
              style: const TextStyle(
                color: AppColors.softSky,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
            const Spacer(),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                valueLabel,
                style: const TextStyle(
                  color: AppColors.white,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
        SliderTheme(
          data: SliderTheme.of(context).copyWith(
            activeTrackColor: AppColors.skyBlue,
            inactiveTrackColor: Colors.white24,
            thumbColor: AppColors.white,
            overlayColor: AppColors.skyBlue.withValues(alpha: 0.2),
            trackHeight: 3.5,
          ),
          child: Slider(
            key: sliderKey,
            value: value,
            min: min,
            max: max,
            onChanged: onChanged,
          ),
        ),
      ],
    );
  }
}

class _SensorDiagnosticsCard extends StatelessWidget {
  const _SensorDiagnosticsCard({required this.sensorController});

  final ArSensorController sensorController;

  @override
  Widget build(BuildContext context) {
    final quality = sensorController.sensorQuality;
    final gpsAcc = sensorController.gpsAccuracyMeters;
    final hint = sensorController.sensorQualityHint;
    final isDisturbance = sensorController.isMagneticDisturbance;
    final hasGyro = sensorController.isGyroscopeActive;

    final Color badgeColor = switch (quality) {
      ArSensorQuality.good => const Color(0xFF2ECC71),
      ArSensorQuality.fair => const Color(0xFFF5B041),
      ArSensorQuality.poor => const Color(0xFFFF6B6B),
    };
    final String badgeLabel = switch (quality) {
      ArSensorQuality.good => 'Sensör Kalitesi: İyi',
      ArSensorQuality.fair => 'Sensör Kalitesi: Orta',
      ArSensorQuality.poor => 'Sensör Uyarısı',
    };

    return Container(
      key: const ValueKey('ar_sensor_diagnostics_card'),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: badgeColor.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: badgeColor.withValues(alpha: 0.42)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Container(
                width: 9,
                height: 9,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: badgeColor,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  badgeLabel,
                  style: TextStyle(
                    color: badgeColor,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              if (gpsAcc != null)
                Text(
                  'GPS ±${gpsAcc.round()} m',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.85),
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
            ],
          ),
          if (hasGyro || isDisturbance) ...[
            const SizedBox(height: 5),
            Text(
              hint ??
                  (hasGyro
                      ? 'Jiroskop + pusula füzyonu aktif.'
                      : 'Pusula ve ivmeölçer modu aktif.'),
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.86),
                fontSize: 11.8,
                height: 1.3,
              ),
            ),
          ] else if (hint != null) ...[
            const SizedBox(height: 5),
            Text(
              hint,
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.86),
                fontSize: 11.8,
                height: 1.3,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
