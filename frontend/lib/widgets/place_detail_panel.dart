import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/historical_place.dart';
import '../theme/app_theme.dart';
import 'place_symbol.dart';
import 'place_video_player.dart';
import 'vector_icons.dart';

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
    this.displayStopNumber,
    this.onDeleteCustomPlace,
    this.onOpenAr,
    this.onListenAudio,
    this.scrollController,
    this.scrollPhysics,
    this.isBottomSheet = false,
    this.showDragHandle = true,
  });

  final HistoricalPlace place;
  final int currentIndex;
  final int totalCount;
  final VoidCallback onClose;
  final VoidCallback onPrevious;
  final VoidCallback onNext;
  final VoidCallback onFocusMap;
  final int? displayStopNumber;
  final VoidCallback? onDeleteCustomPlace;
  final VoidCallback? onOpenAr;
  final VoidCallback? onListenAudio;
  final ScrollController? scrollController;
  final ScrollPhysics? scrollPhysics;
  final bool isBottomSheet;
  final bool showDragHandle;

  @override
  State<PlaceDetailPanel> createState() => _PlaceDetailPanelState();
}

class _PlaceDetailPanelState extends State<PlaceDetailPanel> {
  static const Color _oldBadgeColor = Color(0xFF7C4D1E);
  static const Color _videoBadgeColor = Color(0xFF6D28D9);

  PageController _pageController = PageController();
  PhotoPeriodFilter _selectedPeriodFilter = PhotoPeriodFilter.all;
  int _photoIndex = 0;
  final Map<int, PlaceVideoSlideController> _videoSlideControllers = {};

  PlaceVideoSlideController _videoControllerFor(int videoId) {
    return _videoSlideControllers.putIfAbsent(
      videoId,
      PlaceVideoSlideController.new,
    );
  }

  @override
  void didUpdateWidget(covariant PlaceDetailPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.place.id != widget.place.id) {
      _selectedPeriodFilter = PhotoPeriodFilter.all;
      _videoSlideControllers.clear();
      _resetPageController();
    }
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _resetPageController() {
    final oldController = _pageController;
    _pageController = PageController();
    _photoIndex = 0;
    oldController.dispose();
  }

  List<PlacePhoto> _filteredPhotos(List<PlacePhoto> allPhotos) {
    switch (_selectedPeriodFilter) {
      case PhotoPeriodFilter.video:
        return const [];
      case PhotoPeriodFilter.all:
        return allPhotos;
      case PhotoPeriodFilter.old:
        return allPhotos.where((p) => p.period == PhotoPeriod.old).toList();
      case PhotoPeriodFilter.current:
        return allPhotos.where((p) => p.period == PhotoPeriod.current).toList();
    }
  }

  void _selectPeriodFilter(PhotoPeriodFilter filter) {
    if (_selectedPeriodFilter == filter) return;
    setState(() {
      _selectedPeriodFilter = filter;
      _resetPageController();
    });
  }

  void _goToPhoto(int index, int count) {
    if (index < 0 || index >= count || !_pageController.hasClients) return;
    _pageController.animateToPage(
      index,
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOutCubic,
    );
  }

  void _openFullscreenGallery(BuildContext context, List<PlacePhoto> photos) {
    if (photos.isEmpty) return;
    final safeIndex = _photoIndex.clamp(0, photos.length - 1);
    showDialog<void>(
      context: context,
      barrierColor: Colors.black87,
      builder: (context) => _FullscreenPhotoDialog(
        place: widget.place,
        photos: photos,
        initialIndex: safeIndex,
      ),
    );
  }

