import 'dart:async';
import 'dart:math' as math;

import 'package:audioplayers/audioplayers.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../../config/map_config.dart';
import '../../models/admin_models.dart';
import '../../models/ar_audio_guide.dart';
import '../../services/admin_api_service.dart';
import '../../theme/app_theme.dart';

/// İnteraktif Admin AR Ses Rehberi ve Odak Zaman Çizelgesi Stüdyosu.
///
/// - Sol tuval: Uydu/Sokak haritası, canlı tetikleme yarıçapı çemberi, tıkla-yerleştir
///   odak pinleri, yön çizgileri ve dikey yükseklik kaydırıcısı.
/// - Sağ panel: Ortak ses kütüphanesi ataması + seçili odak noktası detay editörü.
/// - Alt şerit: Oynatılabilir ses zaman çizelgesi (timeline scrubber) ve
///   "Bu Saniyede Odak Ekle" butonu.
class AdminArStudioTab extends StatefulWidget {
  const AdminArStudioTab({
    super.key,
    required this.apiService,
    required this.places,
    this.initialPlaceId,
    required this.onDataChanged,
    required this.onUnauthorized,
  });

  final AdminApiService apiService;
  final List<AdminPlaceItem> places;
  final String? initialPlaceId;
  final Future<void> Function() onDataChanged;
  final VoidCallback onUnauthorized;

  @override
  State<AdminArStudioTab> createState() => _AdminArStudioTabState();
}

class _AdminArStudioTabState extends State<AdminArStudioTab> {
  final MapController _mapController = MapController();
  final AudioPlayer _audioPlayer = AudioPlayer();

  StreamSubscription<Duration>? _posSub;
  StreamSubscription<Duration>? _durSub;
  StreamSubscription<void>? _completeSub;

  String? _selectedPlaceId;
  List<ArAudioTrack> _audioTracks = const [];

  bool _isLoadingTracks = true;
  bool _isLoadingGuide = false;
  bool _isSaving = false;
  bool _isUploadingAudio = false;
  bool _isDirty = false;
  bool _isSatellite = true;
  String? _errorMessage;

  // Düzenlenen mekan AR alanları
  bool _arEnabled = true;
  int _arTriggerRadiusMeters = 150;
  double _arHeightMeters = 2.0;
  final TextEditingController _shortGuideController = TextEditingController();
  int? _selectedAudioTrackId;
  bool _arAudioAutoPlay = true;
  List<ArFocusCue> _cues = [];
  int? _selectedCueIndex;

  // Ses önizleme durumu
  bool _isPlaying = false;
  bool _hasLoadedAudio = false;
  int? _loadedAudioTrackId;
  double _positionSeconds = 0.0;
  double _durationSeconds = 60.0;

  // Seçili cue form denetleyicileri
  final TextEditingController _cueTitleController = TextEditingController();
  final TextEditingController _cueInstructionController =
      TextEditingController();
  final TextEditingController _cueStartController = TextEditingController();
  final TextEditingController _cueEndController = TextEditingController();
  bool _syncingCueFields = false;

  AdminPlaceItem? get _selectedPlace {
    if (_selectedPlaceId == null) return null;
    for (final p in widget.places) {
      if (p.id == _selectedPlaceId) return p;
    }
    return null;
  }

  ArAudioTrack? get _selectedTrack {
    if (_selectedAudioTrackId == null) return null;
    for (final t in _audioTracks) {
      if (t.id == _selectedAudioTrackId) return t;
    }
    return null;
  }

  ArFocusCue? get _selectedCue {
    if (_selectedCueIndex == null ||
        _selectedCueIndex! < 0 ||
        _selectedCueIndex! >= _cues.length) {
      return null;
    }
    return _cues[_selectedCueIndex!];
  }

  ArFocusCue? get _livePreviewCue =>
      resolveActiveFocusCue(_cues, _positionSeconds);

  @override
  void initState() {
    super.initState();
    _initAudioListeners();
    _pickInitialPlace();
    unawaited(_loadInitialData());
  }

