import 'dart:async';

import 'package:flutter/material.dart';

import '../config/api_config.dart';
import '../models/historical_place.dart';
import '../theme/app_theme.dart';
import 'place_symbol.dart';

class _DesktopHeroSlide {
  const _DesktopHeroSlide({
    required this.key,
    required this.imagePath,
    this.photo,
  });

  final String key;
  final String imagePath;
  final PlacePhoto? photo;
}

/// Masaüstü ana menü üst vitrini:
/// 1) Üstte otomatik dönen Çanakkale görsel akışlı Hero + 2 ana buton + eski alt ok/çizgi kontrolleri
/// 2) Hero alt sınırına oturan canlı arama çubuğu
/// 3) Veritabanından durak sırasına (`stopNumber`) göre gelen konum kartları
class DesktopHomeContent extends StatefulWidget {
  const DesktopHomeContent({
    super.key,
    required this.isWide,
    required this.places,
    required this.isLoadingPlaces,
    required this.placesError,
    required this.allowNetworkPhotos,
    required this.onRetryLoadPlaces,
    required this.onOpenMap,
    required this.onExploreNearby,
    required this.onSelectPlace,
  });

  final bool isWide;
  final List<HistoricalPlace> places;
  final bool isLoadingPlaces;
  final String? placesError;
  final bool allowNetworkPhotos;
  final VoidCallback onRetryLoadPlaces;
  final VoidCallback onOpenMap;
  final VoidCallback onExploreNearby;
  final ValueChanged<HistoricalPlace> onSelectPlace;

  @override
  State<DesktopHomeContent> createState() => _DesktopHomeContentState();
}

class _DesktopHomeContentState extends State<DesktopHomeContent> {
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();

  String _searchQuery = '';
  PlaceCategory? _selectedCategory;

  @override
  void dispose() {
    _searchController.dispose();
    _searchFocusNode.dispose();
    super.dispose();
  }

  static String _normalizeTr(String input) {
    return input
        .replaceAll('İ', 'i')
        .replaceAll('I', 'ı')
        .toLowerCase()
        .trim();
  }

  List<HistoricalPlace> get _orderedPlaces {
    final sorted = [...widget.places]
      ..sort((a, b) => a.stopNumber.compareTo(b.stopNumber));
    return sorted;
  }

  List<HistoricalPlace> get _filteredPlaces {
    final query = _normalizeTr(_searchQuery);
    return _orderedPlaces.where((place) {
      if (_selectedCategory != null && place.category != _selectedCategory) {
        return false;
      }
      if (query.isEmpty) return true;
      final haystack = _normalizeTr(
        '${place.stopNumber} ${place.name} ${place.subtitle} '
        '${place.category.label} ${place.era.label} '
        '${place.yearLabel} ${place.address}',
      );
      return haystack.contains(query);
    }).toList(growable: false);
  }

  List<PlaceCategory> get _availableCategories {
    final present = widget.places.map((p) => p.category).toSet();
    return PlaceCategory.values
        .where(present.contains)
        .toList(growable: false);
  }

