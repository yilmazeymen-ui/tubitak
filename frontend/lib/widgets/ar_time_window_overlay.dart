import 'package:flutter/material.dart';

import '../models/historical_place.dart';
import '../theme/app_theme.dart';

/// Zaman Penceresi görüntüleme modu.
enum ArTimeWindowMode {
  /// Arşiv fotoğrafını ayarlanabilir şeffaflıkla tam ekran bindirir.
  blend,

  /// Sol tarafta Eski (arşiv), sağ tarafta Günümüz (canlı kamera) gösteren
  /// sürüklenebilir karşılaştırma perdesi.
  split,
}

/// "Zaman Penceresi" görsel katmanı (ekran görüntüsü / Anı Yakala sınırının içinde yer alır).
///
/// - İki parmakla yakınlaştırma ve sürükleyerek hizalama (`InteractiveViewer`) destekler.
/// - [ArTimeWindowMode.blend] modunda şeffaf bindirme,
///   [ArTimeWindowMode.split] modunda sürüklenebilir Eski/Yeni perde sunar.
class ArTimeWindowCanvas extends StatelessWidget {
  const ArTimeWindowCanvas({
    super.key,
    required this.photo,
    required this.mode,
    required this.opacity,
    required this.splitPosition,
    required this.sepiaEnabled,
    required this.transformationController,
    required this.onSplitPositionChanged,
    this.onTransformChanged,
    this.isCapturing = false,
  });

  final PlacePhoto photo;
  final ArTimeWindowMode mode;
  final double opacity;
  final double splitPosition;
  final bool sepiaEnabled;
  final TransformationController transformationController;
  final ValueChanged<double> onSplitPositionChanged;
  final VoidCallback? onTransformChanged;
  final bool isCapturing;

  static const List<double> _sepiaMatrix = <double>[
    0.393, 0.769, 0.189, 0, 0,
    0.349, 0.686, 0.168, 0, 0,
    0.272, 0.534, 0.131, 0, 0,
    0, 0, 0, 1, 0,
  ];

  Widget _buildRawImage() {
    if (photo.isDataUri) {
      final bytes = photo.decodeDataUri();
      if (bytes != null) {
        return Image.memory(
          bytes,
          fit: BoxFit.cover,
          width: double.infinity,
          height: double.infinity,
        );
      }
    }
    if (photo.isNetworkImage) {
      return Image.network(
        photo.resolvedUrl,
        fit: BoxFit.cover,
        width: double.infinity,
        height: double.infinity,
        errorBuilder: (_, _, _) => const _PhotoFallback(),
      );
    }
    return Image.asset(
      photo.assetPath,
      fit: BoxFit.cover,
      width: double.infinity,
      height: double.infinity,
      errorBuilder: (_, _, _) => const _PhotoFallback(),
    );
  }

  Widget _buildStyledPhoto() {
    final image = _buildRawImage();
    final filtered = sepiaEnabled
        ? ColorFiltered(
            colorFilter: const ColorFilter.matrix(_sepiaMatrix),
            child: image,
          )
        : image;

    final interactive = InteractiveViewer(
      key: const ValueKey('ar_time_window_interactive_viewer'),
      transformationController: transformationController,
      minScale: 0.75,
      maxScale: 3.5,
      boundaryMargin: const EdgeInsets.all(220),
      onInteractionEnd: (_) => onTransformChanged?.call(),
      child: SizedBox.expand(child: filtered),
    );

    if (mode == ArTimeWindowMode.blend) {
      return Opacity(
        opacity: opacity.clamp(0.05, 0.92),
        child: interactive,
      );
    }

    return Opacity(
      opacity: opacity.clamp(0.35, 1.0),
      child: interactive,
    );
  }

