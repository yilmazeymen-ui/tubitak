import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';

import '../config/map_config.dart';
import '../models/historical_place.dart';
import '../services/location_service.dart';
import '../theme/app_theme.dart';
import 'place_symbol.dart';

/// Kullanıcının konumunu alarak en yakın tarihî konumları mesafe ve
/// tahmini yürüyüş süresiyle listeleyen "Çevreyi Keşfet" penceresi.
class NearbyPlacesDialog extends StatefulWidget {
  const NearbyPlacesDialog({
    super.key,
    required this.places,
    required this.locationService,
    required this.onEnsurePlacesLoaded,
    required this.onSelectPlace,
  });

  final List<HistoricalPlace> places;
  final LocationService locationService;
  final Future<List<HistoricalPlace>> Function() onEnsurePlacesLoaded;
  final void Function(HistoricalPlace place, LatLng? userLocation)
      onSelectPlace;

  @override
  State<NearbyPlacesDialog> createState() => _NearbyPlacesDialogState();
}

class _NearbyPlacesDialogState extends State<NearbyPlacesDialog> {
  bool _isLoading = true;
  String? _errorMessage;
  LatLng? _origin;
  bool _isFallbackOrigin = false;
  List<NearbyPlaceEntry> _nearest = const [];
  List<HistoricalPlace> _loadedPlaces = const [];

  @override
  void initState() {
    super.initState();
    _loadedPlaces = widget.places;
    _discoverNearby();
  }

  Future<void> _discoverNearby({LatLng? overrideOrigin}) async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
      _isFallbackOrigin = overrideOrigin != null;
    });

    try {
      var places = _loadedPlaces;
      if (places.isEmpty) {
        places = await widget.onEnsurePlacesLoaded();
        if (!mounted) return;
        _loadedPlaces = places;
      }

      if (places.isEmpty) {
        setState(() {
          _isLoading = false;
          _errorMessage =
              'Tarihî konum verileri henüz yüklenemedi. Lütfen tekrar deneyin.';
        });
        return;
      }

      final origin =
          overrideOrigin ?? await widget.locationService.getCurrentLocation();
      if (!mounted) return;

      final nearest = LocationService.findNearestPlaces(
        origin: origin,
        places: places,
        limit: 3,
      );

      setState(() {
        _origin = origin;
        _nearest = nearest;
        _isLoading = false;
      });
    } on LocationLookupException catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _errorMessage = e.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _errorMessage = 'Konum bilgisi alınırken beklenmeyen bir hata oluştu.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Dialog(
      backgroundColor: palette.cardSurface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: BorderSide(color: palette.border),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520, maxHeight: 640),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Başlık
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 10, 14),
              child: Row(
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [AppColors.oceanTeal, AppColors.deepBlue],
                      ),
                      borderRadius: BorderRadius.circular(13),
                    ),
                    alignment: Alignment.center,
                    child: const Icon(
                      Icons.my_location_rounded,
                      color: Colors.white,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Çevreyi Keşfet',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: palette.heading,
                          ),
                        ),
                        Text(
                          _isFallbackOrigin
                              ? 'Çanakkale Merkez baz alınarak en yakın duraklar'
                              : 'Konumunuza en yakın tarihî yerler',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: palette.mutedInk,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Kapat',
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
            ),
            Divider(height: 1, color: palette.border),

            // İçerik
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: _buildBody(context),
              ),
            ),

            // Alt aksiyon satırı
            Divider(height: 1, color: palette.border),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  if (!_isLoading)
                    TextButton.icon(
                      onPressed: () => _discoverNearby(),
                      icon: const Icon(Icons.refresh_rounded, size: 18),
                      label: const Text('Konumu Yenile'),
                    )
                  else
                    const SizedBox.shrink(),
                  OutlinedButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('Kapat'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBody(BuildContext context) {
    final palette = context.palette;
    if (_isLoading) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 34),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(color: palette.primary),
            const SizedBox(height: 16),
            Text(
              'Konumunuz belirleniyor...',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: palette.heading,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Çevrenizdeki en yakın tarihî duraklar hesaplanıyor.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13,
                color: palette.mutedInk,
              ),
            ),
          ],
        ),
      );
    }

    if (_errorMessage != null) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: palette.elevatedSurface,
                shape: BoxShape.circle,
              ),
              alignment: Alignment.center,
              child: Icon(
                Icons.location_off_rounded,
                size: 28,
                color: palette.accentText,
              ),
            ),
            const SizedBox(height: 14),
            Text(
              'Konum Bilgisine Ulaşılamadı',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: palette.heading,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              _errorMessage!,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13,
                height: 1.5,
                color: palette.mutedInk,
              ),
            ),
            const SizedBox(height: 18),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              alignment: WrapAlignment.center,
              children: [
                FilledButton.icon(
                  onPressed: () => _discoverNearby(),
                  icon: const Icon(Icons.my_location_rounded, size: 18),
                  label: const Text('Tekrar Dene'),
                ),
                OutlinedButton.icon(
                  onPressed: () => _discoverNearby(
                    overrideOrigin: canakkaleCenter,
                  ),
                  icon: const Icon(Icons.explore_outlined, size: 18),
                  label: const Text('Çanakkale Merkez\'den Hesapla'),
                ),
              ],
            ),
          ],
        ),
      );
    }

    if (_nearest.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 24),
        child: Text(
          'Gösterilecek tarihî konum bulunamadı.',
          textAlign: TextAlign.center,
          style: TextStyle(color: palette.mutedInk),
        ),
      );
    }

    final closest = _nearest.first;
    final others = _nearest.skip(1).toList();
    final mapOrigin = _isFallbackOrigin ? null : _origin;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 1. Öne çıkan en yakın tarihî konum kartı
        _ClosestPlaceCard(
          entry: closest,
          onShowOnMap: () => widget.onSelectPlace(closest.place, mapOrigin),
        ),

        if (others.isNotEmpty) ...[
          const SizedBox(height: 18),
          Text(
            'Yakındaki Diğer Tarihî Duraklar',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w800,
              color: palette.heading,
            ),
          ),
          const SizedBox(height: 8),
          for (var i = 0; i < others.length; i++) ...[
            if (i > 0) const SizedBox(height: 8),
            _SecondaryNearbyTile(
              rank: i + 2,
              entry: others[i],
              onTap: () => widget.onSelectPlace(others[i].place, mapOrigin),
            ),
          ],
        ],
      ],
    );
  }
}