  void _clearFilters() {
    _searchController.clear();
    setState(() {
      _searchQuery = '';
      _selectedCategory = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final orderedPlaces = _orderedPlaces;
    final filteredPlaces = _filteredPlaces;
    final categories = _availableCategories;
    final hasFilter = _searchQuery.trim().isNotEmpty || _selectedCategory != null;

    return ColoredBox(
      color: palette.scaffoldBg,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 1. Hero görsel akışı + önceki alt oklar + alt kenara oturan arama çubuğu
          _HeroWithFloatingSearch(
            isWide: widget.isWide,
            places: orderedPlaces,
            allowNetworkPhotos: widget.allowNetworkPhotos,
            searchController: _searchController,
            searchFocusNode: _searchFocusNode,
            searchQuery: _searchQuery,
            onSearchChanged: (value) => setState(() => _searchQuery = value),
            onClearSearch: () {
              _searchController.clear();
              setState(() => _searchQuery = '');
            },
            onOpenMap: widget.onOpenMap,
            onExploreNearby: widget.onExploreNearby,
          ),

          // 2. Veritabanından sıraya göre konumlar bölümü (tam genişlik)
          Padding(
            padding: EdgeInsets.fromLTRB(
              widget.isWide ? 32 : 18,
              28,
              widget.isWide ? 32 : 18,
              44,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _LocationsSectionHeader(
                  isWide: widget.isWide,
                  totalCount: orderedPlaces.length,
                  filteredCount: filteredPlaces.length,
                  hasFilter: hasFilter,
                  onClearFilters: _clearFilters,
                  onOpenMap: widget.onOpenMap,
                ),

                if (categories.length > 1) ...[
                  const SizedBox(height: 14),
                  _CategoryFilterRow(
                    categories: categories,
                    selectedCategory: _selectedCategory,
                    onSelect: (category) =>
                        setState(() => _selectedCategory = category),
                  ),
                ],

                const SizedBox(height: 20),

                if (widget.isLoadingPlaces && orderedPlaces.isEmpty)
                  _LocationsLoadingGrid(isWide: widget.isWide)
                else if (widget.placesError != null && orderedPlaces.isEmpty)
                  _LocationsErrorBox(
                    message: widget.placesError!,
                    onRetry: widget.onRetryLoadPlaces,
                  )
                else if (filteredPlaces.isEmpty)
                  _EmptyFilterState(
                    hasFilter: hasFilter,
                    onClearFilters: _clearFilters,
                  )
                else
                  _OrderedPlacesGrid(
                    places: filteredPlaces,
                    allowNetworkPhotos: widget.allowNetworkPhotos,
                    onSelectPlace: widget.onSelectPlace,
                  ),
              ],
            ),
          ),

          Divider(height: 1, color: palette.border),
        ],
      ),
    );
  }
}

class _HeroWithFloatingSearch extends StatefulWidget {
  const _HeroWithFloatingSearch({
    required this.isWide,
    required this.places,
    required this.allowNetworkPhotos,
    required this.searchController,
    required this.searchFocusNode,
    required this.searchQuery,
    required this.onSearchChanged,
    required this.onClearSearch,
    required this.onOpenMap,
    required this.onExploreNearby,
  });

  final bool isWide;
  final List<HistoricalPlace> places;
  final bool allowNetworkPhotos;
  final TextEditingController searchController;
  final FocusNode searchFocusNode;
  final String searchQuery;
  final ValueChanged<String> onSearchChanged;
  final VoidCallback onClearSearch;
  final VoidCallback onOpenMap;
  final VoidCallback onExploreNearby;

  @override
  State<_HeroWithFloatingSearch> createState() =>
      _HeroWithFloatingSearchState();
}

class _HeroWithFloatingSearchState extends State<_HeroWithFloatingSearch> {
  static const _rotationDuration = Duration(milliseconds: 4200);

  static const List<_DesktopHeroSlide> _fallbackSlides = [
    _DesktopHeroSlide(
      key: 'fallback_saat_kulesi',
      imagePath: 'assets/images/saat_kulesi/1.jpg',
    ),
    _DesktopHeroSlide(
      key: 'fallback_cimenlik_kalesi',
      imagePath: 'assets/images/cimenlik_kalesi/1.jpg',
    ),
    _DesktopHeroSlide(
      key: 'fallback_yali_camii',
      imagePath: 'assets/images/yali_camii/1.jpg',
    ),
    _DesktopHeroSlide(
      key: 'fallback_aynali_carsi',
      imagePath: 'assets/images/aynali_carsi/1.jpg',
    ),
  ];

  Timer? _timer;
  int _currentIndex = 0;

