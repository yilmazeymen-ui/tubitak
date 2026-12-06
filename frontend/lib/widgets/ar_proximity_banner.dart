import 'package:flutter/material.dart';

import '../models/ar_target.dart';
import '../theme/app_theme.dart';

/// Kullanıcı bir tarihî esere yaklaştığında haritada beliren sade kart.
/// Kullanıcı isterse AR anlatımı açabilir, isterse yalnızca ses kaydını dinleyebilir.
class ArProximityBanner extends StatelessWidget {
  const ArProximityBanner({
    super.key,
    required this.target,
    required this.onOpenArCamera,
    this.onListenAudio,
    this.isSimulated = false,
    this.onDismiss,
  });

  final ArTarget target;
  final VoidCallback onOpenArCamera;
  final VoidCallback? onListenAudio;
  final bool isSimulated;
  final VoidCallback? onDismiss;

  @override
  Widget build(BuildContext context) {
    final hasAudioOption = onListenAudio != null;

    return Material(
      color: Colors.transparent,
      child: Container(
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
              color: AppColors.navy.withValues(alpha: 0.36),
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
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: AppColors.primaryBlue.withValues(alpha: 0.34),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: AppColors.softSky.withValues(alpha: 0.45),
                    ),
                  ),
                  child: const Icon(
                    Icons.place_rounded,
                    color: AppColors.skyBlue,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        isSimulated ? 'Yakınlaşma (Test)' : 'Yakınınızdasınız',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppColors.softSky,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 1),
                      Text(
                        '${target.place.name} • ${target.formattedDistance}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppColors.white,
                          fontSize: 14.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ),
                if (onDismiss != null)
                  IconButton(
                    key: const ValueKey('ar_proximity_dismiss_button'),
                    tooltip: 'Kapat',
                    visualDensity: VisualDensity.compact,
                    onPressed: onDismiss,
                    icon: const Icon(
                      Icons.close_rounded,
                      color: AppColors.softSky,
                      size: 18,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    key: const ValueKey('ar_proximity_open_camera_button'),
                    onPressed: onOpenArCamera,
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.primaryBlue,
                      foregroundColor: AppColors.white,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    icon: const Icon(Icons.view_in_ar_rounded, size: 18),
                    label: const Text(
                      'AR Anlatım',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                      ),
                    ),
                  ),
                ),
                if (hasAudioOption) ...[
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      key: const ValueKey('ar_proximity_listen_audio_button'),
                      onPressed: onListenAudio,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.white,
                        backgroundColor: Colors.white.withValues(alpha: 0.1),
                        side: BorderSide(
                          color: AppColors.softSky.withValues(alpha: 0.55),
                        ),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      icon: const Icon(Icons.headphones_rounded, size: 18),
                      label: const Text(
                        'Sesli Dinle',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}
