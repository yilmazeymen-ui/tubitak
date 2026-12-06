import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';

import '../models/ar_audio_guide.dart';
import '../models/ar_target.dart';
import '../models/historical_place.dart';

/// Testlerde mock'lanabilir ses oynatıcı adaptörü.
abstract class ArAudioPlaybackAdapter {
  Stream<Duration> get onPositionChanged;
  Stream<Duration> get onDurationChanged;
  Stream<void> get onPlayerComplete;

  Future<void> playUrl(String url);
  Future<void> pause();
  Future<void> resume();
  Future<void> stop();
  Future<void> seek(Duration position);
  Future<void> setVolume(double volume);
  Future<void> dispose();
}

/// `audioplayers` paketi tabanlı gerçek çok-platformlu oynatıcı adaptörü.
class AudioplayersPlaybackAdapter implements ArAudioPlaybackAdapter {
  AudioplayersPlaybackAdapter() : _player = AudioPlayer();

  final AudioPlayer _player;

  @override
  Stream<Duration> get onPositionChanged => _player.onPositionChanged;

  @override
  Stream<Duration> get onDurationChanged => _player.onDurationChanged;

  @override
  Stream<void> get onPlayerComplete => _player.onPlayerComplete;

  @override
  Future<void> playUrl(String url) async {
    await _player.play(UrlSource(url));
  }

  @override
  Future<void> pause() => _player.pause();

  @override
  Future<void> resume() => _player.resume();

  @override
  Future<void> stop() => _player.stop();

  @override
  Future<void> seek(Duration position) => _player.seek(position);

  @override
  Future<void> setVolume(double volume) => _player.setVolume(volume);

  @override
  Future<void> dispose() => _player.dispose();
}

/// AR kamerası açıkken hedefe yaklaşma durumunu izleyerek otomatik ses kaydı başlatan
/// ve sesin o anki saniyesine göre aktif AR odak noktasını (`ArFocusCue`) yöneten kontrolcü.
class ArAudioGuideController extends ChangeNotifier {
  ArAudioGuideController({
    ArAudioPlaybackAdapter? adapter,
  }) : _adapter = adapter ?? AudioplayersPlaybackAdapter() {
    _positionSub = _adapter.onPositionChanged.listen(_handlePositionUpdate);
    _durationSub = _adapter.onDurationChanged.listen(_handleDurationUpdate);
    _completeSub = _adapter.onPlayerComplete.listen((_) => _handleComplete());
  }

  final ArAudioPlaybackAdapter _adapter;

  StreamSubscription<Duration>? _positionSub;
  StreamSubscription<Duration>? _durationSub;
  StreamSubscription<void>? _completeSub;

  HistoricalPlace? _boundPlace;
  bool _hasStartedCurrentSource = false;
  bool _isPlaying = false;
  bool _isLoading = false;
  bool _isMuted = false;
  bool _focusSyncEnabled = true;
  double _positionSeconds = 0.0;
  double _durationSeconds = 0.0;
  ArFocusCue? _activeFocusCue;
  String? _errorMessage;
  bool _disposed = false;

  final Set<String> _autoStartedPlaceIds = <String>{};

  HistoricalPlace? get boundPlace => _boundPlace;
  ArAudioTrack? get track => _boundPlace?.arAudioTrack;
  List<ArFocusCue> get cues => _boundPlace?.arFocusCues ?? const [];
  bool get hasAudioGuide => track != null && track!.audioUrl.trim().isNotEmpty;
  bool get isPlaying => _isPlaying;
  bool get isLoading => _isLoading;
  bool get isMuted => _isMuted;
  bool get focusSyncEnabled => _focusSyncEnabled;
  double get positionSeconds => _positionSeconds;
  double get durationSeconds {
    if (_durationSeconds > 0) return _durationSeconds;
    return track?.durationSeconds ?? 0.0;
  }

  ArFocusCue? get activeFocusCue => _focusSyncEnabled ? _activeFocusCue : null;
  String? get errorMessage => _errorMessage;

  /// `ArSensorController` her güncellendiğinde çağrılır.
  /// - Aktif mekan değiştiyse yeni mekanın ses rehberine geçer.
  /// - Tetikleme yarıçapı içindeyse ve `arAudioAutoPlay` açıksa sesi otomatik başlatır.
  void onProximityUpdated(ArTarget? target) {
    if (_disposed) return;

    final place = target?.place;
    if (place == null) {
      if (_boundPlace != null) {
        unawaited(_resetForPlace(null));
      }
      return;
    }

    if (_boundPlace?.id != place.id) {
      unawaited(_resetForPlace(place, autoTrigger: target!.isWithinTriggerRadius));
      return;
    }

    if (target!.isWithinTriggerRadius &&
        hasAudioGuide &&
        place.arAudioAutoPlay &&
        !_isPlaying &&
        !_isLoading &&
        !_autoStartedPlaceIds.contains(place.id)) {
      _autoStartedPlaceIds.add(place.id);
      unawaited(play());
    }
  }