  List<_DesktopHeroSlide> _buildSlides() {
    final slides = <_DesktopHeroSlide>[];
    for (final place in widget.places) {
      if (place.photos.isEmpty) continue;
      PlacePhoto? chosen;
      for (final photo in place.photos) {
        if (photo.assetPath.isEmpty) continue;
        if (!widget.allowNetworkPhotos && photo.isNetworkImage) continue;
        chosen = photo;
        break;
      }
      if (chosen == null) continue;
      slides.add(
        _DesktopHeroSlide(
          key: 'hero_${place.id}_${chosen.assetPath}',
          imagePath: chosen.assetPath,
          photo: chosen,
        ),
      );
      if (slides.length >= 8) break;
    }
    return slides.isNotEmpty ? slides : _fallbackSlides;
  }

  void _startRotation() {
    _timer?.cancel();
    _timer = Timer.periodic(_rotationDuration, (_) {
      if (!mounted) return;
      final slides = _buildSlides();
      if (slides.length <= 1) return;
      setState(() {
        _currentIndex = (_currentIndex + 1) % slides.length;
      });
    });
  }

  void _selectSlide(int index) {
    setState(() => _currentIndex = index);
    _startRotation();
  }

  void _stepSlide(int delta) {
    final slides = _buildSlides();
    if (slides.length <= 1) return;
    final nextIndex = (_currentIndex + delta) % slides.length;
    _selectSlide(nextIndex < 0 ? nextIndex + slides.length : nextIndex);
  }

