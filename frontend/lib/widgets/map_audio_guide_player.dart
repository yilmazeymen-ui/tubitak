import 'package:flutter/material.dart';

import '../models/ar_audio_guide.dart';
import '../models/historical_place.dart';
import '../services/ar_audio_guide_controller.dart';
import '../theme/app_theme.dart';

/// Harita üzerinde kamera açmadan yalnızca sesli anlatımı dinlemek için
/// sade, tek elle kullanılabilir alt oynatıcı kartı.
class MapAudioGuidePlayer extends StatelessWidget {
  const MapAudioGuidePlayer({
    super.key,
    required this.place,
    required this.controller,
    required this.onClose,
    this.onSwitchToAr,
  });

  final HistoricalPlace place;
  final ArAudioGuideController controller;
  final VoidCallback onClose;
  final VoidCallback? onSwitchToAr;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final track = controller.track ?? place.arAudioTrack;
        if (track == null) return const SizedBox.shrink();

        final duration = controller.durationSeconds;
        final position = controller.positionSeconds;
        final progress =
            duration > 0 ? (position / duration).clamp(0.0, 1.0) : 0.0;

        return Material(
          color: Colors.transparent,
          child: Container(
            key: const ValueKey('map_audio_guide_player'),
            padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [AppColors.navy, AppColors.deepBlue],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: AppColors.softSky.withValues(alpha: 0.42),
              ),
              boxShadow: [
                BoxShadow(
                  color: AppColors.navy.withValues(alpha: 0.38),
                  blurRadius: 18,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    InkWell(
                      key: const ValueKey('map_audio_play_pause_button'),
                      onTap: controller.isLoading
                          ? null
                          : controller.togglePlayPause,
                      borderRadius: BorderRadius.circular(999),
                      child: Container(
                        width: 40,
                        height: 40,
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: LinearGradient(
                            colors: [AppColors.skyBlue, AppColors.primaryBlue],
                          ),
                        ),
                        child: controller.isLoading
                            ? const Padding(
                                padding: EdgeInsets.all(10),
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
                                size: 24,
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
                            place.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: AppColors.white,
                              fontSize: 14,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 1),
                          Text(
                            controller.errorMessage ??
                                '${track.title} • ${formatAudioSeconds(position)} / ${duration > 0 ? formatAudioSeconds(duration) : '--:--'}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: controller.errorMessage != null
                                  ? const Color(0xFFFCA5A5)
                                  : AppColors.softSky,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      key: const ValueKey('map_audio_mute_button'),
                      tooltip: controller.isMuted ? 'Sesi Aç' : 'Sessize Al',
                      visualDensity: VisualDensity.compact,
                      onPressed: controller.toggleMute,
                      icon: Icon(
                        controller.isMuted
                            ? Icons.volume_off_rounded
                            : Icons.volume_up_rounded,
                        color: AppColors.softSky,
                        size: 19,
                      ),
                    ),
                    if (onSwitchToAr != null)
                      IconButton(
                        key: const ValueKey('map_audio_switch_to_ar_button'),
                        tooltip: 'AR Anlatıma Geç',
                        visualDensity: VisualDensity.compact,
                        onPressed: onSwitchToAr,
                        icon: const Icon(
                          Icons.view_in_ar_rounded,
                          color: AppColors.skyBlue,
                          size: 20,
                        ),
                      ),
                    IconButton(
                      key: const ValueKey('map_audio_close_button'),
                      tooltip: 'Kapat',
                      visualDensity: VisualDensity.compact,
                      onPressed: onClose,
                      icon: const Icon(
                        Icons.close_rounded,
                        color: AppColors.softSky,
                        size: 19,
                      ),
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
                        final ratio = (details.localPosition.dx / barWidth)
                            .clamp(0.0, 1.0);
                        controller.seekTo(ratio * duration);
                      },
                      child: SizedBox(
                        height: 18,
                        child: Stack(
                          alignment: Alignment.centerLeft,
                          children: [
                            Container(
                              height: 5,
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.18),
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
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