  Future<void> _resetForPlace(
    HistoricalPlace? place, {
    bool autoTrigger = false,
  }) async {
    if (_isPlaying || _hasStartedCurrentSource) {
      try {
        await _adapter.stop();
      } catch (_) {}
    }
    if (_disposed) return;

    _boundPlace = place;
    _hasStartedCurrentSource = false;
    _isPlaying = false;
    _isLoading = false;
    _positionSeconds = 0.0;
    _durationSeconds = place?.arAudioTrack?.durationSeconds ?? 0.0;
    _activeFocusCue = null;
    _errorMessage = null;
    _safeNotify();

    if (autoTrigger &&
        place != null &&
        hasAudioGuide &&
        place.arAudioAutoPlay &&
        !_autoStartedPlaceIds.contains(place.id)) {
      _autoStartedPlaceIds.add(place.id);
      await play();
    }
  }

  /// Belirli bir tarihî yerin ses kaydını (kamera açmadan haritada dinleme vb.)
  /// doğrudan bağlar ve oynatmaya başlar.
  Future<void> playForPlace(HistoricalPlace place) async {
    if (_disposed) return;
    if (_boundPlace?.id != place.id) {
      await _resetForPlace(place, autoTrigger: false);
    }
    if (_disposed || !hasAudioGuide) return;
    if (!_isPlaying) {
      await play();
    }
  }

  /// Oynatmayı tamamen durdurur ve bağlı mekanı temizler.
  Future<void> stop() async {
    if (_disposed) return;
    await _resetForPlace(null, autoTrigger: false);
  }

  Future<void> play() async {
    if (_disposed || !hasAudioGuide) return;
    _errorMessage = null;

    try {
      if (!_hasStartedCurrentSource) {
        _isLoading = true;
        _safeNotify();

        final url = track!.resolvedAudioUrl();
        await _adapter.setVolume(_isMuted ? 0.0 : 1.0);
        await _adapter.playUrl(url);
        if (_disposed) return;

        _hasStartedCurrentSource = true;
        _isLoading = false;
        _isPlaying = true;
        _updateActiveCue();
        _safeNotify();
      } else {
        await _adapter.resume();
        if (_disposed) return;
        _isPlaying = true;
        _safeNotify();
      }
    } catch (_) {
      if (_disposed) return;
      _isLoading = false;
      _isPlaying = false;
      _errorMessage = 'Ses kaydı oynatılamadı.';
      _safeNotify();
    }
  }

  Future<void> pause() async {
    if (_disposed || !_isPlaying) return;
    try {
      await _adapter.pause();
    } catch (_) {}
    if (_disposed) return;
    _isPlaying = false;
    _safeNotify();
  }

  Future<void> togglePlayPause() async {
    if (_isPlaying) {
      await pause();
    } else {
      await play();
    }
  }

  Future<void> seekTo(double seconds) async {
    if (_disposed || !hasAudioGuide) return;
    final maxSec = durationSeconds > 0 ? durationSeconds : seconds;
    final clamped = seconds.clamp(0.0, maxSec > 0 ? maxSec : 86400.0).toDouble();

    if (!_hasStartedCurrentSource) {
      await play();
    }
    try {
      await _adapter.seek(Duration(milliseconds: (clamped * 1000).round()));
    } catch (_) {}
    if (_disposed) return;
    _positionSeconds = clamped;
    _updateActiveCue();
    _safeNotify();
  }

  Future<void> seekBy(double deltaSeconds) async {
    await seekTo(_positionSeconds + deltaSeconds);
  }

  Future<void> jumpToCue(ArFocusCue cue) async {
    _focusSyncEnabled = true;
    await seekTo(cue.startSeconds);
  }

  Future<void> toggleMute() async {
    if (_disposed) return;
    _isMuted = !_isMuted;
    try {
      await _adapter.setVolume(_isMuted ? 0.0 : 1.0);
    } catch (_) {}
    _safeNotify();
  }

  void setFocusSyncEnabled(bool enabled) {
    if (_disposed || _focusSyncEnabled == enabled) return;
    _focusSyncEnabled = enabled;
    _safeNotify();
  }

  void _handlePositionUpdate(Duration position) {
    if (_disposed) return;
    final secs = position.inMilliseconds / 1000.0;
    if ((secs - _positionSeconds).abs() < 0.05 && _activeFocusCue != null) {
      return;
    }
    _positionSeconds = secs;
    _updateActiveCue();
    _safeNotify();
  }

  void _handleDurationUpdate(Duration duration) {
    if (_disposed) return;
    final secs = duration.inMilliseconds / 1000.0;
    if (secs > 0) {
      _durationSeconds = secs;
      _safeNotify();
    }
  }

  void _handleComplete() {
    if (_disposed) return;
    _isPlaying = false;
    _hasStartedCurrentSource = false;
    _positionSeconds = durationSeconds;
    _activeFocusCue = null;
    _safeNotify();
  }

  void _updateActiveCue() {
    if (_boundPlace == null) {
      _activeFocusCue = null;
      return;
    }
    _activeFocusCue = resolveActiveFocusCue(cues, _positionSeconds);
  }

  void _safeNotify() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _positionSub?.cancel();
    _durationSub?.cancel();
    _completeSub?.cancel();
    unawaited(_adapter.dispose());
    super.dispose();
  }
}