  Widget _buildSlideArrowButton({
    required IconData icon,
    required VoidCallback? onPressed,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(4),
        hoverColor: Colors.white.withValues(alpha: 0.10),
        splashColor: AppColors.skyBlue.withValues(alpha: 0.16),
        child: SizedBox(
          width: 32,
          height: 32,
          child: Center(
            child: Icon(
              icon,
              size: 18,
              color: onPressed != null
                  ? AppColors.softSky
                  : Colors.white.withValues(alpha: 0.28),
            ),
          ),
        ),
      ),
    );
  }

  @override
  void initState() {
    super.initState();
    _startRotation();
  }

  @override
  void didUpdateWidget(covariant _HeroWithFloatingSearch oldWidget) {
    super.didUpdateWidget(oldWidget);
    final slides = _buildSlides();
    if (_currentIndex >= slides.length) {
      _currentIndex = 0;
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Widget _buildSlidePhoto(_DesktopHeroSlide slide) {
    Widget fallback() {
      return const DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [AppColors.deepSea, AppColors.navy, AppColors.deepBlue],
          ),
        ),
      );
    }

    final photo = slide.photo;
    if (photo != null) {
      if (photo.isDataUri) {
        final bytes = photo.decodeDataUri();
        if (bytes != null) {
          return Image.memory(
            bytes,
            key: ValueKey(slide.key),
            fit: BoxFit.cover,
            gaplessPlayback: true,
            filterQuality: FilterQuality.medium,
            width: double.infinity,
            height: double.infinity,
            errorBuilder: (_, _, _) => fallback(),
          );
        }
      }
      if (photo.isNetworkImage && widget.allowNetworkPhotos) {
        return Image.network(
          ApiConfig.resolveMediaUrl(photo.assetPath),
          key: ValueKey(slide.key),
          fit: BoxFit.cover,
          gaplessPlayback: true,
          filterQuality: FilterQuality.medium,
          width: double.infinity,
          height: double.infinity,
          errorBuilder: (_, _, _) => fallback(),
        );
      }
    }

    return Image.asset(
      slide.imagePath,
      key: ValueKey(slide.key),
      fit: BoxFit.cover,
      gaplessPlayback: true,
      filterQuality: FilterQuality.medium,
      width: double.infinity,
      height: double.infinity,
      errorBuilder: (_, _, _) => fallback(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final isWide = widget.isWide;
    final slides = _buildSlides();
    final safeIndex = _currentIndex % slides.length;
    final activeSlide = slides[safeIndex];
    final heroHeight = isWide ? 390.0 : 350.0;
    const searchOverlap = 26.0;

    return Padding(
      padding: const EdgeInsets.only(bottom: searchOverlap),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          // Hero görsel alanı
          Container(
            width: double.infinity,
            height: heroHeight,
            decoration: const BoxDecoration(color: AppColors.deepSea),
            clipBehavior: Clip.hardEdge,
            child: Stack(
              fit: StackFit.expand,
              children: [
                // 1. Otomatik değişen Çanakkale görsel akışı
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 900),
                  switchInCurve: Curves.easeInOut,
                  switchOutCurve: Curves.easeInOut,
                  layoutBuilder: (currentChild, previousChildren) {
                    return Stack(
                      fit: StackFit.expand,
                      children: [
                        ...previousChildren,
                        ?currentChild,
                      ],
                    );
                  },
                  child: _buildSlidePhoto(activeSlide),
                ),

                // 2. Zümrüt & gece çam yeşili atmosferik örtü
                IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.centerLeft,
                        end: Alignment.centerRight,
                        stops: const [0.0, 0.48, 0.78, 1.0],
                        colors: [
                          AppColors.deepSea.withValues(alpha: 0.90),
                          AppColors.navy.withValues(alpha: 0.72),
                          AppColors.deepSea.withValues(alpha: 0.34),
                          AppColors.deepSea.withValues(alpha: 0.48),
                        ],
                      ),
                    ),
                  ),
                ),

                IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        stops: const [0.0, 0.65, 1.0],
                        colors: [
                          AppColors.deepSea.withValues(alpha: 0.25),
                          Colors.transparent,
                          AppColors.deepSea.withValues(alpha: 0.78),
                        ],
                      ),
                    ),
                  ),
                ),

                // 3. Sol hizalı başlık ve iki ana buton
                Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1320),
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(
                        isWide ? 40 : 20,
                        isWide ? 28 : 20,
                        isWide ? 40 : 20,
                        isWide ? 82 : 76,
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Expanded(
                            flex: isWide ? 7 : 10,
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text.rich(
                                  TextSpan(
                                    style: TextStyle(
                                      fontFamily: 'PlayfairDisplay',
                                      color: AppColors.white,
                                      fontSize: isWide ? 48 : 31,
                                      fontWeight: FontWeight.w500,
                                      height: 1.12,
                                      letterSpacing: -0.4,
                                    ),
                                    children: [
                                      const TextSpan(text: 'Çanakkale\'yi '),
                                      TextSpan(
                                        text: 'Adım Adım',
                                        style: TextStyle(
                                          fontFamily: 'PlayfairDisplay',
                                          fontStyle: FontStyle.italic,
                                          fontWeight: FontWeight.w500,
                                          color: AppColors.skyBlue,
                                          fontSize: isWide ? 49 : 32,
                                        ),
                                      ),
                                      const TextSpan(text: ' Öğrenelim!'),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 24),

                                // Ana sayfadaki iki temel buton
                                Wrap(
                                  spacing: 12,
                                  runSpacing: 10,
                                  children: [
                                    FilledButton.icon(
                                      onPressed: widget.onOpenMap,
                                      style: FilledButton.styleFrom(
                                        backgroundColor: AppColors.primaryBlue,
                                        foregroundColor: AppColors.white,
                                        elevation: 0,
                                        shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(999),
                                        ),
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 24,
                                          vertical: 15,
                                        ),
                                        textStyle: const TextStyle(
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.w700,
                                          letterSpacing: 0.4,
                                        ),
                                      ),
                                      icon: const Icon(
                                        Icons.map_outlined,
                                        size: 18,
                                      ),
                                      label: const Text('Haritayı aç'),
                                    ),
                                    OutlinedButton.icon(
                                      key: const ValueKey(
                                        'menu_explore_nearby_button',
                                      ),
                                      onPressed: widget.onExploreNearby,
                                      style: OutlinedButton.styleFrom(
                                        foregroundColor: AppColors.white,
                                        backgroundColor: AppColors.deepSea
                                            .withValues(alpha: 0.58),
                                        side: BorderSide(
                                          color: AppColors.skyBlue
                                              .withValues(alpha: 0.72),
                                          width: 1.2,
                                        ),
                                        shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(999),
                                        ),
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 22,
                                          vertical: 15,
                                        ),
                                        textStyle: const TextStyle(
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.w700,
                                          letterSpacing: 0.4,
                                        ),
                                      ),
                                      icon: const Icon(
                                        Icons.my_location_rounded,
                                        size: 17,
                                        color: AppColors.skyBlue,
                                      ),
                                      label: const Text('Çevreni keşfet'),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          if (isWide) const Spacer(flex: 3),
                        ],
                      ),
                    ),
                  ),
                ),

                // 4. Önceki ortalanmış ilerleme çizgileri ve sağ/sol ok butonları
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 34,
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 960),
                      child: Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: isWide ? 36 : 20,
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            _buildSlideArrowButton(
                              icon: Icons.chevron_left_rounded,
                              onPressed: slides.length > 1
                                  ? () => _stepSlide(-1)
                                  : null,
                            ),
                            SizedBox(width: isWide ? 18 : 12),
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: List.generate(slides.length, (index) {
                                final active = index == safeIndex;
                                return MouseRegion(
                                  cursor: SystemMouseCursors.click,
                                  child: GestureDetector(
                                    onTap: () => _selectSlide(index),
                                    behavior: HitTestBehavior.opaque,
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 3,
                                        vertical: 6,
                                      ),
                                      child: AnimatedContainer(
                                        duration:
                                            const Duration(milliseconds: 280),
                                        width: active ? 26 : 10,
                                        height: 2,
                                        color: active
                                            ? AppColors.skyBlue
                                            : Colors.white
                                                .withValues(alpha: 0.28),
                                      ),
                                    ),
                                  ),
                                );
                              }),
                            ),
                            SizedBox(width: isWide ? 18 : 12),
                            _buildSlideArrowButton(
                              icon: Icons.chevron_right_rounded,
                              onPressed: slides.length > 1
                                  ? () => _stepSlide(1)
                                  : null,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Hero ile alt içerik arasında yüzen arama çubuğu
          Positioned(
            left: 16,
            right: 16,
            bottom: -searchOverlap,
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 640),
                child: Material(
                  color: Colors.transparent,
                  child: Container(
                    height: 52,
                    decoration: BoxDecoration(
                      color: palette.cardSurface,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: palette.isDark
                            ? palette.border
                            : AppColors.primaryBlue.withValues(alpha: 0.28),
                        width: 1.2,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: palette.shadowColor.withValues(
                            alpha: palette.isDark ? 0.45 : 0.14,
                          ),
                          blurRadius: 20,
                          offset: const Offset(0, 8),
                        ),
                      ],
                    ),
                    child: Row(
                      children: [
                        const SizedBox(width: 18),
                        Icon(
                          Icons.search_rounded,
                          size: 20,
                          color: palette.mutedInk,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextField(
                            key: const ValueKey('desktop_home_search_field'),
                            controller: widget.searchController,
                            focusNode: widget.searchFocusNode,
                            onChanged: widget.onSearchChanged,
                            style: TextStyle(
                              fontSize: 14,
                              color: palette.ink,
                            ),
                            decoration: InputDecoration(
                              hintText:
                                  'Tarihî durak, dönem veya kategori ara...',
                              hintStyle: TextStyle(
                                color: palette.mutedInk,
                                fontSize: 13.5,
                              ),
                              border: InputBorder.none,
                              enabledBorder: InputBorder.none,
                              focusedBorder: InputBorder.none,
                              filled: false,
                              isDense: true,
                              contentPadding: const EdgeInsets.symmetric(
                                vertical: 14,
                              ),
                            ),
                          ),
                        ),
                        if (widget.searchQuery.isNotEmpty)
                          IconButton(
                            onPressed: widget.onClearSearch,
                            tooltip: 'Temizle',
                            icon: Icon(
                              Icons.close_rounded,
                              size: 18,
                              color: palette.mutedInk,
                            ),
                          ),
                        Padding(
                          padding: const EdgeInsets.all(5),
                          child: Material(
                            color: AppColors.primaryBlue,
                            borderRadius: BorderRadius.circular(999),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(999),
                              onTap: () => widget.searchFocusNode.requestFocus(),
                              child: const SizedBox(
                                width: 44,
                                height: 42,
                                child: Icon(
                                  Icons.search_rounded,
                                  size: 19,
                                  color: AppColors.white,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _LocationsSectionHeader extends StatelessWidget {
  const _LocationsSectionHeader({
    required this.isWide,
    required this.totalCount,
    required this.filteredCount,
    required this.hasFilter,
    required this.onClearFilters,
    required this.onOpenMap,
  });

  final bool isWide;
  final int totalCount;
  final int filteredCount;
  final bool hasFilter;
  final VoidCallback onClearFilters;
  final VoidCallback onOpenMap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 12,
      runSpacing: 10,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 4,
              height: 24,
              decoration: BoxDecoration(
                color: palette.primary,
                borderRadius: BorderRadius.circular(999),
              ),
            ),
            const SizedBox(width: 10),
            Text(
              'Konumlar',
              style: TextStyle(
                fontSize: isWide ? 22 : 18.5,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.3,
                color: palette.heading,
              ),
            ),
            if (totalCount > 0) ...[
              const SizedBox(width: 10),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: palette.isDark
                      ? palette.elevatedSurface
                      : AppColors.softSky,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: palette.border),
                ),
                child: Text(
                  hasFilter ? '$filteredCount / $totalCount' : '$totalCount',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: palette.accentText,
                  ),
                ),
              ),
            ],
          ],
        ),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (hasFilter) ...[
              TextButton.icon(
                onPressed: onClearFilters,
                icon: const Icon(Icons.filter_alt_off_rounded, size: 16),
                label: const Text('Filtreyi Temizle'),
              ),
              const SizedBox(width: 6),
            ],
            TextButton.icon(
              onPressed: onOpenMap,
              icon: const Icon(Icons.map_outlined, size: 17),
              label: const Text('Tümünü Haritada Gör'),
            ),
          ],
        ),
      ],
    );
  }
}