class _ClosestPlaceCard extends StatelessWidget {
  const _ClosestPlaceCard({
    required this.entry,
    required this.onShowOnMap,
  });

  final NearbyPlaceEntry entry;
  final VoidCallback onShowOnMap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final place = entry.place;
    final accent = place.category.color;
    final readableAccent = palette.readableAccent(accent);
    final walkLabel = entry.walkingTimeLabel;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            palette.elevatedSurface.withValues(alpha: palette.isDark ? 0.85 : 0.72),
            palette.cardSurface,
          ],
        ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: readableAccent.withValues(alpha: 0.35),
          width: 1.4,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: palette.chipSelectedBg,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: const Text(
                  'EN YAKIN KONUM',
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.5,
                    color: Colors.white,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: readableAccent.withValues(
                    alpha: palette.isDark ? 0.20 : 0.14,
                  ),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  entry.formattedDistance,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                    color: readableAccent,
                  ),
                ),
              ),
              if (walkLabel != null)
                Text(
                  walkLabel,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: palette.mutedInk,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: accent,
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: PlaceSymbol(
                  type: place.symbolType,
                  size: 22,
                  color: Colors.white,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      place.name,
                      style: TextStyle(
                        fontSize: 17.5,
                        fontWeight: FontWeight.w800,
                        color: palette.heading,
                        height: 1.2,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${place.category.label}${place.yearLabel.isNotEmpty ? ' • ${place.yearLabel}' : ''}',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: readableAccent,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (place.summary.trim().isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              place.summary,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 13,
                height: 1.45,
                color: palette.mutedInk,
              ),
            ),
          ],
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              key: const ValueKey('nearby_show_closest_on_map'),
              onPressed: onShowOnMap,
              icon: const Icon(Icons.map_rounded, size: 18),
              label: const Text('Haritada Göster'),
            ),
          ),
        ],
      ),
    );
  }
}

class _SecondaryNearbyTile extends StatelessWidget {
  const _SecondaryNearbyTile({
    required this.rank,
    required this.entry,
    required this.onTap,
  });

  final int rank;
  final NearbyPlaceEntry entry;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final place = entry.place;
    final accent = place.category.color;
    final walkLabel = entry.walkingTimeLabel;

    return Material(
      color: palette.pageBg,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: palette.border),
          ),
          child: Row(
            children: [
              Container(
                width: 26,
                height: 26,
                decoration: BoxDecoration(
                  color: palette.chipSelectedBg,
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: Text(
                  '$rank',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: accent,
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: PlaceSymbol(
                  type: place.symbolType,
                  size: 17,
                  color: Colors.white,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      place.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: palette.heading,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${place.category.label} • ${entry.formattedDistance}${walkLabel != null ? ' ($walkLabel)' : ''}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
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
    );
  }
}
