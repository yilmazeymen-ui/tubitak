import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../../config/map_config.dart';
import '../../models/admin_models.dart';
import '../../models/historical_place.dart';
import '../../services/admin_api_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/place_symbol.dart';
import 'admin_place_editor_dialog.dart';

enum _AdminMapMode { browse, addPlace, moveSelected }

class AdminMapTab extends StatefulWidget {
  const AdminMapTab({
    super.key,
    required this.apiService,
    required this.cities,
    required this.places,
    required this.isLoading,
    required this.onDataChanged,
    required this.onUnauthorized,
  });

  final AdminApiService apiService;
  final List<CityItem> cities;
  final List<AdminPlaceItem> places;
  final bool isLoading;
  final Future<void> Function() onDataChanged;
  final VoidCallback onUnauthorized;

  @override
  State<AdminMapTab> createState() => _AdminMapTabState();
}

class _AdminMapTabState extends State<AdminMapTab> {
  final MapController _mapController = MapController();

  bool _isSatellite = true;
  String? _statusFilter;
  int? _cityFilter;

  _AdminMapMode _mode = _AdminMapMode.browse;
  String? _selectedPlaceId;
  LatLng? _draftMoveLocation;
  bool _isSaving = false;

  AdminPlaceItem? get _selectedPlace {
    if (_selectedPlaceId == null) return null;
    for (final p in widget.places) {
      if (p.id == _selectedPlaceId) return p;
    }
    return null;
  }

  List<AdminPlaceItem> get _filteredPlaces {
    return widget.places.where((p) {
      if (_statusFilter != null &&
          p.status.toLowerCase() != _statusFilter!.toLowerCase()) {
        return false;
      }
      if (_cityFilter != null && p.cityId != _cityFilter) {
        return false;
      }
      return true;
    }).toList();
  }

  String _tileUrl(bool isDarkMode) => resolveMapTileUrl(
        isSatellite: _isSatellite,
        isDarkMode: isDarkMode,
      );

  @override
  void dispose() {
    _mapController.dispose();
    super.dispose();
  }

  void _showSnack(String message, {bool isError = false}) {
    if (!mounted) return;
    final palette = context.palette;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? AppColors.errorRed : palette.snackBarBg,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  void _focusCity(int? cityId) {
    setState(() => _cityFilter = cityId);
    if (cityId == null) return;
    for (final c in widget.cities) {
      if (c.id == cityId) {
        _mapController.move(LatLng(c.latitude, c.longitude), 13.5);
        break;
      }
    }
  }

  Future<void> _onMapTap(LatLng point) async {
    if (_mode == _AdminMapMode.addPlace) {
      setState(() => _mode = _AdminMapMode.browse);
      final created = await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (_) => AdminPlaceEditorDialog(
          apiService: widget.apiService,
          cities: widget.cities,
          initialCoordinates: point,
          initialCityId: _cityFilter,
        ),
      );
      if (created == true) {
        await widget.onDataChanged();
        _showSnack('Yeni mekan haritadan sunucuya eklendi.');
      }
      return;
    }

    if (_mode == _AdminMapMode.moveSelected && _selectedPlace != null) {
      setState(() => _draftMoveLocation = point);
      return;
    }

    if (_selectedPlaceId != null) {
      setState(() {
        _selectedPlaceId = null;
        _draftMoveLocation = null;
      });
    }
  }

  Future<void> _saveRelocatedPlace() async {
    final place = _selectedPlace;
    final newPoint = _draftMoveLocation;
    if (place == null || newPoint == null) return;

    setState(() => _isSaving = true);
    try {
      await widget.apiService.updatePlace(place.id, {
        'cityId': place.cityId,
        'name': place.name,
        'subtitle': place.subtitle,
        'category': place.category,
        'era': place.era,
        'yearLabel': place.yearLabel,
        'latitude': newPoint.latitude,
        'longitude': newPoint.longitude,
        'symbolType': place.symbolType,
        'summary': place.summary,
        'history': place.history,
        'culturalNote': place.culturalNote,
        'address': place.address,
        'isAnonymous': place.isAnonymous,
        'stopNumber': place.stopNumber,
        'status': place.status,
        'sources': place.sources,
      });
      await widget.onDataChanged();
      if (!mounted) return;
      setState(() {
        _mode = _AdminMapMode.browse;
        _draftMoveLocation = null;
        _isSaving = false;
      });
      _showSnack('"${place.name}" yeni konumu sunucuya kaydedildi.');
    } on AdminApiException catch (e) {
      if (!mounted) return;
      setState(() => _isSaving = false);
      if (e.statusCode == 401) {
        widget.onUnauthorized();
        return;
      }
      _showSnack(e.message, isError: true);
    } catch (_) {
      if (!mounted) return;
      setState(() => _isSaving = false);
      _showSnack('Konum kaydedilirken beklenmeyen bir hata oluştu.', isError: true);
    }
  }

