import 'package:flutter/material.dart';

import '../config/api_config.dart';
import '../models/historical_place.dart';
import '../theme/app_theme.dart';
import 'place_symbol.dart';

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
        color: AppColors.white.withValues(alpha: 0.94),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppColors.border, width: 1.1),
        boxShadow: [
          BoxShadow(
            color: AppColors.deepBlue.withValues(alpha: 0.06),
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
                        color: AppColors.border,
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
                      const VerticalDivider(
                        width: 1,
                        thickness: 1,
                        color: AppColors.border,
                      ),
                      Expanded(child: _StatColumn(item: items[1], isWide: false)),
                    ],
                  ),
                ),
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 14),
                  child: Divider(height: 1, thickness: 1, color: AppColors.border),
                ),
                IntrinsicHeight(
                  child: Row(
                    children: [
                      Expanded(child: _StatColumn(item: items[2], isWide: false)),
                      const VerticalDivider(
                        width: 1,
                        thickness: 1,
                        color: AppColors.border,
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
              color: AppColors.navy,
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
              color: AppColors.mutedInk,
            ),
          ),
        ],
      ),
    );
  }
}

/// Ana sayfada Çanakkale'nin tarihî yerlerini kartlar halinde sergileyen vitrin bölümü.
class HomePlacesShowcase extends StatelessWidget {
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
  Widget build(BuildContext context) {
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
                const Text(
                  'TARİHÎ MİRAS VİTRİNİ',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.6,
                    color: AppColors.primaryBlue,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Çanakkale\'nin Tarihî Yerleri',
                  style: TextStyle(
                    fontFamily: 'PlayfairDisplay',
                    fontSize: isWide ? 30 : 24,
                    fontWeight: FontWeight.w600,
                    color: AppColors.navy,
                    height: 1.15,
                  ),
                ),
              ],
            ),
            OutlinedButton.icon(
              onPressed: onOpenAllOnMap,
              style: OutlinedButton.styleFrom(
                backgroundColor: AppColors.white,
                foregroundColor: AppColors.deepBlue,
                side: const BorderSide(color: AppColors.border, width: 1.3),
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 10,
                ),
                textStyle: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
              icon: const Icon(Icons.map_outlined, size: 17),
              label: const Text('Tümünü Haritada Gör'),
            ),
          ],
        ),
        const SizedBox(height: 16),

        if (isLoading && places.isEmpty)
          Container(
            padding: const EdgeInsets.symmetric(vertical: 36),
            decoration: BoxDecoration(
              color: AppColors.white,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: AppColors.border),
            ),
            child: const Column(
              children: [
                CircularProgressIndicator(
                  strokeWidth: 2.6,
                  color: AppColors.primaryBlue,
                ),
                SizedBox(height: 12),
                Text(
                  'Tarihî yerler yükleniyor...',
                  style: TextStyle(
                    fontSize: 13.5,
                    color: AppColors.mutedInk,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          )
        else if (places.isEmpty && errorMessage != null)
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: AppColors.white,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: AppColors.border),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.cloud_off_rounded,
                  color: AppColors.errorRed,
                  size: 26,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    errorMessage!,
                    style: const TextStyle(
                      fontSize: 13,
                      color: AppColors.mutedInk,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                OutlinedButton.icon(
                  onPressed: onRetry,
                  icon: const Icon(Icons.refresh_rounded, size: 16),
                  label: const Text('Yenile'),
                ),
              ],
            ),
          )
        else
          LayoutBuilder(
            builder: (context, constraints) {
              final maxW = constraints.maxWidth;
              final columns = maxW >= 820
                  ? 3
                  : maxW >= 540
                      ? 2
                      : 1;
              const spacing = 16.0;
              final cardWidth = (maxW - (spacing * (columns - 1))) / columns;

              return Wrap(
                spacing: spacing,
                runSpacing: spacing,
                children: places
                    .map(
                      (place) => SizedBox(
                        width: cardWidth,
                        child: _ShowcasePlaceCard(
                          place: place,
                          onTap: () => onSelectPlace(place),
                        ),
                      ),
                    )
                    .toList(),
              );
            },
          ),
      ],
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
    final place = widget.place;
    final accent = place.category.color;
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
            color: AppColors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: _isHovered
                  ? AppColors.primaryBlue.withValues(alpha: 0.75)
                  : AppColors.border,
              width: _isHovered ? 1.5 : 1.1,
            ),
            boxShadow: [
              BoxShadow(
                color: AppColors.deepBlue.withValues(
                  alpha: _isHovered ? 0.14 : 0.06,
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
                                color: Colors.white.withValues(alpha: 0.92),
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                place.yearLabel,
                                style: const TextStyle(
                                  color: AppColors.navy,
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
                                color: accent,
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
                                  color: accent,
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
                          style: const TextStyle(
                            fontSize: 16.5,
                            fontWeight: FontWeight.w800,
                            color: AppColors.navy,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          place.summary,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12.8,
                            height: 1.48,
                            color: AppColors.mutedInk,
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
                                    ? AppColors.primaryBlue
                                    : AppColors.deepBlue,
                              ),
                            ),
                            const SizedBox(width: 4),
                            Icon(
                              Icons.arrow_forward_rounded,
                              size: 15,
                              color: _isHovered
                                  ? AppColors.primaryBlue
                                  : AppColors.deepBlue,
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
