import 'package:flutter/material.dart';

import '../../models/admin_models.dart';
import '../../models/historical_place.dart';
import '../../services/admin_api_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/responsive_layout.dart';
import 'admin_place_editor_dialog.dart';

class AdminPlacesTab extends StatefulWidget {
  const AdminPlacesTab({
    super.key,
    required this.apiService,
    required this.cities,
    required this.places,
    required this.isLoading,
    this.initialStatusFilter,
    this.onOpenArStudio,
    required this.onDataChanged,
    required this.onUnauthorized,
  });

  final AdminApiService apiService;
  final List<CityItem> cities;
  final List<AdminPlaceItem> places;
  final bool isLoading;
  final String? initialStatusFilter;
  final void Function(String placeId)? onOpenArStudio;
  final Future<void> Function() onDataChanged;
  final VoidCallback onUnauthorized;

  @override
  State<AdminPlacesTab> createState() => _AdminPlacesTabState();
}

class _AdminPlacesTabState extends State<AdminPlacesTab> {
  String? _statusFilter;
  int? _cityFilter;
  String _searchQuery = '';
  bool _isMutating = false;

  @override
  void initState() {
    super.initState();
    _statusFilter = widget.initialStatusFilter;
  }

  @override
  void didUpdateWidget(covariant AdminPlacesTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialStatusFilter != oldWidget.initialStatusFilter &&
        widget.initialStatusFilter != null) {
      _statusFilter = widget.initialStatusFilter;
    }
  }

  List<AdminPlaceItem> get _filteredPlaces {
    final q = _searchQuery.trim().toLowerCase();
    return widget.places.where((p) {
      if (_statusFilter != null &&
          p.status.toLowerCase() != _statusFilter!.toLowerCase()) {
        return false;
      }
      if (_cityFilter != null && p.cityId != _cityFilter) {
        return false;
      }
      if (q.isNotEmpty) {
        final match = p.name.toLowerCase().contains(q) ||
            p.subtitle.toLowerCase().contains(q) ||
            p.cityName.toLowerCase().contains(q) ||
            (p.submittedByDisplayName?.toLowerCase().contains(q) ?? false);
        if (!match) return false;
      }
      return true;
    }).toList();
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

  Future<void> _openEditor({AdminPlaceItem? place}) async {
    final changed = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => AdminPlaceEditorDialog(
        apiService: widget.apiService,
        cities: widget.cities,
        existingPlace: place,
      ),
    );
    if (changed == true) {
      await widget.onDataChanged();
      _showSnack(
        place == null ? 'Yeni mekan sunucuya eklendi.' : 'Mekan güncellendi.',
      );
    }
  }

  Future<void> _approve(AdminPlaceItem place) async {
    setState(() => _isMutating = true);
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
      if (mounted) setState(() => _isMutating = false);
    }
  }

  Future<void> _reject(AdminPlaceItem place) async {
    final reasonController = TextEditingController();
    final reason = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('"${place.name}" Reddet'),
        content: TextField(
          controller: reasonController,
          maxLines: 3,
          decoration: const InputDecoration(
            labelText: 'Red Gerekçesi *',
            hintText: 'Örn: Koordinat bilgisi hatalı veya kaynak eksik.',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('İptal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.errorRed),
            onPressed: () {
              final text = reasonController.text.trim();
              if (text.isEmpty) return;
              Navigator.of(ctx).pop(text);
            },
            child: const Text('Reddet'),
          ),
        ],
      ),
    );
    reasonController.dispose();

    if (reason == null || reason.isEmpty) return;

    setState(() => _isMutating = true);
    try {
      await widget.apiService.rejectSubmission(place.id, reason: reason);
      await widget.onDataChanged();
      _showSnack('"${place.name}" reddedildi.');
    } on AdminApiException catch (e) {
      if (e.statusCode == 401) {
        widget.onUnauthorized();
        return;
      }
      _showSnack(e.message, isError: true);
    } finally {
      if (mounted) setState(() => _isMutating = false);
    }
  }

  Future<void> _delete(AdminPlaceItem place) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Mekanı Sil'),
        content: Text(
          '"${place.name}" kaydı ve sunucudaki tüm fotoğrafları kalıcı olarak silinecek. Emin misiniz?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.errorRed),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Kalıcı Olarak Sil'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    setState(() => _isMutating = true);
    try {
      await widget.apiService.deletePlace(place.id);
      await widget.onDataChanged();
      _showSnack('"${place.name}" silindi.');
    } on AdminApiException catch (e) {
      if (e.statusCode == 401) {
        widget.onUnauthorized();
        return;
      }
      _showSnack(e.message, isError: true);
    } finally {
      if (mounted) setState(() => _isMutating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final filtered = _filteredPlaces;
    final isMobile = isMobileViewport(context);

    return Padding(
      padding: EdgeInsets.all(isMobile ? 12 : 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Üst araç çubuğu
          Wrap(
            spacing: 12,
            runSpacing: 10,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    'Mekanlar ve Öneriler',
                    style: TextStyle(
                      fontSize: isMobile ? 19 : 22,
                      fontWeight: FontWeight.w800,
                      color: palette.heading,
                    ),
                  ),
                  Chip(label: Text('${filtered.length} kayıt')),
                ],
              ),
              FilledButton.icon(
                onPressed: _isMutating ? null : () => _openEditor(),
                icon: const Icon(Icons.add_rounded, size: 20),
                label: const Text('Yeni Mekan Ekle'),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Filtre satırı
          Wrap(
            spacing: 10,
            runSpacing: 10,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              SizedBox(
                width: isMobile ? double.infinity : 280,
                child: TextField(
                  decoration: const InputDecoration(
                    hintText: 'Mekan, il veya gönderen ara...',
                    prefixIcon: Icon(Icons.search_rounded, size: 20),
                    isDense: true,
                  ),
                  onChanged: (v) => setState(() => _searchQuery = v),
                ),
              ),
              ChoiceChip(
                label: const Text('Tümü'),
                selected: _statusFilter == null,
                onSelected: (_) => setState(() => _statusFilter = null),
              ),
              ChoiceChip(
                label: const Text('Bekleyen'),
                selected: _statusFilter == 'Pending',
                onSelected: (_) => setState(() => _statusFilter = 'Pending'),
              ),
              ChoiceChip(
                label: const Text('Onaylı'),
                selected: _statusFilter == 'Approved',
                onSelected: (_) => setState(() => _statusFilter = 'Approved'),
              ),
              ChoiceChip(
                label: const Text('Reddedilen'),
                selected: _statusFilter == 'Rejected',
                onSelected: (_) => setState(() => _statusFilter = 'Rejected'),
              ),
              SizedBox(
                width: isMobile ? double.infinity : 210,
                child: DropdownButtonFormField<int?>(
                  initialValue: _cityFilter,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'İl Filtresi',
                    isDense: true,
                  ),
                  items: [
                    const DropdownMenuItem<int?>(value: null, child: Text('Tüm İller')),
                    ...widget.cities.map(
                      (c) => DropdownMenuItem<int?>(
                        value: c.id,
                        child: Text('${c.id} - ${c.name}'),
                      ),
                    ),
                  ],
                  onChanged: (v) => setState(() => _cityFilter = v),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          if (widget.isLoading && widget.places.isEmpty)
            const Expanded(child: Center(child: CircularProgressIndicator()))
          else if (filtered.isEmpty)
            Expanded(
              child: Center(
                child: Text(
                  'Seçili filtrelere uygun mekan kaydı bulunamadı.',
                  style: TextStyle(color: palette.mutedInk, fontSize: 15),
                ),
              ),
            )
          else
            Expanded(
              child: ListView.separated(
                itemCount: filtered.length,
                separatorBuilder: (_, _) => const SizedBox(height: 10),
                itemBuilder: (context, index) {
                  final place = filtered[index];
                  return _PlaceAdminCard(
                    place: place,
                    disabled: _isMutating,
                    onEdit: () => _openEditor(place: place),
                    onOpenArStudio: widget.onOpenArStudio == null
                        ? null
                        : () => widget.onOpenArStudio!(place.id),
                    onApprove: () => _approve(place),
                    onReject: () => _reject(place),
                    onDelete: () => _delete(place),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }
}

class _PlaceAdminCard extends StatelessWidget {
  const _PlaceAdminCard({
    required this.place,
    required this.disabled,
    required this.onEdit,
    this.onOpenArStudio,
    required this.onApprove,
    required this.onReject,
    required this.onDelete,
  });

  final AdminPlaceItem place;
  final bool disabled;
  final VoidCallback onEdit;
  final VoidCallback? onOpenArStudio;
  final VoidCallback onApprove;
  final VoidCallback onReject;
  final VoidCallback onDelete;

  Color _statusColor(AppPalette palette) {
    switch (place.status.toLowerCase()) {
      case 'approved':
        return palette.successColor;
      case 'rejected':
        return palette.errorColor;
      default:
        return palette.warningColor;
    }
  }

  String _statusLabel() {
    switch (place.status.toLowerCase()) {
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
    final statusColor = _statusColor(palette);
    final isApproved = place.status.toLowerCase() == 'approved';

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Wrap(
          spacing: 16,
          runSpacing: 12,
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            SizedBox(
              width: 520,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: statusColor.withValues(
                            alpha: palette.isDark ? 0.20 : 0.12,
                          ),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          _statusLabel(),
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: statusColor,
                          ),
                        ),
                      ),
                      Chip(
                        visualDensity: VisualDensity.compact,
                        label: Text('Durak ${place.stopNumber}'),
                      ),
                      Chip(
                        visualDensity: VisualDensity.compact,
                        label: Text(place.cityName),
                      ),
                      Chip(
                        visualDensity: VisualDensity.compact,
                        label: Text(PlaceCategory.fromJson(place.category).label),
                      ),
                      Chip(
                        visualDensity: VisualDensity.compact,
                        label: Text('${place.photos.length} foto'),
                      ),
                      if (place.arAudioTrackId != null ||
                          place.arFocusCueCount > 0)
                        Chip(
                          visualDensity: VisualDensity.compact,
                          avatar: Icon(
                            Icons.spatial_audio_off_rounded,
                            size: 15,
                            color: palette.accentText,
                          ),
                          label: Text(
                            place.arFocusCueCount > 0
                                ? 'AR Ses • ${place.arFocusCueCount} odak'
                                : 'AR Sesli',
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    place.name,
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      color: palette.heading,
                    ),
                  ),
                  if (place.subtitle.isNotEmpty)
                    Text(
                      place.subtitle,
                      style: TextStyle(
                        fontSize: 13,
                        color: palette.mutedInk,
                      ),
                    ),
                  if (place.submittedByDisplayName != null) ...[
                    const SizedBox(height: 4),
                    Text(
                      'Gönderen: ${place.submittedByDisplayName} (${place.submittedByEmail ?? ''})${place.isAnonymous ? ' • Anonim' : ''}',
                      style: TextStyle(
                        fontSize: 12,
                        color: palette.mutedInk,
                      ),
                    ),
                  ],
                  if (place.rejectionReason != null &&
                      place.rejectionReason!.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      'Red Gerekçesi: ${place.rejectionReason}',
                      style: TextStyle(
                        fontSize: 12,
                        color: palette.errorColor,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (!isApproved)
                  FilledButton.icon(
                    onPressed: disabled ? null : onApprove,
                    style: FilledButton.styleFrom(
                      backgroundColor: Colors.green.shade700,
                    ),
                    icon: const Icon(Icons.check_rounded, size: 17),
                    label: const Text('Onayla'),
                  ),
                if (place.status.toLowerCase() != 'rejected')
                  OutlinedButton.icon(
                    onPressed: disabled ? null : onReject,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: palette.warningColor,
                      side: BorderSide(color: palette.warningColor),
                    ),
                    icon: const Icon(Icons.block_rounded, size: 17),
                    label: const Text('Reddet'),
                  ),
                if (onOpenArStudio != null)
                  OutlinedButton.icon(
                    onPressed: disabled ? null : onOpenArStudio,
                    icon: const Icon(Icons.spatial_audio_off_rounded, size: 17),
                    label: const Text('AR Rehber'),
                  ),
                OutlinedButton.icon(
                  onPressed: disabled ? null : onEdit,
                  icon: const Icon(Icons.edit_outlined, size: 17),
                  label: const Text('Düzenle'),
                ),
                IconButton(
                  tooltip: 'Sil',
                  onPressed: disabled ? null : onDelete,
                  icon: Icon(
                    Icons.delete_outline_rounded,
                    color: palette.errorColor,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