  @override
  Widget build(BuildContext context) {
    if (mode == ArTimeWindowMode.blend) {
      return Positioned.fill(child: _buildStyledPhoto());
    }

    return Positioned.fill(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth;
          final clampedSplit = splitPosition.clamp(0.05, 0.95).toDouble();
          final dividerX = width * clampedSplit;

          return Stack(
            fit: StackFit.expand,
            children: [
              // Sol taraf: Tarihî arşiv fotoğrafı (yakınlaştırılabilir/hizalanabilir)
              ClipRect(
                clipper: _HorizontalSplitClipper(fraction: clampedSplit),
                child: _buildStyledPhoto(),
              ),

              // Eski / Günümüz köşe etiketleri
              if (!isCapturing) ...[
                Positioned(
                  left: 14,
                  top: 132,
                  child: IgnorePointer(
                    child: _SplitSideBadge(
                      label: 'ESKİ',
                      visible: clampedSplit > 0.18,
                    ),
                  ),
                ),
                Positioned(
                  right: 14,
                  top: 132,
                  child: IgnorePointer(
                    child: _SplitSideBadge(
                      label: 'GÜNÜMÜZ',
                      visible: clampedSplit < 0.82,
                    ),
                  ),
                ),
              ],

              // Sürüklenebilir dikey perde çizgisi ve tutamacı
              Positioned(
                left: (dividerX - 24).clamp(0.0, width - 48.0),
                top: 0,
                bottom: 0,
                width: 48,
                child: GestureDetector(
                  key: const ValueKey('ar_time_window_split_handle'),
                  behavior: HitTestBehavior.translucent,
                  onHorizontalDragUpdate: (details) {
                    if (width <= 0) return;
                    final next =
                        (clampedSplit + details.delta.dx / width)
                            .clamp(0.05, 0.95)
                            .toDouble();
                    onSplitPositionChanged(next);
                  },
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      Container(
                        width: 2.5,
                        color: AppColors.white.withValues(alpha: 0.92),
                      ),
                      if (!isCapturing)
                        Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: AppColors.navy.withValues(alpha: 0.9),
                            border: Border.all(
                              color: AppColors.white,
                              width: 2,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.45),
                                blurRadius: 10,
                              ),
                            ],
                          ),
                          child: const Icon(
                            Icons.compare_arrows_rounded,
                            color: AppColors.white,
                            size: 20,
                          ),
                        ),
                    ],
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

/// "Zaman Penceresi" kontrol kartı: mod seçici (Şeffaflık / Perde), galeri geçişi,
/// hizalama sıfırlama, sepya tonu ve Anı Yakala aksiyonu.
class ArTimeWindowControlsPanel extends StatelessWidget {
  const ArTimeWindowControlsPanel({
    super.key,
    required this.photos,
    required this.currentIndex,
    required this.mode,
    required this.opacity,
    required this.splitPosition,
    required this.sepiaEnabled,
    required this.isTransformed,
    required this.onPhotoIndexChanged,
    required this.onModeChanged,
    required this.onOpacityChanged,
    required this.onSplitPositionChanged,
    required this.onSepiaChanged,
    required this.onResetTransform,
    required this.onClose,
    this.onCaptureMemory,
  });

  final List<PlacePhoto> photos;
  final int currentIndex;
  final ArTimeWindowMode mode;
  final double opacity;
  final double splitPosition;
  final bool sepiaEnabled;
  final bool isTransformed;
  final ValueChanged<int> onPhotoIndexChanged;
  final ValueChanged<ArTimeWindowMode> onModeChanged;
  final ValueChanged<double> onOpacityChanged;
  final ValueChanged<double> onSplitPositionChanged;
  final ValueChanged<bool> onSepiaChanged;
  final VoidCallback onResetTransform;
  final VoidCallback onClose;
  final VoidCallback? onCaptureMemory;

  @override
  Widget build(BuildContext context) {
    final safeIndex = photos.isEmpty
        ? 0
        : currentIndex.clamp(0, photos.length - 1);
    final photo = photos[safeIndex];
    final hasGallery = photos.length > 1;

    return Container(
      key: const ValueKey('ar_time_window_controls'),
      padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
      decoration: BoxDecoration(
        color: AppColors.navy.withValues(alpha: 0.88),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: AppColors.softSky.withValues(alpha: 0.42),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.35),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 1. Başlık + Galeri Geçişi + Kapat
          Row(
            children: [
              const Icon(
                Icons.history_rounded,
                color: AppColors.softSky,
                size: 17,
              ),
              const SizedBox(width: 7),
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
              if (hasGallery) ...[
                IconButton(
                  key: const ValueKey('ar_time_window_prev_photo'),
                  visualDensity: VisualDensity.compact,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(
                    minWidth: 28,
                    minHeight: 28,
                  ),
                  tooltip: 'Önceki Arşiv Fotoğrafı',
                  onPressed: () => onPhotoIndexChanged(
                    (safeIndex - 1 + photos.length) % photos.length,
                  ),
                  icon: const Icon(
                    Icons.chevron_left_rounded,
                    color: AppColors.white,
                    size: 20,
                  ),
                ),
                Text(
                  '${safeIndex + 1}/${photos.length}',
                  key: const ValueKey('ar_time_window_gallery_counter'),
                  style: const TextStyle(
                    color: AppColors.softSky,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                IconButton(
                  key: const ValueKey('ar_time_window_next_photo'),
                  visualDensity: VisualDensity.compact,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(
                    minWidth: 28,
                    minHeight: 28,
                  ),
                  tooltip: 'Sonraki Arşiv Fotoğrafı',
                  onPressed: () => onPhotoIndexChanged(
                    (safeIndex + 1) % photos.length,
                  ),
                  icon: const Icon(
                    Icons.chevron_right_rounded,
                    color: AppColors.white,
                    size: 20,
                  ),
                ),
              ],
              IconButton(
                visualDensity: VisualDensity.compact,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(
                  minWidth: 30,
                  minHeight: 30,
                ),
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

          const SizedBox(height: 6),

          // 2. Mod ve hizalama çipleri (Şeffaflık / Perde / Sepya / Sıfırla / Anı Yakala)
          Wrap(
            spacing: 6,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              _MiniControlChip(
                key: const ValueKey('ar_time_window_mode_blend'),
                icon: Icons.opacity_rounded,
                label: 'Bindirme',
                active: mode == ArTimeWindowMode.blend,
                onTap: () => onModeChanged(ArTimeWindowMode.blend),
              ),
              _MiniControlChip(
                key: const ValueKey('ar_time_window_mode_split'),
                icon: Icons.compare_rounded,
                label: 'Eski / Yeni Perde',
                active: mode == ArTimeWindowMode.split,
                onTap: () => onModeChanged(ArTimeWindowMode.split),
              ),
              _MiniControlChip(
                key: const ValueKey('ar_time_window_sepia_toggle'),
                icon: Icons.filter_vintage_rounded,
                label: 'Sepya',
                active: sepiaEnabled,
                onTap: () => onSepiaChanged(!sepiaEnabled),
              ),
              if (isTransformed)
                _MiniControlChip(
                  key: const ValueKey('ar_time_window_reset_transform'),
                  icon: Icons.center_focus_strong_rounded,
                  label: 'Sıfırla',
                  active: false,
                  onTap: onResetTransform,
                ),
              if (onCaptureMemory != null)
                _MiniControlChip(
                  key: const ValueKey('ar_time_window_capture_button'),
                  icon: Icons.photo_camera_rounded,
                  label: 'Anı Yakala',
                  active: false,
                  accent: const Color(0xFF22C55E),
                  onTap: onCaptureMemory!,
                ),
            ],
          ),

          // 3. Mod bazlı kaydırıcı
          if (mode == ArTimeWindowMode.blend)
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
                    key: const ValueKey('ar_time_window_opacity_slider'),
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
            )
          else
            Row(
              children: [
                const Text(
                  'Perde',
                  style: TextStyle(
                    color: AppColors.softSky,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Expanded(
                  child: Slider(
                    key: const ValueKey('ar_time_window_split_slider'),
                    value: splitPosition.clamp(0.05, 0.95),
                    min: 0.05,
                    max: 0.95,
                    activeColor: AppColors.skyBlue,
                    inactiveColor: Colors.white24,
                    onChanged: onSplitPositionChanged,
                  ),
                ),
                Text(
                  '%${(splitPosition * 100).round()}',
                  style: const TextStyle(
                    color: AppColors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),

          Text(
            'İki parmakla yakınlaştırıp sürükleyerek yapıyla hizalayabilirsiniz.',
            style: TextStyle(
              color: AppColors.softSky.withValues(alpha: 0.72),
              fontSize: 10,
            ),
          ),
        ],
      ),
    );
  }
}

class _HorizontalSplitClipper extends CustomClipper<Rect> {
  const _HorizontalSplitClipper({required this.fraction});

  final double fraction;

  @override
  Rect getClip(Size size) =>
      Rect.fromLTWH(0, 0, size.width * fraction.clamp(0.0, 1.0), size.height);

  @override
  bool shouldReclip(covariant _HorizontalSplitClipper oldClipper) =>
      oldClipper.fraction != fraction;
}

class _SplitSideBadge extends StatelessWidget {
  const _SplitSideBadge({required this.label, required this.visible});

  final String label;
  final bool visible;

  @override
  Widget build(BuildContext context) {
    if (!visible) return const SizedBox.shrink();
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: AppColors.navy.withValues(alpha: 0.78),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: AppColors.softSky.withValues(alpha: 0.45),
        ),
      ),
      child: Text(
        label,
        style: const TextStyle(
          color: AppColors.white,
          fontSize: 10,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.5,
        ),
      ),
    );
  }
}

class _MiniControlChip extends StatelessWidget {
  const _MiniControlChip({
    super.key,
    required this.icon,
    required this.label,
    required this.active,
    required this.onTap,
    this.accent,
  });

  final IconData icon;
  final String label;
  final bool active;
  final VoidCallback onTap;
  final Color? accent;

  @override
  Widget build(BuildContext context) {
    final bgColor = active
        ? AppColors.primaryBlue
        : (accent != null
            ? accent!.withValues(alpha: 0.22)
            : Colors.white.withValues(alpha: 0.08));
    final borderColor = active
        ? AppColors.white.withValues(alpha: 0.7)
        : (accent != null
            ? accent!.withValues(alpha: 0.65)
            : AppColors.softSky.withValues(alpha: 0.3));

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(999),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: borderColor),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 13.5, color: AppColors.white),
            const SizedBox(width: 4),
            Text(
              label,
              style: const TextStyle(
                color: AppColors.white,
                fontSize: 11,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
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