class _CategoryFilterRow extends StatelessWidget {
  const _CategoryFilterRow({
    required this.categories,
    required this.selectedCategory,
    required this.onSelect,
  });

  final List<PlaceCategory> categories;
  final PlaceCategory? selectedCategory;
  final ValueChanged<PlaceCategory?> onSelect;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    Widget buildChip({
      required String label,
      required bool selected,
      required VoidCallback onTap,
      Color? dotColor,
    }) {
      return Material(
        color: selected
            ? (palette.isDark ? palette.primary : AppColors.navy)
            : (palette.isDark ? palette.cardSurface : palette.pageBg),
        borderRadius: BorderRadius.circular(999),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(999),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(999),
              border: Border.all(
                color: selected
                    ? (palette.isDark ? palette.skyAccent : AppColors.navy)
                    : palette.border,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (dotColor != null) ...[
                  Container(
                    width: 7,
                    height: 7,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: selected
                          ? AppColors.white
                          : palette.readableAccent(dotColor),
                    ),
                  ),
                  const SizedBox(width: 7),
                ],
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: selected ? AppColors.white : palette.ink,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          buildChip(
            label: 'Tümü',
            selected: selectedCategory == null,
            onTap: () => onSelect(null),
          ),
          for (final category in categories) ...[
            const SizedBox(width: 8),
            buildChip(
              label: category.label,
              dotColor: category.color,
              selected: selectedCategory == category,
              onTap: () =>
                  onSelect(selectedCategory == category ? null : category),
            ),
          ],
        ],
      ),
    );
  }
}