  @override
  void didUpdateWidget(covariant AdminArStudioTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialPlaceId != null &&
        widget.initialPlaceId != oldWidget.initialPlaceId &&
        widget.initialPlaceId != _selectedPlaceId) {
      _selectPlace(widget.initialPlaceId!);
    } else if (_selectedPlaceId == null && widget.places.isNotEmpty) {
      _pickInitialPlace();
      if (_selectedPlaceId != null) {
        unawaited(_loadGuideForPlace(_selectedPlaceId!));
      }
    }
  }

  void _initAudioListeners() {
    _posSub = _audioPlayer.onPositionChanged.listen((d) {
      if (!mounted) return;
      setState(() {
        _positionSeconds = d.inMilliseconds / 1000.0;
      });
    });
    _durSub = _audioPlayer.onDurationChanged.listen((d) {
      if (!mounted) return;
      final secs = d.inMilliseconds / 1000.0;
      if (secs > 0) {
        setState(() {
          _durationSeconds = secs;
        });
      }
    });
    _completeSub = _audioPlayer.onPlayerComplete.listen((_) {
      if (!mounted) return;
      setState(() {
        _isPlaying = false;
        _hasLoadedAudio = false;
        _positionSeconds = _durationSeconds;
      });
    });
  }

  void _pickInitialPlace() {
    if (widget.initialPlaceId != null &&
        widget.places.any((p) => p.id == widget.initialPlaceId)) {
      _selectedPlaceId = widget.initialPlaceId;
    } else if (widget.places.isNotEmpty) {
      _selectedPlaceId = widget.places.first.id;
    }
  }

  @override
  void dispose() {
    _posSub?.cancel();
    _durSub?.cancel();
    _completeSub?.cancel();
    unawaited(_audioPlayer.dispose());
    _mapController.dispose();
    _shortGuideController.dispose();
    _cueTitleController.dispose();
    _cueInstructionController.dispose();
    _cueStartController.dispose();
    _cueEndController.dispose();
    super.dispose();
  }

  Future<void> _loadInitialData() async {
    await _loadAudioTracks();
    if (_selectedPlaceId != null) {
      await _loadGuideForPlace(_selectedPlaceId!);
    }
  }

  Future<void> _loadAudioTracks() async {
    setState(() => _isLoadingTracks = true);
    try {
      final tracks = await widget.apiService.fetchAudioTracks();
      if (!mounted) return;
      setState(() {
        _audioTracks = tracks;
        _isLoadingTracks = false;
      });
    } on AdminApiException catch (e) {
      if (!mounted) return;
      if (e.statusCode == 401) {
        widget.onUnauthorized();
        return;
      }
      setState(() {
        _errorMessage = e.message;
        _isLoadingTracks = false;
      });
    }
  }

  Future<void> _selectPlace(String placeId) async {
    await _stopAudio();
    setState(() {
      _selectedPlaceId = placeId;
      _selectedCueIndex = null;
      _isDirty = false;
    });
    await _loadGuideForPlace(placeId);
  }

  Future<void> _loadGuideForPlace(String placeId) async {
    setState(() {
      _isLoadingGuide = true;
      _errorMessage = null;
    });
    try {
      final guide = await widget.apiService.fetchPlaceArGuide(placeId);
      if (!mounted) return;
      final trackDuration = guide.arAudioTrack?.durationSeconds;
      final maxCueSec = guide.focusCues.isEmpty
          ? 0.0
          : guide.focusCues
              .map((c) => c.endSeconds ?? (c.startSeconds + 15.0))
              .reduce(math.max);

      setState(() {
        _arEnabled = guide.arEnabled;
        _arTriggerRadiusMeters = guide.arTriggerRadiusMeters;
        _arHeightMeters = guide.arHeightMeters;
        _shortGuideController.text = guide.arShortGuide ?? '';
        _selectedAudioTrackId = guide.arAudioTrackId;
        _arAudioAutoPlay = guide.arAudioAutoPlay;
        _cues = List<ArFocusCue>.from(guide.focusCues);
        _selectedCueIndex = _cues.isNotEmpty ? 0 : null;
        _positionSeconds = 0.0;
        _durationSeconds = math.max(
          trackDuration ?? 60.0,
          math.max(maxCueSec, 30.0),
        );
        _isDirty = false;
        _isLoadingGuide = false;
      });
      _syncCueEditorFromSelection();

      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        try {
          _mapController.move(
            LatLng(guide.placeLatitude, guide.placeLongitude),
            17.2,
          );
        } catch (_) {}
      });
    } on AdminApiException catch (e) {
      if (!mounted) return;
      if (e.statusCode == 401) {
        widget.onUnauthorized();
        return;
      }
      setState(() {
        _errorMessage = e.message;
        _isLoadingGuide = false;
      });
    }
  }

  void _syncCueEditorFromSelection() {
    _syncingCueFields = true;
    final cue = _selectedCue;
    if (cue == null) {
      _cueTitleController.text = '';
      _cueInstructionController.text = '';
      _cueStartController.text = '';
      _cueEndController.text = '';
    } else {
      _cueTitleController.text = cue.title;
      _cueInstructionController.text = cue.instructionText ?? '';
      _cueStartController.text = cue.startSeconds.toStringAsFixed(1);
      _cueEndController.text =
          cue.endSeconds != null ? cue.endSeconds!.toStringAsFixed(1) : '';
    }
    _syncingCueFields = false;
  }

  void _updateSelectedCue(ArFocusCue updated, {bool sortCues = false}) {
    final idx = _selectedCueIndex;
    if (idx == null || idx < 0 || idx >= _cues.length) return;

    setState(() {
      _cues[idx] = updated;
      if (sortCues) {
        _cues.sort((a, b) => a.startSeconds.compareTo(b.startSeconds));
        _selectedCueIndex = _cues.indexOf(updated);
      }
      _isDirty = true;
    });
  }

  void _addCueAtCurrentTime({
    LatLng? customCoords,
    AdminPlaceItem? targetPlace,
  }) {
    final host = _selectedPlace;
    if (host == null) return;

    final startSec = double.parse(_positionSeconds.toStringAsFixed(1));
    final colorHex =
        arFocusCuePresetColors[_cues.length % arFocusCuePresetColors.length];

    final newCue = targetPlace != null
        ? ArFocusCue(
            startSeconds: startSec,
            title: targetPlace.name,
            instructionText: '${targetPlace.name} yönüne bakın.',
            targetType: ArFocusTargetType.place,
            targetPlaceId: targetPlace.id,
            targetPlaceName: targetPlace.name,
            latitude: targetPlace.latitude,
            longitude: targetPlace.longitude,
            heightMeters: targetPlace.arHeightMeters,
            accentColorHex: colorHex,
            sortOrder: _cues.length + 1,
          )
        : ArFocusCue(
            startSeconds: startSec,
            title: 'Odak Noktası ${_cues.length + 1}',
            instructionText: 'Bu noktaya odaklanın.',
            targetType: ArFocusTargetType.customPoint,
            latitude: customCoords?.latitude ?? (host.latitude + 0.00018),
            longitude: customCoords?.longitude ?? (host.longitude + 0.00018),
            heightMeters: 4.0,
            accentColorHex: colorHex,
            sortOrder: _cues.length + 1,
          );

    setState(() {
      _cues.add(newCue);
      _cues.sort((a, b) => a.startSeconds.compareTo(b.startSeconds));
      _selectedCueIndex = _cues.indexOf(newCue);
      if (startSec + 10 > _durationSeconds) {
        _durationSeconds = startSec + 15;
      }
      _isDirty = true;
    });
    _syncCueEditorFromSelection();
  }

  void _deleteSelectedCue() {
    final idx = _selectedCueIndex;
    if (idx == null || idx < 0 || idx >= _cues.length) return;
    setState(() {
      _cues.removeAt(idx);
      _selectedCueIndex = _cues.isEmpty
          ? null
          : idx.clamp(0, _cues.length - 1).toInt();
      _isDirty = true;
    });
    _syncCueEditorFromSelection();
  }

  Future<void> _saveGuide() async {
    final placeId = _selectedPlaceId;
    if (placeId == null) return;

    setState(() {
      _isSaving = true;
      _errorMessage = null;
    });

    try {
      final saved = await widget.apiService.savePlaceArGuide(
        placeId,
        arEnabled: _arEnabled,
        arTriggerRadiusMeters: _arTriggerRadiusMeters,
        arHeightMeters: _arHeightMeters,
        arShortGuide: _shortGuideController.text,
        arAudioTrackId: _selectedAudioTrackId,
        arAudioAutoPlay: _arAudioAutoPlay,
        focusCues: _cues,
      );
      if (!mounted) return;
      setState(() {
        _cues = List<ArFocusCue>.from(saved.focusCues);
        if (_selectedCueIndex != null && _selectedCueIndex! >= _cues.length) {
          _selectedCueIndex = _cues.isEmpty ? null : _cues.length - 1;
        }
        _isDirty = false;
        _isSaving = false;
      });
      _syncCueEditorFromSelection();
      await widget.onDataChanged();
      _showSnack('AR ses rehberi ve ${_cues.length} odak noktası kaydedildi.');
    } on AdminApiException catch (e) {
      if (!mounted) return;
      if (e.statusCode == 401) {
        widget.onUnauthorized();
        return;
      }
      setState(() {
        _isSaving = false;
        _errorMessage = e.message;
      });
      _showSnack(e.message, isError: true);
    }
  }

  // --- Ses Oynatıcı Kontrolleri ---

  Future<void> _stopAudio() async {
    try {
      await _audioPlayer.stop();
    } catch (_) {}
    if (!mounted) return;
    setState(() {
      _isPlaying = false;
      _hasLoadedAudio = false;
      _loadedAudioTrackId = null;
    });
  }

  Future<void> _togglePlayPause() async {
    final track = _selectedTrack;
    if (track == null) {
      _showSnack('Önizleme için önce bir ses kaydı seçin veya yükleyin.',
          isError: true);
      return;
    }

    try {
      if (_isPlaying) {
        await _audioPlayer.pause();
        if (!mounted) return;
        setState(() => _isPlaying = false);
      } else if (_hasLoadedAudio && _loadedAudioTrackId == track.id) {
        await _audioPlayer.resume();
        if (!mounted) return;
        setState(() => _isPlaying = true);
      } else {
        final url = track.resolvedAudioUrl();
        await _audioPlayer.play(UrlSource(url));
        if (_positionSeconds > 0.2) {
          await _audioPlayer.seek(
            Duration(milliseconds: (_positionSeconds * 1000).round()),
          );
        }
        if (!mounted) return;
        setState(() {
          _isPlaying = true;
          _hasLoadedAudio = true;
          _loadedAudioTrackId = track.id;
        });
      }
    } catch (_) {
      _showSnack('Ses kaydı oynatılamadı. URL veya dosya formatını kontrol edin.',
          isError: true);
    }
  }

  Future<void> _seekTo(double seconds) async {
    final clamped = seconds.clamp(0.0, _durationSeconds).toDouble();
    setState(() => _positionSeconds = clamped);
    if (_hasLoadedAudio && _selectedTrack != null) {
      try {
        await _audioPlayer.seek(
          Duration(milliseconds: (clamped * 1000).round()),
        );
      } catch (_) {}
    }
  }

  // --- Ses Kütüphanesi İşlemleri ---

  Future<void> _pickAndUploadAudio() async {
    setState(() => _isUploadingAudio = true);
    try {
      final files = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: const ['mp3', 'm4a', 'wav', 'ogg'],
      );
      if (!mounted) return;
      if (files.isEmpty) {
        setState(() => _isUploadingAudio = false);
        return;
      }

      final file = files.first;
      final bytes = await file.readAsBytes();
      if (bytes.isEmpty) {
        setState(() => _isUploadingAudio = false);
        _showSnack('Seçilen ses dosyası okunamadı.', isError: true);
        return;
      }

      final defaultTitle = file.name.replaceAll(RegExp(r'\.[^.]+$'), '');
      final title = await _askAudioTitleDialog(initialTitle: defaultTitle);
      if (!mounted || title == null) {
        setState(() => _isUploadingAudio = false);
        return;
      }

      final created = await widget.apiService.uploadAudioTrack(
        bytes: bytes,
        filename: file.name,
        title: title,
      );
      if (!mounted) return;

      await _stopAudio();
      setState(() {
        _audioTracks = [created, ..._audioTracks];
        _selectedAudioTrackId = created.id;
        _durationSeconds = created.durationSeconds ?? 60.0;
        _isDirty = true;
        _isUploadingAudio = false;
      });
      _showSnack('"${created.title}" ses kütüphanesine yüklendi ve seçildi.');
    } on AdminApiException catch (e) {
      if (!mounted) return;
      if (e.statusCode == 401) {
        widget.onUnauthorized();
        return;
      }
      setState(() => _isUploadingAudio = false);
      _showSnack(e.message, isError: true);
    } catch (_) {
      if (!mounted) return;
      setState(() => _isUploadingAudio = false);
      _showSnack('Ses yükleme sırasında bir hata oluştu.', isError: true);
    }
  }

  Future<String?> _askAudioTitleDialog({required String initialTitle}) async {
    final controller = TextEditingController(text: initialTitle);
    final res = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Ses Kaydı Başlığı'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(
            labelText: 'Başlık',
            hintText: 'Örn. Saat Kulesi Tarihî Anlatım',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('İptal'),
          ),
          FilledButton(
            onPressed: () {
              final t = controller.text.trim();
              if (t.isNotEmpty) Navigator.of(ctx).pop(t);
            },
            child: const Text('Yükle'),
          ),
        ],
      ),
    );
    controller.dispose();
    return res;
  }

  Future<void> _openExternalAudioDialog() async {
    final titleCtrl = TextEditingController();
    final urlCtrl = TextEditingController();
    final durationCtrl = TextEditingController();

    final created = await showDialog<ArAudioTrack>(
      context: context,
      builder: (ctx) {
        var submitting = false;
        String? err;
        return StatefulBuilder(
          builder: (ctx, setLocal) => AlertDialog(
            title: const Text('Harici Ses URL\'si Ekle'),
            content: SizedBox(
              width: 420,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: titleCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Ses Başlığı *',
                      hintText: 'Örn. Truva Atı Sesli Rehber',
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: urlCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Ses URL\'si (http/https) *',
                      hintText: 'https://.../rehber.mp3',
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: durationCtrl,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(
                      labelText: 'Süre (saniye, opsiyonel)',
                      hintText: 'Örn. 95',
                    ),
                  ),
                  if (err != null) ...[
                    const SizedBox(height: 10),
                    Text(
                      err!,
                      style: TextStyle(
                        color: ctx.palette.errorColor,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: submitting ? null : () => Navigator.of(ctx).pop(),
                child: const Text('İptal'),
              ),
              FilledButton(
                onPressed: submitting
                    ? null
                    : () async {
                        final title = titleCtrl.text.trim();
                        final url = urlCtrl.text.trim();
                        if (title.isEmpty || url.isEmpty) {
                          setLocal(() => err = 'Başlık ve URL zorunludur.');
                          return;
                        }
                        setLocal(() {
                          submitting = true;
                          err = null;
                        });
                        try {
                          final dur = double.tryParse(
                            durationCtrl.text.trim().replaceAll(',', '.'),
                          );
                          final track =
                              await widget.apiService.addExternalAudioTrack(
                            title: title,
                            audioUrl: url,
                            durationSeconds: dur,
                          );
                          if (ctx.mounted) Navigator.of(ctx).pop(track);
                        } on AdminApiException catch (e) {
                          setLocal(() {
                            submitting = false;
                            err = e.message;
                          });
                        }
                      },
                child: submitting
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('Ekle'),
              ),
            ],
          ),
        );
      },
    );

    titleCtrl.dispose();
    urlCtrl.dispose();
    durationCtrl.dispose();

    if (created != null && mounted) {
      await _stopAudio();
      setState(() {
        _audioTracks = [created, ..._audioTracks];
        _selectedAudioTrackId = created.id;
        _durationSeconds = created.durationSeconds ?? 60.0;
        _isDirty = true;
      });
      _showSnack('"${created.title}" ses kütüphanesine eklendi.');
    }
  }

  Future<void> _openAudioLibraryDialog() async {
    await showDialog<void>(
      context: context,
      builder: (ctx) {
        final palette = ctx.palette;
        return StatefulBuilder(
          builder: (ctx, setLocal) => AlertDialog(
            title: Row(
              children: [
                Icon(Icons.library_music_rounded, color: palette.accentText),
                const SizedBox(width: 8),
                const Expanded(child: Text('Ortak Ses Kütüphanesi')),
                TextButton.icon(
                  onPressed: () async {
                    Navigator.of(ctx).pop();
                    await _pickAndUploadAudio();
                  },
                  icon: const Icon(Icons.upload_file_rounded, size: 18),
                  label: const Text('Yükle'),
                ),
              ],
            ),
            content: SizedBox(
              width: 520,
              height: 360,
              child: _audioTracks.isEmpty
                  ? Center(
                      child: Text(
                        'Henüz ses kaydı yok. Yeni bir .mp3/.wav dosyası yükleyin veya URL ekleyin.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: palette.mutedInk),
                      ),
                    )
                  : ListView.separated(
                      itemCount: _audioTracks.length,
                      separatorBuilder: (_, _) => const Divider(height: 1),
                      itemBuilder: (_, i) {
                        final t = _audioTracks[i];
                        final isSelected = t.id == _selectedAudioTrackId;
                        return ListTile(
                          leading: CircleAvatar(
                            backgroundColor: isSelected
                                ? palette.primary
                                : palette.elevatedSurface,
                            child: Icon(
                              Icons.graphic_eq_rounded,
                              color: isSelected
                                  ? Colors.white
                                  : palette.accentText,
                            ),
                          ),
                          title: Text(
                            t.title,
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          subtitle: Text(
                            '${t.formattedDuration} • ${t.assignedPlaceCount} mekanda kullanılıyor',
                            style: const TextStyle(fontSize: 12),
                          ),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              TextButton(
                                onPressed: () {
                                  setState(() {
                                    _selectedAudioTrackId = t.id;
                                    if (t.durationSeconds != null &&
                                        t.durationSeconds! > 0) {
                                      _durationSeconds = t.durationSeconds!;
                                    }
                                    _isDirty = true;
                                  });
                                  Navigator.of(ctx).pop();
                                },
                                child: Text(isSelected ? 'Seçili' : 'Seç'),
                              ),
                              IconButton(
                                tooltip: 'Sil',
                                onPressed: () async {
                                  try {
                                    await widget.apiService
                                        .deleteAudioTrack(t.id);
                                    if (!mounted) return;
                                    setState(() {
                                      _audioTracks.removeWhere(
                                          (x) => x.id == t.id);
                                      if (_selectedAudioTrackId == t.id) {
                                        _selectedAudioTrackId = null;
                                        _isDirty = true;
                                      }
                                    });
                                    setLocal(() {});
                                    _showSnack('"${t.title}" silindi.');
                                  } on AdminApiException catch (e) {
                                    _showSnack(e.message, isError: true);
                                  }
                                },
                                icon: Icon(
                                  Icons.delete_outline_rounded,
                                  color: palette.errorColor,
                                  size: 20,
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: const Text('Kapat'),
              ),
            ],
          ),
        );
      },
    );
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

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    if (widget.places.isEmpty) {
      return Center(
        child: Text(
          'AR rehberi düzenlemek için önce en az bir mekan ekleyin.',
          style: TextStyle(color: palette.mutedInk),
        ),
      );
    }

    final isWide = MediaQuery.sizeOf(context).width >= 980;

    return Column(
      children: [
        _buildTopBar(),
        if (_errorMessage != null)
          Container(
            width: double.infinity,
            color: palette.errorColor.withValues(
              alpha: palette.isDark ? 0.16 : 0.1,
            ),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Text(
              _errorMessage!,
              style: TextStyle(
                color: palette.errorColor,
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        Expanded(
          child: _isLoadingGuide
              ? const Center(child: CircularProgressIndicator())
              : isWide
                  ? Row(
                      children: [
                        Expanded(flex: 6, child: _buildInteractiveMapCanvas()),
                        VerticalDivider(width: 1, color: palette.border),
                        Expanded(flex: 4, child: _buildRightInspector()),
                      ],
                    )
                  : ListView(
                      padding: const EdgeInsets.all(12),
                      children: [
                        SizedBox(
                          height: 340,
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(16),
                            child: _buildInteractiveMapCanvas(),
                          ),
                        ),
                        const SizedBox(height: 12),
                        _buildRightInspector(scrollable: false),
                      ],
                    ),
        ),
        _buildAudioTimelineFooter(),
      ],
    );
  }

  Widget _buildTopBar() {
    final palette = context.palette;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: palette.cardSurface,
        border: Border(bottom: BorderSide(color: palette.border)),
      ),
      child: Wrap(
        spacing: 12,
        runSpacing: 10,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          SizedBox(
            width: 280,
            child: DropdownButtonFormField<String>(
              initialValue: _selectedPlaceId,
              isExpanded: true,
              decoration: const InputDecoration(
                labelText: 'Düzenlenen Mekan',
                prefixIcon: Icon(Icons.place_rounded, size: 18),
                isDense: true,
                contentPadding:
                    EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              ),
              items: widget.places
                  .map(
                    (p) => DropdownMenuItem<String>(
                      value: p.id,
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              '${p.name} (${p.cityName})',
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 13),
                            ),
                          ),
                          if (p.arAudioTrackId != null)
                            Padding(
                              padding: const EdgeInsets.only(left: 4),
                              child: Icon(
                                Icons.graphic_eq_rounded,
                                size: 15,
                                color: palette.accentText,
                              ),
                            ),
                        ],
                      ),
                    ),
                  )
                  .toList(),
              onChanged: (val) {
                if (val != null && val != _selectedPlaceId) {
                  _selectPlace(val);
                }
              },
            ),
          ),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'AR',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: palette.heading,
                ),
              ),
              Switch(
                value: _arEnabled,
                onChanged: (v) => setState(() {
                  _arEnabled = v;
                  _isDirty = true;
                }),
              ),
            ],
          ),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Yaklaşınca Otomatik Ses',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: palette.ink,
                ),
              ),
              Switch(
                value: _arAudioAutoPlay,
                onChanged: (v) => setState(() {
                  _arAudioAutoPlay = v;
                  _isDirty = true;
                }),
              ),
            ],
          ),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Yarıçap: ${_arTriggerRadiusMeters}m',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: palette.heading,
                ),
              ),
              SizedBox(
                width: 130,
                child: Slider(
                  min: 15,
                  max: 500,
                  divisions: 97,
                  value: _arTriggerRadiusMeters.clamp(15, 500).toDouble(),
                  onChanged: (v) => setState(() {
                    _arTriggerRadiusMeters = v.round();
                    _isDirty = true;
                  }),
                ),
              ),
            ],
          ),
          FilledButton.icon(
            onPressed: _isSaving ? null : _saveGuide,
            style: FilledButton.styleFrom(
              backgroundColor: _isDirty
                  ? (palette.isDark
                      ? const Color(0xFF05855C)
                      : AppColors.deepBlue)
                  : (palette.isDark ? palette.elevatedSurface : AppColors.navy),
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
            label: Text(_isDirty ? 'Değişiklikleri Kaydet' : 'Kaydet'),
          ),
        ],
      ),
    );
  }

  Widget _buildInteractiveMapCanvas() {
    final host = _selectedPlace;
    if (host == null) return const SizedBox.shrink();

    final hostLatLng = LatLng(host.latitude, host.longitude);
    final liveCue = _livePreviewCue;
    final selectedCue = _selectedCue;

    final polylines = <Polyline>[];
    for (var i = 0; i < _cues.length; i++) {
      final cue = _cues[i];
      final pt = cue.coordinates;
      if (pt == null) continue;
      final isLive = liveCue != null &&
          liveCue.startSeconds == cue.startSeconds &&
          liveCue.title == cue.title;
      polylines.add(
        Polyline(
          points: [hostLatLng, pt],
          color: cue.accentColor.withValues(alpha: isLive ? 0.95 : 0.55),
          strokeWidth: isLive ? 4.0 : 2.2,
        ),
      );
    }

    return Stack(
      children: [
        FlutterMap(
          mapController: _mapController,
          options: MapOptions(
            initialCenter: hostLatLng,
            initialZoom: 17.2,
            minZoom: 5,
            maxZoom: 20,
            onTap: (_, tappedPoint) {
              if (_selectedCue != null &&
                  _selectedCue!.targetType == ArFocusTargetType.customPoint) {
                _updateSelectedCue(
                  _selectedCue!.copyWith(
                    latitude: tappedPoint.latitude,
                    longitude: tappedPoint.longitude,
                  ),
                );
              } else {
                _addCueAtCurrentTime(customCoords: tappedPoint);
              }
            },
          ),
          children: [
            TileLayer(
              key: ValueKey('${_isSatellite}_${context.isDarkMode}'),
              urlTemplate: resolveMapTileUrl(
                isSatellite: _isSatellite,
                isDarkMode: context.isDarkMode,
              ),
              tileBuilder: resolveMapTileBuilder(
                isSatellite: _isSatellite,
                isDarkMode: context.isDarkMode,
              ),
              userAgentPackageName: 'com.tubitak.canakkale',
            ),
            CircleLayer(
              circles: [
                CircleMarker(
                  point: hostLatLng,
                  radius: _arTriggerRadiusMeters.toDouble(),
                  useRadiusInMeter: true,
                  color: AppColors.primaryBlue.withValues(alpha: 0.14),
                  borderColor: AppColors.primaryBlue.withValues(alpha: 0.7),
                  borderStrokeWidth: 2,
                ),
              ],
            ),
            PolylineLayer(polylines: polylines),
            MarkerLayer(
              markers: [
                // Diğer kayıtlı mekanlar (tıklayıp hedef mekan yapılabilir)
                for (final other in widget.places)
                  if (other.id != host.id)
                    Marker(
                      point: LatLng(other.latitude, other.longitude),
                      width: 34,
                      height: 34,
                      child: GestureDetector(
                        onTap: () {
                          if (_selectedCue != null &&
                              _selectedCue!.targetType ==
                                  ArFocusTargetType.place) {
                            _updateSelectedCue(
                              _selectedCue!.copyWith(
                                targetPlaceId: other.id,
                                targetPlaceName: other.name,
                                latitude: other.latitude,
                                longitude: other.longitude,
                                heightMeters: other.arHeightMeters,
                              ),
                            );
                          } else {
                            _addCueAtCurrentTime(targetPlace: other);
                          }
                        },
                        child: Tooltip(
                          message: 'Kayıtlı mekanı odak yap: ${other.name}',
                          child: Container(
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.88),
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: AppColors.navy.withValues(alpha: 0.6),
                                width: 1.5,
                              ),
                            ),
                            child: const Icon(
                              Icons.account_balance_rounded,
                              size: 16,
                              color: AppColors.navy,
                            ),
                          ),
                        ),
                      ),
                    ),

                // Ana mekan pini
                Marker(
                  point: hostLatLng,
                  width: 44,
                  height: 44,
                  child: Tooltip(
                    message: 'Ana Mekan: ${host.name}',
                    child: Container(
                      decoration: BoxDecoration(
                        color: AppColors.primaryBlue,
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 3),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.35),
                            blurRadius: 8,
                          ),
                        ],
                      ),
                      child: const Icon(
                        Icons.flag_rounded,
                        color: Colors.white,
                        size: 20,
                      ),
                    ),
                  ),
                ),

                // Odak noktası pinleri
                for (var i = 0; i < _cues.length; i++)
                  if (_cues[i].coordinates != null)
                    Marker(
                      point: _cues[i].coordinates!,
                      width: 46,
                      height: 46,
                      child: GestureDetector(
                        onTap: () {
                          setState(() => _selectedCueIndex = i);
                          _syncCueEditorFromSelection();
                          unawaited(_seekTo(_cues[i].startSeconds));
                        },
                        child: _CueMapPin(
                          index: i + 1,
                          cue: _cues[i],
                          isSelected: _selectedCueIndex == i,
                          isLiveActive: liveCue != null &&
                              liveCue.startSeconds == _cues[i].startSeconds &&
                              liveCue.title == _cues[i].title,
                        ),
                      ),
                    ),
              ],
            ),
          ],
        ),

        // Sol üst: kullanım ipucu + harita katman düğmesi
        Positioned(
          top: 12,
          left: 12,
          right: 76,
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: AppColors.navy.withValues(alpha: 0.86),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.touch_app_rounded,
                        color: AppColors.softSky, size: 16),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        selectedCue != null &&
                                selectedCue.targetType ==
                                    ArFocusTargetType.customPoint
                            ? 'Haritaya dokun: "${selectedCue.title}" konumunu taşı'
                            : 'Haritaya dokun: ${formatAudioSeconds(_positionSeconds)} anına yeni odak ekle',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              ActionChip(
                avatar: Icon(
                  _isSatellite ? Icons.map_rounded : Icons.satellite_alt_rounded,
                  size: 16,
                ),
                label: Text(_isSatellite ? 'Sokak' : 'Uydu'),
                onPressed: () => setState(() => _isSatellite = !_isSatellite),
              ),
            ],
          ),
        ),

        // Canlı önizleme aktif odak göstergesi
        if (liveCue != null)
          Positioned(
            bottom: 14,
            left: 14,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: AppColors.navy.withValues(alpha: 0.9),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: liveCue.accentColor, width: 1.5),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.center_focus_strong_rounded,
                      color: liveCue.accentColor, size: 16),
                  const SizedBox(width: 6),
                  Text(
                    'Canlı Odak (${formatAudioSeconds(_positionSeconds)}): ${liveCue.title} • ${liveCue.heightMeters.toStringAsFixed(1)}m',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ),

        // Sağ kenar: Görsel dikey yükseklik kaydırıcısı (seçili customPoint için)
        if (selectedCue != null &&
            selectedCue.targetType == ArFocusTargetType.customPoint)
          Positioned(
            top: 64,
            right: 12,
            bottom: 24,
            child: Container(
              width: 58,
              padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
              decoration: BoxDecoration(
                color: AppColors.navy.withValues(alpha: 0.88),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: selectedCue.accentColor.withValues(alpha: 0.8),
                ),
              ),
              child: Column(
                children: [
                  const Icon(Icons.height_rounded,
                      color: AppColors.softSky, size: 18),
                  const SizedBox(height: 2),
                  Text(
                    '${selectedCue.heightMeters.toStringAsFixed(1)}m',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Expanded(
                    child: RotatedBox(
                      quarterTurns: 3,
                      child: Slider(
                        min: 0,
                        max: 80,
                        divisions: 160,
                        activeColor: selectedCue.accentColor,
                        value: selectedCue.heightMeters.clamp(0.0, 80.0),
                        onChanged: (val) => _updateSelectedCue(
                          selectedCue.copyWith(heightMeters: val),
                        ),
                      ),
                    ),
                  ),
                  const Text(
                    'Zemin',
                    style: TextStyle(color: Colors.white60, fontSize: 9.5),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildRightInspector({bool scrollable = true}) {
    final palette = context.palette;
    final selectedCue = _selectedCue;
    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // 1. Ses Kaydı Atama Kartı
        Card(
          margin: EdgeInsets.zero,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.headphones_rounded,
                        color: palette.accentText, size: 20),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Otomatik Başlayacak Ses Kaydı',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 14,
                          color: palette.heading,
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: _openAudioLibraryDialog,
                      child: Text('Kütüphane (${_audioTracks.length})'),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                if (_isLoadingTracks)
                  const LinearProgressIndicator()
                else
                  DropdownButtonFormField<int?>(
                    initialValue: _audioTracks
                            .any((t) => t.id == _selectedAudioTrackId)
                        ? _selectedAudioTrackId
                        : null,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Atanmış Ses Kaydı',
                      isDense: true,
                    ),
                    items: [
                      const DropdownMenuItem<int?>(
                        value: null,
                        child: Text('— Ses kaydı atanmamış —'),
                      ),
                      for (final t in _audioTracks)
                        DropdownMenuItem<int?>(
                          value: t.id,
                          child: Text(
                            '${t.title} (${t.formattedDuration})',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ],
                    onChanged: (val) async {
                      await _stopAudio();
                      setState(() {
                        _selectedAudioTrackId = val;
                        final found = _selectedTrack;
                        if (found?.durationSeconds != null &&
                            found!.durationSeconds! > 0) {
                          _durationSeconds = found.durationSeconds!;
                        }
                        _isDirty = true;
                      });
                    },
                  ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    OutlinedButton.icon(
                      onPressed:
                          _isUploadingAudio ? null : _pickAndUploadAudio,
                      icon: _isUploadingAudio
                          ? const SizedBox(
                              width: 14,
                              height: 14,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.upload_file_rounded, size: 16),
                      label: const Text('Ses Yükle (.mp3/.wav)'),
                    ),
                    OutlinedButton.icon(
                      onPressed: _openExternalAudioDialog,
                      icon: const Icon(Icons.link_rounded, size: 16),
                      label: const Text('Harici URL'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),

        // 2. Seçili Odak Noktası Editörü
        Card(
          margin: EdgeInsets.zero,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: selectedCue == null
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Odak Noktası Seçilmedi',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          color: palette.heading,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Aşağıdaki ses zaman çizelgesinden "Bu Saniyede Odak Ekle" butonuna basın veya doğrudan haritada bir noktaya tıklayın.',
                        style: TextStyle(
                          fontSize: 12.5,
                          color: palette.mutedInk,
                        ),
                      ),
                      const SizedBox(height: 10),
                      FilledButton.icon(
                        onPressed: () => _addCueAtCurrentTime(),
                        icon: const Icon(Icons.add_location_alt_rounded,
                            size: 18),
                        label: Text(
                          '${formatAudioSeconds(_positionSeconds)} Anına Odak Ekle',
                        ),
                      ),
                    ],
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          CircleAvatar(
                            radius: 13,
                            backgroundColor: selectedCue.accentColor,
                            child: Text(
                              '${(_selectedCueIndex ?? 0) + 1}',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Seçili Odak Noktası',
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 14,
                                color: palette.heading,
                              ),
                            ),
                          ),
                          IconButton(
                            tooltip: 'Odağı Sil',
                            onPressed: _deleteSelectedCue,
                            icon: Icon(
                              Icons.delete_outline_rounded,
                              color: palette.errorColor,
                              size: 20,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      SegmentedButton<ArFocusTargetType>(
                        segments: const [
                          ButtonSegment(
                            value: ArFocusTargetType.customPoint,
                            icon: Icon(Icons.place_rounded, size: 16),
                            label: Text('Harita Noktası'),
                          ),
                          ButtonSegment(
                            value: ArFocusTargetType.place,
                            icon: Icon(Icons.account_balance_rounded, size: 16),
                            label: Text('Kayıtlı Mekan'),
                          ),
                        ],
                        selected: {selectedCue.targetType},
                        onSelectionChanged: (set) {
                          final nextType = set.first;
                          if (nextType == ArFocusTargetType.place) {
                            final fallback = widget.places.firstWhere(
                              (p) => p.id != _selectedPlaceId,
                              orElse: () => widget.places.first,
                            );
                            _updateSelectedCue(
                              selectedCue.copyWith(
                                targetType: ArFocusTargetType.place,
                                targetPlaceId: fallback.id,
                                targetPlaceName: fallback.name,
                                latitude: fallback.latitude,
                                longitude: fallback.longitude,
                                heightMeters: fallback.arHeightMeters,
                              ),
                            );
                          } else {
                            _updateSelectedCue(
                              selectedCue.copyWith(
                                targetType: ArFocusTargetType.customPoint,
                                clearTargetPlaceId: true,
                                clearTargetPlaceName: true,
                              ),
                            );
                          }
                        },
                      ),
                      const SizedBox(height: 10),
                      if (selectedCue.targetType ==
                          ArFocusTargetType.place) ...[
                        DropdownButtonFormField<String>(
                          initialValue: widget.places.any(
                                  (p) => p.id == selectedCue.targetPlaceId)
                              ? selectedCue.targetPlaceId
                              : null,
                          isExpanded: true,
                          decoration: const InputDecoration(
                            labelText: 'Odaklanılacak Kayıtlı Mekan',
                            isDense: true,
                          ),
                          items: widget.places
                              .map(
                                (p) => DropdownMenuItem<String>(
                                  value: p.id,
                                  child: Text(
                                    '${p.name} (${p.cityName})',
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              )
                              .toList(),
                          onChanged: (pid) {
                            if (pid == null) return;
                            final target =
                                widget.places.firstWhere((p) => p.id == pid);
                            _updateSelectedCue(
                              selectedCue.copyWith(
                                targetPlaceId: target.id,
                                targetPlaceName: target.name,
                                latitude: target.latitude,
                                longitude: target.longitude,
                                heightMeters: target.arHeightMeters,
                              ),
                            );
                          },
                        ),
                        const SizedBox(height: 10),
                      ],
                      TextField(
                        controller: _cueTitleController,
                        decoration: const InputDecoration(
                          labelText: 'Odak Başlığı *',
                          hintText: 'Örn. Saat Kadranı / Giriş Çeşmesi',
                          isDense: true,
                        ),
                        onChanged: (val) {
                          if (_syncingCueFields) return;
                          _updateSelectedCue(selectedCue.copyWith(title: val));
                        },
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: _cueInstructionController,
                        maxLines: 2,
                        decoration: const InputDecoration(
                          labelText: 'Ekranda Görünecek Yönlendirme',
                          hintText: 'Örn. Yukarıdaki kesme taş kadrana bakın.',
                          isDense: true,
                        ),
                        onChanged: (val) {
                          if (_syncingCueFields) return;
                          _updateSelectedCue(
                            selectedCue.copyWith(instructionText: val),
                          );
                        },
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _cueStartController,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                      decimal: true),
                              decoration: InputDecoration(
                                labelText: 'Başlangıç (sn)',
                                isDense: true,
                                suffixIcon: IconButton(
                                  tooltip: 'Şu anki ses saniyesini al',
                                  icon: const Icon(Icons.my_location_rounded,
                                      size: 16),
                                  onPressed: () {
                                    final s = double.parse(
                                        _positionSeconds.toStringAsFixed(1));
                                    _cueStartController.text =
                                        s.toStringAsFixed(1);
                                    _updateSelectedCue(
                                      selectedCue.copyWith(startSeconds: s),
                                      sortCues: true,
                                    );
                                  },
                                ),
                              ),
                              onChanged: (val) {
                                if (_syncingCueFields) return;
                                final parsed = double.tryParse(
                                    val.trim().replaceAll(',', '.'));
                                if (parsed != null && parsed >= 0) {
                                  _updateSelectedCue(
                                    selectedCue.copyWith(startSeconds: parsed),
                                  );
                                }
                              },
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: TextField(
                              controller: _cueEndController,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                      decimal: true),
                              decoration: const InputDecoration(
                                labelText: 'Bitiş (sn, ops.)',
                                hintText: 'Sonrakine kadar',
                                isDense: true,
                              ),
                              onChanged: (val) {
                                if (_syncingCueFields) return;
                                if (val.trim().isEmpty) {
                                  _updateSelectedCue(
                                    selectedCue.copyWith(clearEndSeconds: true),
                                  );
                                  return;
                                }
                                final parsed = double.tryParse(
                                    val.trim().replaceAll(',', '.'));
                                if (parsed != null &&
                                    parsed > selectedCue.startSeconds) {
                                  _updateSelectedCue(
                                    selectedCue.copyWith(endSeconds: parsed),
                                  );
                                }
                              },
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Text(
                            'Vurgu Rengi:',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: palette.mutedInk,
                            ),
                          ),
                          const SizedBox(width: 8),
                          for (final hex in arFocusCuePresetColors)
                            Padding(
                              padding: const EdgeInsets.only(right: 6),
                              child: GestureDetector(
                                onTap: () => _updateSelectedCue(
                                  selectedCue.copyWith(accentColorHex: hex),
                                ),
                                child: Container(
                                  width: 22,
                                  height: 22,
                                  decoration: BoxDecoration(
                                    color: parseCueAccentColor(hex),
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: selectedCue.accentColorHex == hex
                                          ? palette.heading
                                          : palette.border,
                                      width: selectedCue.accentColorHex == hex
                                          ? 2.5
                                          : 1.5,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
          ),
        ),
        const SizedBox(height: 12),

        // 3. Odak Zaman Çizelgesi Listesi
        Text(
          'Odak Akışı (${_cues.length})',
          style: TextStyle(
            fontWeight: FontWeight.w800,
            fontSize: 13.5,
            color: palette.heading,
          ),
        ),
        const SizedBox(height: 6),
        if (_cues.isEmpty)
          Text(
            'Henüz odak noktası eklenmedi.',
            style: TextStyle(fontSize: 12.5, color: palette.mutedInk),
          )
        else
          ...List.generate(_cues.length, (i) {
            final c = _cues[i];
            final isSelected = i == _selectedCueIndex;
            return Card(
              margin: const EdgeInsets.only(bottom: 6),
              color: isSelected
                  ? c.accentColor.withValues(
                      alpha: palette.isDark ? 0.22 : 0.12,
                    )
                  : palette.cardSurface,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: BorderSide(
                  color: isSelected ? c.accentColor : palette.border,
                  width: isSelected ? 1.5 : 1,
                ),
              ),
              child: ListTile(
                dense: true,
                leading: CircleAvatar(
                  radius: 13,
                  backgroundColor: c.accentColor,
                  child: Text(
                    '${i + 1}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                title: Text(
                  c.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                  ),
                ),
                subtitle: Text(
                  '${formatAudioSeconds(c.startSeconds)}'
                  '${c.endSeconds != null ? ' – ${formatAudioSeconds(c.endSeconds!)}' : ''}'
                  ' • ${c.targetType == ArFocusTargetType.place ? (c.targetPlaceName ?? 'Mekan') : '${c.heightMeters.toStringAsFixed(1)}m'}',
                  style: const TextStyle(fontSize: 11.5),
                ),
                onTap: () {
                  setState(() => _selectedCueIndex = i);
                  _syncCueEditorFromSelection();
                  unawaited(_seekTo(c.startSeconds));
                  if (c.coordinates != null) {
                    try {
                      _mapController.move(
                        c.coordinates!,
                        _mapController.camera.zoom,
                      );
                    } catch (_) {}
                  }
                },
              ),
            );
          }),
      ],
    );

    if (!scrollable) return content;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(14),
      child: content,
    );
  }

  Widget _buildAudioTimelineFooter() {
    final track = _selectedTrack;
    final progress = _durationSeconds > 0
        ? (_positionSeconds / _durationSeconds).clamp(0.0, 1.0)
        : 0.0;

    return Container(
      color: AppColors.navy,
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              IconButton.filled(
                onPressed: _togglePlayPause,
                style: IconButton.styleFrom(
                  backgroundColor: AppColors.skyBlue,
                  foregroundColor: Colors.white,
                ),
                icon: Icon(
                  _isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                ),
              ),
              const SizedBox(width: 4),
              IconButton(
                tooltip: '-5 sn',
                onPressed: () => _seekTo(_positionSeconds - 5),
                icon: const Icon(Icons.replay_5_rounded, color: Colors.white70),
              ),
              IconButton(
                tooltip: '+5 sn',
                onPressed: () => _seekTo(_positionSeconds + 5),
                icon:
                    const Icon(Icons.forward_5_rounded, color: Colors.white70),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      track?.title ??
                          'Ses kaydı seçilmedi (zaman çizelgesini manuel test edebilirsiniz)',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      '${formatAudioSeconds(_positionSeconds)} / ${formatAudioSeconds(_durationSeconds)}',
                      style: const TextStyle(
                        color: AppColors.softSky,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              FilledButton.icon(
                onPressed: () => _addCueAtCurrentTime(),
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFFF59E0B),
                  foregroundColor: AppColors.navy,
                ),
                icon: const Icon(Icons.add_circle_rounded, size: 18),
                label: Text(
                  'Bu Saniyede Odak Ekle (${formatAudioSeconds(_positionSeconds)})',
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          LayoutBuilder(
            builder: (context, constraints) {
              final w = constraints.maxWidth;
              return GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapDown: (details) {
                  if (w <= 0) return;
                  final ratio = (details.localPosition.dx / w).clamp(0.0, 1.0);
                  unawaited(_seekTo(ratio * _durationSeconds));
                },
                onHorizontalDragUpdate: (details) {
                  if (w <= 0) return;
                  final ratio = (details.localPosition.dx / w).clamp(0.0, 1.0);
                  unawaited(_seekTo(ratio * _durationSeconds));
                },
                child: SizedBox(
                  height: 36,
                  child: Stack(
                    alignment: Alignment.centerLeft,
                    children: [
                      // Arka plan rayı
                      Container(
                        height: 8,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(999),
                        ),
                      ),
                      // İlerleme çubuğu
                      FractionallySizedBox(
                        widthFactor: progress,
                        child: Container(
                          height: 8,
                          decoration: BoxDecoration(
                            color: AppColors.skyBlue,
                            borderRadius: BorderRadius.circular(999),
                          ),
                        ),
                      ),
                      // Odak noktası işaretçileri
                      for (var i = 0; i < _cues.length; i++)
                        Positioned(
                          left: ((_cues[i].startSeconds /
                                      math.max(_durationSeconds, 1.0))
                                  .clamp(0.0, 1.0) *
                              math.max(0.0, w - 24)),
                          child: GestureDetector(
                            onTap: () {
                              setState(() => _selectedCueIndex = i);
                              _syncCueEditorFromSelection();
                              unawaited(_seekTo(_cues[i].startSeconds));
                            },
                            child: Tooltip(
                              message:
                                  '${formatAudioSeconds(_cues[i].startSeconds)} • ${_cues[i].title}',
                              child: Container(
                                width: 24,
                                height: 24,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: _cues[i].accentColor,
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: _selectedCueIndex == i
                                        ? Colors.white
                                        : AppColors.navy,
                                    width: _selectedCueIndex == i ? 2.5 : 1.5,
                                  ),
                                ),
                                child: Text(
                                  '${i + 1}',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _CueMapPin extends StatelessWidget {
  const _CueMapPin({
    required this.index,
    required this.cue,
    required this.isSelected,
    required this.isLiveActive,
  });

  final int index;
  final ArFocusCue cue;
  final bool isSelected;
  final bool isLiveActive;

  @override
  Widget build(BuildContext context) {
    final color = cue.accentColor;
    return Tooltip(
      message: '${formatAudioSeconds(cue.startSeconds)} • ${cue.title}',
      child: AnimatedScale(
        scale: isLiveActive ? 1.2 : (isSelected ? 1.1 : 1.0),
        duration: const Duration(milliseconds: 180),
        child: Container(
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
            border: Border.all(
              color: isLiveActive || isSelected ? Colors.white : AppColors.navy,
              width: isLiveActive ? 3.2 : 2.2,
            ),
            boxShadow: [
              BoxShadow(
                color: color.withValues(alpha: isLiveActive ? 0.85 : 0.45),
                blurRadius: isLiveActive ? 14 : 6,
                spreadRadius: isLiveActive ? 2 : 0,
              ),
            ],
          ),
          child: Text(
            '$index',
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w900,
              fontSize: 13,
            ),
          ),
        ),
      ),
    );
  }
}
