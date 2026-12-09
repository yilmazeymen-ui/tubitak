import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../../config/map_config.dart';
import '../../models/admin_models.dart';
import '../../models/historical_place.dart';
import '../../services/admin_api_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/responsive_layout.dart';
import '../../widgets/place_symbol.dart';

class AdminPlaceEditorDialog extends StatefulWidget {
  const AdminPlaceEditorDialog({
    super.key,
    required this.apiService,
    required this.cities,
    this.existingPlace,
    this.initialCoordinates,
    this.initialCityId,
  });

  final AdminApiService apiService;
  final List<CityItem> cities;
  final AdminPlaceItem? existingPlace;
  final LatLng? initialCoordinates;
  final int? initialCityId;

  @override
  State<AdminPlaceEditorDialog> createState() => _AdminPlaceEditorDialogState();
}

class _AdminPlaceEditorDialogState extends State<AdminPlaceEditorDialog> {
  final _formKey = GlobalKey<FormState>();
  final _mapController = MapController();

  late final TextEditingController _nameController;
  late final TextEditingController _subtitleController;
  late final TextEditingController _stopNumberController;
  late final TextEditingController _yearLabelController;
  late final TextEditingController _latController;
  late final TextEditingController _lngController;
  late final TextEditingController _arHeightController;
  late final TextEditingController _summaryController;
  late final TextEditingController _historyController;
  late final TextEditingController _culturalNoteController;
  late final TextEditingController _addressController;
  late final TextEditingController _sourcesController;

  final _externalPhotoUrlController = TextEditingController();
  final _photoCaptionController = TextEditingController();
  final _externalVideoUrlController = TextEditingController();
  final _videoTitleController = TextEditingController();
  final _videoCaptionController = TextEditingController();

  late int _cityId;
  late String _category;
  late String _era;
  late String _symbolType;
  late String _status;
  late bool _isAnonymous;

  late LatLng _selectedLocation;
  late List<AdminPhotoItem> _serverPhotos;
  late List<AdminVideoItem> _serverVideos;
  final List<PhotoUploadPayload> _queuedUploads = [];
  final List<Map<String, String>> _queuedExternalPhotos = [];
  final List<VideoUploadPayload> _queuedVideoUploads = [];
  final List<Map<String, String>> _queuedExternalVideos = [];
  PhotoPeriod _newPhotoPeriod = PhotoPeriod.old;

  bool _isSaving = false;
  bool _isPhotoBusy = false;
  bool _isVideoBusy = false;
  bool _hasMediaChanged = false;
  String? _errorMessage;
  String? _photoFeedback;
  bool _photoFeedbackIsError = false;
  String? _videoFeedback;
  bool _videoFeedbackIsError = false;

  bool get _isEditing => widget.existingPlace != null;

  @override
  void initState() {
    super.initState();
    final p = widget.existingPlace;
    _cityId = p?.cityId ??
        widget.initialCityId ??
        (widget.cities.any((c) => c.id == 17)
            ? 17
            : (widget.cities.isNotEmpty ? widget.cities.first.id : 17));
    _category = p != null
        ? PlaceCategory.fromJson(p.category).name
        : PlaceCategory.monument.name;
    _era = p?.era ?? HistoricalEra.ottoman.name;
    _symbolType = p?.symbolType ?? PlaceSymbolType.trojanHorse.name;
    _status = p?.status ?? 'Approved';
    _isAnonymous = p?.isAnonymous ?? false;

    final defaultCity = _findCity(_cityId);
    _selectedLocation = widget.initialCoordinates ??
        LatLng(
          p?.latitude ?? defaultCity?.latitude ?? 40.1494,
          p?.longitude ?? defaultCity?.longitude ?? 26.4036,
        );

    _nameController = TextEditingController(text: p?.name ?? '');
    _subtitleController = TextEditingController(text: p?.subtitle ?? '');
    _stopNumberController = TextEditingController(
      text: p != null ? '${p.stopNumber}' : '',
    );
    _yearLabelController = TextEditingController(text: p?.yearLabel ?? '');
    _latController = TextEditingController(
      text: _selectedLocation.latitude.toStringAsFixed(6),
    );
    _lngController = TextEditingController(
      text: _selectedLocation.longitude.toStringAsFixed(6),
    );
    _arHeightController = TextEditingController(
      text: (p?.arHeightMeters ?? 2.0).toStringAsFixed(1),
    );
    _summaryController = TextEditingController(text: p?.summary ?? '');
    _historyController = TextEditingController(text: p?.history ?? '');
    _culturalNoteController = TextEditingController(text: p?.culturalNote ?? '');
    _addressController = TextEditingController(text: p?.address ?? '');
    _sourcesController = TextEditingController(
      text: p?.sources.join('\n') ?? '',
    );

    _serverPhotos = List<AdminPhotoItem>.from(p?.photos ?? const []);
    _serverVideos = List<AdminVideoItem>.from(p?.videos ?? const []);
  }

  CityItem? _findCity(int id) {
    for (final c in widget.cities) {
      if (c.id == id) return c;
    }
    return null;
  }

  @override
  void dispose() {
    _mapController.dispose();
    _nameController.dispose();
    _subtitleController.dispose();
    _stopNumberController.dispose();
    _yearLabelController.dispose();
    _latController.dispose();
    _lngController.dispose();
    _arHeightController.dispose();
    _summaryController.dispose();
    _historyController.dispose();
    _culturalNoteController.dispose();
    _addressController.dispose();
    _sourcesController.dispose();
    _externalPhotoUrlController.dispose();
    _photoCaptionController.dispose();
    _externalVideoUrlController.dispose();
    _videoTitleController.dispose();
    _videoCaptionController.dispose();
    super.dispose();
  }

