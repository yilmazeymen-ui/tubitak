import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';

import '../../config/map_config.dart';
import '../../models/historical_place.dart';
import '../../services/location_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/map_overlay_controls.dart';
import 'mobile_place_thumbnail.dart';

enum MobilePlacesMode { all, nearby }

/// Telefon ekranları için tam sayfa Duraklar + Yakınımdakiler sekmesi.
class MobilePlacesTab extends StatefulWidget {
  const MobilePlacesTab({
    super.key,
    required this.places,
    required this.isLoading,
    required this.errorMessage,
    required this.locationService,
    required this.mode,
    required this.onModeChanged,
    required this.onRefresh,
    required this.onSelectPlace,
  });

  final List<HistoricalPlace> places;
  final bool isLoading;
  final String? errorMessage;
  final LocationService locationService;
  final MobilePlacesMode mode;
  final ValueChanged<MobilePlacesMode> onModeChanged;
  final Future<void> Function() onRefresh;
  final void Function(HistoricalPlace place, {LatLng? userLocation})
      onSelectPlace;

  @override
  State<MobilePlacesTab> createState() => _MobilePlacesTabState();
}

class _MobilePlacesTabState extends State<MobilePlacesTab> {
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  PlaceCategory? _selectedCategory;

  bool _isLoadingNearby = false;
  String? _nearbyError;
  LatLng? _origin;
  bool _isFallbackOrigin = false;
  List<NearbyPlaceEntry> _nearbyEntries = const [];

  @override
  void initState() {
    super.initState();
    if (widget.mode == MobilePlacesMode.nearby) {
      _discoverNearby();
    }
  }

