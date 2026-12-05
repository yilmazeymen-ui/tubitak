import 'package:flutter/material.dart';

import '../models/ar_target.dart';
import '../theme/app_theme.dart';

/// Kullanıcı bir tarihî konuma yaklaştığında ekranda beliren
/// ve canlı AR kamerasını tek dokunuşla açan bildirim kartı.
class ArProximityBanner extends StatelessWidget {
  const ArProximityBanner({
    super.key,
    required this.target,
    required this.onOpenArCamera,
    this.isSimulated = false,
    this.onDismiss,
  });

  final ArTarget target;
  final VoidCallback onOpenArCamera;
  final bool isSimulated;
  final VoidCallback? onDismiss;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [AppColors.navy, AppColors.deepBlue],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: AppColors.softSky.withValues(alpha: 0.45),
          ),
          boxShadow: [
            BoxShadow(
              color: AppColors.navy.withValues(alpha: 0.35),
              blurRadius: 16,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: AppColors.primaryBlue.withValues(alpha: 0.35),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: AppColors.softSky.withValues(alpha: 0.5),
                ),
              ),
              child: const Icon(
                Icons.view_in_ar_rounded,
                color: AppColors.white,
                size: 24,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    isSimulated
                        ? 'AR YAKINLAŞMA (SİMÜLASYON)'
                        : 'KONUMA YAKLAŞTINIZ',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppColors.softSky,
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.6,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${target.place.name} • ${target.formattedDistance}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppColors.white,
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            FilledButton.icon(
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
              icon: const Icon(Icons.camera_alt_rounded, size: 18),
              label: const Text(
                'AR Aç',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
              ),
            ),
            if (onDismiss != null) ...[
              const SizedBox(width: 2),
              IconButton(
                key: const ValueKey('ar_proximity_dismiss_button'),
                tooltip: 'Bildirimi Kapat',
                visualDensity: VisualDensity.compact,
                onPressed: onDismiss,
                icon: const Icon(
                  Icons.close_rounded,
                  color: AppColors.softSky,
                  size: 18,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
