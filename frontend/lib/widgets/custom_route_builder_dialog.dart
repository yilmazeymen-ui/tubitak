import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';

import '../config/api_config.dart';
import '../models/historical_place.dart';
import '../theme/app_theme.dart';
import 'place_symbol.dart';

/// Kişisel yürüyüş rotası için mesafe, süre ve en kısa sıralama hesaplayıcısı.
class CustomRoutePlanner {
  const CustomRoutePlanner._();

  static const Distance _distance = Distance();

  /// Sıralı duraklar arasındaki toplam kuş uçuşu yürüyüş mesafesini (metre) döndürür.
  static double calculateTotalDistanceMeters(List<HistoricalPlace> stops) {
    if (stops.length < 2) return 0.0;
    var total = 0.0;
    for (var i = 0; i < stops.length - 1; i++) {
      total += _distance.as(
        LengthUnit.Meter,
        stops[i].coordinates,
        stops[i + 1].coordinates,
      );
    }
    return total;
  }

  /// İlk durağı başlangıç kabul ederek en yakın komşu (nearest-neighbor)
  /// yaklaşımıyla durakları en kısa yürüyüş sırasına dizer.
  static List<HistoricalPlace> optimizeOrderNearestNeighbor(
    List<HistoricalPlace> stops,
  ) {
    if (stops.length <= 2) return List<HistoricalPlace>.from(stops);

    final remaining = stops.sublist(1);
    final ordered = <HistoricalPlace>[stops.first];

    while (remaining.isNotEmpty) {
      final current = ordered.last;
      var bestIdx = 0;
      var bestDist = double.infinity;

      for (var i = 0; i < remaining.length; i++) {
        final d = _distance.as(
          LengthUnit.Meter,
          current.coordinates,
          remaining[i].coordinates,
        );
        if (d < bestDist) {
          bestDist = d;
          bestIdx = i;
        }
      }

      ordered.add(remaining.removeAt(bestIdx));
    }

    return ordered;
  }

  static String formatDistance(double meters) {
    if (meters < 1000) {
      return '${meters.round()} m';
    }
    final km = meters / 1000.0;
    return '${km.toStringAsFixed(km >= 10 ? 0 : 1).replaceAll('.', ',')} km';
  }

  /// Ortalama yürüyüş hızı (4,5 km/sa ≈ 75 m/dk) üzerinden tahmini süre.
  static int estimateWalkingMinutes(double meters) {
    if (meters <= 0) return 0;
    return (meters / 75.0).ceil().clamp(1, 360);
  }
}

/// Kullanıcının kendi görmek istediği tarihî durakları seçip sırasını düzenleyerek
/// kişisel Çanakkale rotasını oluşturduğu pencere.
class CustomRouteBuilderDialog extends StatefulWidget {
  const CustomRouteBuilderDialog({
    super.key,
    required this.places,
    this.initialSelectedIds = const [],
    this.allowNetworkPhotos = true,
  });

  final List<HistoricalPlace> places;
  final List<String> initialSelectedIds;
  final bool allowNetworkPhotos;

  @override
  State<CustomRouteBuilderDialog> createState() =>
      _CustomRouteBuilderDialogState();
}

class _CustomRouteBuilderDialogState extends State<CustomRouteBuilderDialog> {
  final TextEditingController _searchController = TextEditingController();
  final List<HistoricalPlace> _selectedStops = [];

  PlaceCategory? _selectedCategory;
  String _searchQuery = '';
  HistoricalPlace? _previewPlace;
  int _previewPhotoIndex = 0;