  @override
  void didUpdateWidget(covariant MobilePlacesTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.mode == MobilePlacesMode.nearby &&
        oldWidget.mode != MobilePlacesMode.nearby &&
        _nearbyEntries.isEmpty &&
        !_isLoadingNearby) {
      _discoverNearby();
    } else if (widget.mode == MobilePlacesMode.nearby &&
        widget.places.length != oldWidget.places.length &&
        _origin != null) {
      _recomputeNearby(_origin!);
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _recomputeNearby(LatLng origin) {
    final entries = LocationService.findNearestPlaces(
      origin: origin,
      places: widget.places,
      limit: widget.places.length.clamp(1, 50),
    );
    setState(() {
      _nearbyEntries = entries;
    });
  }

  Future<void> _discoverNearby({LatLng? overrideOrigin}) async {
    setState(() {
      _isLoadingNearby = true;
      _nearbyError = null;
      _isFallbackOrigin = overrideOrigin != null;
    });

    try {
      if (widget.places.isEmpty) {
        await widget.onRefresh();
        if (!mounted) return;
      }

      if (widget.places.isEmpty) {
        setState(() {
          _isLoadingNearby = false;
          _nearbyError = 'Tarihî durak verileri henüz yüklenemedi.';
        });
        return;
      }

      final origin =
          overrideOrigin ?? await widget.locationService.getCurrentLocation();
      if (!mounted) return;

      final nearest = LocationService.findNearestPlaces(
        origin: origin,
        places: widget.places,
        limit: widget.places.length.clamp(1, 50),
      );

      setState(() {
        _origin = origin;
        _nearbyEntries = nearest;
        _isLoadingNearby = false;
      });
    } on LocationLookupException catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoadingNearby = false;
        _nearbyError = e.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isLoadingNearby = false;
        _nearbyError = 'Konum bilgisi alınırken bir hata oluştu.';
      });
    }
  }

  List<HistoricalPlace> get _filteredAllPlaces {
    final q = _searchQuery.trim().toLowerCase();
    return widget.places.where((p) {
      if (_selectedCategory != null && p.category != _selectedCategory) {
        return false;
      }
      if (q.isEmpty) return true;
      return p.name.toLowerCase().contains(q) ||
          p.subtitle.toLowerCase().contains(q) ||
          p.category.label.toLowerCase().contains(q);
    }).toList(growable: false);
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final availableCategories = PlaceCategory.values
        .where((c) => widget.places.any((p) => p.category == c))
        .toList(growable: false);

    return Scaffold(
      backgroundColor: palette.pageBg,
      appBar: AppBar(
        backgroundColor: palette.cardSurface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        title: Text(
          'Tarihî Duraklar',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: palette.heading,
          ),
        ),
        actions: [
          if (widget.mode == MobilePlacesMode.nearby)
            IconButton(
              tooltip: 'Konumu Yenile',
              onPressed: _isLoadingNearby ? null : () => _discoverNearby(),
              icon: Icon(
                Icons.my_location_rounded,
                color: palette.primary,
              ),
            ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(54),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
            child: _ModeSegmentedBar(
              mode: widget.mode,
              onChanged: (next) {
                widget.onModeChanged(next);
                if (next == MobilePlacesMode.nearby &&
                    _nearbyEntries.isEmpty &&
                    !_isLoadingNearby) {
                  _discoverNearby();
                }
              },
            ),
          ),
        ),
      ),
      body: widget.mode == MobilePlacesMode.all
          ? _buildAllPlacesView(context, availableCategories)
          : _buildNearbyView(context),
    );
  }

  Widget _buildAllPlacesView(
    BuildContext context,
    List<PlaceCategory> availableCategories,
  ) {
    final palette = context.palette;
    final filtered = _filteredAllPlaces;

    return Column(
      children: [
        // Arama + Kategori Çipleri
        Container(
          color: palette.cardSurface,
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
          child: Column(
            children: [
              TextField(
                controller: _searchController,
                onChanged: (v) => setState(() => _searchQuery = v),
                decoration: InputDecoration(
                  hintText: 'Durak veya kategori ara...',
                  isDense: true,
                  prefixIcon: Icon(
                    Icons.search_rounded,
                    size: 20,
                    color: palette.heading,
                  ),
                  suffixIcon: _searchQuery.isNotEmpty
                      ? IconButton(
                          onPressed: () {
                            _searchController.clear();
                            setState(() => _searchQuery = '');
                          },
                          icon: const Icon(Icons.close_rounded, size: 18),
                        )
                      : null,
                ),
              ),
              if (availableCategories.isNotEmpty) ...[
                const SizedBox(height: 10),
                SizedBox(
                  height: 36,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    children: [
                      _FilterPill(
                        label: 'Tümü (${widget.places.length})',
                        selected: _selectedCategory == null,
                        color: palette.chipSelectedBg,
                        onTap: () => setState(() => _selectedCategory = null),
                      ),
                      for (final cat in availableCategories) ...[
                        const SizedBox(width: 8),
                        _FilterPill(
                          label: cat.label,
                          category: cat,
                          selected: _selectedCategory == cat,
                          color: cat.color,
                          onTap: () => setState(
                            () => _selectedCategory =
                                _selectedCategory == cat ? null : cat,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
        Divider(height: 1, color: palette.border),
        Expanded(
          child: widget.isLoading && widget.places.isEmpty
              ? const Center(child: CircularProgressIndicator())
              : filtered.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(
                          widget.errorMessage ??
                              'Aramanızla eşleşen tarihî durak bulunamadı.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 13.5,
                            color: palette.mutedInk,
                          ),
                        ),
                      ),
                    )
                  : RefreshIndicator(
                      onRefresh: widget.onRefresh,
                      child: ListView.separated(
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                        itemCount: filtered.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 10),
                        itemBuilder: (context, index) {
                          final place = filtered[index];
                          return _MobilePlaceListCard(
                            place: place,
                            onTap: () => widget.onSelectPlace(place),
                          );
                        },
                      ),
                    ),
        ),
      ],
    );
  }

  Widget _buildNearbyView(BuildContext context) {
    final palette = context.palette;
    if (_isLoadingNearby) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(color: palette.primary),
            const SizedBox(height: 12),
            Text(
              'Konumunuz belirleniyor...',
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                color: palette.mutedInk,
              ),
            ),
          ],
        ),
      );
    }

    if (_nearbyError != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.location_off_rounded,
                    size: 38,
                    color: palette.errorColor,
                  ),
                  const SizedBox(height: 10),
                  Text(
                    _nearbyError!,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 13.5,
                      height: 1.45,
                      color: palette.mutedInk,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: 10,
                    runSpacing: 8,
                    alignment: WrapAlignment.center,
                    children: [
                      OutlinedButton.icon(
                        onPressed: () => _discoverNearby(),
                        icon: const Icon(Icons.refresh_rounded, size: 17),
                        label: const Text('Tekrar Dene'),
                      ),
                      FilledButton.icon(
                        onPressed: () =>
                            _discoverNearby(overrideOrigin: canakkaleCenter),
                        icon: const Icon(Icons.location_city_rounded, size: 17),
                        label: const Text('Çanakkale Merkez'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return Column(
      children: [
        if (_isFallbackOrigin)
          Container(
            width: double.infinity,
            color: palette.elevatedSurface,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Text(
              'Çanakkale Merkez baz alınarak mesafeler hesaplandı.',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: palette.accentText,
              ),
            ),
          ),
        Expanded(
          child: ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
            itemCount: _nearbyEntries.length,
            separatorBuilder: (_, _) => const SizedBox(height: 10),
            itemBuilder: (context, index) {
              final entry = _nearbyEntries[index];
              return _MobilePlaceListCard(
                place: entry.place,
                distanceLabel: entry.formattedDistance,
                walkingLabel: entry.walkingTimeLabel,
                onTap: () => widget.onSelectPlace(
                  entry.place,
                  userLocation: _isFallbackOrigin ? null : _origin,
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _ModeSegmentedBar extends StatelessWidget {
  const _ModeSegmentedBar({
    required this.mode,
    required this.onChanged,
  });

  final MobilePlacesMode mode;
  final ValueChanged<MobilePlacesMode> onChanged;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: palette.pageBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: palette.border),
      ),
      child: Row(
        children: [
          Expanded(
            child: _SegmentButton(
              key: const ValueKey('mobile_places_mode_all'),
              label: 'Tüm Duraklar',
              icon: Icons.location_city_rounded,
              selected: mode == MobilePlacesMode.all,
              onTap: () => onChanged(MobilePlacesMode.all),
            ),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: _SegmentButton(
              key: const ValueKey('mobile_places_mode_nearby'),
              label: 'Yakınımdakiler',
              icon: Icons.my_location_rounded,
              selected: mode == MobilePlacesMode.nearby,
              onTap: () => onChanged(MobilePlacesMode.nearby),
            ),
          ),
        ],
      ),
    );
  }
}

class _SegmentButton extends StatelessWidget {
  const _SegmentButton({
    super.key,
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Material(
      color: selected ? palette.chipSelectedBg : Colors.transparent,
      borderRadius: BorderRadius.circular(9),
      child: InkWell(
        borderRadius: BorderRadius.circular(9),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 16,
                color: selected ? Colors.white : palette.mutedInk,
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12.5,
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

class _FilterPill extends StatelessWidget {
  const _FilterPill({
    required this.label,
    required this.selected,
    required this.color,
    required this.onTap,
    this.category,
  });

  final String label;
  final bool selected;
  final Color color;
  final VoidCallback onTap;
  final PlaceCategory? category;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final iconColor = selected ? Colors.white : palette.readableAccent(color);
    return Material(
      color: selected ? color : palette.pageBg,
      borderRadius: BorderRadius.circular(999),
      child: InkWell(
        borderRadius: BorderRadius.circular(999),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: selected ? color : palette.border,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (category != null) ...[
                CategoryVectorIcon(
                  category: category,
                  size: 14,
                  color: iconColor,
                ),
                const SizedBox(width: 5),
              ],
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: selected ? Colors.white : palette.heading,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MobilePlaceListCard extends StatelessWidget {
  const _MobilePlaceListCard({
    required this.place,
    required this.onTap,
    this.distanceLabel,
    this.walkingLabel,
  });

  final HistoricalPlace place;
  final VoidCallback onTap;
  final String? distanceLabel;
  final String? walkingLabel;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final accent = palette.readableAccent(place.category.color);
    return Material(
      color: palette.cardSurface,
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: palette.border),
          ),
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: SizedBox(
                    width: 72,
                    height: 72,
                    child: MobilePlaceThumbnail(place: place, iconSize: 24),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: palette.chipSelectedBg,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              'Durak ${place.stopNumber}',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              place.category.label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: accent,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        place.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: palette.heading,
                        ),
                      ),
                      const SizedBox(height: 2),
                      if (distanceLabel != null)
                        Text(
                          walkingLabel != null
                              ? '$distanceLabel • $walkingLabel'
                              : distanceLabel!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: palette.accentText,
                          ),
                        )
                      else
                        Text(
                          place.subtitle.isNotEmpty
                              ? place.subtitle
                              : place.yearLabel,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12,
                            color: palette.mutedInk,
                          ),
                        ),
                    ],
                  ),
                ),
                Icon(
                  Icons.chevron_right_rounded,
                  color: palette.mutedInk,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