  Future<void> _openFullscreenVideo(
    BuildContext context,
    List<PlaceVideo> videos,
  ) async {
    if (videos.isEmpty) return;
    final safeIndex = _photoIndex.clamp(0, videos.length - 1);
    final activeVideo = videos[safeIndex];
    final initialSnapshot =
        _videoSlideControllers[activeVideo.id]?.captureAndPause();

    final result = await showDialog<FullscreenVideoResult>(
      context: context,
      barrierColor: Colors.black,
      builder: (context) => FullscreenVideoDialog(
        place: widget.place,
        videos: videos,
        initialIndex: safeIndex,
        initialSnapshot: initialSnapshot,
      ),
    );

    if (!mounted || result == null) return;
    final nextIndex = result.index.clamp(0, videos.length - 1);
    if (nextIndex != safeIndex) {
      setState(() => _photoIndex = nextIndex);
      if (_pageController.hasClients) {
        _pageController.jumpToPage(nextIndex);
      }
    }
    final targetVideo = videos[nextIndex];
    await _videoSlideControllers[targetVideo.id]?.applySnapshot(
      result.snapshot,
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final place = widget.place;
    final accent = place.category.color;
    final readableAccent = palette.readableAccent(accent);
    final allPhotos = place.photos;
    final allVideos = place.videos;
    final oldCount =
        allPhotos.where((p) => p.period == PhotoPeriod.old).length;
    final currentCount =
        allPhotos.where((p) => p.period == PhotoPeriod.current).length;
    final filteredPhotos = _filteredPhotos(allPhotos);

    return Material(
      color: palette.cardSurface,
      elevation: widget.isBottomSheet ? 0 : 12,
      borderRadius: widget.isBottomSheet
          ? const BorderRadius.vertical(top: Radius.circular(24))
          : BorderRadius.circular(22),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          Expanded(
            child: ListView(
              controller: widget.scrollController,
              physics: widget.scrollPhysics,
              padding: EdgeInsets.zero,
              children: [
                if (widget.isBottomSheet && widget.showDragHandle)
                  Center(
                    child: Padding(
                      padding: const EdgeInsets.only(top: 10, bottom: 6),
                      child: Container(
                        width: 42,
                        height: 4,
                        decoration: BoxDecoration(
                          color: palette.border,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                  ),
                // 1. Çoklu fotoğraf ve video galerisi (Video / Tümü / Eski / Yeni)
                if (_selectedPeriodFilter == PhotoPeriodFilter.video)
                  _buildVideoCarousel(
                    context,
                    place,
                    accent,
                    allVideos,
                    hasAnyPhotos: allPhotos.isNotEmpty,
                  )
                else
                  _buildPhotoCarousel(
                    context,
                    place,
                    accent,
                    filteredPhotos,
                    hasAnyPhotos: allPhotos.isNotEmpty,
                  ),

                // 1b. Video / Tümü / Eski / Yeni medya seçim çubuğu
                _buildPeriodFilterBar(
                  context,
                  videoCount: allVideos.length,
                  totalCount: allPhotos.length,
                  oldCount: oldCount,
                  currentCount: currentCount,
                ),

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
                            label:
                                'Durak ${widget.displayStopNumber ?? place.stopNumber}',
                            backgroundColor: palette.chipSelectedBg,
                            textColor: Colors.white,
                          ),
                          _BadgeChip(
                            label: place.category.label,
                            backgroundColor: readableAccent.withValues(
                              alpha: palette.isDark ? 0.20 : 0.14,
                            ),
                            textColor: readableAccent,
                          ),
                          _BadgeChip(
                            label: '${place.era.label} • ${place.yearLabel}',
                            backgroundColor: palette.elevatedSurface,
                            textColor: palette.mutedInk,
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),

                      // Başlık ve alt başlık
                      Text(
                        place.name,
                        style: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w800,
                          color: palette.heading,
                          height: 1.15,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        place.subtitle,
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          color: palette.mutedInk,
                        ),
                      ),
                      const SizedBox(height: 14),

                      // Özet kartı
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: palette.isDark
                              ? palette.elevatedSurface.withValues(alpha: 0.65)
                              : palette.pageBg,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: palette.border),
                        ),
                        child: Text(
                          place.summary,
                          style: TextStyle(
                            fontSize: 14,
                            height: 1.5,
                            fontWeight: FontWeight.w500,
                            color: palette.ink,
                          ),
                        ),
                      ),
                      if (widget.onOpenAr != null && place.arEnabled) ...[
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: FilledButton.tonalIcon(
                                key: const ValueKey(
                                  'place_detail_open_ar_button',
                                ),
                                onPressed: widget.onOpenAr,
                                style: FilledButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 11,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                ),
                                icon: const Icon(
                                  Icons.view_in_ar_rounded,
                                  size: 19,
                                ),
                                label: const Text(
                                  'AR Anlatım',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(fontWeight: FontWeight.w700),
                                ),
                              ),
                            ),
                            if (widget.onListenAudio != null &&
                                place.arAudioTrack != null &&
                                place.arAudioTrack!.audioUrl
                                    .trim()
                                    .isNotEmpty) ...[
                              const SizedBox(width: 10),
                              Expanded(
                                child: OutlinedButton.icon(
                                  key: const ValueKey(
                                    'place_detail_listen_audio_button',
                                  ),
                                  onPressed: widget.onListenAudio,
                                  style: OutlinedButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 11,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                  ),
                                  icon: const Icon(
                                    Icons.headphones_rounded,
                                    size: 19,
                                  ),
                                  label: const Text(
                                    'Sesli Dinle',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style:
                                        TextStyle(fontWeight: FontWeight.w700),
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ],
                      const SizedBox(height: 18),

                      // Tarihçe bölümü (kültürel not ayrı kutu olmadan ikinci paragraf olarak eklenir)
                      const _SectionTitle(
                        icon: Icons.menu_book_rounded,
                        title: 'Tarihçe',
                      ),
                      const SizedBox(height: 8),
                      Text(
                        place.history,
                        style: TextStyle(
                          fontSize: 14,
                          height: 1.6,
                          color: palette.ink,
                        ),
                      ),
                      if (place.culturalNote.trim().isNotEmpty) ...[
                        const SizedBox(height: 12),
                        Text(
                          place.culturalNote,
                          style: TextStyle(
                            fontSize: 14,
                            height: 1.6,
                            color: palette.ink,
                          ),
                        ),
                      ],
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
                                  style: TextStyle(
                                    fontSize: 13,
                                    height: 1.45,
                                    color: palette.mutedInk,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  '${place.coordinates.latitude.toStringAsFixed(5)}° K, '
                                  '${place.coordinates.longitude.toStringAsFixed(5)}° D',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: palette.heading,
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
                                Text(
                                  '• ',
                                  style: TextStyle(
                                    color: palette.mutedInk,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                Expanded(
                                  child: Text(
                                    source,
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      color: palette.mutedInk,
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
            padding: EdgeInsets.symmetric(
              horizontal: widget.isBottomSheet ? 12 : 16,
              vertical: widget.isBottomSheet ? 10 : 12,
            ),
            decoration: BoxDecoration(
              color: palette.pageBg,
              border: Border(top: BorderSide(color: palette.border)),
            ),
            child: SafeArea(
              top: false,
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed:
                          widget.totalCount > 1 ? widget.onPrevious : null,
                      style: widget.isBottomSheet
                          ? OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 11,
                              ),
                            )
                          : null,
                      icon: const Icon(Icons.arrow_back_rounded, size: 17),
                      label: Text(
                        widget.isBottomSheet ? 'Önceki' : 'Önceki Durak',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    child: Text(
                      '${widget.currentIndex + 1}/${widget.totalCount}',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: palette.mutedInk,
                      ),
                    ),
                  ),
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: widget.totalCount > 1 ? widget.onNext : null,
                      style: widget.isBottomSheet
                          ? FilledButton.styleFrom(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 11,
                              ),
                            )
                          : null,
                      icon: const Icon(Icons.arrow_forward_rounded, size: 17),
                      label: Text(
                        widget.isBottomSheet ? 'Sonraki' : 'Sonraki Durak',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPeriodFilterBar(
    BuildContext context, {
    required int videoCount,
    required int totalCount,
    required int oldCount,
    required int currentCount,
  }) {
    final palette = context.palette;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
      decoration: BoxDecoration(
        color: palette.pageBg,
        border: Border(bottom: BorderSide(color: palette.border)),
      ),
      child: Container(
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(
          color: palette.cardSurface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: palette.border),
        ),
        child: Row(
          children: [
            Expanded(
              child: _PeriodFilterTab(
                key: const ValueKey('place_media_tab_video'),
                label: 'Video ($videoCount)',
                icon: Icons.videocam_rounded,
                selected: _selectedPeriodFilter == PhotoPeriodFilter.video,
                activeColor: _videoBadgeColor,
                onTap: () => _selectPeriodFilter(PhotoPeriodFilter.video),
              ),
            ),
            const SizedBox(width: 3),
            Expanded(
              child: _PeriodFilterTab(
                label: 'Tümü ($totalCount)',
                icon: Icons.collections_outlined,
                selected: _selectedPeriodFilter == PhotoPeriodFilter.all,
                activeColor: palette.chipSelectedBg,
                onTap: () => _selectPeriodFilter(PhotoPeriodFilter.all),
              ),
            ),
            const SizedBox(width: 3),
            Expanded(
              child: _PeriodFilterTab(
                label: 'Eski ($oldCount)',
                icon: Icons.history_rounded,
                selected: _selectedPeriodFilter == PhotoPeriodFilter.old,
                activeColor: _oldBadgeColor,
                onTap: () => _selectPeriodFilter(PhotoPeriodFilter.old),
              ),
            ),
            const SizedBox(width: 3),
            Expanded(
              child: _PeriodFilterTab(
                label: 'Yeni ($currentCount)',
                icon: Icons.photo_camera_rounded,
                selected: _selectedPeriodFilter == PhotoPeriodFilter.current,
                activeColor: palette.primary,
                onTap: () => _selectPeriodFilter(PhotoPeriodFilter.current),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildVideoCarousel(
    BuildContext context,
    HistoricalPlace place,
    Color accent,
    List<PlaceVideo> videos, {
    required bool hasAnyPhotos,
  }) {
    final safeIndex = _photoIndex.clamp(0, videos.isEmpty ? 0 : videos.length - 1);
    final currentVideo = videos.isNotEmpty ? videos[safeIndex] : null;

    return SizedBox(
      height: widget.isBottomSheet ? 200 : 235,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (videos.isEmpty)
            _EmptyPhotoPeriodView(
              place: place,
              accent: accent,
              filter: PhotoPeriodFilter.video,
              hasAnyPhotos: hasAnyPhotos,
              onShowAll: () => _selectPeriodFilter(PhotoPeriodFilter.all),
            )
          else
            PageView.builder(
              key: ValueKey('${place.id}_video'),
              controller: _pageController,
              itemCount: videos.length,
              onPageChanged: (index) {
                if (index != _photoIndex &&
                    _photoIndex >= 0 &&
                    _photoIndex < videos.length) {
                  _videoSlideControllers[videos[_photoIndex].id]
                      ?.captureAndPause();
                }
                setState(() => _photoIndex = index);
              },
              itemBuilder: (context, index) {
                final video = videos[index];
                return PlaceVideoSlide(
                  place: place,
                  video: video,
                  accent: accent,
                  slideController: _videoControllerFor(video.id),
                  onToggleFullscreen: () =>
                      _openFullscreenVideo(context, videos),
                );
              },
            ),

          // Üst sol: Video rozeti
          if (currentVideo != null)
            Positioned(
              top: 12,
              left: 12,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: _videoBadgeColor.withValues(alpha: 0.90),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.28),
                    width: 1,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.28),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.videocam_rounded,
                      size: 13,
                      color: Colors.white,
                    ),
                    const SizedBox(width: 5),
                    Text(
                      videos.length > 1
                          ? 'Video • ${safeIndex + 1}/${videos.length}'
                          : (currentVideo.formattedDuration != null
                              ? 'Video • ${currentVideo.formattedDuration}'
                              : 'Video'),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.15,
                      ),
                    ),
                  ],
                ),
              ),
            ),

          // Üst sağ: Özel konum sil, tam ekran & kapat butonları
          Positioned(
            top: 12,
            right: 12,
            child: Row(
              children: [
                if (place.isLocalCustom &&
                    widget.onDeleteCustomPlace != null) ...[
                  _CircleOverlayButton(
                    icon: Icons.delete_outline_rounded,
                    tooltip: 'Eklenen konumu sil',
                    onTap: widget.onDeleteCustomPlace!,
                  ),
                  const SizedBox(width: 8),
                ],
                if (videos.isNotEmpty) ...[
                  _CircleOverlayButton(
                    icon: Icons.fullscreen_rounded,
                    tooltip: 'Videoyu büyüt',
                    onTap: () => _openFullscreenVideo(context, videos),
                  ),
                  const SizedBox(width: 8),
                ],
                _CircleOverlayButton(
                  icon: Icons.close_rounded,
                  tooltip: 'Paneli kapat',
                  onTap: widget.onClose,
                ),
              ],
            ),
          ),

          // Sol / Sağ geçiş okları
          if (videos.length > 1) ...[
            Positioned(
              left: 10,
              top: 0,
              bottom: 0,
              child: Center(
                child: _CircleOverlayButton(
                  icon: Icons.chevron_left_rounded,
                  tooltip: 'Önceki video',
                  onTap: () => _goToPhoto(
                    (safeIndex - 1 + videos.length) % videos.length,
                    videos.length,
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
                  tooltip: 'Sonraki video',
                  onTap: () => _goToPhoto(
                    (safeIndex + 1) % videos.length,
                    videos.length,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildPhotoCarousel(
    BuildContext context,
    HistoricalPlace place,
    Color accent,
    List<PlacePhoto> photos, {
    required bool hasAnyPhotos,
  }) {
    final safeIndex = _photoIndex.clamp(0, photos.isEmpty ? 0 : photos.length - 1);
    final currentPhoto = photos.isNotEmpty ? photos[safeIndex] : null;
    final captionText = currentPhoto?.displayCaption ?? '';

    return SizedBox(
      height: widget.isBottomSheet ? 200 : 235,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (photos.isEmpty)
            _EmptyPhotoPeriodView(
              place: place,
              accent: accent,
              filter: _selectedPeriodFilter,
              hasAnyPhotos: hasAnyPhotos,
              onShowAll: () => _selectPeriodFilter(PhotoPeriodFilter.all),
            )
          else
            PageView.builder(
              key: ValueKey('${place.id}_${_selectedPeriodFilter.name}'),
              controller: _pageController,
              itemCount: photos.length,
              onPageChanged: (index) => setState(() => _photoIndex = index),
              itemBuilder: (context, index) {
                final photo = photos[index];
                return GestureDetector(
                  onTap: () => _openFullscreenGallery(context, photos),
                  child: _PlacePhotoView(
                    place: place,
                    photo: photo,
                    accent: accent,
                  ),
                );
              },
            ),

          // Üst sol: Eski / Yeni dönem etiketi
          if (currentPhoto != null)
            Positioned(
              top: 12,
              left: 12,
              child: _PeriodOverlayBadge(period: currentPhoto.period),
            ),

          // Üst sağ: Özel konum sil, tam ekran & kapat butonları
          Positioned(
            top: 12,
            right: 12,
            child: Row(
              children: [
                if (place.isLocalCustom &&
                    widget.onDeleteCustomPlace != null) ...[
                  _CircleOverlayButton(
                    icon: Icons.delete_outline_rounded,
                    tooltip: 'Eklenen konumu sil',
                    onTap: widget.onDeleteCustomPlace!,
                  ),
                  const SizedBox(width: 8),
                ],
                if (photos.isNotEmpty) ...[
                  _CircleOverlayButton(
                    icon: Icons.fullscreen_rounded,
                    tooltip: 'Tam ekran incele',
                    onTap: () => _openFullscreenGallery(context, photos),
                  ),
                  const SizedBox(width: 8),
                ],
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
                    photos.length,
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
                  onTap: () => _goToPhoto(
                    (safeIndex + 1) % photos.length,
                    photos.length,
                  ),
                ),
              ),
            ),
          ],

          // Alt kısım: Görsel açıklaması ve sayfa noktaları
          if (photos.isNotEmpty)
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
                        captionText,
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

class _PeriodFilterTab extends StatelessWidget {
  const _PeriodFilterTab({
    super.key,
    required this.label,
    required this.icon,
    required this.selected,
    required this.activeColor,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final Color activeColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Material(
      color: selected ? activeColor : Colors.transparent,
      borderRadius: BorderRadius.circular(9),
      child: InkWell(
        borderRadius: BorderRadius.circular(9),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 7),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: 13,
                color: selected ? Colors.white : palette.mutedInk,
              ),
              const SizedBox(width: 3),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11.2,
                    fontWeight: FontWeight.w700,
                    color: selected ? Colors.white : palette.heading,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PeriodOverlayBadge extends StatelessWidget {
  const _PeriodOverlayBadge({required this.period});

  final PhotoPeriod period;

  @override
  Widget build(BuildContext context) {
    final isOld = period == PhotoPeriod.old;
    final bgColor = isOld
        ? const Color(0xFF5D3A1A).withValues(alpha: 0.88)
        : AppColors.primaryBlue.withValues(alpha: 0.90);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.28),
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.28),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            isOld ? Icons.history_rounded : Icons.photo_camera_rounded,
            size: 13,
            color: Colors.white,
          ),
          const SizedBox(width: 5),
          Text(
            isOld ? 'Eski • Arşiv' : 'Yeni • Günümüz',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.15,
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyPhotoPeriodView extends StatelessWidget {
  const _EmptyPhotoPeriodView({
    required this.place,
    required this.accent,
    required this.filter,
    required this.hasAnyPhotos,
    required this.onShowAll,
  });

  final HistoricalPlace place;
  final Color accent;
  final PhotoPeriodFilter filter;
  final bool hasAnyPhotos;
  final VoidCallback onShowAll;

  @override
  Widget build(BuildContext context) {
    final String title;
    final String subtitle;
    final IconData icon;

    if (filter == PhotoPeriodFilter.video) {
      title = 'Video Henüz Eklenmemiş';
      subtitle = '${place.name} için henüz video yüklenmemiş.';
      icon = Icons.videocam_off_outlined;
    } else if (!hasAnyPhotos || filter == PhotoPeriodFilter.all) {
      title = 'Görsel Henüz Eklenmemiş';
      subtitle = '${place.name} için yakında arşiv ve günümüz fotoğrafları eklenecek.';
      icon = Icons.photo_library_outlined;
    } else if (filter == PhotoPeriodFilter.old) {
      title = 'Eski (Arşiv) Görseli Yok';
      subtitle = 'Bu durak için henüz tarihî arşiv fotoğrafı eklenmemiş.';
      icon = Icons.history_rounded;
    } else {
      title = 'Yeni (Günümüz) Görseli Yok';
      subtitle = 'Bu durak için henüz günümüz fotoğrafı eklenmemiş.';
      icon = Icons.photo_camera_outlined;
    }

    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            AppColors.navy,
            Color.lerp(AppColors.navy, accent, 0.50) ?? accent,
          ],
        ),
      ),
      padding: const EdgeInsets.fromLTRB(22, 24, 22, 16),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.14),
              shape: BoxShape.circle,
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.32),
                width: 1.4,
              ),
            ),
            alignment: Alignment.center,
            child: Icon(icon, color: Colors.white, size: 24),
          ),
          const SizedBox(height: 10),
          Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 14.5,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            subtitle,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.84),
              fontSize: 12,
              height: 1.35,
            ),
          ),
          if (hasAnyPhotos && filter != PhotoPeriodFilter.all) ...[
            const SizedBox(height: 10),
            OutlinedButton(
              onPressed: onShowAll,
              style: OutlinedButton.styleFrom(
                foregroundColor: Colors.white,
                side: BorderSide(color: Colors.white.withValues(alpha: 0.5)),
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 6,
                ),
                minimumSize: const Size(0, 32),
                visualDensity: VisualDensity.compact,
                textStyle: const TextStyle(
                  fontSize: 11.8,
                  fontWeight: FontWeight.w700,
                ),
              ),
              child: const Text('Tüm Görselleri Gör'),
            ),
          ],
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

    if (photo.isDataUri) {
      final bytes = photo.decodeDataUri();
      if (bytes != null) {
        return Image.memory(
          bytes,
          fit: BoxFit.cover,
          errorBuilder: placeholder,
        );
      }
    }

    if (photo.isNetworkImage) {
      return Image.network(
        photo.resolvedUrl,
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
    required this.photos,
    required this.initialIndex,
  });

  final HistoricalPlace place;
  final List<PlacePhoto> photos;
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
    _currentIndex = widget.initialIndex.clamp(
      0,
      widget.photos.isEmpty ? 0 : widget.photos.length - 1,
    );
    _controller = PageController(initialPage: _currentIndex);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _stepPhoto(int delta) {
    final target = _currentIndex + delta;
    if (target < 0 || target >= widget.photos.length) return;
    _controller.animateToPage(
      target,
      duration: const Duration(milliseconds: 240),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    final photos = widget.photos;
    final currentPhoto = photos.isNotEmpty ? photos[_currentIndex] : null;
    final caption = currentPhoto?.displayCaption ?? '';
    final canGoPrev = _currentIndex > 0;
    final canGoNext = _currentIndex < photos.length - 1;

    return Dialog.fullscreen(
      backgroundColor: Colors.black.withValues(alpha: 0.92),
      child: Focus(
        autofocus: true,
        onKeyEvent: (_, event) {
          if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
            return KeyEventResult.ignored;
          }
          if (event.logicalKey == LogicalKeyboardKey.arrowLeft) {
            _stepPhoto(-1);
            return KeyEventResult.handled;
          }
          if (event.logicalKey == LogicalKeyboardKey.arrowRight) {
            _stepPhoto(1);
            return KeyEventResult.handled;
          }
          return KeyEventResult.ignored;
        },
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
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 68),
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
                  if (currentPhoto != null) ...[
                    _PeriodOverlayBadge(period: currentPhoto.period),
                    const SizedBox(width: 12),
                  ],
                  Expanded(
                    child: Text(
                      '${widget.place.name} (${_currentIndex + 1}/${photos.length})',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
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
                    icon: const AppVectorIcon(
                      type: AppVectorIconType.close,
                      size: 18,
                      color: Colors.white,
                    ),
                  ),
                ],
              ),
            ),
            if (photos.length > 1) ...[
              Positioned(
                left: 16,
                top: 0,
                bottom: 0,
                child: Center(
                  child: _FullscreenNavButton(
                    key: const ValueKey('fullscreen_prev_photo'),
                    icon: AppVectorIconType.chevronLeft,
                    tooltip: 'Önceki görsel',
                    enabled: canGoPrev,
                    onTap: () => _stepPhoto(-1),
                  ),
                ),
              ),
              Positioned(
                right: 16,
                top: 0,
                bottom: 0,
                child: Center(
                  child: _FullscreenNavButton(
                    key: const ValueKey('fullscreen_next_photo'),
                    icon: AppVectorIconType.chevronRight,
                    tooltip: 'Sonraki görsel',
                    enabled: canGoNext,
                    onTap: () => _stepPhoto(1),
                  ),
                ),
              ),
            ],
            if (caption.isNotEmpty)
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
                      caption,
                      style: const TextStyle(color: Colors.white, fontSize: 14),
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _FullscreenNavButton extends StatelessWidget {
  const _FullscreenNavButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.enabled,
    required this.onTap,
  });

  final AppVectorIconType icon;
  final String tooltip;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.white.withValues(alpha: enabled ? 0.18 : 0.06),
        shape: const CircleBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: enabled ? onTap : null,
          hoverColor: Colors.white.withValues(alpha: 0.28),
          child: Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: Colors.white.withValues(alpha: enabled ? 0.28 : 0.10),
              ),
            ),
            alignment: Alignment.center,
            child: AppVectorIcon(
              type: icon,
              size: 22,
              color: Colors.white.withValues(alpha: enabled ? 1.0 : 0.35),
            ),
          ),
        ),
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
    final palette = context.palette;
    return Row(
      children: [
        Icon(icon, size: 18, color: palette.heading),
        const SizedBox(width: 7),
        Expanded(
          child: Text(
            title,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: palette.heading,
            ),
          ),
        ),
      ],
    );
  }
}
