import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';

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
  });

  final List<HistoricalPlace> places;
  final List<String> initialSelectedIds;

  @override
  State<CustomRouteBuilderDialog> createState() =>
      _CustomRouteBuilderDialogState();
}

class _CustomRouteBuilderDialogState extends State<CustomRouteBuilderDialog> {
  final TextEditingController _searchController = TextEditingController();
  final List<HistoricalPlace> _selectedStops = [];

  PlaceCategory? _selectedCategory;
  String _searchQuery = '';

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
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  bool _isSelected(HistoricalPlace place) =>
      _selectedStops.any((p) => p.id == place.id);

  void _togglePlace(HistoricalPlace place) {
    setState(() {
      final existingIdx = _selectedStops.indexWhere((p) => p.id == place.id);
      if (existingIdx != -1) {
        _selectedStops.removeAt(existingIdx);
      } else {
        _selectedStops.add(place);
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
                    final orderIndex = selected
                        ? _selectedStops.indexWhere((p) => p.id == place.id) + 1
                        : null;

                    return ListTile(
                      key: ValueKey('custom_route_catalog_${place.id}'),
                      dense: true,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      onTap: () => _togglePlace(place),
                      leading: Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          color: selected
                              ? accent
                              : place.category.color.withValues(alpha: 0.16),
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: selected
                                ? accent
                                : place.category.color.withValues(alpha: 0.45),
                          ),
                        ),
                        alignment: Alignment.center,
                        child: selected
                            ? Text(
                                '$orderIndex',
                                style: TextStyle(
                                  color: palette.isDark
                                      ? AppColors.deepSea
                                      : AppColors.white,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 13,
                                ),
                              )
                            : PlaceSymbol(
                                type: place.symbolType,
                                size: 16,
                                color: palette.readableAccent(
                                  place.category.color,
                                ),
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
                      trailing: Icon(
                        selected
                            ? Icons.check_circle_rounded
                            : Icons.add_circle_outline_rounded,
                        color: selected ? accent : palette.mutedInk,
                        size: 20,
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
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.route_outlined,
                            size: 36,
                            color: palette.mutedInk.withValues(alpha: 0.55),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            'Görmek istediğin durakları soldaki listeden seçerek kendi rotanı oluştur.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: palette.mutedInk,
                              fontSize: 12.5,
                              height: 1.45,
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
                      return Container(
                        key: ValueKey('custom_route_selected_${stop.id}'),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 7,
                        ),
                        decoration: BoxDecoration(
                          color: palette.cardSurface,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: palette.border),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 24,
                              height: 24,
                              decoration: BoxDecoration(
                                color: accent.withValues(alpha: 0.16),
                                shape: BoxShape.circle,
                              ),
                              alignment: Alignment.center,
                              child: Text(
                                '${index + 1}',
                                style: TextStyle(
                                  color: accent,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 11.5,
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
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
                              key: ValueKey('custom_route_remove_${stop.id}'),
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
                      );
                    },
                  ),
          ),
        ],
      ),
    );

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
          maxWidth: isWide ? 880 : 540,
          maxHeight: size.height * 0.86,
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

              // İçerik: Sol (durak seçimi) + Sağ (seçili rota)
              Expanded(
                child: isWide
                    ? Row(
                        children: [
                          Expanded(flex: 11, child: catalogPanel),
                          const SizedBox(width: 16),
                          Expanded(flex: 10, child: selectedPanel),
                        ],
                      )
                    : Column(
                        children: [
                          Expanded(flex: 11, child: catalogPanel),
                          const SizedBox(height: 12),
                          Expanded(flex: 9, child: selectedPanel),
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
                  const SizedBox(width: 10),
                  FilledButton.icon(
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
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 14,
                      ),
                    ),
                    icon: const Icon(Icons.map_rounded, size: 18),
                    label: Text(
                      _selectedStops.length >= 2
                          ? 'Rotayı Haritada Başlat (${_selectedStops.length} Durak)'
                          : (_selectedStops.length == 1
                              ? 'Durağı Haritada Aç'
                              : 'En Az 1 Durak Seçin'),
                      style: const TextStyle(fontWeight: FontWeight.w700),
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
