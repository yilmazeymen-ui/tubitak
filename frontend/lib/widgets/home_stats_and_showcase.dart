import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../config/api_config.dart';
import '../models/historical_place.dart';
import '../theme/app_theme.dart';
import 'place_symbol.dart';
import 'vector_icons.dart';

/// Ana ekranın altında yer alan, editöryal serif (Playfair Display) rakamlı
/// 4 sütunlu istatistik şeridi.
class HomeStatsStrip extends StatelessWidget {
  const HomeStatsStrip({
    super.key,
    required this.places,
    required this.isLoading,
  });

  final List<HistoricalPlace> places;
  final bool isLoading;

  int get _restoredCount {
    return places.where((place) {
      final text =
          '${place.summary} ${place.history} ${place.culturalNote}'.toLowerCase();
      return text.contains('restore') ||
          text.contains('restorasyon') ||
          text.contains('onarım') ||
          text.contains('onaril');
    }).length;
  }

  int get _distinctRegionsCount {
    if (places.isEmpty) return 0;
    final regions = <String>{};
    for (final place in places) {
      final addr = place.address.trim();
      if (addr.isNotEmpty) {
        final primaryPart = addr.split(',').first.trim().toLowerCase();
        if (primaryPart.isNotEmpty) {
          regions.add(primaryPart);
          continue;
        }
      }
      regions.add(
        '${place.coordinates.latitude.toStringAsFixed(3)},'
        '${place.coordinates.longitude.toStringAsFixed(3)}',
      );
    }
    return regions.length;
  }

  int get _totalPhotosCount {
    var total = 0;
    for (final place in places) {
      total += place.photos.length;
    }
    return total;
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final isWide = MediaQuery.sizeOf(context).width >= 760;

    final items = [
      _StatItemData(
        value: isLoading && places.isEmpty ? '—' : '${places.length}',
        label: 'Tarihî yapı',
      ),
      _StatItemData(
        value: isLoading && places.isEmpty ? '—' : '$_restoredCount',
        label: 'Restore edilmiş yapı',
      ),
      _StatItemData(
        value: isLoading && places.isEmpty ? '—' : '$_distinctRegionsCount',
        label: 'Farklı konum bölgesi',
      ),
      _StatItemData(
        value: isLoading && places.isEmpty
            ? '—'
            : (_totalPhotosCount > 0 ? '$_totalPhotosCount' : 'GPS'),
        label: _totalPhotosCount > 0
            ? 'Tarihî görsel & konum'
            : 'Kuş bakışı harita',
      ),
    ];

    return Container(
      decoration: BoxDecoration(
        color: palette.cardSurface.withValues(alpha: 0.94),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: palette.border, width: 1.1),
        boxShadow: [
          BoxShadow(
            color: palette.shadowColor.withValues(
              alpha: palette.isDark ? 0.30 : 0.06,
            ),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      padding: EdgeInsets.symmetric(
        horizontal: isWide ? 8 : 12,
        vertical: isWide ? 24 : 18,
      ),
      child: isWide
          ? IntrinsicHeight(
              child: Row(
                children: [
                  for (var i = 0; i < items.length; i++) ...[
                    Expanded(
                      child: _StatColumn(item: items[i], isWide: true),
                    ),
                    if (i < items.length - 1)
                      VerticalDivider(
                        width: 1,
                        thickness: 1,
                        indent: 6,
                        endIndent: 6,
                        color: palette.border,
                      ),
                  ],
                ],
              ),
            )
          : Column(
              children: [
                IntrinsicHeight(
                  child: Row(
                    children: [
                      Expanded(child: _StatColumn(item: items[0], isWide: false)),
                      VerticalDivider(
                        width: 1,
                        thickness: 1,
                        color: palette.border,
                      ),
                      Expanded(child: _StatColumn(item: items[1], isWide: false)),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  child: Divider(height: 1, thickness: 1, color: palette.border),
                ),
                IntrinsicHeight(
                  child: Row(
                    children: [
                      Expanded(child: _StatColumn(item: items[2], isWide: false)),
                      VerticalDivider(
                        width: 1,
                        thickness: 1,
                        color: palette.border,
                      ),
                      Expanded(child: _StatColumn(item: items[3], isWide: false)),
                    ],
                  ),
                ),
              ],
            ),
    );
  }
}

class _StatItemData {
  const _StatItemData({
    required this.value,
    required this.label,
  });

  final String value;
  final String label;
}

class _StatColumn extends StatelessWidget {
  const _StatColumn({
    required this.item,
    required this.isWide,
  });

  final _StatItemData item;
  final bool isWide;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            item.value,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'PlayfairDisplay',
              fontSize: isWide ? 44 : 34,
              fontWeight: FontWeight.w500,
              color: palette.heading,
              height: 1.05,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            item.label,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: isWide ? 13 : 12,
              fontWeight: FontWeight.w600,
              color: palette.mutedInk,
            ),
          ),
        ],
      ),
    );
  }
}

