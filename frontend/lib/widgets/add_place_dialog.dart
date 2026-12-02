import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:latlong2/latlong.dart';

import '../models/historical_place.dart';
import '../theme/app_theme.dart';
import 'place_symbol.dart';

/// Haritadan seçilen bir nokta için görsel, yazı, sembol ve sıra bilgisiyle
/// yeni tarihî konum ekleme penceresi.
class AddPlaceDialog extends StatefulWidget {
  const AddPlaceDialog({
    super.key,
    required this.coordinates,
    required this.suggestedStopNumber,
    this.onRepickOnMap,
  });

  final LatLng coordinates;
  final int suggestedStopNumber;
  final VoidCallback? onRepickOnMap;

  @override
  State<AddPlaceDialog> createState() => _AddPlaceDialogState();
}

class _AddPlaceDialogState extends State<AddPlaceDialog> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _subtitleController = TextEditingController();
  late final TextEditingController _stopNumberController;
  final _yearController = TextEditingController();
  final _summaryController = TextEditingController();
  final _historyController = TextEditingController();
  final _culturalNoteController = TextEditingController();
  final _addressController = TextEditingController();
  final _sourcesController = TextEditingController();
  final _photoUrlController = TextEditingController();
  final _photoCaptionController = TextEditingController();

  PlaceCategory _category = PlaceCategory.monument;
  HistoricalEra _era = HistoricalEra.ottoman;
  PlaceSymbolType _symbolType = PlaceSymbolType.trojanHorse;

  final List<PlacePhoto> _photos = [];
  bool _isPickingFiles = false;
  String? _photoFeedback;

  @override
  void initState() {
    super.initState();
    _stopNumberController = TextEditingController(
      text: '${widget.suggestedStopNumber}',
    );
  }

  @override
  void dispose() {
    _nameController.dispose();
    _subtitleController.dispose();
    _stopNumberController.dispose();
    _yearController.dispose();
    _summaryController.dispose();
    _historyController.dispose();
    _culturalNoteController.dispose();
    _addressController.dispose();
    _sourcesController.dispose();
    _photoUrlController.dispose();
    _photoCaptionController.dispose();
    super.dispose();
  }

  String _mimeFromExtension(String? ext) {
    switch ((ext ?? '').toLowerCase()) {
      case 'png':
        return 'image/png';
      case 'webp':
        return 'image/webp';
      case 'gif':
        return 'image/gif';
      default:
        return 'image/jpeg';
    }
  }

  Future<void> _pickLocalImages() async {
    setState(() {
      _isPickingFiles = true;
      _photoFeedback = null;
    });
    try {
      final files = await FilePicker.pickFiles(
        type: FileType.image,
      );
      if (!mounted) return;
      if (files.isEmpty) {
        setState(() => _isPickingFiles = false);
        return;
      }

      var addedCount = 0;
      for (final file in files) {
        final bytes = await file.readAsBytes();
        if (bytes.isEmpty) continue;
        final ext = file.name.contains('.') ? file.name.split('.').last : '';
        final caption = _photoCaptionController.text.trim().isNotEmpty
            ? _photoCaptionController.text.trim()
            : file.name;
        _photos.add(
          PlacePhoto.fromBytes(
            bytes: bytes,
            caption: caption,
            mimeType: _mimeFromExtension(ext),
          ),
        );
        addedCount++;
      }

      setState(() {
        _isPickingFiles = false;
        _photoCaptionController.clear();
        _photoFeedback = addedCount > 0
            ? '$addedCount görsel eklendi.'
            : 'Seçilen dosya okunamadı.';
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isPickingFiles = false;
        _photoFeedback = 'Görsel seçilirken bir hata oluştu.';
      });
    }
  }

  void _addPhotoByUrlOrPath() {
    final path = _photoUrlController.text.trim();
    if (path.isEmpty) return;
    final caption = _photoCaptionController.text.trim().isNotEmpty
        ? _photoCaptionController.text.trim()
        : (_nameController.text.trim().isNotEmpty
            ? '${_nameController.text.trim()} görünümü'
            : 'Konum görseli');

    setState(() {
      _photos.add(PlacePhoto(assetPath: path, caption: caption));
      _photoUrlController.clear();
      _photoCaptionController.clear();
      _photoFeedback = 'Görsel bağlantısı eklendi.';
    });
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;

    final name = _nameController.text.trim();
    final stopNumber =
        int.tryParse(_stopNumberController.text.trim()) ??
        widget.suggestedStopNumber;
    final slug = name
        .toLowerCase()
        .replaceAll('ç', 'c')
        .replaceAll('ğ', 'g')
        .replaceAll('ı', 'i')
        .replaceAll('ö', 'o')
        .replaceAll('ş', 's')
        .replaceAll('ü', 'u')
        .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
        .replaceAll(RegExp(r'^_+|_+$'), '');
    final id =
        'custom_${slug.isEmpty ? 'durak' : slug}_${DateTime.now().millisecondsSinceEpoch}';

    final summary = _summaryController.text.trim().isNotEmpty
        ? _summaryController.text.trim()
        : '$name — Çanakkale haritasına kullanıcı tarafından eklenen tarihî/kültürel durak.';
    final history = _historyController.text.trim().isNotEmpty
        ? _historyController.text.trim()
        : summary;
    final culturalNote = _culturalNoteController.text.trim().isNotEmpty
        ? _culturalNoteController.text.trim()
        : 'Adım Adım Çanakkale projesi kapsamında haritaya eklenmiştir.';
    final sources = _sourcesController.text
        .split('\n')
        .map((line) => line.trim())
        .where((line) => line.isNotEmpty)
        .toList();

    final finalPhotos = _photos.isNotEmpty
        ? List<PlacePhoto>.from(_photos)
        : [
            PlacePhoto(
              assetPath: 'assets/images/${slug.isEmpty ? 'custom' : slug}/1.jpg',
              caption: '$name görünümü',
            ),
          ];

    final newPlace = HistoricalPlace(
      id: id,
      stopNumber: stopNumber,
      name: name,
      subtitle: _subtitleController.text.trim().isNotEmpty
          ? _subtitleController.text.trim()
          : '${_category.label} • ${_era.label}',
      category: _category,
      era: _era,
      yearLabel: _yearController.text.trim().isNotEmpty
          ? _yearController.text.trim()
          : 'Belirtilmedi',
      coordinates: widget.coordinates,
      symbolType: _symbolType,
      imageFolder: 'assets/images/${slug.isEmpty ? 'custom' : slug}/',
      photos: finalPhotos,
      summary: summary,
      history: history,
      culturalNote: culturalNote,
      address: _addressController.text.trim().isNotEmpty
          ? _addressController.text.trim()
          : 'Merkez / Çanakkale',
      sources: sources.isNotEmpty
          ? sources
          : const ['Adım Adım Çanakkale Kullanıcı Girişi'],
      isLocalCustom: true,
    );

    Navigator.of(context).pop(newPlace);
  }

  @override
  Widget build(BuildContext context) {
    final coordText =
        '${widget.coordinates.latitude.toStringAsFixed(5)}° K, '
        '${widget.coordinates.longitude.toStringAsFixed(5)}° D';

    return Dialog(
      backgroundColor: AppColors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: const BorderSide(color: AppColors.border),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 620, maxHeight: 720),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Üst başlık
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 18, 12, 14),
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [AppColors.skyBlue, AppColors.primaryBlue],
                      ),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    alignment: Alignment.center,
                    child: const Icon(
                      Icons.add_location_alt_rounded,
                      color: Colors.white,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Yeni Konum Ekle',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: AppColors.navy,
                          ),
                        ),
                        Text(
                          'Haritadan seçilen noktaya görsel, yazı ve sıra ekleyin',
                          style: TextStyle(
                            fontSize: 12,
                            color: AppColors.mutedInk,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded),
                    tooltip: 'İptal',
                  ),
                ],
              ),
            ),
            const Divider(height: 1, color: AppColors.border),

            // Form içeriği
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(22, 16, 22, 20),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Seçilen koordinat bandı
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.softSky,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: AppColors.primaryBlue.withValues(alpha: 0.3),
                          ),
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.pin_drop_rounded,
                              color: AppColors.primaryBlue,
                              size: 20,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Seçilen Konum: $coordText',
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.navy,
                                ),
                              ),
                            ),
                            if (widget.onRepickOnMap != null)
                              TextButton(
                                onPressed: () {
                                  Navigator.of(context).pop();
                                  widget.onRepickOnMap!();
                                },
                                child: const Text('Değiştir'),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Konum Adı ve Sıra Numarası
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SizedBox(
                            width: 100,
                            child: TextFormField(
                              controller: _stopNumberController,
                              keyboardType: TextInputType.number,
                              inputFormatters: [
                                FilteringTextInputFormatter.digitsOnly,
                              ],
                              decoration: const InputDecoration(
                                labelText: 'Sıra *',
                                hintText: '6',
                              ),
                              validator: (val) {
                                final parsed = int.tryParse(val?.trim() ?? '');
                                if (parsed == null || parsed < 1) {
                                  return '≥ 1';
                                }
                                return null;
                              },
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: TextFormField(
                              controller: _nameController,
                              decoration: const InputDecoration(
                                labelText: 'Konum Adı *',
                                hintText: 'Örn: Çanakkale Şehitler Abidesi',
                              ),
                              validator: (val) {
                                if (val == null || val.trim().isEmpty) {
                                  return 'Lütfen bir konum adı girin';
                                }
                                return null;
                              },
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),

                      // Alt başlık ve Yıl
                      Row(
                        children: [
                          Expanded(
                            flex: 2,
                            child: TextFormField(
                              controller: _subtitleController,
                              decoration: const InputDecoration(
                                labelText: 'Alt Başlık',
                                hintText: 'Örn: Gelibolu • Tarihî Anıt',
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: TextFormField(
                              controller: _yearController,
                              decoration: const InputDecoration(
                                labelText: 'Yıl / Dönem',
                                hintText: 'Örn: 1960',
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),

                      // Kategori ve Tarihsel Dönem
                      Row(
                        children: [
                          Expanded(
                            child: DropdownButtonFormField<PlaceCategory>(
                              initialValue: _category,
                              isExpanded: true,
                              decoration: const InputDecoration(
                                labelText: 'Kategori',
                              ),
                              items: PlaceCategory.values
                                  .map(
                                    (c) => DropdownMenuItem(
                                      value: c,
                                      child: Text(
                                        c.label,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  )
                                  .toList(),
                              onChanged: (val) {
                                if (val != null) {
                                  setState(() => _category = val);
                                }
                              },
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: DropdownButtonFormField<HistoricalEra>(
                              initialValue: _era,
                              isExpanded: true,
                              decoration: const InputDecoration(
                                labelText: 'Tarihsel Dönem',
                              ),
                              items: HistoricalEra.values
                                  .map(
                                    (e) => DropdownMenuItem(
                                      value: e,
                                      child: Text(
                                        e.label,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  )
                                  .toList(),
                              onChanged: (val) {
                                if (val != null) {
                                  setState(() => _era = val);
                                }
                              },
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),

                      // Harita sembolü seçimi
                      const Text(
                        'Harita Sembolü',
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: AppColors.navy,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: PlaceSymbolType.values.map((symbol) {
                          final selected = _symbolType == symbol;
                          return InkWell(
                            borderRadius: BorderRadius.circular(14),
                            onTap: () => setState(() => _symbolType = symbol),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 150),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 8,
                              ),
                              decoration: BoxDecoration(
                                color: selected
                                    ? AppColors.primaryBlue
                                    : AppColors.iceSurface,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: selected
                                      ? AppColors.primaryBlue
                                      : AppColors.border,
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  PlaceSymbol(
                                    type: symbol,
                                    size: 18,
                                    color: selected
                                        ? Colors.white
                                        : AppColors.navy,
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    symbol.label,
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w700,
                                      color: selected
                                          ? Colors.white
                                          : AppColors.ink,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 18),

                      // Görseller bölümü
                      const Text(
                        'Görseller (Birden Fazla Eklenebilir)',
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: AppColors.navy,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: AppColors.iceSurface,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            TextField(
                              controller: _photoCaptionController,
                              decoration: const InputDecoration(
                                labelText: 'Görsel Açıklaması (Opsiyonel)',
                                hintText: 'Örn: Günbatımında anıt görünümü',
                                isDense: true,
                              ),
                            ),
                            const SizedBox(height: 10),
                            Wrap(
                              spacing: 10,
                              runSpacing: 8,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                FilledButton.icon(
                                  onPressed:
                                      _isPickingFiles ? null : _pickLocalImages,
                                  icon: _isPickingFiles
                                      ? const SizedBox(
                                          width: 16,
                                          height: 16,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                            color: Colors.white,
                                          ),
                                        )
                                      : const Icon(
                                          Icons.upload_file_rounded,
                                          size: 18,
                                        ),
                                  label: const Text('Bilgisayardan Görsel Seç'),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            Row(
                              children: [
                                Expanded(
                                  child: TextField(
                                    controller: _photoUrlController,
                                    decoration: const InputDecoration(
                                      hintText:
                                          'veya Görsel URL / assets/images/... yazın',
                                      isDense: true,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                OutlinedButton(
                                  onPressed: _addPhotoByUrlOrPath,
                                  child: const Text('Ekle'),
                                ),
                              ],
                            ),
                            if (_photoFeedback != null) ...[
                              const SizedBox(height: 8),
                              Text(
                                _photoFeedback!,
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.deepBlue,
                                ),
                              ),
                            ],
                            if (_photos.isNotEmpty) ...[
                              const SizedBox(height: 12),
                              SizedBox(
                                height: 84,
                                child: ListView.separated(
                                  scrollDirection: Axis.horizontal,
                                  itemCount: _photos.length,
                                  separatorBuilder: (_, _) =>
                                      const SizedBox(width: 10),
                                  itemBuilder: (context, index) {
                                    final photo = _photos[index];
                                    return _PhotoThumbnailTile(
                                      photo: photo,
                                      onRemove: () => setState(
                                        () => _photos.removeAt(index),
                                      ),
                                    );
                                  },
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Yazılar
                      TextFormField(
                        controller: _summaryController,
                        maxLines: 2,
                        decoration: const InputDecoration(
                          labelText: 'Kısa Özet Yazısı',
                          hintText: 'Konum hakkında 1-2 cümlelik özet...',
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _historyController,
                        maxLines: 3,
                        decoration: const InputDecoration(
                          labelText: 'Tarihçe Metni',
                          hintText: 'Yapının veya bölgenin tarihî geçmişi...',
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _culturalNoteController,
                        maxLines: 2,
                        decoration: const InputDecoration(
                          labelText: 'Sosyal ve Kültürel Not',
                          hintText: 'Kültürel önemi ve ilginç bilgiler...',
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _addressController,
                        decoration: const InputDecoration(
                          labelText: 'Adres / Konum Tarifi',
                          hintText: 'Örn: Eceabat / Çanakkale',
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _sourcesController,
                        maxLines: 2,
                        decoration: const InputDecoration(
                          labelText: 'Kaynakça (Her satıra bir kaynak)',
                          hintText: 'Çanakkale İl Kültür ve Turizm Müdürlüğü',
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),

            // Alt aksiyon butonları
            const Divider(height: 1, color: AppColors.border),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  OutlinedButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('İptal'),
                  ),
                  const SizedBox(width: 10),
                  FilledButton.icon(
                    onPressed: _submit,
                    icon: const Icon(Icons.check_rounded, size: 19),
                    label: const Text('Haritaya Ekle'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PhotoThumbnailTile extends StatelessWidget {
  const _PhotoThumbnailTile({
    required this.photo,
    required this.onRemove,
  });

  final PlacePhoto photo;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    Widget preview;
    if (photo.isDataUri) {
      final bytes = photo.decodeDataUri();
      preview = bytes != null
          ? Image.memory(bytes, fit: BoxFit.cover)
          : const Icon(Icons.image_outlined, color: AppColors.primaryBlue);
    } else if (photo.isNetworkImage) {
      preview = Image.network(
        photo.assetPath,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) =>
            const Icon(Icons.broken_image_outlined, color: AppColors.mutedInk),
      );
    } else {
      preview = Image.asset(
        photo.assetPath,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) =>
            const Icon(Icons.image_outlined, color: AppColors.primaryBlue),
      );
    }

    return Stack(
      clipBehavior: Clip.none,
      children: [
        Container(
          width: 108,
          height: 82,
          decoration: BoxDecoration(
            color: AppColors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.border),
          ),
          clipBehavior: Clip.antiAlias,
          child: preview,
        ),
        Positioned(
          top: -6,
          right: -6,
          child: Material(
            color: AppColors.errorRed,
            shape: const CircleBorder(),
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: onRemove,
              child: const Padding(
                padding: EdgeInsets.all(4),
                child: Icon(Icons.close_rounded, size: 13, color: Colors.white),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