class _OrderedPlacesGrid extends StatelessWidget {
  const _OrderedPlacesGrid({
    required this.places,
    required this.allowNetworkPhotos,
    required this.onSelectPlace,
  });

  final List<HistoricalPlace> places;
  final bool allowNetworkPhotos;
  final ValueChanged<HistoricalPlace> onSelectPlace;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final crossAxisCount = width >= 1860
            ? 6
            : width >= 1500
                ? 5
                : width >= 1120
                    ? 4
                    : width >= 820
                        ? 3
                        : width >= 540
                            ? 2
                            : 1;
        const spacing = 18.0;
        final cardWidth =
            (width - spacing * (crossAxisCount - 1)) / crossAxisCount;
        final imageHeight = cardWidth * 0.64;
        final cardHeight = imageHeight + 46;

        return GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: places.length,
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: crossAxisCount,
            crossAxisSpacing: spacing,
            mainAxisSpacing: spacing,
            mainAxisExtent: cardHeight,
          ),
          itemBuilder: (context, index) {
            final place = places[index];
            return _DesktopPlaceCard(
              place: place,
              allowNetworkPhotos: allowNetworkPhotos,
              onTap: () => onSelectPlace(place),
            );
          },
        );
      },
    );
  }
}

class _DesktopPlaceCard extends StatefulWidget {
  const _DesktopPlaceCard({
    required this.place,
    required this.allowNetworkPhotos,
    required this.onTap,
  });