/// Ana sayfada Çanakkale'nin tarihî yerlerini 3'erli sayfalarda, sağ/sol oklarla
/// gezilebilen kart vitrini halinde sergiler.
class HomePlacesShowcase extends StatefulWidget {
  const HomePlacesShowcase({
    super.key,
    required this.places,
    required this.isLoading,
    required this.errorMessage,
    required this.onRetry,
    required this.onSelectPlace,
    required this.onOpenAllOnMap,
  });

  final List<HistoricalPlace> places;
  final bool isLoading;
  final String? errorMessage;
  final VoidCallback onRetry;
  final ValueChanged<HistoricalPlace> onSelectPlace;
  final VoidCallback onOpenAllOnMap;

  @override
  State<HomePlacesShowcase> createState() => _HomePlacesShowcaseState();
}

class _HomePlacesShowcaseState extends State<HomePlacesShowcase> {
  int _currentPage = 0;
  int _slideDirection = 1;

  void _goToPage(int targetPage, int totalPages) {
    final maxPage = math.max(0, totalPages - 1);
    final clamped = targetPage.clamp(0, maxPage).toInt();
    if (clamped == _currentPage) return;
    setState(() {
      _slideDirection = clamped > _currentPage ? 1 : -1;
      _currentPage = clamped;
    });
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final places = widget.places;
    final width = MediaQuery.sizeOf(context).width;
    final isWide = width >= 760;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Bölüm başlığı
        Wrap(
          spacing: 12,
          runSpacing: 10,
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.end,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'TARİHÎ MİRAS VİTRİNİ',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.6,
                    color: palette.primary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Çanakkale\'nin Tarihî Yerleri',
                  style: TextStyle(
                    fontFamily: 'PlayfairDisplay',
                    fontSize: isWide ? 30 : 24,
                    fontWeight: FontWeight.w600,
                    color: palette.heading,
                    height: 1.15,
                  ),
                ),
              ],
            ),
            OutlinedButton.icon(
              onPressed: widget.onOpenAllOnMap,
              style: OutlinedButton.styleFrom(
                backgroundColor: palette.cardSurface,
                foregroundColor: palette.accentText,
                side: BorderSide(color: palette.border, width: 1.3),
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 10,
                ),
                textStyle: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
              icon: AppVectorIcon(
                type: AppVectorIconType.foldedMap,
                size: 17,
                color: palette.accentText,
              ),
              label: const Text('Tümünü Haritada Gör'),
            ),
          ],
        ),
        const SizedBox(height: 16),

        if (widget.isLoading && places.isEmpty)
          Container(
            padding: const EdgeInsets.symmetric(vertical: 36),
            decoration: BoxDecoration(
              color: palette.cardSurface,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: palette.border),
            ),
            child: Column(
              children: [
                CircularProgressIndicator(
                  strokeWidth: 2.6,
                  color: palette.primary,
                ),
                const SizedBox(height: 12),
                Text(
                  'Tarihî yerler yükleniyor...',
                  style: TextStyle(
                    fontSize: 13.5,
                    color: palette.mutedInk,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          )
        else if (places.isEmpty && widget.errorMessage != null)
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: palette.cardSurface,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: palette.border),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.cloud_off_rounded,
                  color: palette.errorColor,
                  size: 26,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    widget.errorMessage!,
                    style: TextStyle(
                      fontSize: 13,
                      color: palette.mutedInk,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                OutlinedButton.icon(
                  onPressed: widget.onRetry,
                  icon: const Icon(Icons.refresh_rounded, size: 16),
                  label: const Text('Yenile'),
                ),
              ],
            ),
          )
        else if (places.isNotEmpty)
          LayoutBuilder(
            builder: (context, constraints) {
              final maxW = constraints.maxWidth;
              final itemsPerPage = maxW >= 820
                  ? 3
                  : maxW >= 540
                      ? 2
                      : 1;
              final totalPages =
                  (places.length / itemsPerPage).ceil().clamp(1, 9999);
              final safePage = _currentPage.clamp(0, totalPages - 1);
              final startIndex = safePage * itemsPerPage;
              final endIndex = math.min(startIndex + itemsPerPage, places.length);
              final pagePlaces = places.sublist(startIndex, endIndex);
              final canGoPrev = safePage > 0;
              final canGoNext = safePage < totalPages - 1;
              final arrowGap = maxW >= 600 ? 12.0 : 8.0;
              final rangeLabel = startIndex + 1 == endIndex
                  ? '$endIndex / ${places.length}'
                  : '${startIndex + 1}–$endIndex / ${places.length}';

              return Column(
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      _ShowcaseNavArrowButton(
                        icon: Icons.chevron_left_rounded,
                        tooltip: 'Önceki $itemsPerPage durak',
                        enabled: canGoPrev,
                        compact: maxW < 600,
                        onTap: () => _goToPage(safePage - 1, totalPages),
                      ),
                      SizedBox(width: arrowGap),
                      Expanded(
                        child: ClipRect(
                          child: AnimatedSwitcher(
                            duration: const Duration(milliseconds: 260),
                            switchInCurve: Curves.easeOutCubic,
                            switchOutCurve: Curves.easeInCubic,
                            transitionBuilder: (child, animation) {
                              final isIncoming = child.key ==
                                  ValueKey('page_${safePage}_$itemsPerPage');
                              final beginDx = isIncoming
                                  ? 0.08 * _slideDirection
                                  : -0.08 * _slideDirection;
                              return FadeTransition(
                                opacity: animation,
                                child: SlideTransition(
                                  position: Tween<Offset>(
                                    begin: Offset(beginDx, 0),
                                    end: Offset.zero,
                                  ).animate(animation),
                                  child: child,
                                ),
                              );
                            },
                            child: Padding(
                              key: ValueKey('page_${safePage}_$itemsPerPage'),
                              padding: const EdgeInsets.symmetric(vertical: 8),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  for (var i = 0; i < itemsPerPage; i++) ...[
                                    Expanded(
                                      child: i < pagePlaces.length
                                          ? _ShowcasePlaceCard(
                                              place: pagePlaces[i],
                                              onTap: () => widget
                                                  .onSelectPlace(pagePlaces[i]),
                                            )
                                          : const SizedBox.shrink(),
                                    ),
                                    if (i < itemsPerPage - 1)
                                      const SizedBox(width: 16),
                                  ],
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                      SizedBox(width: arrowGap),
                      _ShowcaseNavArrowButton(
                        icon: Icons.chevron_right_rounded,
                        tooltip: 'Sonraki $itemsPerPage durak',
                        enabled: canGoNext,
                        compact: maxW < 600,
                        onTap: () => _goToPage(safePage + 1, totalPages),
                      ),
                    ],
                  ),
                  if (totalPages > 1) ...[
                    const SizedBox(height: 16),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          alignment: WrapAlignment.center,
                          children: List.generate(
                            totalPages,
                            (index) {
                              final active = index == safePage;
                              return MouseRegion(
                                cursor: SystemMouseCursors.click,
                                child: GestureDetector(
                                  onTap: () => _goToPage(index, totalPages),
                                  child: AnimatedContainer(
                                    duration: const Duration(milliseconds: 200),
                                    width: active ? 22 : 7,
                                    height: 7,
                                    decoration: BoxDecoration(
                                      color: active
                                          ? palette.primary
                                          : palette.border,
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                        const SizedBox(width: 12),
                        Text(
                          rangeLabel,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: palette.mutedInk,
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              );
            },
          ),
      ],
    );
  }
}

class _ShowcaseNavArrowButton extends StatefulWidget {
  const _ShowcaseNavArrowButton({
    required this.icon,
    required this.tooltip,
    required this.enabled,
    required this.compact,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final bool enabled;
  final bool compact;
  final VoidCallback onTap;

  @override
  State<_ShowcaseNavArrowButton> createState() =>
      _ShowcaseNavArrowButtonState();
}

class _ShowcaseNavArrowButtonState extends State<_ShowcaseNavArrowButton> {
  bool _isHovered = false;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final size = widget.compact ? 36.0 : 44.0;
    final activeHover = widget.enabled && _isHovered;

    return Tooltip(
      message: widget.tooltip,
      child: MouseRegion(
        cursor: widget.enabled
            ? SystemMouseCursors.click
            : SystemMouseCursors.basic,
        onEnter: (_) => setState(() => _isHovered = true),
        onExit: (_) => setState(() => _isHovered = false),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          width: size,
          height: size,
          decoration: BoxDecoration(
            color: !widget.enabled
                ? palette.cardSurface.withValues(alpha: 0.65)
                : activeHover
                    ? palette.primary
                    : palette.cardSurface,
            shape: BoxShape.circle,
            border: Border.all(
              color: !widget.enabled
                  ? palette.border.withValues(alpha: 0.7)
                  : activeHover
                      ? palette.primary
                      : palette.border,
              width: 1.3,
            ),
            boxShadow: widget.enabled
                ? [
                    BoxShadow(
                      color: (activeHover
                              ? palette.primary
                              : palette.shadowColor)
                          .withValues(alpha: activeHover ? 0.28 : 0.12),
                      blurRadius: activeHover ? 14 : 10,
                      offset: const Offset(0, 4),
                    ),
                  ]
                : const [],
          ),
          child: Material(
            color: Colors.transparent,
            shape: const CircleBorder(),
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: widget.enabled ? widget.onTap : null,
              child: Center(
                child: Icon(
                  widget.icon,
                  size: widget.compact ? 22 : 26,
                  color: !widget.enabled
                      ? palette.mutedInk.withValues(alpha: 0.35)
                      : activeHover
                          ? Colors.white
                          : palette.heading,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ShowcasePlaceCard extends StatefulWidget {
  const _ShowcasePlaceCard({
    required this.place,
    required this.onTap,
  });

  final HistoricalPlace place;
  final VoidCallback onTap;

  @override
  State<_ShowcasePlaceCard> createState() => _ShowcasePlaceCardState();
}

class _ShowcasePlaceCardState extends State<_ShowcasePlaceCard> {
  bool _isHovered = false;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final place = widget.place;
    final accent = place.category.color;
    final readableAccent = palette.readableAccent(accent);
    final primaryPhoto = place.photos.isNotEmpty ? place.photos.first : null;

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      child: AnimatedSlide(
        offset: _isHovered ? const Offset(0, -0.02) : Offset.zero,
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOutCubic,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          decoration: BoxDecoration(
            color: palette.cardSurface,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: _isHovered
                  ? palette.primary.withValues(alpha: 0.75)
                  : palette.border,
              width: _isHovered ? 1.5 : 1.1,
            ),
            boxShadow: [
              BoxShadow(
                color: palette.shadowColor.withValues(
                  alpha: _isHovered
                      ? (palette.isDark ? 0.42 : 0.14)
                      : (palette.isDark ? 0.28 : 0.06),
                ),
                blurRadius: _isHovered ? 22 : 12,
                offset: Offset(0, _isHovered ? 8 : 4),
              ),
            ],
          ),
          clipBehavior: Clip.antiAlias,
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: widget.onTap,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Üst görsel alanı
                  SizedBox(
                    height: 148,
                    width: double.infinity,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        _ShowcasePhoto(
                          place: place,
                          photo: primaryPhoto,
                          accent: accent,
                        ),
                        // Üst rozetler (Durak no + Yıl)
                        Positioned(
                          top: 10,
                          left: 10,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.navy.withValues(alpha: 0.86),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              'Durak ${place.stopNumber}',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                        if (place.yearLabel.isNotEmpty)
                          Positioned(
                            top: 10,
                            right: 10,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 9,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: palette.cardSurface.withValues(alpha: 0.92),
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                place.yearLabel,
                                style: TextStyle(
                                  color: palette.heading,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),

                  // Kart gövdesi
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 8,
                              height: 8,
                              decoration: BoxDecoration(
                                color: readableAccent,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                place.category.label,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: readableAccent,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          place.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 16.5,
                            fontWeight: FontWeight.w800,
                            color: palette.heading,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          place.summary,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12.8,
                            height: 1.48,
                            color: palette.mutedInk,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Text(
                              'Haritada İncele',
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w800,
                                color: _isHovered
                                    ? palette.primary
                                    : palette.accentText,
                              ),
                            ),
                            const SizedBox(width: 4),
                            Icon(
                              Icons.arrow_forward_rounded,
                              size: 15,
                              color: _isHovered
                                  ? palette.primary
                                  : palette.accentText,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ShowcasePhoto extends StatelessWidget {
  const _ShowcasePhoto({
    required this.place,
    required this.photo,
    required this.accent,
  });

  final HistoricalPlace place;
  final PlacePhoto? photo;
  final Color accent;

  Widget _fallback() {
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
      alignment: Alignment.center,
      child: Container(
        width: 58,
        height: 58,
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.14),
          shape: BoxShape.circle,
          border: Border.all(
            color: Colors.white.withValues(alpha: 0.32),
            width: 1.4,
          ),
        ),
        alignment: Alignment.center,
        child: PlaceSymbol(
          type: place.symbolType,
          size: 30,
          color: Colors.white,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final current = photo;
    if (current == null || current.assetPath.isEmpty) {
      return _fallback();
    }

    if (current.isDataUri) {
      final bytes = current.decodeDataUri();
      if (bytes != null) {
        return Image.memory(
          bytes,
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => _fallback(),
        );
      }
    }

    if (current.isNetworkImage) {
      final resolvedUrl = ApiConfig.resolveMediaUrl(current.assetPath);
      return Image.network(
        resolvedUrl,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => _fallback(),
      );
    }

    return Image.asset(
      current.assetPath,
      fit: BoxFit.cover,
      errorBuilder: (_, _, _) => _fallback(),
    );
  }
}
