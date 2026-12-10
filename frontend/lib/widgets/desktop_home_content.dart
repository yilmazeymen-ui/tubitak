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
    this.scrollController,
    this.isLocationsExpanded = false,
    this.onLocationsExpandedChanged,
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
  final ScrollController? scrollController;
  final bool isLocationsExpanded;
  final ValueChanged<bool>? onLocationsExpandedChanged;

  @override
  State<DesktopHomeContent> createState() => _DesktopHomeContentState();
}

class _DesktopHomeContentState extends State<DesktopHomeContent>
    with SingleTickerProviderStateMixin {
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();
  final GlobalKey _locationsSectionKey = GlobalKey();
  late final AnimationController _scrollSyncController;

  String _searchQuery = '';
  PlaceCategory? _selectedCategory;
  bool _showAllLocations = false;
  double? _scrollOffsetBeforeExpand;
  double _scrollAnimStart = 0.0;
  double _scrollAnimTarget = 0.0;

  @override
  void initState() {
    super.initState();
    _showAllLocations = widget.isLocationsExpanded;
    _scrollSyncController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 560),
    )
      ..addListener(_handleScrollSyncTick)
      ..addStatusListener((status) {
        if (status == AnimationStatus.completed) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!mounted) return;
            final controller = widget.scrollController;
            if (controller == null || !controller.hasClients) return;
            final pos = controller.position;
            final target = _scrollAnimTarget.clamp(
              pos.minScrollExtent,
              pos.maxScrollExtent,
            );
            if ((pos.pixels - target).abs() > 0.5) {
              controller.jumpTo(target);
            }
          });
        }
      });
  }

  void _handleScrollSyncTick() {
    final controller = widget.scrollController;
    if (controller == null || !controller.hasClients) return;
    final pos = controller.position;
    final t = Curves.easeInOutCubic.transform(_scrollSyncController.value);
    final desired =
        _scrollAnimStart + (_scrollAnimTarget - _scrollAnimStart) * t;
    controller.jumpTo(desired.clamp(pos.minScrollExtent, pos.maxScrollExtent));
  }

  @override
  void didUpdateWidget(covariant DesktopHomeContent oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isLocationsExpanded != oldWidget.isLocationsExpanded &&
        widget.isLocationsExpanded != _showAllLocations) {
      _setShowAllLocations(
        widget.isLocationsExpanded,
        notifyParent: false,
      );
    }
  }

  @override
  void dispose() {
    _scrollSyncController.dispose();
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
    if (_showAllLocations) {
      _setShowAllLocations(false);
    }
  }

  void _setShowAllLocations(bool expanded, {bool notifyParent = true}) {
    if (_showAllLocations == expanded) return;
    final controller = widget.scrollController;
    if (expanded && controller != null && controller.hasClients) {
      _scrollOffsetBeforeExpand = controller.offset;
    }

    final targetOffset = expanded ? 0.0 : (_scrollOffsetBeforeExpand ?? 0.0);

    setState(() {
      _showAllLocations = expanded;
    });
    if (notifyParent) {
      widget.onLocationsExpandedChanged?.call(expanded);
    }

    if (controller != null && controller.hasClients) {
      _scrollAnimStart = controller.offset;
      _scrollAnimTarget = targetOffset;
      if ((_scrollAnimStart - _scrollAnimTarget).abs() > 0.5) {
        _scrollSyncController.forward(from: 0.0);
      }
    } else if (!expanded) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final ctx = _locationsSectionKey.currentContext;
        if (ctx != null && ctx.mounted) {
          Scrollable.ensureVisible(
            ctx,
            duration: const Duration(milliseconds: 560),
            curve: Curves.easeInOutCubic,
            alignment: 0.04,
          );
        }
      });
    }
  }

  void _toggleShowAllLocations() {
    _setShowAllLocations(!_showAllLocations);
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
            isLocationsExpanded: _showAllLocations,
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
            key: _locationsSectionKey,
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
                ),

                if (categories.length > 1) ...[
                  const SizedBox(height: 14),
                  _CategoryFilterRow(
                    categories: categories,
                    selectedCategory: _selectedCategory,
                    isLocationsExpanded: _showAllLocations,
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
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _EmptyFilterState(
                        hasFilter: hasFilter,
                        onClearFilters: _clearFilters,
                      ),
                      if (_showAllLocations) ...[
                        const SizedBox(height: 22),
                        Center(
                          child: OutlinedButton.icon(
                            key: const ValueKey(
                              'desktop_locations_show_less_button',
                            ),
                            onPressed: _toggleShowAllLocations,
                            icon: const Icon(
                              Icons.expand_less_rounded,
                              size: 19,
                            ),
                            label: const Text('Daha Az Göster'),
                          ),
                        ),
                      ],
                    ],
                  )
                else
                  _OrderedPlacesGrid(
                    places: filteredPlaces,
                    allowNetworkPhotos: widget.allowNetworkPhotos,
                    showAll: _showAllLocations,
                    onToggleShowAll: _toggleShowAllLocations,
                    onSelectPlace: widget.onSelectPlace,
                  ),
              ],
            ),
          ),

          if (!_showAllLocations) Divider(height: 1, color: palette.border),
        ],
      ),
    );
  }
}