  Future<void> _openFullEditor(AdminPlaceItem place) async {
    final saved = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => AdminPlaceEditorDialog(
        apiService: widget.apiService,
        cities: widget.cities,
        existingPlace: place,
        initialCoordinates: _draftMoveLocation,
      ),
    );
    if (saved == true) {
      setState(() {
        _mode = _AdminMapMode.browse;
        _draftMoveLocation = null;
      });
      await widget.onDataChanged();
      _showSnack('"${place.name}" güncellendi.');
    }
  }

  Future<void> _approvePlace(AdminPlaceItem place) async {
    setState(() => _isSaving = true);
    try {
      await widget.apiService.approveSubmission(place.id);
      await widget.onDataChanged();
      _showSnack('"${place.name}" onaylandı.');
    } on AdminApiException catch (e) {
      if (e.statusCode == 401) {
        widget.onUnauthorized();
        return;
      }
      _showSnack(e.message, isError: true);
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _deletePlace(AdminPlaceItem place) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Mekanı Sil'),
        content: Text(
          '"${place.name}" kaydı ve tüm fotoğrafları sunucudan kalıcı olarak silinecek. Emin misiniz?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.errorRed),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Sil'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    setState(() => _isSaving = true);
    try {
      await widget.apiService.deletePlace(place.id);
      if (!mounted) return;
      setState(() {
        _selectedPlaceId = null;
        _draftMoveLocation = null;
        _mode = _AdminMapMode.browse;
      });
      await widget.onDataChanged();
      _showSnack('"${place.name}" silindi.');
    } on AdminApiException catch (e) {
      if (e.statusCode == 401) {
        widget.onUnauthorized();
        return;
      }
      _showSnack(e.message, isError: true);
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Color _statusColor(String status, AppPalette palette) {
    switch (status.toLowerCase()) {
      case 'approved':
        return palette.successColor;
      case 'rejected':
        return palette.errorColor;
      default:
        return palette.warningColor;
    }
  }

  Color _markerBadgeColor(String status) {
    switch (status.toLowerCase()) {
      case 'approved':
        return Colors.green.shade700;
      case 'rejected':
        return AppColors.errorRed;
      default:
        return Colors.orange.shade800;
    }
  }

  String _statusLabel(String status) {
    switch (status.toLowerCase()) {
      case 'approved':
        return 'Onaylı';
      case 'rejected':
        return 'Reddedildi';
      default:
        return 'Bekliyor';
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final visiblePlaces = _filteredPlaces;
    final selected = _selectedPlace;
    final isWide = MediaQuery.sizeOf(context).width >= 960;

    return Stack(
      children: [
        // 1. Etkileşimli Harita
        MouseRegion(
          cursor: _mode != _AdminMapMode.browse
              ? SystemMouseCursors.precise
              : MouseCursor.defer,
          child: FlutterMap(
            mapController: _mapController,
            options: MapOptions(
              initialCenter: const LatLng(40.1494, 26.4036),
              initialZoom: 14.5,
              minZoom: 5.5,
              maxZoom: 19.0,
              onTap: (_, point) => _onMapTap(point),
            ),
            children: [
              TileLayer(
                key: ValueKey('${_isSatellite}_${palette.isDark}'),
                urlTemplate: _tileUrl(palette.isDark),
                tileBuilder: resolveMapTileBuilder(
                  isSatellite: _isSatellite,
                  isDarkMode: palette.isDark,
                ),
                userAgentPackageName: 'tr.tubitak.adim_adim_canakkale',
                maxNativeZoom: 19,
              ),
              MarkerLayer(
                markers: [
                  ...visiblePlaces.map((place) {
                    final isSelected = selected?.id == place.id;
                    final point = (isSelected && _draftMoveLocation != null)
                        ? _draftMoveLocation!
                        : LatLng(place.latitude, place.longitude);
                    final color = _markerBadgeColor(place.status);
                    return Marker(
                      point: point,
                      width: 150,
                      height: 76,
                      alignment: Alignment.center,
                      child: GestureDetector(
                        onTap: () {
                          if (_mode == _AdminMapMode.addPlace) {
                            _onMapTap(point);
                            return;
                          }
                          setState(() {
                            _selectedPlaceId = place.id;
                            _draftMoveLocation = null;
                            _mode = _AdminMapMode.browse;
                          });
                          _mapController.move(
                            point,
                            _mapController.camera.zoom < 15.5
                                ? 16.0
                                : _mapController.camera.zoom,
                          );
                        },
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            AnimatedContainer(
                              duration: const Duration(milliseconds: 160),
                              width: isSelected ? 44 : 36,
                              height: isSelected ? 44 : 36,
                              decoration: BoxDecoration(
                                color: isSelected ? AppColors.primaryBlue : color,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: Colors.white,
                                  width: isSelected ? 3 : 2,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withValues(alpha: 0.3),
                                    blurRadius: isSelected ? 12 : 6,
                                  ),
                                ],
                              ),
                              alignment: Alignment.center,
                              child: PlaceSymbol(
                                type: PlaceSymbolType.fromJson(place.symbolType),
                                size: isSelected ? 22 : 18,
                                color: Colors.white,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: isSelected
                                    ? AppColors.navy
                                    : palette.cardSurface.withValues(alpha: 0.94),
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                  color: isSelected
                                      ? AppColors.skyBlue
                                      : _statusColor(place.status, palette),
                                ),
                              ),
                              child: Text(
                                '${place.stopNumber}. ${place.name}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700,
                                  color: isSelected
                                      ? Colors.white
                                      : palette.heading,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }),
                ],
              ),
            ],
          ),
        ),

        // 2. Üst Sol Araç Çubuğu
        Positioned(
          top: 14,
          left: 14,
          right: isWide && selected != null ? 390 : 14,
          child: Card(
            elevation: 6,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: Wrap(
                spacing: 10,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  SizedBox(
                    width: 190,
                    child: DropdownButtonFormField<int?>(
                      initialValue: _cityFilter,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'İl Seç / Git',
                        isDense: true,
                      ),
                      items: [
                        const DropdownMenuItem<int?>(
                          value: null,
                          child: Text('Tüm İller'),
                        ),
                        ...widget.cities.map(
                          (c) => DropdownMenuItem<int?>(
                            value: c.id,
                            child: Text('${c.id} - ${c.name}'),
                          ),
                        ),
                      ],
                      onChanged: _focusCity,
                    ),
                  ),
                  SizedBox(
                    width: 145,
                    child: DropdownButtonFormField<String?>(
                      initialValue: _statusFilter,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Durum',
                        isDense: true,
                      ),
                      items: const [
                        DropdownMenuItem<String?>(value: null, child: Text('Tümü')),
                        DropdownMenuItem<String?>(value: 'Approved', child: Text('Onaylı')),
                        DropdownMenuItem<String?>(value: 'Pending', child: Text('Bekleyen')),
                        DropdownMenuItem<String?>(value: 'Rejected', child: Text('Reddedilen')),
                      ],
                      onChanged: (v) => setState(() => _statusFilter = v),
                    ),
                  ),
                  FilledButton.icon(
                    onPressed: _isSaving
                        ? null
                        : () => setState(() {
                              _draftMoveLocation = null;
                              _mode = _mode == _AdminMapMode.addPlace
                                  ? _AdminMapMode.browse
                                  : _AdminMapMode.addPlace;
                            }),
                    style: FilledButton.styleFrom(
                      backgroundColor: _mode == _AdminMapMode.addPlace
                          ? Colors.orange.shade800
                          : AppColors.primaryBlue,
                    ),
                    icon: Icon(
                      _mode == _AdminMapMode.addPlace
                          ? Icons.close_rounded
                          : Icons.add_location_alt_rounded,
                      size: 18,
                    ),
                    label: Text(
                      _mode == _AdminMapMode.addPlace
                          ? 'Eklemeyi İptal Et'
                          : 'Haritadan Ekle',
                    ),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => setState(() => _isSatellite = !_isSatellite),
                    icon: Icon(
                      _isSatellite ? Icons.map_outlined : Icons.satellite_alt_rounded,
                      size: 18,
                    ),
                    label: Text(_isSatellite ? 'Sokak' : 'Uydu'),
                  ),
                  Chip(label: Text('${visiblePlaces.length} nokta')),
                ],
              ),
            ),
          ),
        ),

        // 3. Aktif Mod Bilgi Bandı
        if (_mode != _AdminMapMode.browse)
          Positioned(
            bottom: 18,
            left: 18,
            child: Material(
              color: _mode == _AdminMapMode.addPlace
                  ? AppColors.primaryBlue
                  : Colors.orange.shade800,
              elevation: 8,
              borderRadius: BorderRadius.circular(999),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.touch_app_rounded, color: Colors.white, size: 19),
                    const SizedBox(width: 8),
                    Text(
                      _mode == _AdminMapMode.addPlace
                          ? 'Yeni mekan eklemek için haritada bir noktaya tıklayın'
                          : 'Seçili mekanı taşımak için haritada yeni noktaya tıklayın',
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),

        // 4. Seçili Mekan Düzenleme Yan Paneli
        if (selected != null)
          Positioned(
            top: isWide ? 14 : null,
            right: 14,
            bottom: 14,
            left: isWide ? null : 14,
            width: isWide ? 364 : null,
            child: Card(
              elevation: 10,
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: _statusColor(selected.status, palette)
                                  .withValues(
                                    alpha: palette.isDark ? 0.20 : 0.12,
                                  ),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              _statusLabel(selected.status),
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: _statusColor(selected.status, palette),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Chip(
                            visualDensity: VisualDensity.compact,
                            label: Text('Durak ${selected.stopNumber}'),
                          ),
                          const Spacer(),
                          IconButton(
                            onPressed: () => setState(() {
                              _selectedPlaceId = null;
                              _draftMoveLocation = null;
                              _mode = _AdminMapMode.browse;
                            }),
                            icon: const Icon(Icons.close_rounded),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        selected.name,
                        style: TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.w800,
                          color: palette.heading,
                        ),
                      ),
                      if (selected.subtitle.isNotEmpty)
                        Text(
                          selected.subtitle,
                          style: TextStyle(
                            fontSize: 13,
                            color: palette.mutedInk,
                          ),
                        ),
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: palette.isDark
                              ? palette.elevatedSurface
                              : palette.pageBg,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: palette.border),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'İl: ${selected.cityName} • ${selected.photos.length} fotoğraf',
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: palette.heading,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              _draftMoveLocation != null
                                  ? 'Yeni Konum: ${_draftMoveLocation!.latitude.toStringAsFixed(6)}, ${_draftMoveLocation!.longitude.toStringAsFixed(6)}'
                                  : 'Konum: ${selected.latitude.toStringAsFixed(6)}, ${selected.longitude.toStringAsFixed(6)}',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: _draftMoveLocation != null
                                    ? palette.warningColor
                                    : palette.mutedInk,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),

                      // Konum Taşıma Kontrolleri
                      if (_mode == _AdminMapMode.moveSelected) ...[
                        if (_draftMoveLocation != null)
                          FilledButton.icon(
                            onPressed: _isSaving ? null : _saveRelocatedPlace,
                            style: FilledButton.styleFrom(
                              backgroundColor: Colors.green.shade700,
                            ),
                            icon: _isSaving
                                ? const SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  )
                                : const Icon(Icons.save_rounded, size: 18),
                            label: const Text('Yeni Konumu Sunucuya Kaydet'),
                          ),
                        const SizedBox(height: 8),
                        OutlinedButton.icon(
                          onPressed: _isSaving
                              ? null
                              : () => setState(() {
                                    _mode = _AdminMapMode.browse;
                                    _draftMoveLocation = null;
                                  }),
                          icon: const Icon(Icons.close_rounded, size: 18),
                          label: const Text('Taşımayı İptal Et'),
                        ),
                      ] else ...[
                        FilledButton.icon(
                          onPressed: _isSaving
                              ? null
                              : () => _openFullEditor(selected),
                          icon: const Icon(Icons.edit_rounded, size: 18),
                          label: const Text('Tüm Bilgileri ve Fotoğrafları Düzenle'),
                        ),
                        const SizedBox(height: 8),
                        OutlinedButton.icon(
                          onPressed: _isSaving
                              ? null
                              : () => setState(() {
                                    _mode = _AdminMapMode.moveSelected;
                                    _draftMoveLocation = null;
                                  }),
                          icon: const Icon(Icons.open_with_rounded, size: 18),
                          label: const Text('Konumu Haritada Taşı'),
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            if (selected.status.toLowerCase() != 'approved')
                              Expanded(
                                child: OutlinedButton.icon(
                                  onPressed: _isSaving
                                      ? null
                                      : () => _approvePlace(selected),
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: palette.successColor,
                                    side: BorderSide(color: palette.successColor),
                                  ),
                                  icon: const Icon(Icons.check_rounded, size: 17),
                                  label: const Text('Onayla'),
                                ),
                              ),
                            if (selected.status.toLowerCase() != 'approved')
                              const SizedBox(width: 8),
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: _isSaving
                                    ? null
                                    : () => _deletePlace(selected),
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: palette.errorColor,
                                  side: BorderSide(color: palette.errorColor),
                                ),
                                icon: const Icon(Icons.delete_outline_rounded, size: 17),
                                label: const Text('Sil'),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