  @override
  void initState() {
    super.initState();
    if (widget.initialSelectedIds.isNotEmpty) {
      final byId = {for (final p in widget.places) p.id: p};
      for (final id in widget.initialSelectedIds) {
        final found = byId[id];
        if (found != null && !_selectedStops.any((p) => p.id == found.id)) {
          _selectedStops.add(found);
        }
      }
    }
    if (_selectedStops.isNotEmpty) {
      _previewPlace = _selectedStops.last;
    } else if (widget.places.isNotEmpty) {
      _previewPlace = widget.places.first;
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  bool _isSelected(HistoricalPlace place) =>
      _selectedStops.any((p) => p.id == place.id);

  void _setPreviewPlace(HistoricalPlace place) {
    if (_previewPlace?.id == place.id) return;
    setState(() {
      _previewPlace = place;
      _previewPhotoIndex = 0;
    });
  }

  List<PlacePhoto> _displayablePhotos(HistoricalPlace place) {
    return place.photos
        .where(
          (photo) =>
              photo.assetPath.isNotEmpty &&
              (widget.allowNetworkPhotos || !photo.isNetworkImage),
        )
        .toList(growable: false);
  }

  void _stepPreviewPhoto(int delta) {
    final place = _previewPlace;
    if (place == null) return;
    final photos = _displayablePhotos(place);
    if (photos.length < 2) return;
    setState(() {
      _previewPhotoIndex = (_previewPhotoIndex + delta) % photos.length;
      if (_previewPhotoIndex < 0) {
        _previewPhotoIndex += photos.length;
      }
    });
  }

  void _togglePlace(HistoricalPlace place) {
    setState(() {
      final existingIdx = _selectedStops.indexWhere((p) => p.id == place.id);
      if (existingIdx != -1) {
        _selectedStops.removeAt(existingIdx);
      } else {
        _selectedStops.add(place);
      }
      if (_previewPlace?.id != place.id) {
        _previewPlace = place;
        _previewPhotoIndex = 0;
      }
    });
  }

  void _moveStop(int index, int delta) {
    final next = index + delta;
    if (next < 0 || next >= _selectedStops.length) return;
    setState(() {
      final item = _selectedStops.removeAt(index);
      _selectedStops.insert(next, item);
    });
  }

  void _optimizeOrder() {
    if (_selectedStops.length < 3) return;
    final optimized =
        CustomRoutePlanner.optimizeOrderNearestNeighbor(_selectedStops);
    setState(() {
      _selectedStops
        ..clear()
        ..addAll(optimized);
    });
  }

  void _clearSelection() {
    setState(() => _selectedStops.clear());
  }

  List<HistoricalPlace> get _filteredPlaces {
    final q = _searchQuery.trim().toLowerCase();
    return widget.places.where((place) {
      if (_selectedCategory != null && place.category != _selectedCategory) {
        return false;
      }
      if (q.isEmpty) return true;
      return place.name.toLowerCase().contains(q) ||
          place.subtitle.toLowerCase().contains(q) ||
          place.category.label.toLowerCase().contains(q) ||
          place.era.label.toLowerCase().contains(q);
    }).toList(growable: false);
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final accent = palette.isDark ? palette.skyAccent : AppColors.primaryBlue;
    final size = MediaQuery.sizeOf(context);
    final isWide = size.width >= 820;

    final filtered = _filteredPlaces;
    final totalMeters =
        CustomRoutePlanner.calculateTotalDistanceMeters(_selectedStops);
    final totalMinutes = CustomRoutePlanner.estimateWalkingMinutes(totalMeters);

    final availableCategories = PlaceCategory.values
        .where((c) => widget.places.any((p) => p.category == c))
        .toList(growable: false);

    final catalogPanel = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          key: const ValueKey('custom_route_search_field'),
          controller: _searchController,
          onChanged: (v) => setState(() => _searchQuery = v),
          style: TextStyle(color: palette.ink, fontSize: 13.5),
          decoration: InputDecoration(
            isDense: true,
            hintText: 'Durak adı, kategori veya dönem ara...',
            hintStyle: TextStyle(color: palette.mutedInk, fontSize: 13),
            prefixIcon: Icon(
              Icons.search_rounded,
              size: 18,
              color: palette.mutedInk,
            ),
            suffixIcon: _searchQuery.isNotEmpty
                ? IconButton(
                    icon: const Icon(Icons.clear_rounded, size: 16),
                    onPressed: () {
                      _searchController.clear();
                      setState(() => _searchQuery = '');
                    },
                  )
                : null,
            filled: true,
            fillColor: palette.pageBg,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: BorderSide(color: palette.border),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: BorderSide(color: palette.border),
            ),
          ),
        ),
        if (availableCategories.isNotEmpty) ...[
          const SizedBox(height: 10),
          SizedBox(
            height: 34,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                _CategoryFilterChip(
                  label: 'Tümü (${widget.places.length})',
                  selected: _selectedCategory == null,
                  onTap: () => setState(() => _selectedCategory = null),
                ),
                const SizedBox(width: 6),
                for (final cat in availableCategories) ...[
                  _CategoryFilterChip(
                    label: cat.label,
                    selected: _selectedCategory == cat,
                    onTap: () => setState(() => _selectedCategory = cat),
                  ),
                  const SizedBox(width: 6),
                ],
              ],
            ),
          ),
        ],
        const SizedBox(height: 10),
        Expanded(
          child: filtered.isEmpty
              ? Center(
                  child: Text(
                    'Aramanıza uygun durak bulunamadı.',
                    style: TextStyle(color: palette.mutedInk, fontSize: 13),
                  ),
                )
              : ListView.separated(
                  itemCount: filtered.length,
                  separatorBuilder: (_, _) =>
                      Divider(height: 1, color: palette.border),
                  itemBuilder: (context, index) {
                    final place = filtered[index];
                    final selected = _isSelected(place);
                    final isPreviewed = _previewPlace?.id == place.id;
                    final orderIndex = selected
                        ? _selectedStops.indexWhere((p) => p.id == place.id) + 1
                        : null;
                    final placePhotos = _displayablePhotos(place);

                    return MouseRegion(
                      onEnter: (_) => _setPreviewPlace(place),
                      child: ListTile(
                        key: ValueKey('custom_route_catalog_${place.id}'),
                        dense: true,
                        selected: isPreviewed,
                        selectedTileColor: accent.withValues(alpha: 0.08),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        onTap: () => _togglePlace(place),
                        leading: GestureDetector(
                          onTap: () => _setPreviewPlace(place),
                          child: _PlaceThumbnail(
                            place: place,
                            photo: placePhotos.isNotEmpty
                                ? placePhotos.first
                                : null,
                            allowNetworkPhotos: widget.allowNetworkPhotos,
                            size: 44,
                            selected: selected,
                            orderIndex: orderIndex,
                            accent: accent,
                          ),
                        ),
                        title: Text(
                          place.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: palette.heading,
                            fontWeight: FontWeight.w700,
                            fontSize: 13.5,
                          ),
                        ),
                        subtitle: Text(
                          '${place.category.label}${place.yearLabel.isNotEmpty ? ' · ${place.yearLabel}' : ''}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: palette.mutedInk,
                            fontSize: 11.5,
                          ),
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (placePhotos.isNotEmpty)
                              IconButton(
                                key: ValueKey(
                                  'custom_route_preview_btn_${place.id}',
                                ),
                                tooltip: 'Görseli Önizle',
                                visualDensity: VisualDensity.compact,
                                padding: EdgeInsets.zero,
                                constraints: const BoxConstraints(
                                  minWidth: 28,
                                  minHeight: 28,
                                ),
                                onPressed: () => _setPreviewPlace(place),
                                icon: Icon(
                                  Icons.photo_outlined,
                                  size: 16,
                                  color: isPreviewed
                                      ? accent
                                      : palette.mutedInk
                                          .withValues(alpha: 0.75),
                                ),
                              ),
                            const SizedBox(width: 2),
                            Icon(
                              selected
                                  ? Icons.check_circle_rounded
                                  : Icons.add_circle_outline_rounded,
                              color: selected ? accent : palette.mutedInk,
                              size: 20,
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );

    final selectedPanel = Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: palette.pageBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: palette.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(Icons.alt_route_rounded, size: 18, color: accent),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Senin Rotan (${_selectedStops.length} durak)',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: palette.heading,
                  ),
                ),
              ),
              if (_selectedStops.isNotEmpty)
                TextButton(
                  key: const ValueKey('custom_route_clear_button'),
                  onPressed: _clearSelection,
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    foregroundColor: palette.mutedInk,
                  ),
                  child: const Text('Temizle', style: TextStyle(fontSize: 12)),
                ),
            ],
          ),
          if (_selectedStops.length >= 2) ...[
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                _RouteStatBadge(
                  icon: Icons.straighten_rounded,
                  label: '~${CustomRoutePlanner.formatDistance(totalMeters)}',
                ),
                _RouteStatBadge(
                  icon: Icons.directions_walk_rounded,
                  label: '~$totalMinutes dk yürüyüş',
                ),
                if (_selectedStops.length >= 3)
                  ActionChip(
                    key: const ValueKey('custom_route_optimize_button'),
                    visualDensity: VisualDensity.compact,
                    avatar: Icon(
                      Icons.auto_fix_high_rounded,
                      size: 14,
                      color: accent,
                    ),
                    label: Text(
                      'En Kısa Sıraya Diz',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: palette.heading,
                      ),
                    ),
                    onPressed: _optimizeOrder,
                  ),
              ],
            ),
          ],
          const SizedBox(height: 10),
          Expanded(
            child: _selectedStops.isEmpty
                ? Center(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.route_outlined,
                            size: isWide ? 36 : 24,
                            color: palette.mutedInk.withValues(alpha: 0.55),
                          ),
                          SizedBox(height: isWide ? 10 : 6),
                          Text(
                            'Görmek istediğin durakları listeden seçerek kendi rotanı oluştur.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: palette.mutedInk,
                              fontSize: 12,
                              height: 1.4,
                            ),
                          ),
                        ],
                      ),
                    ),
                  )
                : ListView.separated(
                    itemCount: _selectedStops.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 6),
                    itemBuilder: (context, index) {
                      final stop = _selectedStops[index];
                      final stopPhotos = _displayablePhotos(stop);
                      final isPreviewed = _previewPlace?.id == stop.id;
                      return MouseRegion(
                        onEnter: (_) => _setPreviewPlace(stop),
                        child: InkWell(
                          key: ValueKey('custom_route_selected_${stop.id}'),
                          borderRadius: BorderRadius.circular(10),
                          onTap: () => _setPreviewPlace(stop),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 7,
                            ),
                            decoration: BoxDecoration(
                              color: palette.cardSurface,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: isPreviewed
                                    ? accent.withValues(alpha: 0.7)
                                    : palette.border,
                              ),
                            ),
                            child: Row(
                              children: [
                                _PlaceThumbnail(
                                  place: stop,
                                  photo: stopPhotos.isNotEmpty
                                      ? stopPhotos.first
                                      : null,
                                  allowNetworkPhotos:
                                      widget.allowNetworkPhotos,
                                  size: 34,
                                  selected: true,
                                  orderIndex: index + 1,
                                  accent: accent,
                                ),
                                const SizedBox(width: 9),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        stop.name,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          color: palette.heading,
                                          fontWeight: FontWeight.w700,
                                          fontSize: 12.5,
                                        ),
                                      ),
                                      Text(
                                        stop.category.label,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          color: palette.mutedInk,
                                          fontSize: 11,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                IconButton(
                                  key: ValueKey('custom_route_up_${stop.id}'),
                                  tooltip: 'Yukarı Taşı',
                                  visualDensity: VisualDensity.compact,
                                  padding: EdgeInsets.zero,
                                  constraints: const BoxConstraints(
                                    minWidth: 28,
                                    minHeight: 28,
                                  ),
                                  onPressed: index > 0
                                      ? () => _moveStop(index, -1)
                                      : null,
                                  icon: const Icon(
                                    Icons.keyboard_arrow_up_rounded,
                                    size: 18,
                                  ),
                                ),
                                IconButton(
                                  key: ValueKey('custom_route_down_${stop.id}'),
                                  tooltip: 'Aşağı Taşı',
                                  visualDensity: VisualDensity.compact,
                                  padding: EdgeInsets.zero,
                                  constraints: const BoxConstraints(
                                    minWidth: 28,
                                    minHeight: 28,
                                  ),
                                  onPressed: index < _selectedStops.length - 1
                                      ? () => _moveStop(index, 1)
                                      : null,
                                  icon: const Icon(
                                    Icons.keyboard_arrow_down_rounded,
                                    size: 18,
                                  ),
                                ),
                                IconButton(
                                  key: ValueKey(
                                    'custom_route_remove_${stop.id}',
                                  ),
                                  tooltip: 'Rotadan Çıkar',
                                  visualDensity: VisualDensity.compact,
                                  padding: EdgeInsets.zero,
                                  constraints: const BoxConstraints(
                                    minWidth: 28,
                                    minHeight: 28,
                                  ),
                                  onPressed: () => _togglePlace(stop),
                                  icon: Icon(
                                    Icons.close_rounded,
                                    size: 17,
                                    color: palette.mutedInk,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );

    final previewPlace = _previewPlace;
    final previewPhotos = previewPlace != null
        ? _displayablePhotos(previewPlace)
        : const <PlacePhoto>[];
    final safePreviewIndex = previewPhotos.isEmpty
        ? 0
        : _previewPhotoIndex.clamp(0, previewPhotos.length - 1);

    final Widget? previewCard = previewPlace == null
        ? null
        : _PlacePreviewCard(
            key: const ValueKey('custom_route_preview_card'),
            place: previewPlace,
            photos: previewPhotos,
            photoIndex: safePreviewIndex,
            allowNetworkPhotos: widget.allowNetworkPhotos,
            isSelected: _isSelected(previewPlace),
            compact: !isWide,
            accent: accent,
            onPrevPhoto: () => _stepPreviewPhoto(-1),
            onNextPhoto: () => _stepPreviewPhoto(1),
            onToggleSelect: () => _togglePlace(previewPlace),
          );

    final rightColumn = isWide && previewCard != null
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              previewCard,
              const SizedBox(height: 12),
              Expanded(child: selectedPanel),
            ],
          )
        : selectedPanel;

    return Dialog(
      key: const ValueKey('custom_route_builder_dialog'),
      backgroundColor: palette.cardSurface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: palette.border),
      ),
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: isWide ? 960 : 540,
          maxHeight: size.height * 0.88,
        ),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Başlık
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'KİŞİSEL GEZİ PLANLAYICI',
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1.8,
                            color: accent,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          'Nereleri Görmek İstiyorsun?',
                          style: TextStyle(
                            fontFamily: 'PlayfairDisplay',
                            fontSize: isWide ? 26 : 21,
                            fontWeight: FontWeight.w600,
                            color: palette.heading,
                            height: 1.15,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Kapat',
                    onPressed: () => Navigator.of(context).pop(),
                    icon: Icon(Icons.close_rounded, color: palette.mutedInk),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Divider(height: 1, color: palette.border),
              const SizedBox(height: 14),

              // İçerik: Sol (durak seçimi) + Sağ (görsel önizleme + seçili rota)
              Expanded(
                child: isWide
                    ? Row(
                        children: [
                          Expanded(flex: 11, child: catalogPanel),
                          const SizedBox(width: 16),
                          Expanded(flex: 11, child: rightColumn),
                        ],
                      )
                    : Column(
                        children: [
                          if (previewCard != null) ...[
                            previewCard,
                            const SizedBox(height: 10),
                          ],
                          Expanded(flex: 11, child: catalogPanel),
                          const SizedBox(height: 10),
                          Expanded(flex: 8, child: selectedPanel),
                        ],
                      ),
              ),

              const SizedBox(height: 14),
              Divider(height: 1, color: palette.border),
              const SizedBox(height: 12),

              // Alt aksiyonlar
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('Vazgeç'),
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: FilledButton.icon(
                      key: const ValueKey('custom_route_start_button'),
                      onPressed: _selectedStops.isEmpty
                          ? null
                          : () => Navigator.of(context).pop(
                                _selectedStops
                                    .map((p) => p.id)
                                    .toList(growable: false),
                              ),
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.primaryBlue,
                        foregroundColor: AppColors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(4),
                        ),
                        padding: EdgeInsets.symmetric(
                          horizontal: isWide ? 20 : 12,
                          vertical: isWide ? 14 : 11,
                        ),
                      ),
                      icon: const Icon(Icons.map_rounded, size: 18),
                      label: Text(
                        _selectedStops.length >= 2
                            ? 'Rotayı Başlat (${_selectedStops.length} Durak)'
                            : (_selectedStops.length == 1
                                ? 'Durağı Haritada Aç'
                                : 'En Az 1 Durak Seçin'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PlaceThumbnail extends StatelessWidget {
  const _PlaceThumbnail({
    required this.place,
    required this.photo,
    required this.allowNetworkPhotos,
    required this.size,
    required this.selected,
    required this.orderIndex,
    required this.accent,
  });

  final HistoricalPlace place;
  final PlacePhoto? photo;
  final bool allowNetworkPhotos;
  final double size;
  final bool selected;
  final int? orderIndex;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final hasPhoto = photo != null;
    final radius = BorderRadius.circular(hasPhoto ? 9 : size / 2);

    Widget content;
    if (hasPhoto) {
      content = ClipRRect(
        borderRadius: radius,
        child: _PlacePhotoImage(
          photo: photo!,
          allowNetworkPhotos: allowNetworkPhotos,
          fallback: _fallbackIcon(palette),
        ),
      );
    } else {
      content = _fallbackIcon(palette);
    }

    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Container(
            decoration: BoxDecoration(
              borderRadius: radius,
              border: Border.all(
                color: selected
                    ? accent
                    : place.category.color.withValues(alpha: 0.45),
                width: selected ? 1.8 : 1.0,
              ),
            ),
            child: content,
          ),
          if (selected && orderIndex != null)
            Positioned(
              right: -1,
              bottom: -1,
              child: Container(
                width: 18,
                height: 18,
                decoration: BoxDecoration(
                  color: accent,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: palette.cardSurface,
                    width: 1.5,
                  ),
                ),
                alignment: Alignment.center,
                child: Text(
                  '$orderIndex',
                  style: TextStyle(
                    color: palette.isDark
                        ? AppColors.deepSea
                        : AppColors.white,
                    fontWeight: FontWeight.w800,
                    fontSize: 9.5,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _fallbackIcon(AppPalette palette) {
    return Container(
      decoration: BoxDecoration(
        color: selected
            ? accent.withValues(alpha: 0.22)
            : place.category.color.withValues(alpha: 0.16),
        shape: photo != null ? BoxShape.rectangle : BoxShape.circle,
        borderRadius: photo != null ? BorderRadius.circular(8) : null,
      ),
      alignment: Alignment.center,
      child: PlaceSymbol(
        type: place.symbolType,
        size: size * 0.45,
        color: palette.readableAccent(place.category.color),
      ),
    );
  }
}

class _PlacePreviewCard extends StatelessWidget {
  const _PlacePreviewCard({
    super.key,
    required this.place,
    required this.photos,
    required this.photoIndex,
    required this.allowNetworkPhotos,
    required this.isSelected,
    required this.compact,
    required this.accent,
    required this.onPrevPhoto,
    required this.onNextPhoto,
    required this.onToggleSelect,
  });

  final HistoricalPlace place;
  final List<PlacePhoto> photos;
  final int photoIndex;
  final bool allowNetworkPhotos;
  final bool isSelected;
  final bool compact;
  final Color accent;
  final VoidCallback onPrevPhoto;
  final VoidCallback onNextPhoto;
  final VoidCallback onToggleSelect;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final activePhoto = photos.isNotEmpty ? photos[photoIndex] : null;
    final periodLabel = activePhoto != null
        ? (activePhoto.period == PhotoPeriod.old ? 'Eski' : 'Yeni')
        : null;
    final subtitleText = activePhoto != null &&
            activePhoto.displayCaption.isNotEmpty
        ? activePhoto.displayCaption
        : (place.summary.isNotEmpty ? place.summary : place.subtitle);

    if (compact) {
      return Container(
        height: 86,
        decoration: BoxDecoration(
          color: palette.pageBg,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: palette.border),
        ),
        clipBehavior: Clip.antiAlias,
        child: Row(
          children: [
            SizedBox(
              width: 112,
              height: double.infinity,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (activePhoto != null)
                    _PlacePhotoImage(
                      photo: activePhoto,
                      allowNetworkPhotos: allowNetworkPhotos,
                      fallback: _emptyPhotoPlaceholder(palette),
                    )
                  else
                    _emptyPhotoPlaceholder(palette),
                  if (photos.length > 1)
                    Positioned(
                      right: 4,
                      bottom: 4,
                      child: _PhotoPill(
                        label: '${photoIndex + 1}/${photos.length}',
                      ),
                    ),
                ],
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 8,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            place.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: palette.heading,
                              fontWeight: FontWeight.w800,
                              fontSize: 12.5,
                            ),
                          ),
                        ),
                        if (photos.length > 1) ...[
                          InkWell(
                            key: const ValueKey('custom_route_preview_prev'),
                            onTap: onPrevPhoto,
                            child: Icon(
                              Icons.chevron_left_rounded,
                              size: 18,
                              color: palette.mutedInk,
                            ),
                          ),
                          InkWell(
                            key: const ValueKey('custom_route_preview_next'),
                            onTap: onNextPhoto,
                            child: Icon(
                              Icons.chevron_right_rounded,
                              size: 18,
                              color: palette.mutedInk,
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      subtitleText,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: palette.mutedInk,
                        fontSize: 11,
                        height: 1.3,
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

    return Container(
      height: 196,
      decoration: BoxDecoration(
        color: palette.pageBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: palette.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        fit: StackFit.expand,
        children: [
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 220),
            child: activePhoto != null
                ? KeyedSubtree(
                    key: ValueKey('${place.id}_$photoIndex'),
                    child: _PlacePhotoImage(
                      photo: activePhoto,
                      allowNetworkPhotos: allowNetworkPhotos,
                      fallback: _emptyPhotoPlaceholder(palette),
                    ),
                  )
                : KeyedSubtree(
                    key: ValueKey('${place.id}_empty'),
                    child: _emptyPhotoPlaceholder(palette),
                  ),
          ),

          // Alt okunabilirlik gradyanı
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Colors.black.withValues(alpha: 0.25),
                  Colors.transparent,
                  Colors.black.withValues(alpha: 0.82),
                ],
                stops: const [0.0, 0.42, 1.0],
              ),
            ),
          ),

          // Üst rozetler (dönem, fotoğraf sayacı, hızlı ekle/çıkar)
          Positioned(
            top: 10,
            left: 10,
            right: 10,
            child: Row(
              children: [
                if (periodLabel != null)
                  _PhotoPill(
                    label: periodLabel,
                    accentColor: activePhoto!.period == PhotoPeriod.old
                        ? const Color(0xFFD99A4E)
                        : accent,
                  ),
                if (photos.length > 1) ...[
                  const SizedBox(width: 6),
                  _PhotoPill(label: '${photoIndex + 1} / ${photos.length}'),
                ],
                const Spacer(),
                Material(
                  color: isSelected
                      ? accent
                      : Colors.black.withValues(alpha: 0.52),
                  borderRadius: BorderRadius.circular(999),
                  child: InkWell(
                    onTap: onToggleSelect,
                    borderRadius: BorderRadius.circular(999),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            isSelected
                                ? Icons.check_rounded
                                : Icons.add_rounded,
                            size: 13,
                            color: isSelected && palette.isDark
                                ? AppColors.deepSea
                                : Colors.white,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            isSelected ? 'Rotada' : 'Rotaya Ekle',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: isSelected && palette.isDark
                                  ? AppColors.deepSea
                                  : Colors.white,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Çoklu fotoğraf sağ/sol okları
          if (photos.length > 1) ...[
            Positioned(
              left: 8,
              top: 0,
              bottom: 24,
              child: Center(
                child: _PreviewNavArrow(
                  key: const ValueKey('custom_route_preview_prev'),
                  icon: Icons.chevron_left_rounded,
                  tooltip: 'Önceki görsel',
                  onTap: onPrevPhoto,
                ),
              ),
            ),
            Positioned(
              right: 8,
              top: 0,
              bottom: 24,
              child: Center(
                child: _PreviewNavArrow(
                  key: const ValueKey('custom_route_preview_next'),
                  icon: Icons.chevron_right_rounded,
                  tooltip: 'Sonraki görsel',
                  onTap: onNextPhoto,
                ),
              ),
            ),
          ],

          // Alt bilgi metni
          Positioned(
            left: 12,
            right: 12,
            bottom: 10,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  place.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                    fontSize: 14,
                    shadows: [
                      Shadow(
                        color: Colors.black54,
                        blurRadius: 6,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitleText,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.88),
                    fontSize: 11.5,
                    height: 1.25,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _emptyPhotoPlaceholder(AppPalette palette) {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            place.category.color.withValues(alpha: 0.24),
            palette.pageBg,
          ],
        ),
      ),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            PlaceSymbol(
              type: place.symbolType,
              size: compact ? 24 : 34,
              color: palette.readableAccent(place.category.color),
            ),
            if (!compact) ...[
              const SizedBox(height: 6),
              Text(
                'Bu durak için görsel henüz eklenmemiş',
                style: TextStyle(
                  color: palette.mutedInk,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 18),
            ],
          ],
        ),
      ),
    );
  }
}

class _PlacePhotoImage extends StatelessWidget {
  const _PlacePhotoImage({
    required this.photo,
    required this.allowNetworkPhotos,
    required this.fallback,
  });

  final PlacePhoto photo;
  final bool allowNetworkPhotos;
  final Widget fallback;

  @override
  Widget build(BuildContext context) {
    if (photo.assetPath.isEmpty) return fallback;

    if (photo.isDataUri) {
      final bytes = photo.decodeDataUri();
      if (bytes != null) {
        return Image.memory(
          bytes,
          fit: BoxFit.cover,
          width: double.infinity,
          height: double.infinity,
          gaplessPlayback: true,
          errorBuilder: (_, _, _) => fallback,
        );
      }
      return fallback;
    }

    if (photo.isNetworkImage) {
      if (!allowNetworkPhotos) return fallback;
      return Image.network(
        ApiConfig.resolveMediaUrl(photo.assetPath),
        fit: BoxFit.cover,
        width: double.infinity,
        height: double.infinity,
        gaplessPlayback: true,
        errorBuilder: (_, _, _) => fallback,
      );
    }

    return Image.asset(
      photo.assetPath,
      fit: BoxFit.cover,
      width: double.infinity,
      height: double.infinity,
      gaplessPlayback: true,
      errorBuilder: (_, _, _) => fallback,
    );
  }
}

class _PhotoPill extends StatelessWidget {
  const _PhotoPill({required this.label, this.accentColor});

  final String label;
  final Color? accentColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.56),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: (accentColor ?? Colors.white).withValues(alpha: 0.45),
        ),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: accentColor ?? Colors.white,
          fontSize: 10.5,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _PreviewNavArrow extends StatelessWidget {
  const _PreviewNavArrow({
    super.key,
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
          onTap: onTap,
          customBorder: const CircleBorder(),
          child: Padding(
            padding: const EdgeInsets.all(4),
            child: Icon(icon, size: 18, color: Colors.white),
          ),
        ),
      ),
    );
  }
}

class _CategoryFilterChip extends StatelessWidget {
  const _CategoryFilterChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Material(
      color: selected ? palette.primary : palette.pageBg,
      borderRadius: BorderRadius.circular(999),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: selected ? palette.primary : palette.border,
            ),
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: selected ? AppColors.white : palette.heading,
            ),
          ),
        ),
      ),
    );
  }
}

class _RouteStatBadge extends StatelessWidget {
  const _RouteStatBadge({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: palette.cardSurface,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: palette.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: palette.primary),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: palette.heading,
            ),
          ),
        ],
      ),
    );
  }
}