class _HeroWithFloatingSearch extends StatefulWidget {
  const _HeroWithFloatingSearch({
    required this.isWide,
    required this.isLocationsExpanded,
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
  final bool isLocationsExpanded;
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
    const searchHeight = 52.0;
    const searchOverlap = 26.0;
    const expandedSearchTopPadding = 24.0;

    return TweenAnimationBuilder<double>(
      tween: Tween<double>(end: widget.isLocationsExpanded ? 1.0 : 0.0),
      duration: const Duration(milliseconds: 560),
      curve: Curves.easeInOutCubic,
      builder: (context, t, _) {
        final visibleHeroHeight = heroHeight * (1.0 - t);
        final searchOffsetFromHero =
            -searchOverlap + (expandedSearchTopPadding + searchOverlap) * t;
        final searchBarTop = visibleHeroHeight + searchOffsetFromHero;
        final totalHeight = searchBarTop + searchHeight;

        return SizedBox(
          width: double.infinity,
          height: totalHeight,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              // Hero görsel alanı (genişletilmiş modda yukarı doğru yumuşakça kapanır)
              if (visibleHeroHeight > 0.5)
                Positioned(
                  key: const ValueKey('desktop_hero_section'),
                  top: 0,
                  left: 0,
                  right: 0,
                  height: visibleHeroHeight,
                  child: IgnorePointer(
                    ignoring: widget.isLocationsExpanded,
                    child: ClipRect(
                      child: OverflowBox(
                        alignment: Alignment.bottomCenter,
                        minHeight: heroHeight,
                        maxHeight: heroHeight,
                        child: Container(
                          width: double.infinity,
                          height: heroHeight,
                          decoration: const BoxDecoration(
                            color: AppColors.deepSea,
                          ),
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
                      ),
                    ),
                  ),
                ),

              // Normalde Hero alt sınırına oturan, "Daha Fazla" açıkken tamamen beyaz bölüme inen arama çubuğu
              Positioned(
                key: const ValueKey('desktop_floating_search_wrapper'),
                left: 16,
                right: 16,
                top: searchBarTop,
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
                          child: Stack(
                            alignment: Alignment.centerLeft,
                            children: [
                              if (widget.searchQuery.isEmpty)
                                IgnorePointer(
                                  child: Text(
                                    'Tarihî durak, dönem veya kategori ara...',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: palette.mutedInk,
                                      fontSize: 13.5,
                                    ),
                                  ),
                                ),
                              TextField(
                                key: const ValueKey(
                                  'desktop_home_search_field',
                                ),
                                controller: widget.searchController,
                                focusNode: widget.searchFocusNode,
                                onChanged: widget.onSearchChanged,
                                style: TextStyle(
                                  fontSize: 14,
                                  color: palette.ink,
                                ),
                                decoration: const InputDecoration(
                                  border: InputBorder.none,
                                  enabledBorder: InputBorder.none,
                                  focusedBorder: InputBorder.none,
                                  filled: false,
                                  isDense: true,
                                  contentPadding: EdgeInsets.symmetric(
                                    vertical: 14,
                                  ),
                                ),
                              ),
                            ],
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
      },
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
  });

  final bool isWide;
  final int totalCount;
  final int filteredCount;
  final bool hasFilter;
  final VoidCallback onClearFilters;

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
              'Duraklar',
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
        if (hasFilter)
          TextButton.icon(
            onPressed: onClearFilters,
            icon: const Icon(Icons.filter_alt_off_rounded, size: 16),
            label: const Text('Filtreyi Temizle'),
          ),
      ],
    );
  }
}

class _CategoryFilterRow extends StatefulWidget {
  const _CategoryFilterRow({
    required this.categories,
    required this.selectedCategory,
    required this.isLocationsExpanded,
    required this.onSelect,
  });