  void _updateCoordinates(LatLng point, {bool moveMap = false}) {
    setState(() {
      _selectedLocation = point;
      _latController.text = point.latitude.toStringAsFixed(6);
      _lngController.text = point.longitude.toStringAsFixed(6);
    });
    if (moveMap) {
      _mapController.move(point, 12.5);
    }
  }

  void _syncMapFromInputs() {
    final lat = double.tryParse(_latController.text.trim().replaceAll(',', '.'));
    final lng = double.tryParse(_lngController.text.trim().replaceAll(',', '.'));
    if (lat != null && lng != null && lat >= -90 && lat <= 90 && lng >= -180 && lng <= 180) {
      final pt = LatLng(lat, lng);
      setState(() => _selectedLocation = pt);
      _mapController.move(pt, _mapController.camera.zoom);
    }
  }

  Future<void> _pickAndUploadPhotos() async {
    setState(() {
      _isPhotoBusy = true;
      _errorMessage = null;
      _photoFeedback = null;
      _photoFeedbackIsError = false;
    });
    try {
      final files = await FilePicker.pickFiles(type: FileType.image);
      if (!mounted) return;
      if (files.isEmpty) {
        setState(() => _isPhotoBusy = false);
        return;
      }

      final taggedCaption = PlacePhoto.applyPeriodTag(
        _photoCaptionController.text.trim(),
        _newPhotoPeriod,
      );
      final payloads = <PhotoUploadPayload>[];
      for (final file in files) {
        final bytes = await file.readAsBytes();
        if (bytes.isEmpty) continue;
        payloads.add(
          PhotoUploadPayload(
            bytes: bytes,
            filename: file.name,
            caption: taggedCaption,
          ),
        );
      }

      if (payloads.isEmpty) {
        setState(() {
          _isPhotoBusy = false;
          _photoFeedback = 'Seçilen görsel dosyası okunamadı veya boş.';
          _photoFeedbackIsError = true;
        });
        return;
      }

      if (_isEditing) {
        final uploaded = await widget.apiService.uploadPhotos(
          widget.existingPlace!.id,
          payloads,
        );
        if (!mounted) return;
        setState(() {
          _serverPhotos = [..._serverPhotos, ...uploaded];
          _photoCaptionController.clear();
          _hasMediaChanged = true;
          _isPhotoBusy = false;
          _photoFeedback = '${uploaded.length} fotoğraf sunucuya yüklendi.';
          _photoFeedbackIsError = false;
        });
      } else {
        setState(() {
          _queuedUploads.addAll(payloads);
          _photoCaptionController.clear();
          _isPhotoBusy = false;
          _photoFeedback = '${payloads.length} fotoğraf kuyruğa eklendi.';
          _photoFeedbackIsError = false;
        });
      }
    } on AdminApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _isPhotoBusy = false;
        _photoFeedback = e.message;
        _photoFeedbackIsError = true;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isPhotoBusy = false;
        _photoFeedback = 'Görsel seçilirken veya yüklenirken hata oluştu.';
        _photoFeedbackIsError = true;
      });
    }
  }

  Future<void> _addExternalPhotoUrl() async {
    final url = _externalPhotoUrlController.text.trim();
    if (url.isEmpty) return;

    setState(() {
      _isPhotoBusy = true;
      _errorMessage = null;
      _photoFeedback = null;
      _photoFeedbackIsError = false;
    });

    try {
      final taggedCaption = PlacePhoto.applyPeriodTag(
        _photoCaptionController.text.trim(),
        _newPhotoPeriod,
      );
      if (_isEditing) {
        final created = await widget.apiService.addExternalPhoto(
          widget.existingPlace!.id,
          url: url,
          caption: taggedCaption,
        );
        if (!mounted) return;
        setState(() {
          _serverPhotos = [..._serverPhotos, created];
          _externalPhotoUrlController.clear();
          _photoCaptionController.clear();
          _hasMediaChanged = true;
          _isPhotoBusy = false;
          _photoFeedback = 'Harici fotoğraf eklendi.';
          _photoFeedbackIsError = false;
        });
      } else {
        setState(() {
          _queuedExternalPhotos.add({
            'url': url,
            'caption': taggedCaption,
          });
          _externalPhotoUrlController.clear();
          _photoCaptionController.clear();
          _isPhotoBusy = false;
          _photoFeedback = 'Harici fotoğraf kuyruğa eklendi.';
          _photoFeedbackIsError = false;
        });
      }
    } on AdminApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _isPhotoBusy = false;
        _photoFeedback = e.message;
        _photoFeedbackIsError = true;
      });
    }
  }

  Future<void> _editServerPhoto(AdminPhotoItem photo) async {
    final captionCtrl = TextEditingController(
      text: PlacePhoto.stripPeriodTag(photo.caption),
    );
    final orderCtrl = TextEditingController(text: '${photo.sortOrder}');
    var selectedPeriod = PlacePhoto.resolvePeriod(
      assetPath: photo.assetPath,
      caption: photo.caption,
    );
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Fotoğraf Bilgilerini Düzenle'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Görsel Dönemi',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: ctx.palette.heading,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: [
                  ChoiceChip(
                    selected: selectedPeriod == PhotoPeriod.old,
                    label: const Text('Eski (Arşiv)'),
                    onSelected: (_) =>
                        setDialogState(() => selectedPeriod = PhotoPeriod.old),
                  ),
                  ChoiceChip(
                    selected: selectedPeriod == PhotoPeriod.current,
                    label: const Text('Yeni (Günümüz)'),
                    onSelected: (_) => setDialogState(
                      () => selectedPeriod = PhotoPeriod.current,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              TextField(
                controller: captionCtrl,
                decoration: const InputDecoration(labelText: 'Açıklama'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: orderCtrl,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: const InputDecoration(labelText: 'Sıra No'),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('İptal'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Kaydet'),
            ),
          ],
        ),
      ),
    );

    if (confirmed != true || !mounted) return;

    setState(() {
      _isPhotoBusy = true;
      _errorMessage = null;
    });
    try {
      final updated = await widget.apiService.updatePhoto(
        widget.existingPlace!.id,
        photo.id,
        caption: PlacePhoto.applyPeriodTag(
          captionCtrl.text.trim(),
          selectedPeriod,
        ),
        sortOrder: int.tryParse(orderCtrl.text.trim()),
      );
      if (!mounted) return;
      setState(() {
        _serverPhotos = _serverPhotos
            .map((p) => p.id == updated.id ? updated : p)
            .toList()
          ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
        _hasMediaChanged = true;
        _isPhotoBusy = false;
      });
    } on AdminApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _isPhotoBusy = false;
        _photoFeedback = e.message;
        _photoFeedbackIsError = true;
      });
    } finally {
      captionCtrl.dispose();
      orderCtrl.dispose();
    }
  }

  Future<void> _deleteServerPhoto(AdminPhotoItem photo) async {
    setState(() {
      _isPhotoBusy = true;
      _errorMessage = null;
    });
    try {
      await widget.apiService.deletePhoto(widget.existingPlace!.id, photo.id);
      if (!mounted) return;
      setState(() {
        _serverPhotos = _serverPhotos.where((p) => p.id != photo.id).toList();
        _hasMediaChanged = true;
        _isPhotoBusy = false;
        _photoFeedback = 'Fotoğraf silindi.';
        _photoFeedbackIsError = false;
      });
    } on AdminApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _isPhotoBusy = false;
        _photoFeedback = e.message;
        _photoFeedbackIsError = true;
      });
    }
  }

  Future<void> _pickAndUploadVideos() async {
    setState(() {
      _isVideoBusy = true;
      _errorMessage = null;
      _videoFeedback = null;
      _videoFeedbackIsError = false;
    });
    try {
      final files = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: const ['mp4', 'webm', 'mov', 'm4v'],
      );
      if (!mounted) return;
      if (files.isEmpty) {
        setState(() => _isVideoBusy = false);
        return;
      }

      final customTitle = _videoTitleController.text.trim();
      final customCaption = _videoCaptionController.text.trim();
      final payloads = <VideoUploadPayload>[];
      for (final file in files) {
        final bytes = await file.readAsBytes();
        if (bytes.isEmpty) continue;
        payloads.add(
          VideoUploadPayload(
            bytes: bytes,
            filename: file.name,
            title: customTitle,
            caption: customCaption,
          ),
        );
      }

      if (payloads.isEmpty) {
        setState(() {
          _isVideoBusy = false;
          _videoFeedback = 'Seçilen video dosyası okunamadı veya boş.';
          _videoFeedbackIsError = true;
        });
        return;
      }

      if (_isEditing) {
        final uploaded = await widget.apiService.uploadVideos(
          widget.existingPlace!.id,
          payloads,
        );
        if (!mounted) return;
        setState(() {
          _serverVideos = [..._serverVideos, ...uploaded];
          _videoTitleController.clear();
          _videoCaptionController.clear();
          _hasMediaChanged = true;
          _isVideoBusy = false;
          _videoFeedback = '${uploaded.length} video sunucuya yüklendi.';
          _videoFeedbackIsError = false;
        });
      } else {
        setState(() {
          _queuedVideoUploads.addAll(payloads);
          _videoTitleController.clear();
          _videoCaptionController.clear();
          _isVideoBusy = false;
          _videoFeedback = '${payloads.length} video kuyruğa eklendi.';
          _videoFeedbackIsError = false;
        });
      }
    } on AdminApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _isVideoBusy = false;
        _videoFeedback = e.message;
        _videoFeedbackIsError = true;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isVideoBusy = false;
        _videoFeedback = 'Video seçilirken veya yüklenirken hata oluştu.';
        _videoFeedbackIsError = true;
      });
    }
  }

  Future<void> _addExternalVideoUrl() async {
    final url = _externalVideoUrlController.text.trim();
    if (url.isEmpty) return;

    final rawTitle = _videoTitleController.text.trim();
    final title = rawTitle.isNotEmpty ? rawTitle : 'Video';
    final caption = _videoCaptionController.text.trim();

    setState(() {
      _isVideoBusy = true;
      _errorMessage = null;
      _videoFeedback = null;
      _videoFeedbackIsError = false;
    });

    try {
      if (_isEditing) {
        final created = await widget.apiService.addExternalVideo(
          widget.existingPlace!.id,
          title: title,
          videoUrl: url,
          caption: caption,
        );
        if (!mounted) return;
        setState(() {
          _serverVideos = [..._serverVideos, created];
          _externalVideoUrlController.clear();
          _videoTitleController.clear();
          _videoCaptionController.clear();
          _hasMediaChanged = true;
          _isVideoBusy = false;
          _videoFeedback = 'Harici video eklendi.';
          _videoFeedbackIsError = false;
        });
      } else {
        setState(() {
          _queuedExternalVideos.add({
            'title': title,
            'videoUrl': url,
            'caption': caption,
          });
          _externalVideoUrlController.clear();
          _videoTitleController.clear();
          _videoCaptionController.clear();
          _isVideoBusy = false;
          _videoFeedback = 'Harici video kuyruğa eklendi.';
          _videoFeedbackIsError = false;
        });
      }
    } on AdminApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _isVideoBusy = false;
        _videoFeedback = e.message;
        _videoFeedbackIsError = true;
      });
    }
  }

  Future<void> _editServerVideo(AdminVideoItem video) async {
    final titleCtrl = TextEditingController(text: video.title);
    final captionCtrl = TextEditingController(text: video.caption);
    final orderCtrl = TextEditingController(text: '${video.sortOrder}');
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Video Bilgilerini Düzenle'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: titleCtrl,
              decoration: const InputDecoration(labelText: 'Video Başlığı *'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: captionCtrl,
              decoration: const InputDecoration(labelText: 'Açıklama'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: orderCtrl,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: const InputDecoration(labelText: 'Sıra No'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('İptal'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Kaydet'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) {
      titleCtrl.dispose();
      captionCtrl.dispose();
      orderCtrl.dispose();
      return;
    }

    setState(() {
      _isVideoBusy = true;
      _errorMessage = null;
    });
    try {
      final updated = await widget.apiService.updateVideo(
        widget.existingPlace!.id,
        video.id,
        title: titleCtrl.text.trim(),
        caption: captionCtrl.text.trim(),
        sortOrder: int.tryParse(orderCtrl.text.trim()),
      );
      if (!mounted) return;
      setState(() {
        _serverVideos = _serverVideos
            .map((v) => v.id == updated.id ? updated : v)
            .toList()
          ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
        _hasMediaChanged = true;
        _isVideoBusy = false;
      });
    } on AdminApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _isVideoBusy = false;
        _videoFeedback = e.message;
        _videoFeedbackIsError = true;
      });
    } finally {
      titleCtrl.dispose();
      captionCtrl.dispose();
      orderCtrl.dispose();
    }
  }

  Future<void> _deleteServerVideo(AdminVideoItem video) async {
    setState(() {
      _isVideoBusy = true;
      _errorMessage = null;
    });
    try {
      await widget.apiService.deleteVideo(widget.existingPlace!.id, video.id);
      if (!mounted) return;
      setState(() {
        _serverVideos = _serverVideos.where((v) => v.id != video.id).toList();
        _hasMediaChanged = true;
        _isVideoBusy = false;
        _videoFeedback = 'Video silindi.';
        _videoFeedbackIsError = false;
      });
    } on AdminApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _isVideoBusy = false;
        _videoFeedback = e.message;
        _videoFeedbackIsError = true;
      });
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    final lat = double.tryParse(_latController.text.trim().replaceAll(',', '.'));
    final lng = double.tryParse(_lngController.text.trim().replaceAll(',', '.'));
    if (lat == null || lng == null || lat < -90 || lat > 90 || lng < -180 || lng > 180) {
      setState(() => _errorMessage = 'Geçerli enlem ve boylam değerleri girin.');
      return;
    }

    final sources = _sourcesController.text
        .split('\n')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();

    final stopNumber = int.tryParse(_stopNumberController.text.trim());
    final arHeight = double.tryParse(
      _arHeightController.text.trim().replaceAll(',', '.'),
    );
    if (arHeight == null || arHeight < 0 || arHeight > 500) {
      setState(
        () => _errorMessage = 'AR yüksekliği 0 ile 500 metre arasında olmalıdır.',
      );
      return;
    }

    setState(() {
      _isSaving = true;
      _errorMessage = null;
    });

    try {
      final payload = <String, dynamic>{
        'cityId': _cityId,
        'name': _nameController.text.trim(),
        'subtitle': _subtitleController.text.trim(),
        'category': _category,
        'era': _era,
        'yearLabel': _yearLabelController.text.trim(),
        'latitude': lat,
        'longitude': lng,
        'symbolType': _symbolType,
        'summary': _summaryController.text.trim(),
        'history': _historyController.text.trim(),
        'culturalNote': _culturalNoteController.text.trim(),
        'address': _addressController.text.trim(),
        'isAnonymous': _isAnonymous,
        'status': _status,
        'stopNumber': ?stopNumber,
        'sources': sources,
        'arHeightMeters': arHeight,
      };

      AdminPlaceItem savedPlace;
      if (_isEditing) {
        savedPlace = await widget.apiService.updatePlace(
          widget.existingPlace!.id,
          payload,
        );
      } else {
        if (_queuedExternalPhotos.isNotEmpty) {
          payload['externalPhotos'] = _queuedExternalPhotos;
        }
        savedPlace = await widget.apiService.createPlace(payload);
        if (_queuedUploads.isNotEmpty) {
          await widget.apiService.uploadPhotos(savedPlace.id, _queuedUploads);
        }
        if (_queuedVideoUploads.isNotEmpty) {
          await widget.apiService.uploadVideos(
            savedPlace.id,
            _queuedVideoUploads,
          );
        }
        for (final extVideo in _queuedExternalVideos) {
          await widget.apiService.addExternalVideo(
            savedPlace.id,
            title: extVideo['title'] ?? 'Video',
            videoUrl: extVideo['videoUrl'] ?? '',
            caption: extVideo['caption'] ?? '',
          );
        }
      }

      if (!mounted) return;
      Navigator.of(context).pop(true);
    } on AdminApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _isSaving = false;
        _errorMessage = e.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isSaving = false;
        _errorMessage = 'Kayıt sırasında beklenmeyen bir hata oluştu.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final categoryItems = PlaceCategory.values.map((e) => e.name).toList();
    if (!categoryItems.contains(_category)) categoryItems.add(_category);

    final eraItems = HistoricalEra.values.map((e) => e.name).toList();
    if (!eraItems.contains(_era)) eraItems.add(_era);

    final palette = context.palette;
    final isMobile = isMobileViewport(context);

    return Dialog(
      backgroundColor: palette.cardSurface,
      insetPadding: isMobile
          ? EdgeInsets.zero
          : const EdgeInsets.symmetric(horizontal: 40, vertical: 24),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(isMobile ? 0 : 22),
        side: isMobile
            ? BorderSide.none
            : BorderSide(color: palette.border),
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: isMobile ? double.infinity : 880,
          maxHeight: isMobile ? double.infinity : 820,
        ),
        child: SafeArea(
          child: Column(
          children: [
            // Başlık
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 16, 12, 14),
              child: Row(
                children: [
                  Icon(
                    _isEditing ? Icons.edit_location_alt_rounded : Icons.add_location_alt_rounded,
                    color: palette.accentText,
                    size: 26,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      _isEditing ? 'Mekanı Düzenle (${widget.existingPlace!.id})' : 'Yeni Mekan Ekle',
                      style: TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w800,
                        color: palette.heading,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: _isSaving
                        ? null
                        : () => Navigator.of(context).pop(_hasMediaChanged),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
            ),
            Divider(height: 1, color: palette.border),

            // Form
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(22),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (_errorMessage != null) ...[
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(12),
                          margin: const EdgeInsets.only(bottom: 16),
                          decoration: BoxDecoration(
                            color: palette.errorColor.withValues(
                              alpha: palette.isDark ? 0.16 : 0.08,
                            ),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: palette.errorColor.withValues(alpha: 0.4),
                            ),
                          ),
                          child: Text(
                            _errorMessage!,
                            style: TextStyle(
                              color: palette.errorColor,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],

                      // İl, Durum ve Durak No
                      Row(
                        children: [
                          Expanded(
                            flex: 2,
                            child: DropdownButtonFormField<int>(
                              initialValue: _cityId,
                              isExpanded: true,
                              decoration: const InputDecoration(labelText: 'İl *'),
                              items: widget.cities
                                  .map(
                                    (c) => DropdownMenuItem(
                                      value: c.id,
                                      child: Text('${c.id} - ${c.name}'),
                                    ),
                                  )
                                  .toList(),
                              onChanged: (val) {
                                if (val == null) return;
                                setState(() => _cityId = val);
                                if (!_isEditing) {
                                  final city = _findCity(val);
                                  if (city != null) {
                                    _updateCoordinates(
                                      LatLng(city.latitude, city.longitude),
                                      moveMap: true,
                                    );
                                  }
                                }
                              },
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: DropdownButtonFormField<String>(
                              initialValue: _status,
                              decoration: const InputDecoration(labelText: 'Durum'),
                              items: const [
                                DropdownMenuItem(value: 'Approved', child: Text('Onaylı (Approved)')),
                                DropdownMenuItem(value: 'Pending', child: Text('Bekliyor (Pending)')),
                                DropdownMenuItem(value: 'Rejected', child: Text('Reddedildi (Rejected)')),
                              ],
                              onChanged: (val) {
                                if (val != null) setState(() => _status = val);
                              },
                            ),
                          ),
                          const SizedBox(width: 12),
                          SizedBox(
                            width: 110,
                            child: TextFormField(
                              controller: _stopNumberController,
                              keyboardType: TextInputType.number,
                              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                              decoration: const InputDecoration(
                                labelText: 'Durak No',
                                hintText: 'Oto',
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),

                      // Ad ve Alt Başlık
                      Row(
                        children: [
                          Expanded(
                            child: TextFormField(
                              controller: _nameController,
                              decoration: const InputDecoration(labelText: 'Mekan Adı *'),
                              validator: (v) =>
                                  (v == null || v.trim().isEmpty) ? 'Zorunlu' : null,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: TextFormField(
                              controller: _subtitleController,
                              decoration: const InputDecoration(labelText: 'Alt Başlık *'),
                              validator: (v) =>
                                  (v == null || v.trim().isEmpty) ? 'Zorunlu' : null,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),

                      // Kategori, Dönem ve Yıl
                      Row(
                        children: [
                          Expanded(
                            child: DropdownButtonFormField<String>(
                              initialValue: _category,
                              isExpanded: true,
                              decoration: const InputDecoration(labelText: 'Kategori *'),
                              items: categoryItems
                                  .map(
                                    (c) => DropdownMenuItem(
                                      value: c,
                                      child: Text(PlaceCategory.fromJson(c).label),
                                    ),
                                  )
                                  .toList(),
                              onChanged: (v) {
                                if (v != null) setState(() => _category = v);
                              },
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: DropdownButtonFormField<String>(
                              initialValue: _era,
                              isExpanded: true,
                              decoration: const InputDecoration(labelText: 'Dönem *'),
                              items: eraItems
                                  .map(
                                    (e) => DropdownMenuItem(
                                      value: e,
                                      child: Text(HistoricalEra.fromJson(e).label),
                                    ),
                                  )
                                  .toList(),
                              onChanged: (v) {
                                if (v != null) setState(() => _era = v);
                              },
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: TextFormField(
                              controller: _yearLabelController,
                              decoration: const InputDecoration(
                                labelText: 'Yıl Etiketi',
                                hintText: 'Örn: 1897',
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),

                      // Sembol seçimi & Anonimlik
                      Text(
                        'Harita Sembolü',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: palette.heading,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: PlaceSymbolType.values.map((sym) {
                          final selected = _symbolType.toLowerCase() == sym.name.toLowerCase();
                          return ChoiceChip(
                            selected: selected,
                            avatar: PlaceSymbol(
                              type: sym,
                              size: 16,
                              color: selected
                                  ? (palette.isDark
                                      ? AppColors.deepSea
                                      : Colors.white)
                                  : palette.heading,
                            ),
                            label: Text(sym.label),
                            onSelected: (_) => setState(() => _symbolType = sym.name),
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 10),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Anonim katkı olarak göster'),
                        value: _isAnonymous,
                        onChanged: (v) => setState(() => _isAnonymous = v),
                      ),
                      const SizedBox(height: 12),

                      // Haritadan Koordinat Seçici
                      Text(
                        'Konum (Haritaya tıklayarak seçebilir veya koordinat girebilirsiniz)',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: palette.heading,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: TextFormField(
                              controller: _latController,
                              decoration: const InputDecoration(labelText: 'Enlem (Latitude) *'),
                              onChanged: (_) => _syncMapFromInputs(),
                              validator: (v) =>
                                  double.tryParse((v ?? '').replaceAll(',', '.')) == null
                                      ? 'Geçersiz'
                                      : null,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: TextFormField(
                              controller: _lngController,
                              decoration: const InputDecoration(labelText: 'Boylam (Longitude) *'),
                              onChanged: (_) => _syncMapFromInputs(),
                              validator: (v) =>
                                  double.tryParse((v ?? '').replaceAll(',', '.')) == null
                                      ? 'Geçersiz'
                                      : null,
                            ),
                          ),
                          const SizedBox(width: 12),
                          SizedBox(
                            width: 145,
                            child: TextFormField(
                              controller: _arHeightController,
                              keyboardType: const TextInputType.numberWithOptions(
                                decimal: true,
                              ),
                              decoration: const InputDecoration(
                                labelText: 'AR Yüksekliği (m)',
                                hintText: 'Örn: 12.0',
                              ),
                              validator: (v) {
                                final parsed = double.tryParse(
                                  (v ?? '').trim().replaceAll(',', '.'),
                                );
                                if (parsed == null || parsed < 0 || parsed > 500) {
                                  return '0–500 m';
                                }
                                return null;
                              },
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(14),
                        child: SizedBox(
                          height: 210,
                          child: FlutterMap(
                            mapController: _mapController,
                            options: MapOptions(
                              initialCenter: _selectedLocation,
                              initialZoom: 13.0,
                              onTap: (_, point) => _updateCoordinates(point),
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
                                    point: _selectedLocation,
                                    width: 40,
                                    height: 40,
                                    child: const Icon(
                                      Icons.location_pin,
                                      size: 40,
                                      color: AppColors.errorRed,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Metin alanları
                      TextFormField(
                        controller: _addressController,
                        decoration: const InputDecoration(labelText: 'Adres *'),
                        validator: (v) =>
                            (v == null || v.trim().isEmpty) ? 'Adres zorunludur' : null,
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _summaryController,
                        maxLines: 2,
                        decoration: const InputDecoration(labelText: 'Kısa Özet *'),
                        validator: (v) =>
                            (v == null || v.trim().isEmpty) ? 'Özet zorunludur' : null,
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _historyController,
                        maxLines: 4,
                        decoration: const InputDecoration(labelText: 'Tarihçe'),
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _culturalNoteController,
                        maxLines: 3,
                        decoration: const InputDecoration(labelText: 'Kültürel Not'),
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _sourcesController,
                        maxLines: 3,
                        decoration: const InputDecoration(
                          labelText: 'Kaynakça (Her satıra bir kaynak)',
                        ),
                      ),
                      const SizedBox(height: 18),

                      // Fotoğraf Yönetimi
                      _buildPhotoSection(),
                      const SizedBox(height: 16),

                      // Video Yönetimi
                      _buildVideoSection(),
                    ],
                  ),
                ),
              ),
            ),

            // Alt butonlar
            Divider(height: 1, color: palette.border),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  OutlinedButton(
                    onPressed: _isSaving
                        ? null
                        : () => Navigator.of(context).pop(_hasMediaChanged),
                    child: const Text('İptal'),
                  ),
                  const SizedBox(width: 12),
                  FilledButton.icon(
                    onPressed: _isSaving ? null : _save,
                    icon: _isSaving
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.cloud_upload_rounded, size: 19),
                    label: Text(
                      _isSaving
                          ? 'Sunucuya Yükleniyor...'
                          : (_isEditing ? 'Değişiklikleri Kaydet' : 'Sunucuya Kaydet'),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        ),
      ),
    );
  }

  Widget _buildPhotoSection() {
    final palette = context.palette;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: palette.isDark ? palette.elevatedSurface : palette.pageBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: palette.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.photo_library_rounded, color: palette.accentText, size: 20),
              const SizedBox(width: 8),
              Text(
                _isEditing
                    ? 'Sunucu Fotoğrafları (${_serverPhotos.length})'
                    : 'Yüklenecek Fotoğraflar (${_queuedUploads.length + _queuedExternalPhotos.length})',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  color: palette.heading,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                'Görsel Dönemi:',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: palette.heading,
                ),
              ),
              ChoiceChip(
                selected: _newPhotoPeriod == PhotoPeriod.old,
                avatar: Icon(
                  Icons.history_rounded,
                  size: 16,
                  color: _newPhotoPeriod == PhotoPeriod.old
                      ? (palette.isDark ? AppColors.deepSea : Colors.white)
                      : palette.warningColor,
                ),
                label: const Text('Eski (Arşiv)'),
                onSelected: (_) =>
                    setState(() => _newPhotoPeriod = PhotoPeriod.old),
              ),
              ChoiceChip(
                selected: _newPhotoPeriod == PhotoPeriod.current,
                avatar: Icon(
                  Icons.photo_camera_rounded,
                  size: 16,
                  color: _newPhotoPeriod == PhotoPeriod.current
                      ? (palette.isDark ? AppColors.deepSea : Colors.white)
                      : palette.accentText,
                ),
                label: const Text('Yeni (Günümüz)'),
                onSelected: (_) =>
                    setState(() => _newPhotoPeriod = PhotoPeriod.current),
              ),
            ],
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _photoCaptionController,
            decoration: const InputDecoration(
              labelText: 'Yeni Fotoğraf Açıklaması (Opsiyonel)',
              hintText: 'Örn: 1930\'lar Saat Kulesi Meydanı',
              isDense: true,
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 10,
            runSpacing: 8,
            children: [
              FilledButton.icon(
                onPressed: _isPhotoBusy ? null : _pickAndUploadPhotos,
                icon: _isPhotoBusy
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.upload_file_rounded, size: 18),
                label: Text(_isEditing ? 'Sunucuya Dosya Yükle' : 'Bilgisayardan Dosya Seç'),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _externalPhotoUrlController,
                  decoration: const InputDecoration(
                    hintText: 'veya harici görsel URL\'si (https://...)',
                    isDense: true,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              OutlinedButton(
                onPressed: _isPhotoBusy ? null : _addExternalPhotoUrl,
                child: const Text('URL Ekle'),
              ),
            ],
          ),
          if (_photoFeedback != null) ...[
            const SizedBox(height: 10),
            _buildInlineFeedback(
              _photoFeedback!,
              isError: _photoFeedbackIsError,
            ),
          ],
          if (_serverPhotos.isNotEmpty) ...[
            const SizedBox(height: 12),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: _serverPhotos.map((photo) {
                final period = PlacePhoto.resolvePeriod(
                  assetPath: photo.assetPath,
                  caption: photo.caption,
                );
                final cleanCaption = PlacePhoto.stripPeriodTag(photo.caption);
                final isOld = period == PhotoPeriod.old;
                return Container(
                  width: 165,
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: palette.cardSurface,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: palette.border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: SizedBox(
                          width: double.infinity,
                          height: 86,
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              photo.isNetworkImage
                                  ? Image.network(
                                      photo.resolvedUrl(),
                                      fit: BoxFit.cover,
                                      errorBuilder: (_, _, _) => const Center(
                                        child: Icon(Icons.broken_image_outlined),
                                      ),
                                    )
                                  : Image.asset(
                                      photo.assetPath,
                                      fit: BoxFit.cover,
                                      errorBuilder: (_, _, _) => const Center(
                                        child: Icon(Icons.image_outlined),
                                      ),
                                    ),
                              Positioned(
                                top: 5,
                                left: 5,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: (isOld
                                            ? const Color(0xFF5D3A1A)
                                            : AppColors.primaryBlue)
                                        .withValues(alpha: 0.9),
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Text(
                                    period.label,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 10,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        cleanCaption.isEmpty ? '(Açıklama yok)' : cleanCaption,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: palette.heading,
                        ),
                      ),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Sıra: ${photo.sortOrder}',
                            style: TextStyle(fontSize: 11, color: palette.mutedInk),
                          ),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                tooltip: 'Düzenle',
                                iconSize: 16,
                                visualDensity: VisualDensity.compact,
                                onPressed: _isPhotoBusy ? null : () => _editServerPhoto(photo),
                                icon: Icon(Icons.edit_outlined, color: palette.accentText),
                              ),
                              IconButton(
                                tooltip: 'Sil',
                                iconSize: 16,
                                visualDensity: VisualDensity.compact,
                                onPressed: _isPhotoBusy ? null : () => _deleteServerPhoto(photo),
                                icon: Icon(Icons.delete_outline, color: palette.errorColor),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
          ],
          if (!_isEditing && (_queuedUploads.isNotEmpty || _queuedExternalPhotos.isNotEmpty)) ...[
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ..._queuedUploads.asMap().entries.map(
                  (entry) => Chip(
                    label: Text(entry.value.filename),
                    onDeleted: () => setState(() => _queuedUploads.removeAt(entry.key)),
                  ),
                ),
                ..._queuedExternalPhotos.asMap().entries.map(
                  (entry) => Chip(
                    label: Text(entry.value['url'] ?? 'URL'),
                    onDeleted: () => setState(() => _queuedExternalPhotos.removeAt(entry.key)),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildVideoSection() {
    final palette = context.palette;
    final totalCount = _isEditing
        ? _serverVideos.length
        : _queuedVideoUploads.length + _queuedExternalVideos.length;

    return Container(
      key: const ValueKey('admin_place_editor_video_section'),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: palette.isDark ? palette.elevatedSurface : palette.pageBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: palette.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.videocam_rounded, color: palette.accentText, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  _isEditing
                      ? 'Sunucu Videoları ($totalCount/5)'
                      : 'Yüklenecek Videolar ($totalCount/5)',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: palette.heading,
                  ),
                ),
              ),
              Text(
                'MP4, WebM, MOV • Maks. 500 MB',
                style: TextStyle(
                  fontSize: 11.5,
                  color: palette.mutedInk,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _videoTitleController,
                  decoration: const InputDecoration(
                    labelText: 'Video Başlığı (Opsiyonel)',
                    hintText: 'Örn: Drone Çekimi',
                    isDense: true,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: TextField(
                  controller: _videoCaptionController,
                  decoration: const InputDecoration(
                    labelText: 'Video Açıklaması (Opsiyonel)',
                    hintText: 'Örn: Kordon boyu kısa tanıtım',
                    isDense: true,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 10,
            runSpacing: 8,
            children: [
              FilledButton.icon(
                onPressed: _isVideoBusy || totalCount >= 5
                    ? null
                    : _pickAndUploadVideos,
                icon: _isVideoBusy
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.video_call_rounded, size: 19),
                label: Text(
                  _isEditing
                      ? 'Sunucuya Video Yükle'
                      : 'Bilgisayardan Video Seç',
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _externalVideoUrlController,
                  decoration: const InputDecoration(
                    hintText:
                        'veya harici video URL\'si (https://... YouTube / MP4)',
                    isDense: true,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              OutlinedButton(
                onPressed: _isVideoBusy || totalCount >= 5
                    ? null
                    : _addExternalVideoUrl,
                child: const Text('URL Ekle'),
              ),
            ],
          ),
          if (_videoFeedback != null) ...[
            const SizedBox(height: 10),
            _buildInlineFeedback(
              _videoFeedback!,
              isError: _videoFeedbackIsError,
            ),
          ],
          if (_serverVideos.isNotEmpty) ...[
            const SizedBox(height: 12),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: _serverVideos.map((video) {
                final sizeLabel = video.formattedFileSize;
                return Container(
                  width: 215,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: palette.cardSurface,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: palette.border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 34,
                            height: 34,
                            decoration: BoxDecoration(
                              color: const Color(0xFF6D28D9)
                                  .withValues(alpha: palette.isDark ? 0.25 : 0.12),
                              borderRadius: BorderRadius.circular(9),
                            ),
                            alignment: Alignment.center,
                            child: Icon(
                              video.isLocalUpload
                                  ? Icons.videocam_rounded
                                  : Icons.link_rounded,
                              size: 18,
                              color: palette.isDark
                                  ? const Color(0xFFC4B5FD)
                                  : const Color(0xFF6D28D9),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  video.title.isEmpty ? 'Video' : video.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                    color: palette.heading,
                                  ),
                                ),
                                Text(
                                  video.isLocalUpload
                                      ? (sizeLabel != null
                                          ? 'Sunucu • $sizeLabel'
                                          : 'Sunucu Dosyası')
                                      : 'Harici URL',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: palette.mutedInk,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      if (video.caption.trim().isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Text(
                          video.caption,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11.5,
                            color: palette.mutedInk,
                          ),
                        ),
                      ],
                      const SizedBox(height: 4),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Sıra: ${video.sortOrder}',
                            style: TextStyle(
                              fontSize: 11,
                              color: palette.mutedInk,
                            ),
                          ),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                tooltip: 'Düzenle',
                                iconSize: 16,
                                visualDensity: VisualDensity.compact,
                                onPressed: _isVideoBusy
                                    ? null
                                    : () => _editServerVideo(video),
                                icon: Icon(
                                  Icons.edit_outlined,
                                  color: palette.accentText,
                                ),
                              ),
                              IconButton(
                                tooltip: 'Sil',
                                iconSize: 16,
                                visualDensity: VisualDensity.compact,
                                onPressed: _isVideoBusy
                                    ? null
                                    : () => _deleteServerVideo(video),
                                icon: Icon(
                                  Icons.delete_outline,
                                  color: palette.errorColor,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
          ],
          if (!_isEditing &&
              (_queuedVideoUploads.isNotEmpty ||
                  _queuedExternalVideos.isNotEmpty)) ...[
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ..._queuedVideoUploads.asMap().entries.map(
                  (entry) => Chip(
                    avatar: const Icon(Icons.videocam_rounded, size: 16),
                    label: Text(entry.value.filename),
                    onDeleted: () => setState(
                      () => _queuedVideoUploads.removeAt(entry.key),
                    ),
                  ),
                ),
                ..._queuedExternalVideos.asMap().entries.map(
                  (entry) => Chip(
                    avatar: const Icon(Icons.link_rounded, size: 16),
                    label: Text(entry.value['title'] ?? 'Video URL'),
                    onDeleted: () => setState(
                      () => _queuedExternalVideos.removeAt(entry.key),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildInlineFeedback(String message, {required bool isError}) {
    final palette = context.palette;
    final color = isError ? palette.errorColor : palette.primary;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: color.withValues(alpha: palette.isDark ? 0.18 : 0.10),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: 0.42)),
      ),
      child: Row(
        children: [
          Icon(
            isError ? Icons.error_outline_rounded : Icons.check_circle_outline_rounded,
            size: 16,
            color: color,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: color,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