  final HistoricalPlace place;
  final bool allowNetworkPhotos;
  final VoidCallback onTap;

  @override
  State<_DesktopPlaceCard> createState() => _DesktopPlaceCardState();
}

class _DesktopPlaceCardState extends State<_DesktopPlaceCard> {
  bool _hovered = false;

  PlacePhoto? _pickCoverPhoto() {
    for (final photo in widget.place.photos) {
      if (photo.assetPath.isEmpty) continue;
      if (!widget.allowNetworkPhotos && photo.isNetworkImage) continue;
      return photo;
    }
    return null;
  }

  Widget _buildCoverFallback() {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            AppColors.deepSea,
            widget.place.category.color.withValues(alpha: 0.85),
          ],
        ),
      ),
      child: Center(
        child: PlaceSymbol(
          type: widget.place.symbolType,
          size: 44,
          color: AppColors.softSky.withValues(alpha: 0.85),
        ),
      ),
    );
  }

  Widget _buildCoverImage() {
    final photo = _pickCoverPhoto();
    if (photo == null) return _buildCoverFallback();

    if (photo.isDataUri) {
      final bytes = photo.decodeDataUri();
      if (bytes != null) {
        return Image.memory(
          bytes,
          fit: BoxFit.cover,
          width: double.infinity,
          height: double.infinity,
          errorBuilder: (_, _, _) => _buildCoverFallback(),
        );
      }
    }

    if (photo.isNetworkImage && widget.allowNetworkPhotos) {
      return Image.network(
        photo.resolvedUrl,
        fit: BoxFit.cover,
        width: double.infinity,
        height: double.infinity,
        errorBuilder: (_, _, _) => _buildCoverFallback(),
      );
    }

    return Image.asset(
      photo.assetPath,
      fit: BoxFit.cover,
      width: double.infinity,
      height: double.infinity,
      errorBuilder: (_, _, _) => _buildCoverFallback(),
    );
  }

  @override
  Widget build(BuildContext context) {
    const palette = AppPalette.dark;
    final place = widget.place;

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOutCubic,
        transform: Matrix4.translationValues(0, _hovered ? -3 : 0, 0),
        decoration: BoxDecoration(
          color: palette.cardSurface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: _hovered
                ? (palette.isDark ? palette.skyAccent : palette.primary)
                : palette.border,
            width: 1,
          ),
          boxShadow: [
            BoxShadow(
              color: palette.shadowColor.withValues(
                alpha: _hovered
                    ? (palette.isDark ? 0.42 : 0.14)
                    : (palette.isDark ? 0.24 : 0.06),
              ),
              blurRadius: _hovered ? 18 : 8,
              offset: Offset(0, _hovered ? 6 : 2),
            ),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            key: ValueKey('desktop_place_card_${place.id}'),
            onTap: widget.onTap,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: ClipRect(
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        AnimatedScale(
                          scale: _hovered ? 1.04 : 1.0,
                          duration: const Duration(milliseconds: 260),
                          curve: Curves.easeOutCubic,
                          child: _buildCoverImage(),
                        ),
                        IgnorePointer(
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                stops: const [0.0, 0.5, 1.0],
                                colors: [
                                  AppColors.deepSea.withValues(alpha: 0.22),
                                  Colors.transparent,
                                  AppColors.deepSea.withValues(alpha: 0.90),
                                ],
                              ),
                            ),
                          ),
                        ),
                        Positioned(
                          top: 10,
                          left: 10,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.deepSea.withValues(alpha: 0.80),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              'Durak ${place.stopNumber}',
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: AppColors.skyBlue,
                              ),
                            ),
                          ),
                        ),
                        Positioned(
                          left: 12,
                          right: 12,
                          bottom: 10,
                          child: Text(
                            place.name,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              height: 1.2,
                              color: AppColors.white,
                              shadows: [
                                Shadow(
                                  color: Colors.black54,
                                  blurRadius: 6,
                                  offset: Offset(0, 1),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                SizedBox(
                  height: 46,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            place.category.label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: palette.mutedInk,
                            ),
                          ),
                        ),
                        if (place.yearLabel.isNotEmpty) ...[
                          const SizedBox(width: 8),
                          Text(
                            place.yearLabel,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: palette.accentText,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _LocationsLoadingGrid extends StatelessWidget {
  const _LocationsLoadingGrid({required this.isWide});

  final bool isWide;

  @override
  Widget build(BuildContext context) {
    const palette = AppPalette.dark;
    final count = isWide ? 4 : 2;
    return Row(
      children: [
        for (var i = 0; i < count; i++) ...[
          if (i > 0) const SizedBox(width: 18),
          Expanded(
            child: Container(
              height: 260,
              decoration: BoxDecoration(
                color: palette.cardSurface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: palette.border),
              ),
              child: Center(
                child: CircularProgressIndicator(
                  strokeWidth: 2.4,
                  color: palette.primary,
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _LocationsErrorBox extends StatelessWidget {
  const _LocationsErrorBox({
    required this.message,
    required this.onRetry,
  });

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
      decoration: BoxDecoration(
        color: palette.cardSurface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: palette.border),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.cloud_off_rounded,
            size: 36,
            color: palette.errorColor,
          ),
          const SizedBox(height: 10),
          Text(
            message,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 14, color: palette.mutedInk),
          ),
          const SizedBox(height: 14),
          FilledButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh_rounded, size: 18),
            label: const Text('Tekrar Dene'),
          ),
        ],
      ),
    );
  }
}

class _EmptyFilterState extends StatelessWidget {
  const _EmptyFilterState({
    required this.hasFilter,
    required this.onClearFilters,
  });

  final bool hasFilter;
  final VoidCallback onClearFilters;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 36),
      decoration: BoxDecoration(
        color: palette.cardSurface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: palette.border),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.search_off_rounded,
            size: 36,
            color: palette.mutedInk,
          ),
          const SizedBox(height: 10),
          Text(
            hasFilter
                ? 'Aramanıza veya seçtiğiniz kategoriye uygun durak bulunamadı.'
                : 'Henüz listelenecek tarihî durak bulunmuyor.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 14, color: palette.mutedInk),
          ),
          if (hasFilter) ...[
            const SizedBox(height: 14),
            OutlinedButton.icon(
              onPressed: onClearFilters,
              icon: const Icon(Icons.filter_alt_off_rounded, size: 16),
              label: const Text('Filtreyi Temizle'),
            ),
          ],
        ],
      ),
    );
  }
}
