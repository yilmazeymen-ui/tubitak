import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../../config/map_config.dart';
import '../../models/admin_models.dart';
import '../../services/admin_api_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/responsive_layout.dart';

class AdminCitiesTab extends StatefulWidget {
  const AdminCitiesTab({
    super.key,
    required this.apiService,
    required this.cities,
    required this.isLoading,
    required this.onDataChanged,
    required this.onUnauthorized,
  });

  final AdminApiService apiService;
  final List<CityItem> cities;
  final bool isLoading;
  final Future<void> Function() onDataChanged;
  final VoidCallback onUnauthorized;

  @override
  State<AdminCitiesTab> createState() => _AdminCitiesTabState();
}

class _AdminCitiesTabState extends State<AdminCitiesTab> {
  String _searchQuery = '';
  bool _onlyWithPlaces = false;

  List<CityItem> get _filteredCities {
    final q = _searchQuery.trim().toLowerCase();
    return widget.cities.where((c) {
      if (_onlyWithPlaces && c.approvedPlaceCount == 0) return false;
      if (q.isNotEmpty) {
        final match = c.name.toLowerCase().contains(q) ||
            c.slug.toLowerCase().contains(q) ||
            '${c.id}'.contains(q);
        if (!match) return false;
      }
      return true;
    }).toList();
  }

  Future<void> _editCity(CityItem city) async {
    final saved = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _EditCityDialog(
        apiService: widget.apiService,
        city: city,
        onUnauthorized: widget.onUnauthorized,
      ),
    );