  final List<PlaceCategory> categories;
  final PlaceCategory? selectedCategory;
  final bool isLocationsExpanded;
  final ValueChanged<PlaceCategory?> onSelect;

  @override
  State<_CategoryFilterRow> createState() => _CategoryFilterRowState();
}

class _CategoryFilterRowState extends State<_CategoryFilterRow>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  bool _isOpen = false;
  bool _openedByLocationsExpand = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 560),
      reverseDuration: const Duration(milliseconds: 280),
    );
    if (widget.isLocationsExpanded) {
      _isOpen = true;
      _openedByLocationsExpand = true;
      _controller.value = 1.0;
    }
  }

  @override
  void didUpdateWidget(covariant _CategoryFilterRow oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!oldWidget.isLocationsExpanded && widget.isLocationsExpanded) {
      if (!_isOpen) {
        _openedByLocationsExpand = true;
        setState(() => _isOpen = true);
        _controller.forward();
      } else {
        _openedByLocationsExpand = false;
      }
    } else if (oldWidget.isLocationsExpanded && !widget.isLocationsExpanded) {
      final shouldAutoClose = _openedByLocationsExpand;
      _openedByLocationsExpand = false;
      if (shouldAutoClose && _isOpen) {
        setState(() => _isOpen = false);
        _controller.reverse();
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _toggle() {
    _openedByLocationsExpand = false;
    setState(() => _isOpen = !_isOpen);
    if (_isOpen) {
      _controller.forward();
    } else {
      _controller.reverse();
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final hasSelection = widget.selectedCategory != null;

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

    final toggleActive = _isOpen || hasSelection;
    final chipWidgets = <Widget>[
      buildChip(
        label: 'Tümü',
        selected: widget.selectedCategory == null,
        onTap: () => widget.onSelect(null),
      ),
      for (final category in widget.categories)
        buildChip(
          label: category.label,
          dotColor: category.color,
          selected: widget.selectedCategory == category,
          onTap: () => widget.onSelect(
            widget.selectedCategory == category ? null : category,
          ),
        ),
    ];

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        // "Kategoriler" aç/kapa butonu
        Material(
          color: toggleActive
              ? (palette.isDark ? palette.primary : AppColors.navy)
              : (palette.isDark ? palette.cardSurface : palette.pageBg),
          borderRadius: BorderRadius.circular(999),
          child: InkWell(
            key: const ValueKey('desktop_categories_toggle_button'),
            onTap: _toggle,
            borderRadius: BorderRadius.circular(999),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(999),
                border: Border.all(
                  color: toggleActive
                      ? (palette.isDark ? palette.skyAccent : AppColors.navy)
                      : palette.border,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.tune_rounded,
                    size: 15,
                    color: toggleActive ? AppColors.white : palette.accentText,
                  ),
                  const SizedBox(width: 7),
                  Text(
                    !_isOpen && hasSelection
                        ? 'Kategoriler · ${widget.selectedCategory!.label}'
                        : 'Kategoriler',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: toggleActive ? AppColors.white : palette.ink,
                    ),
                  ),
                  const SizedBox(width: 4),
                  AnimatedRotation(
                    turns: _isOpen ? 0.5 : 0.0,
                    duration: const Duration(milliseconds: 240),
                    curve: Curves.easeOutCubic,
                    child: Icon(
                      Icons.chevron_right_rounded,
                      size: 17,
                      color: toggleActive ? AppColors.white : palette.mutedInk,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),

        // Sırayla sağa doğru sekerek (bouncing) açılan kategori kartları
        Expanded(
          child: AnimatedBuilder(
            animation: _controller,
            builder: (context, _) {
              if (_controller.isDismissed) {
                return const SizedBox.shrink();
              }

              final count = chipWidgets.length;
              return ClipRect(
                child: Padding(
                  padding: const EdgeInsets.only(left: 10),
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    clipBehavior: Clip.none,
                    child: Row(
                      children: [
                        for (var i = 0; i < count; i++) ...[
                          if (i > 0) const SizedBox(width: 8),
                          Builder(
                            builder: (context) {
                              final step = count > 1 ? 0.45 / (count - 1) : 0.0;
                              final start = (i * step).clamp(0.0, 0.55);
                              final end = (start + 0.45).clamp(0.0, 1.0);
                              final t = Interval(
                                start,
                                end,
                                curve: Curves.easeOutBack,
                              ).transform(_controller.value);

                              if (t <= 0.001) {
                                return const SizedBox.shrink();
                              }

                              final dx = -28.0 * (1.0 - t);
                              final scale = 0.72 + (0.28 * t);

                              return Transform.translate(
                                offset: Offset(dx, 0),
                                child: Transform.scale(
                                  scale: scale.clamp(0.0, 1.12),
                                  alignment: Alignment.centerLeft,
                                  child: chipWidgets[i],
                                ),
                              );
                            },
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _OrderedPlacesGrid extends StatelessWidget {
  const _OrderedPlacesGrid({
    required this.places,
    required this.allowNetworkPhotos,
    required this.showAll,
    required this.onToggleShowAll,
    required this.onSelectPlace,
  });

  final List<HistoricalPlace> places;
  final bool allowNetworkPhotos;
  final bool showAll;
  final VoidCallback onToggleShowAll;
  final ValueChanged<HistoricalPlace> onSelectPlace;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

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
        final imageHeight = (cardWidth * 0.64).roundToDouble();
        final cardHeight = imageHeight + 54.0;

        final hasMoreThanOneRow = places.length > crossAxisCount;

        Widget buildGrid(List<HistoricalPlace> items) {
          return GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: items.length,
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: crossAxisCount,
              crossAxisSpacing: spacing,
              mainAxisSpacing: spacing,
              mainAxisExtent: cardHeight,
            ),
            itemBuilder: (context, index) {
              final place = items[index];
              return _DesktopPlaceCard(
                place: place,
                allowNetworkPhotos: allowNetworkPhotos,
                onTap: () => onSelectPlace(place),
              );
            },
          );
        }

        // İlk satır tam + 2. satırın soluklaşan önizleme şeridi ve "Daha Fazla" butonu
        final secondRowPreview = (cardHeight * 0.56).floorToDouble();
        final firstRow = places.take(crossAxisCount).toList(growable: false);
        final secondRowPlaces = places
            .skip(crossAxisCount)
            .take(crossAxisCount)
            .toList(growable: false);

        Widget buildShowMoreButton({Key? buttonKey}) {
          return FilledButton.icon(
            key: buttonKey,
            onPressed: onToggleShowAll,
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.primaryBlue,
              foregroundColor: AppColors.white,
              elevation: 4,
              shadowColor: palette.shadowColor.withValues(alpha: 0.35),
              padding: const EdgeInsets.symmetric(
                horizontal: 26,
                vertical: 14,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(999),
              ),
            ),
            icon: const Icon(
              Icons.expand_more_rounded,
              size: 20,
            ),
            label: const Text('Daha Fazla'),
          );
        }

        Widget buildShowLessButton({Key? buttonKey}) {
          return OutlinedButton.icon(
            key: buttonKey,
            onPressed: onToggleShowAll,
            icon: const Icon(Icons.expand_less_rounded, size: 19),
            label: const Text('Daha Az Göster'),
          );
        }

        if (!hasMoreThanOneRow) {
          return Column(
            key: const ValueKey('desktop_locations_expanded'),
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              buildGrid(places),
              if (showAll) ...[
                const SizedBox(height: 22),
                Center(
                  child: buildShowLessButton(
                    buttonKey: const ValueKey(
                      'desktop_locations_show_less_button',
                    ),
                  ),
                ),
              ],
            ],
          );
        }

        final totalRows = (places.length / crossAxisCount).ceil();
        final fullGridHeight =
            totalRows * cardHeight + (totalRows - 1) * spacing;
        final collapsedGridHeight = cardHeight + spacing + secondRowPreview;
        const showLessSectionHeight = 22.0 + 44.0;

        return TweenAnimationBuilder<double>(
          tween: Tween<double>(end: showAll ? 1.0 : 0.0),
          duration: const Duration(milliseconds: 560),
          curve: Curves.easeInOutCubic,
          builder: (context, t, _) {
            // Tam daraltılmış durum
            if (t <= 0.001) {
              return Column(
                key: const ValueKey('desktop_locations_collapsed'),
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  buildGrid(firstRow),
                  const SizedBox(height: spacing),
                  SizedBox(
                    height: secondRowPreview,
                    child: Stack(
                      children: [
                        Positioned.fill(
                          child: ShaderMask(
                            blendMode: BlendMode.dstIn,
                            shaderCallback: (bounds) => const LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              stops: [0.0, 0.22, 0.72, 1.0],
                              colors: [
                                Colors.white,
                                Colors.white,
                                Colors.transparent,
                                Colors.transparent,
                              ],
                            ).createShader(bounds),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                for (var i = 0; i < crossAxisCount; i++) ...[
                                  if (i > 0) const SizedBox(width: spacing),
                                  Expanded(
                                    child: i < secondRowPlaces.length
                                        ? Padding(
                                            padding: const EdgeInsets.only(
                                              right: 8,
                                            ),
                                            child: _DesktopPlacePreviewTile(
                                              place: secondRowPlaces[i],
                                              allowNetworkPhotos:
                                                  allowNetworkPhotos,
                                            ),
                                          )
                                        : const SizedBox.shrink(),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                        Positioned(
                          left: 0,
                          right: 0,
                          bottom: 12,
                          child: Center(
                            child: buildShowMoreButton(
                              buttonKey: const ValueKey(
                                'desktop_locations_show_more_button',
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              );
            }

            // Tam genişletilmiş durum
            if (t >= 0.999) {
              return Column(
                key: const ValueKey('desktop_locations_expanded'),
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  buildGrid(places),
                  const SizedBox(height: 22),
                  Center(
                    child: buildShowLessButton(
                      buttonKey: const ValueKey(
                        'desktop_locations_show_less_button',
                      ),
                    ),
                  ),
                ],
              );
            }

            // Ara geçiş: grid yumuşakça açılırken "Daha Fazla" butonu alt kenarla birlikte aşağı kayar
            final currentGridHeight =
                collapsedGridHeight + (fullGridHeight - collapsedGridHeight) * t;
            final currentTotalHeight =
                currentGridHeight + showLessSectionHeight * t;
            final fadeStrength = (1.0 - t * 1.8).clamp(0.0, 1.0);
            final moreOpacity = (1.0 - t * 1.45).clamp(0.0, 1.0);
            final lessOpacity = ((t - 0.35) / 0.65).clamp(0.0, 1.0);
            final buttonBottom = 12.0 * (1.0 - t);

            return SizedBox(
              height: currentTotalHeight,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    height: currentGridHeight,
                    child: ClipRect(
                      child: OverflowBox(
                        alignment: Alignment.topCenter,
                        minHeight: fullGridHeight,
                        maxHeight: fullGridHeight,
                        child: buildGrid(places),
                      ),
                    ),
                  ),
                  if (fadeStrength > 0.01)
                    Positioned(
                      left: 0,
                      right: 0,
                      top: (currentGridHeight - secondRowPreview).clamp(
                        0.0,
                        currentGridHeight,
                      ),
                      height: secondRowPreview,
                      child: IgnorePointer(
                        child: Opacity(
                          opacity: fadeStrength,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                stops: const [0.0, 0.55, 1.0],
                                colors: [
                                  palette.scaffoldBg.withValues(alpha: 0.0),
                                  palette.scaffoldBg.withValues(alpha: 0.86),
                                  palette.scaffoldBg,
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: buttonBottom,
                    child: IgnorePointer(
                      child: Center(
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            if (moreOpacity > 0.01)
                              Opacity(
                                opacity: moreOpacity,
                                child: buildShowMoreButton(),
                              ),
                            if (lessOpacity > 0.01)
                              Opacity(
                                opacity: lessOpacity,
                                child: buildShowLessButton(),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}

/// 3. satırın daraltılmış önizleme kartı (alt gölge/kenarlık ve OverflowBox olmadan
/// yalnızca üst yuvarlatılmış kapak görseli gösterir).
class _DesktopPlacePreviewTile extends StatelessWidget {
  const _DesktopPlacePreviewTile({
    required this.place,
    required this.allowNetworkPhotos,
  });

  final HistoricalPlace place;
  final bool allowNetworkPhotos;

  PlacePhoto? _pickCoverPhoto() {
    for (final photo in place.photos) {
      if (photo.assetPath.isEmpty) continue;
      if (!allowNetworkPhotos && photo.isNetworkImage) continue;
      return photo;
    }
    return null;
  }

  Widget _buildFallback() {
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            AppColors.deepSea,
            place.category.color.withValues(alpha: 0.85),
          ],
        ),
      ),
      child: Center(
        child: PlaceSymbol(
          type: place.symbolType,
          size: 40,
          color: AppColors.softSky.withValues(alpha: 0.75),
        ),
      ),
    );
  }

  Widget _buildImage() {
    final photo = _pickCoverPhoto();
    if (photo == null) return _buildFallback();

    if (photo.isDataUri) {
      final bytes = photo.decodeDataUri();
      if (bytes != null) {
        return Image.memory(
          bytes,
          fit: BoxFit.cover,
          alignment: Alignment.topCenter,
          width: double.infinity,
          height: double.infinity,
          errorBuilder: (_, _, _) => _buildFallback(),
        );
      }
    }

    if (photo.isNetworkImage && allowNetworkPhotos) {
      return Image.network(
        photo.resolvedUrl,
        fit: BoxFit.cover,
        alignment: Alignment.topCenter,
        width: double.infinity,
        height: double.infinity,
        errorBuilder: (_, _, _) => _buildFallback(),
      );
    }

    return Image.asset(
      photo.assetPath,
      fit: BoxFit.cover,
      alignment: Alignment.topCenter,
      width: double.infinity,
      height: double.infinity,
      errorBuilder: (_, _, _) => _buildFallback(),
    );
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: ClipRRect(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(14)),
        child: _buildImage(),
      ),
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
    const circleSize = 44.0;
    const protrude = 8.0;
    final borderColor = _hovered ? palette.skyAccent : palette.border;

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOutCubic,
        transform: Matrix4.translationValues(0, _hovered ? -3 : 0, 0),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            // Ana kart gövdesi
            Positioned.fill(
              right: protrude,
              bottom: protrude,
              child: Container(
                decoration: BoxDecoration(
                  color: palette.cardSurface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: borderColor, width: 1),
                  boxShadow: [
                    BoxShadow(
                      color: palette.shadowColor.withValues(
                        alpha: _hovered ? 0.42 : 0.24,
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
                                          AppColors.deepSea
                                              .withValues(alpha: 0.18),
                                          Colors.transparent,
                                          AppColors.deepSea
                                              .withValues(alpha: 0.90),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                                Positioned(
                                  left: 12,
                                  right: 12,
                                  bottom: 12,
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
                            padding: const EdgeInsets.fromLTRB(12, 0, 44, 0),
                            child: Align(
                              alignment: Alignment.centerLeft,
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
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),

            // Sağ alt köşeden taşan dairesel sıra numarası
            Positioned(
              right: 0,
              bottom: 0,
              child: GestureDetector(
                onTap: widget.onTap,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  width: circleSize,
                  height: circleSize,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: _hovered ? palette.primary : palette.cardSurface,
                    border: Border.all(
                      color: borderColor,
                      width: 1.2,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: palette.shadowColor.withValues(
                          alpha: _hovered ? 0.45 : 0.28,
                        ),
                        blurRadius: _hovered ? 12 : 6,
                        offset: const Offset(0, 3),
                      ),
                    ],
                  ),
                  child: Center(
                    child: Text(
                      '${place.stopNumber}',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: _hovered ? AppColors.white : AppColors.skyBlue,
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
