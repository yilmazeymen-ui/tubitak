import 'package:flutter/material.dart';

import '../models/historical_place.dart';
import '../theme/app_theme.dart';
import 'place_symbol.dart';

/// Haritada bir sembole tıklandığında açılan fotoğraf galerisi ve bilgi paneli.
class PlaceDetailPanel extends StatefulWidget {
  const PlaceDetailPanel({
    super.key,
    required this.place,
    required this.currentIndex,
    required this.totalCount,
    required this.onClose,
    required this.onPrevious,
    required this.onNext,
    required this.onFocusMap,
    this.scrollController,
    this.isBottomSheet = false,
  });

  final HistoricalPlace place;
  final int currentIndex;
  final int totalCount;
  final VoidCallback onClose;
  final VoidCallback onPrevious;
  final VoidCallback onNext;
  final VoidCallback onFocusMap;
  final ScrollController? scrollController;
  final bool isBottomSheet;

  @override
  State<PlaceDetailPanel> createState() => _PlaceDetailPanelState();
}

class _PlaceDetailPanelState extends State<PlaceDetailPanel> {
  late final PageController _pageController;
  int _photoIndex = 0;

  @override
  void initState() {
    super.initState();
    _pageController = PageController();
  }

  @override
  void didUpdateWidget(covariant PlaceDetailPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.place.id != widget.place.id) {
      _photoIndex = 0;
      if (_pageController.hasClients) {
        _pageController.jumpToPage(0);
      }
    }
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _goToPhoto(int index) {
    if (index < 0 || index >= widget.place.photos.length) return;
    _pageController.animateToPage(
      index,
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOutCubic,
    );
  }