    if (saved == true) {
      await widget.onDataChanged();
      if (!mounted) return;
      final palette = context.palette;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('${city.name} il bilgileri güncellendi.'),
          backgroundColor: palette.snackBarBg,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final filtered = _filteredCities;
    final isMobile = isMobileViewport(context);

    return Padding(
      padding: EdgeInsets.all(isMobile ? 12 : 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                'Şehirler (81 İl)',
                style: TextStyle(
                  fontSize: isMobile ? 19 : 22,
                  fontWeight: FontWeight.w800,
                  color: palette.heading,
                ),
              ),
              Chip(label: Text('${filtered.length} il')),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 12,
            runSpacing: 10,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              SizedBox(
                width: isMobile ? double.infinity : 280,
                child: TextField(
                  decoration: const InputDecoration(
                    hintText: 'İl adı, plaka veya slug ara...',
                    prefixIcon: Icon(Icons.search_rounded, size: 20),
                    isDense: true,
                  ),
                  onChanged: (v) => setState(() => _searchQuery = v),
                ),
              ),
              FilterChip(
                label: const Text('Yalnızca Mekan İçerenler'),
                selected: _onlyWithPlaces,
                onSelected: (v) => setState(() => _onlyWithPlaces = v),
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (widget.isLoading && widget.cities.isEmpty)
            const Expanded(child: Center(child: CircularProgressIndicator()))
          else
            Expanded(
              child: ListView.separated(
                itemCount: filtered.length,
                separatorBuilder: (_, _) => const SizedBox(height: 8),
                itemBuilder: (context, index) {
                  final city = filtered[index];
                  return Card(
                    child: ListTile(
                      leading: CircleAvatar(
                        backgroundColor: city.approvedPlaceCount > 0
                            ? (palette.isDark
                                ? const Color(0xFF05855C)
                                : AppColors.deepBlue)
                            : palette.elevatedSurface,
                        foregroundColor: city.approvedPlaceCount > 0
                            ? Colors.white
                            : palette.heading,
                        child: Text(
                          '${city.id}',
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      title: Text(
                        city.name,
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          color: palette.heading,
                        ),
                      ),
                      subtitle: Text(
                        'slug: ${city.slug}  •  '
                        '${city.latitude.toStringAsFixed(4)}, ${city.longitude.toStringAsFixed(4)}',
                        style: TextStyle(
                          fontSize: 12.5,
                          color: palette.mutedInk,
                        ),
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Chip(
                            visualDensity: VisualDensity.compact,
                            label: Text('${city.approvedPlaceCount} mekan'),
                          ),
                          const SizedBox(width: 8),
                          OutlinedButton.icon(
                            onPressed: () => _editCity(city),
                            icon: const Icon(Icons.edit_outlined, size: 17),
                            label: const Text('Düzenle'),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }
}

class _EditCityDialog extends StatefulWidget {
  const _EditCityDialog({
    required this.apiService,
    required this.city,
    required this.onUnauthorized,
  });

  final AdminApiService apiService;
  final CityItem city;
  final VoidCallback onUnauthorized;

  @override
  State<_EditCityDialog> createState() => _EditCityDialogState();
}

class _EditCityDialogState extends State<_EditCityDialog> {
  final _formKey = GlobalKey<FormState>();
  final _mapController = MapController();

  late final TextEditingController _nameController;
  late final TextEditingController _slugController;
  late final TextEditingController _latController;
  late final TextEditingController _lngController;

  late LatLng _location;
  bool _isSaving = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _location = LatLng(widget.city.latitude, widget.city.longitude);
    _nameController = TextEditingController(text: widget.city.name);
    _slugController = TextEditingController(text: widget.city.slug);
    _latController = TextEditingController(
      text: widget.city.latitude.toStringAsFixed(6),
    );
    _lngController = TextEditingController(
      text: widget.city.longitude.toStringAsFixed(6),
    );
  }

  @override
  void dispose() {
    _mapController.dispose();
    _nameController.dispose();
    _slugController.dispose();
    _latController.dispose();
    _lngController.dispose();
    super.dispose();
  }

  void _pickPoint(LatLng point) {
    setState(() {
      _location = point;
      _latController.text = point.latitude.toStringAsFixed(6);
      _lngController.text = point.longitude.toStringAsFixed(6);
    });
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final lat = double.tryParse(_latController.text.trim().replaceAll(',', '.'));
    final lng = double.tryParse(_lngController.text.trim().replaceAll(',', '.'));
    if (lat == null || lng == null) {
      setState(() => _errorMessage = 'Geçerli koordinat giriniz.');
      return;
    }

    setState(() {
      _isSaving = true;
      _errorMessage = null;
    });

    try {
      await widget.apiService.updateCity(
        widget.city.id,
        name: _nameController.text.trim(),
        slug: _slugController.text.trim().toLowerCase(),
        latitude: lat,
        longitude: lng,
      );
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } on AdminApiException catch (e) {
      if (!mounted) return;
      if (e.statusCode == 401) {
        Navigator.of(context).pop(false);
        widget.onUnauthorized();
        return;
      }
      setState(() {
        _isSaving = false;
        _errorMessage = e.message;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return Dialog(
      backgroundColor: palette.cardSurface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: palette.border),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: Padding(
          padding: const EdgeInsets.all(22),
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'İl Düzenle (${widget.city.id} - ${widget.city.name})',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: palette.heading,
                  ),
                ),
                const SizedBox(height: 16),
                if (_errorMessage != null) ...[
                  Text(
                    _errorMessage!,
                    style: TextStyle(
                      color: palette.errorColor,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 10),
                ],
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _nameController,
                        decoration: const InputDecoration(labelText: 'İl Adı *'),
                        validator: (v) =>
                            (v == null || v.trim().isEmpty) ? 'Zorunlu' : null,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextFormField(
                        controller: _slugController,
                        decoration: const InputDecoration(labelText: 'Slug *'),
                        validator: (v) =>
                            (v == null || v.trim().isEmpty) ? 'Zorunlu' : null,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _latController,
                        decoration: const InputDecoration(labelText: 'Enlem *'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextFormField(
                        controller: _lngController,
                        decoration: const InputDecoration(labelText: 'Boylam *'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: SizedBox(
                    height: 200,
                    child: FlutterMap(
                      mapController: _mapController,
                      options: MapOptions(
                        initialCenter: _location,
                        initialZoom: 8.5,
                        onTap: (_, pt) => _pickPoint(pt),
                      ),
                      children: [
                        TileLayer(
                          urlTemplate: resolveMapTileUrl(
                            isSatellite: false,
                            isDarkMode: palette.isDark,
                          ),
                          tileBuilder: resolveMapTileBuilder(
                            isSatellite: false,
                            isDarkMode: palette.isDark,
                          ),
                          userAgentPackageName: 'tr.tubitak.adim_adim_canakkale',
                        ),
                        MarkerLayer(
                          markers: [
                            Marker(
                              point: _location,
                              width: 38,
                              height: 38,
                              child: Icon(
                                Icons.location_pin,
                                color: palette.errorColor,
                                size: 38,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    OutlinedButton(
                      onPressed: _isSaving ? null : () => Navigator.of(context).pop(false),
                      child: const Text('İptal'),
                    ),
                    const SizedBox(width: 10),
                    FilledButton.icon(
                      onPressed: _isSaving ? null : _save,
                      icon: const Icon(Icons.save_rounded, size: 18),
                      label: Text(_isSaving ? 'Kaydediliyor...' : 'Kaydet'),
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
}
