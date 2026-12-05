import 'package:flutter/material.dart';

import '../models/historical_place.dart';
import '../theme/app_theme.dart';

/// "Zaman Penceresi": Seçili durağın eski tarihî arşiv fotoğrafını
/// canlı kamera görüntüsünün üzerine yarı şeffaf olarak bindirir.
class ArTimeWindowOverlay extends StatelessWidget {
  const ArTimeWindowOverlay({
    super.key,
    required this.photo,
    required this.opacity,
    required this.onOpacityChanged,
    required this.onClose,
  });

  final PlacePhoto photo;
  final double opacity;
  final ValueChanged<double> onOpacityChanged;
  final VoidCallback onClose;

  Widget _buildPhotoImage() {
    if (photo.isDataUri) {
      final bytes = photo.decodeDataUri();
      if (bytes != null) {
        return Image.memory(bytes, fit: BoxFit.cover);
      }
    }
    if (photo.isNetworkImage) {
      return Image.network(
        photo.resolvedUrl,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => const _PhotoFallback(),
      );
    }
    return Image.asset(
      photo.assetPath,
      fit: BoxFit.cover,
      errorBuilder: (_, _, _) => const _PhotoFallback(),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        IgnorePointer(
          child: Opacity(
            opacity: opacity.clamp(0.0, 0.9),
            child: ColorFiltered(
              colorFilter: const ColorFilter.matrix(<double>[
                0.393, 0.769, 0.189, 0, 0,
                0.349, 0.686, 0.168, 0, 0,
                0.272, 0.534, 0.131, 0, 0,
                0, 0, 0, 1, 0,
              ]),
              child: _buildPhotoImage(),
            ),
          ),
        ),
        Positioned(
          left: 16,
          right: 16,
          bottom: 184,
          child: Container(
            padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
            decoration: BoxDecoration(
              color: AppColors.navy.withValues(alpha: 0.84),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: AppColors.softSky.withValues(alpha: 0.4),
              ),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.history_rounded,
                      color: AppColors.softSky,
                      size: 18,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        photo.displayCaption.isNotEmpty
                            ? 'Zaman Penceresi • ${photo.displayCaption}'
                            : 'Zaman Penceresi (Tarihî Arşiv)',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppColors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      onPressed: onClose,
                      icon: const Icon(
                        Icons.close_rounded,
                        color: AppColors.white,
                        size: 18,
                      ),
                      tooltip: 'Zaman Penceresini Kapat',
                    ),
                  ],
                ),
                Row(
                  children: [
                    const Text(
                      'Şeffaflık',
                      style: TextStyle(
                        color: AppColors.softSky,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Expanded(
                      child: Slider(
                        value: opacity.clamp(0.05, 0.85),
                        min: 0.05,
                        max: 0.85,
                        activeColor: AppColors.softSky,
                        inactiveColor: Colors.white24,
                        onChanged: onOpacityChanged,
                      ),
                    ),
                    Text(
                      '%${(opacity * 100).round()}',
                      style: const TextStyle(
                        color: AppColors.white,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _PhotoFallback extends StatelessWidget {
  const _PhotoFallback();

  @override
  Widget build(BuildContext context) {
    return Container(
      color: AppColors.navy.withValues(alpha: 0.4),
      alignment: Alignment.center,
      child: const Icon(
        Icons.image_not_supported_outlined,
        color: AppColors.softSky,
        size: 40,
      ),
    );
  }
}