  void _openFullscreenGallery(BuildContext context) {
    showDialog<void>(
      context: context,
      barrierColor: Colors.black87,
      builder: (context) => _FullscreenPhotoDialog(
        place: widget.place,
        initialIndex: _photoIndex,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final place = widget.place;
    final accent = place.category.color;
    final photos = place.photos;

    return Material(
      color: AppColors.cardSurface,
      elevation: widget.isBottomSheet ? 0 : 12,
      borderRadius: widget.isBottomSheet
          ? const BorderRadius.vertical(top: Radius.circular(24))
          : BorderRadius.circular(22),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          if (widget.isBottomSheet)
            Padding(
              padding: const EdgeInsets.only(top: 10, bottom: 4),
              child: Container(
                width: 42,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.border,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
          Expanded(
            child: ListView(
              controller: widget.scrollController,
              padding: EdgeInsets.zero,
              children: [
                // 1. Çoklu fotoğraf galerisi
                _buildPhotoCarousel(context, place, accent, photos),

                // 2. Metin ve tarihçe bilgileri
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Kategori & dönem rozetleri
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: [
                          _BadgeChip(
                            label: 'Durak ${place.stopNumber}',
                            backgroundColor: AppColors.navy,
                            textColor: Colors.white,
                          ),
                          _BadgeChip(
                            label: place.category.label,
                            backgroundColor: accent.withValues(alpha: 0.14),
                            textColor: accent,
                          ),
                          _BadgeChip(
                            label: '${place.era.label} • ${place.yearLabel}',
                            backgroundColor: AppColors.parchment,
                            textColor: AppColors.mutedInk,
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),

                      // Başlık ve alt başlık
                      Text(
                        place.name,
                        style: const TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w800,
                          color: AppColors.ink,
                          height: 1.15,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        place.subtitle,
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          color: AppColors.mutedInk,
                        ),
                      ),
                      const SizedBox(height: 14),

                      // Özet kartı
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: AppColors.parchment,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: Text(
                          place.summary,
                          style: const TextStyle(
                            fontSize: 14,
                            height: 1.5,
                            fontWeight: FontWeight.w500,
                            color: AppColors.ink,
                          ),
                        ),
                      ),
                      const SizedBox(height: 18),

                      // Tarihçe bölümü
                      const _SectionTitle(
                        icon: Icons.menu_book_rounded,
                        title: 'Tarihçe',
                      ),
                      const SizedBox(height: 8),
                      Text(
                        place.history,
                        style: const TextStyle(
                          fontSize: 14,
                          height: 1.6,
                          color: AppColors.ink,
                        ),
                      ),
                      const SizedBox(height: 18),

                      // Sosyal ve kültürel önem kutusu
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: accent.withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: accent.withValues(alpha: 0.25),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(
                                  Icons.auto_awesome_rounded,
                                  size: 18,
                                  color: accent,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    'Sosyal ve Kültürel Önemi',
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w700,
                                      color: accent,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Text(
                              place.culturalNote,
                              style: const TextStyle(
                                fontSize: 13.5,
                                height: 1.55,
                                color: AppColors.ink,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 18),

                      // Konum bilgisi
                      const _SectionTitle(
                        icon: Icons.place_outlined,
                        title: 'Konum Bilgisi',
                      ),
                      const SizedBox(height: 8),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  place.address,
                                  style: const TextStyle(
                                    fontSize: 13,
                                    height: 1.45,
                                    color: AppColors.mutedInk,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  '${place.coordinates.latitude.toStringAsFixed(5)}° K, '
                                  '${place.coordinates.longitude.toStringAsFixed(5)}° D',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.navy,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          TextButton.icon(
                            onPressed: widget.onFocusMap,
                            icon: const Icon(Icons.my_location_rounded, size: 16),
                            label: const Text('Odaklan'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),

                      // Kaynakça
                      if (place.sources.isNotEmpty) ...[
                        const _SectionTitle(
                          icon: Icons.library_books_outlined,
                          title: 'Kaynakça',
                        ),
                        const SizedBox(height: 6),
                        ...place.sources.map(
                          (source) => Padding(
                            padding: const EdgeInsets.only(bottom: 4),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  '• ',
                                  style: TextStyle(
                                    color: AppColors.mutedInk,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                Expanded(
                                  child: Text(
                                    source,
                                    style: const TextStyle(
                                      fontSize: 12.5,
                                      color: AppColors.mutedInk,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),

          // 3. Alt "Adım Adım Gezi" navigasyon çubuğu
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: const BoxDecoration(
              color: AppColors.parchment,
              border: Border(top: BorderSide(color: AppColors.border)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: widget.totalCount > 1 ? widget.onPrevious : null,
                    icon: const Icon(Icons.arrow_back_rounded, size: 17),
                    label: const Text('Önceki Durak'),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  child: Text(
                    '${widget.currentIndex + 1}/${widget.totalCount}',
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.mutedInk,
                    ),
                  ),
                ),
                Expanded(
                  child: FilledButton.icon(
                    onPressed: widget.totalCount > 1 ? widget.onNext : null,
                    icon: const Icon(Icons.arrow_forward_rounded, size: 17),
                    label: const Text('Sonraki Durak'),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPhotoCarousel(
    BuildContext context,
    HistoricalPlace place,
    Color accent,
    List<PlacePhoto> photos,
  ) {
    final safeIndex = _photoIndex.clamp(0, photos.isEmpty ? 0 : photos.length - 1);

    return SizedBox(
      height: 235,
      child: Stack(
        fit: StackFit.expand,
        children: [
          PageView.builder(
            controller: _pageController,
            itemCount: photos.length,
            onPageChanged: (index) => setState(() => _photoIndex = index),
            itemBuilder: (context, index) {
              final photo = photos[index];
              return GestureDetector(
                onTap: () => _openFullscreenGallery(context),
                child: _PlacePhotoView(
                  place: place,
                  photo: photo,
                  accent: accent,
                ),
              );
            },
          ),

          // Üst sağ: Tam ekran & kapat butonları
          Positioned(
            top: 12,
            right: 12,
            child: Row(
              children: [
                _CircleOverlayButton(
                  icon: Icons.fullscreen_rounded,
                  tooltip: 'Tam ekran incele',
                  onTap: () => _openFullscreenGallery(context),
                ),
                const SizedBox(width: 8),
                _CircleOverlayButton(
                  icon: Icons.close_rounded,
                  tooltip: 'Paneli kapat',
                  onTap: widget.onClose,
                ),
              ],
            ),
          ),

          // Sol / Sağ geçiş okları
          if (photos.length > 1) ...[
            Positioned(
              left: 10,
              top: 0,
              bottom: 0,
              child: Center(
                child: _CircleOverlayButton(
                  icon: Icons.chevron_left_rounded,
                  tooltip: 'Önceki görsel',
                  onTap: () => _goToPhoto(
                    (safeIndex - 1 + photos.length) % photos.length,
                  ),
                ),
              ),
            ),
            Positioned(
              right: 10,
              top: 0,
              bottom: 0,
              child: Center(
                child: _CircleOverlayButton(
                  icon: Icons.chevron_right_rounded,
                  tooltip: 'Sonraki görsel',
                  onTap: () => _goToPhoto((safeIndex + 1) % photos.length),
                ),
              ),
            ),
          ],

          // Alt kısım: Görsel açıklaması ve sayfa noktaları
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: Container(
              padding: const EdgeInsets.fromLTRB(14, 24, 14, 10),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.transparent,
                    Colors.black.withValues(alpha: 0.72),
                  ],
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: Text(
                      photos.isNotEmpty ? photos[safeIndex].caption : '',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                  if (photos.length > 1) ...[
                    const SizedBox(width: 8),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: List.generate(
                        photos.length,
                        (i) => AnimatedContainer(
                          duration: const Duration(milliseconds: 180),
                          margin: const EdgeInsets.symmetric(horizontal: 3),
                          width: i == safeIndex ? 16 : 6,
                          height: 6,
                          decoration: BoxDecoration(
                            color: i == safeIndex
                                ? Colors.white
                                : Colors.white.withValues(alpha: 0.45),
                            borderRadius: BorderRadius.circular(3),
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Asset fotoğrafını yükler; dosya henüz manuel eklenmediyse şık bir yer tutucu gösterir.
class _PlacePhotoView extends StatelessWidget {
  const _PlacePhotoView({
    required this.place,
    required this.photo,
    required this.accent,
  });

  final HistoricalPlace place;
  final PlacePhoto photo;
  final Color accent;

  bool get _isNetworkImage =>
      photo.assetPath.startsWith('http://') ||
      photo.assetPath.startsWith('https://');

  @override
  Widget build(BuildContext context) {
    Widget placeholder(
      BuildContext context,
      Object error,
      StackTrace? stackTrace,
    ) {
      return Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              AppColors.navy,
              Color.lerp(AppColors.navy, accent, 0.55) ?? accent,
            ],
          ),
        ),
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 42),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.14),
                shape: BoxShape.circle,
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.35),
                  width: 1.5,
                ),
              ),
              alignment: Alignment.center,
              child: PlaceSymbol(
                type: place.symbolType,
                size: 30,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              '${place.name} — Görsel Alanı',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 14.5,
                fontWeight: FontWeight.w700,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 5),
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: 10,
                vertical: 4,
              ),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.28),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                photo.assetPath,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.9),
                  fontSize: 11,
                  fontFamily: 'monospace',
                ),
              ),
            ),
          ],
        ),
      );
    }

    if (_isNetworkImage) {
      return Image.network(
        photo.assetPath,
        fit: BoxFit.cover,
        errorBuilder: placeholder,
      );
    }

    return Image.asset(
      photo.assetPath,
      fit: BoxFit.cover,
      errorBuilder: placeholder,
    );
  }
}

class _FullscreenPhotoDialog extends StatefulWidget {
  const _FullscreenPhotoDialog({
    required this.place,
    required this.initialIndex,
  });

  final HistoricalPlace place;
  final int initialIndex;

  @override
  State<_FullscreenPhotoDialog> createState() => _FullscreenPhotoDialogState();
}

class _FullscreenPhotoDialogState extends State<_FullscreenPhotoDialog> {
  late final PageController _controller;
  late int _currentIndex;

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex;
    _controller = PageController(initialPage: widget.initialIndex);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final photos = widget.place.photos;
    return Dialog.fullscreen(
      backgroundColor: Colors.black.withValues(alpha: 0.92),
      child: Stack(
        children: [
          PageView.builder(
            controller: _controller,
            itemCount: photos.length,
            onPageChanged: (index) => setState(() => _currentIndex = index),
            itemBuilder: (context, index) {
              return InteractiveViewer(
                minScale: 0.8,
                maxScale: 4.0,
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      maxWidth: 960,
                      maxHeight: 680,
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(16),
                      child: _PlacePhotoView(
                        place: widget.place,
                        photo: photos[index],
                        accent: widget.place.category.color,
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
          Positioned(
            top: 20,
            left: 24,
            right: 24,
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    '${widget.place.name} (${_currentIndex + 1}/${photos.length})',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                IconButton.filled(
                  onPressed: () => Navigator.of(context).pop(),
                  style: IconButton.styleFrom(
                    backgroundColor: Colors.white.withValues(alpha: 0.16),
                    foregroundColor: Colors.white,
                  ),
                  icon: const Icon(Icons.close_rounded),
                ),
              ],
            ),
          ),
          Positioned(
            left: 24,
            right: 24,
            bottom: 28,
            child: Center(
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.65),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  photos[_currentIndex].caption,
                  style: const TextStyle(color: Colors.white, fontSize: 14),
                  textAlign: TextAlign.center,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CircleOverlayButton extends StatelessWidget {
  const _CircleOverlayButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.black.withValues(alpha: 0.48),
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(7),
            child: Icon(icon, color: Colors.white, size: 20),
          ),
        ),
      ),
    );
  }
}

class _BadgeChip extends StatelessWidget {
  const _BadgeChip({
    required this.label,
    required this.backgroundColor,
    required this.textColor,
  });

  final String label;
  final Color backgroundColor;
  final Color textColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: textColor,
          fontSize: 11.5,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({
    required this.icon,
    required this.title,
  });

  final IconData icon;
  final String title;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 18, color: AppColors.navy),
        const SizedBox(width: 7),
        Expanded(
          child: Text(
            title,
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: AppColors.navy,
            ),
          ),
        ),
      ],
    );
  }
}
