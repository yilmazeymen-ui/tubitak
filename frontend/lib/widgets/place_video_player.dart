import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:video_player/video_player.dart';

import '../models/historical_place.dart';
import '../theme/app_theme.dart';
import '../utils/external_link.dart';

/// Videonun o anki oynatma konumu, oynatma durumu ve ses bilgisini taşır.
class PlaceVideoPlaybackSnapshot {
  const PlaceVideoPlaybackSnapshot({
    this.position = Duration.zero,
    this.isPlaying = false,
    this.isMuted = false,
  });

  final Duration position;
  final bool isPlaying;
  final bool isMuted;
}

/// Tam ekran video penceresi kapanırken aktif video ve oynatma durumunu döner.
class FullscreenVideoResult {
  const FullscreenVideoResult({
    required this.index,
    required this.snapshot,
  });

  final int index;
  final PlaceVideoPlaybackSnapshot snapshot;
}

/// [PlaceVideoSlide] ile dış bileşenler (ör. tam ekran geçişi) arasında
/// oynatma durumu senkronizasyonu sağlar.
class PlaceVideoSlideController {
  PlaceVideoPlaybackSnapshot Function()? _captureAndPause;
  Future<void> Function(PlaceVideoPlaybackSnapshot snapshot)? _applySnapshot;
  Future<void> Function()? _togglePlayPause;

  PlaceVideoPlaybackSnapshot captureAndPause() {
    return _captureAndPause?.call() ?? const PlaceVideoPlaybackSnapshot();
  }

  Future<void> applySnapshot(PlaceVideoPlaybackSnapshot snapshot) async {
    await _applySnapshot?.call(snapshot);
  }

  Future<void> togglePlayPause() async {
    await _togglePlayPause?.call();
  }
}

/// Mekan detay panelindeki video karuselinde tek bir videoyu oynatır veya
/// harici video bağlantısı (YouTube/Vimeo vb.) için açma kartı gösterir.
class PlaceVideoSlide extends StatefulWidget {
  const PlaceVideoSlide({
    super.key,
    required this.place,
    required this.video,
    required this.accent,
    this.isFullscreen = false,
    this.onToggleFullscreen,
    this.slideController,
    this.initialSnapshot,
  });

  final HistoricalPlace place;
  final PlaceVideo video;
  final Color accent;
  final bool isFullscreen;
  final VoidCallback? onToggleFullscreen;
  final PlaceVideoSlideController? slideController;
  final PlaceVideoPlaybackSnapshot? initialSnapshot;

  @override
  State<PlaceVideoSlide> createState() => _PlaceVideoSlideState();
}

class _PlaceVideoSlideState extends State<PlaceVideoSlide> {
  VideoPlayerController? _controller;
  bool _isInitializing = false;
  bool _hasError = false;
  bool _isMuted = false;
  bool _fillViewport = false;
  PlaceVideoPlaybackSnapshot? _pendingSnapshot;

  @override
  void initState() {
    super.initState();
    _pendingSnapshot = widget.initialSnapshot;
    _isMuted = widget.initialSnapshot?.isMuted ?? false;
    _attachSlideController(widget.slideController);
    if (widget.video.isDirectPlayable) {
      _initializeController();
    }
  }

  @override
  void didUpdateWidget(covariant PlaceVideoSlide oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.slideController != widget.slideController) {
      _detachSlideController(oldWidget.slideController);
      _attachSlideController(widget.slideController);
    }
    if (oldWidget.video.id != widget.video.id ||
        oldWidget.video.videoUrl != widget.video.videoUrl) {
      _disposeController();
      _pendingSnapshot = widget.initialSnapshot;
      _isMuted = widget.initialSnapshot?.isMuted ?? false;
      _fillViewport = false;
      if (widget.video.isDirectPlayable) {
        _initializeController();
      }
    }
  }

  @override
  void dispose() {
    _detachSlideController(widget.slideController);
    _disposeController();
    super.dispose();
  }

  void _attachSlideController(PlaceVideoSlideController? controller) {
    if (controller == null) return;
    controller._captureAndPause = _captureAndPause;
    controller._applySnapshot = _applySnapshot;
    controller._togglePlayPause = _togglePlayPause;
  }

  void _detachSlideController(PlaceVideoSlideController? controller) {
    if (controller == null) return;
    if (controller._captureAndPause == _captureAndPause) {
      controller._captureAndPause = null;
    }
    if (controller._applySnapshot == _applySnapshot) {
      controller._applySnapshot = null;
    }
    if (controller._togglePlayPause == _togglePlayPause) {
      controller._togglePlayPause = null;
    }
  }

  PlaceVideoPlaybackSnapshot _captureAndPause() {
    final ctrl = _controller;
    if (ctrl == null || !ctrl.value.isInitialized) {
      return PlaceVideoPlaybackSnapshot(isMuted: _isMuted);
    }
    final snapshot = PlaceVideoPlaybackSnapshot(
      position: ctrl.value.position,
      isPlaying: ctrl.value.isPlaying,
      isMuted: _isMuted,
    );
    if (ctrl.value.isPlaying) {
      ctrl.pause();
    }
    return snapshot;
  }

  Future<void> _applySnapshot(PlaceVideoPlaybackSnapshot snapshot) async {
    final ctrl = _controller;
    if (ctrl == null || !ctrl.value.isInitialized) {
      _pendingSnapshot = snapshot;
      if (mounted) {
        setState(() => _isMuted = snapshot.isMuted);
      } else {
        _isMuted = snapshot.isMuted;
      }
      return;
    }
    _pendingSnapshot = null;
    await ctrl.setVolume(snapshot.isMuted ? 0.0 : 1.0);
    final duration = ctrl.value.duration;
    if (duration > Duration.zero && snapshot.position > Duration.zero) {
      final target = snapshot.position > duration ? duration : snapshot.position;
      await ctrl.seekTo(target);
    }
    if (snapshot.isPlaying) {
      await ctrl.play();
    } else if (ctrl.value.isPlaying) {
      await ctrl.pause();
    }
    if (mounted) {
      setState(() => _isMuted = snapshot.isMuted);
    }
  }

  void _disposeController() {
    final ctrl = _controller;
    _controller = null;
    if (ctrl != null) {
      ctrl.removeListener(_onControllerTick);
      ctrl.dispose();
    }
  }

  void _onControllerTick() {
    if (!mounted) return;
    setState(() {});
  }

  Future<void> _initializeController() async {
    final resolved = widget.video.resolvedUrl.trim();
    final uri = Uri.tryParse(resolved);
    if (uri == null || !uri.hasScheme) {
      if (mounted) {
        setState(() {
          _hasError = true;
          _isInitializing = false;
        });
      }
      return;
    }

    setState(() {
      _isInitializing = true;
      _hasError = false;
    });

    try {
      final controller = VideoPlayerController.networkUrl(uri);
      _controller = controller;
      controller.addListener(_onControllerTick);
      await controller.initialize();
      await controller.setLooping(false);
      if (!mounted || _controller != controller) {
        return;
      }
      final pending = _pendingSnapshot;
      _pendingSnapshot = null;
      if (pending != null) {
        await controller.setVolume(pending.isMuted ? 0.0 : 1.0);
        final duration = controller.value.duration;
        if (duration > Duration.zero && pending.position > Duration.zero) {
          final target =
              pending.position > duration ? duration : pending.position;
          await controller.seekTo(target);
        }
        if (pending.isPlaying) {
          await controller.play();
        }
        _isMuted = pending.isMuted;
      }
      if (!mounted || _controller != controller) {
        return;
      }
      setState(() {
        _isInitializing = false;
      });
    } catch (e, st) {
      debugPrint('PlaceVideoSlide video load error ($resolved): $e\n$st');
      _disposeController();
      if (mounted) {
        setState(() {
          _isInitializing = false;
          _hasError = true;
        });
      }
    }
  }

  Future<void> _togglePlayPause() async {
    final ctrl = _controller;
    if (ctrl == null || !ctrl.value.isInitialized) return;
    if (ctrl.value.isPlaying) {
      await ctrl.pause();
    } else {
      if (ctrl.value.position >= ctrl.value.duration &&
          ctrl.value.duration > Duration.zero) {
        await ctrl.seekTo(Duration.zero);
      }
      await ctrl.play();
    }
  }

  Future<void> _toggleMute() async {
    final ctrl = _controller;
    if (ctrl == null || !ctrl.value.isInitialized) return;
    final nextMuted = !_isMuted;
    await ctrl.setVolume(nextMuted ? 0.0 : 1.0);
    if (mounted) {
      setState(() => _isMuted = nextMuted);
    }
  }

  Future<void> _openExternally() async {
    final url = widget.video.resolvedUrl;
    final opened = await openExternalUrl(url);
    if (!opened && mounted) {
      await Clipboard.setData(ClipboardData(text: url));
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Video bağlantısı panoya kopyalandı.'),
          duration: Duration(seconds: 2),
        ),
      );
    }
  }

  static String _formatDuration(Duration duration) {
    final totalSeconds = duration.inSeconds;
    final hours = totalSeconds ~/ 3600;
    final minutes = (totalSeconds % 3600) ~/ 60;
    final seconds = totalSeconds % 60;
    if (hours > 0) {
      return '$hours:${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
    }
    return '$minutes:${seconds.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final video = widget.video;
    final ctrl = _controller;
    final isInitialized = ctrl != null && ctrl.value.isInitialized;
    final isPlaying = isInitialized && ctrl.value.isPlaying;

    if (!video.isDirectPlayable || _hasError) {
      return _buildFallbackCard(context, isError: _hasError);
    }

    return Container(
      color: Colors.black,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (isInitialized)
            GestureDetector(
              onTap: _togglePlayPause,
              onDoubleTap: widget.isFullscreen
                  ? () => setState(() => _fillViewport = !_fillViewport)
                  : widget.onToggleFullscreen,
              child: widget.isFullscreen
                  ? (_fillViewport
                      ? FittedBox(
                          fit: BoxFit.cover,
                          clipBehavior: Clip.hardEdge,
                          child: SizedBox(
                            width: ctrl.value.size.width > 0
                                ? ctrl.value.size.width
                                : 1280,
                            height: ctrl.value.size.height > 0
                                ? ctrl.value.size.height
                                : 720,
                            child: VideoPlayer(ctrl),
                          ),
                        )
                      : Center(
                          child: AspectRatio(
                            aspectRatio: ctrl.value.aspectRatio > 0
                                ? ctrl.value.aspectRatio
                                : 16 / 9,
                            child: VideoPlayer(ctrl),
                          ),
                        ))
                  : FittedBox(
                      fit: BoxFit.cover,
                      clipBehavior: Clip.hardEdge,
                      child: SizedBox(
                        width: ctrl.value.size.width > 0
                            ? ctrl.value.size.width
                            : 640,
                        height: ctrl.value.size.height > 0
                            ? ctrl.value.size.height
                            : 360,
                        child: VideoPlayer(ctrl),
                      ),
                    ),
            )
          else
            Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    AppColors.navy,
                    Color.lerp(AppColors.navy, widget.accent, 0.45) ??
                        widget.accent,
                  ],
                ),
              ),
              alignment: Alignment.center,
              child: _isInitializing
                  ? const SizedBox(
                      width: 28,
                      height: 28,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.6,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(
                      Icons.videocam_rounded,
                      color: Colors.white70,
                      size: 40,
                    ),
            ),

          // Orta oynat / duraklat butonu
          if (isInitialized)
            Center(
              child: AnimatedOpacity(
                opacity: isPlaying ? 0.0 : 1.0,
                duration: const Duration(milliseconds: 180),
                child: IgnorePointer(
                  ignoring: isPlaying,
                  child: Material(
                    color: Colors.black.withValues(alpha: 0.56),
                    shape: const CircleBorder(),
                    child: InkWell(
                      customBorder: const CircleBorder(),
                      onTap: _togglePlayPause,
                      child: const Padding(
                        padding: EdgeInsets.all(12),
                        child: Icon(
                          Icons.play_arrow_rounded,
                          color: Colors.white,
                          size: 34,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),

          // Alt kontrol şeridi (ilerleme + süre + ses + büyüt/tam ekran + başlık)
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: Container(
              padding: EdgeInsets.fromLTRB(
                widget.isFullscreen ? 18 : 14,
                widget.isFullscreen ? 22 : 22,
                widget.isFullscreen ? 18 : 14,
                widget.isFullscreen
                    ? (MediaQuery.paddingOf(context).bottom + 14)
                    : 8,
              ),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.transparent,
                    Colors.black.withValues(alpha: 0.78),
                  ],
                ),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (video.title.trim().isNotEmpty)
                    Text(
                      video.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  if (video.caption.trim().isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 1),
                      child: Text(
                        video.caption,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.85),
                          fontSize: 11.2,
                        ),
                      ),
                    ),
                  if (isInitialized) ...[
                    const SizedBox(height: 6),
                    VideoProgressIndicator(
                      ctrl,
                      allowScrubbing: true,
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      colors: VideoProgressColors(
                        playedColor: AppColors.primaryBlue,
                        bufferedColor: Colors.white.withValues(alpha: 0.35),
                        backgroundColor: Colors.white.withValues(alpha: 0.18),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Row(
                      children: [
                        InkWell(
                          onTap: _togglePlayPause,
                          borderRadius: BorderRadius.circular(999),
                          child: Padding(
                            padding: const EdgeInsets.all(4),
                            child: Icon(
                              isPlaying
                                  ? Icons.pause_rounded
                                  : Icons.play_arrow_rounded,
                              color: Colors.white,
                              size: widget.isFullscreen ? 22 : 18,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          '${_formatDuration(ctrl.value.position)} / ${_formatDuration(ctrl.value.duration)}',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: widget.isFullscreen ? 12 : 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const Spacer(),
                        Tooltip(
                          message: _isMuted ? 'Sesi aç' : 'Sesi kapat',
                          child: InkWell(
                            onTap: _toggleMute,
                            borderRadius: BorderRadius.circular(999),
                            child: Padding(
                              padding: const EdgeInsets.all(4),
                              child: Icon(
                                _isMuted
                                    ? Icons.volume_off_rounded
                                    : Icons.volume_up_rounded,
                                color: Colors.white,
                                size: widget.isFullscreen ? 22 : 18,
                              ),
                            ),
                          ),
                        ),
                        if (widget.isFullscreen) ...[
                          const SizedBox(width: 6),
                          Tooltip(
                            message: _fillViewport
                                ? 'Ekrana sığdır'
                                : 'Ekranı doldur',
                            child: InkWell(
                              key: const ValueKey('video_zoom_fit_button'),
                              onTap: () => setState(
                                () => _fillViewport = !_fillViewport,
                              ),
                              borderRadius: BorderRadius.circular(999),
                              child: Padding(
                                padding: const EdgeInsets.all(4),
                                child: Icon(
                                  _fillViewport
                                      ? Icons.fit_screen_rounded
                                      : Icons.zoom_out_map_rounded,
                                  color: Colors.white,
                                  size: 21,
                                ),
                              ),
                            ),
                          ),
                        ],
                        if (widget.onToggleFullscreen != null) ...[
                          const SizedBox(width: 6),
                          Tooltip(
                            message: widget.isFullscreen
                                ? 'Tam ekrandan çık'
                                : 'Videoyu büyüt',
                            child: InkWell(
                              key: ValueKey(
                                widget.isFullscreen
                                    ? 'video_exit_fullscreen_button'
                                    : 'video_fullscreen_button',
                              ),
                              onTap: widget.onToggleFullscreen,
                              borderRadius: BorderRadius.circular(999),
                              child: Padding(
                                padding: const EdgeInsets.all(4),
                                child: Icon(
                                  widget.isFullscreen
                                      ? Icons.fullscreen_exit_rounded
                                      : Icons.fullscreen_rounded,
                                  color: Colors.white,
                                  size: widget.isFullscreen ? 23 : 20,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFallbackCard(BuildContext context, {required bool isError}) {
    final video = widget.video;
    final durationLabel = video.formattedDuration;

    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            AppColors.navy,
            Color.lerp(AppColors.navy, widget.accent, 0.50) ?? widget.accent,
          ],
        ),
      ),
      padding: const EdgeInsets.fromLTRB(22, 34, 22, 16),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.16),
              shape: BoxShape.circle,
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.36),
                width: 1.4,
              ),
            ),
            alignment: Alignment.center,
            child: Icon(
              isError ? Icons.videocam_off_outlined : Icons.play_arrow_rounded,
              color: Colors.white,
              size: 26,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            video.title.trim().isNotEmpty ? video.title : widget.place.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 14,
              fontWeight: FontWeight.w700,
            ),
          ),
          if (video.caption.trim().isNotEmpty || durationLabel != null) ...[
            const SizedBox(height: 3),
            Text(
              [
                ?durationLabel,
                if (video.caption.trim().isNotEmpty) video.caption.trim(),
              ].join(' • '),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.84),
                fontSize: 11.8,
              ),
            ),
          ],
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            alignment: WrapAlignment.center,
            children: [
              if (isError && video.isDirectPlayable)
                OutlinedButton.icon(
                  onPressed: _initializeController,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.white,
                    side: BorderSide(
                      color: Colors.white.withValues(alpha: 0.5),
                    ),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    minimumSize: const Size(0, 32),
                    visualDensity: VisualDensity.compact,
                    textStyle: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  icon: const Icon(Icons.refresh_rounded, size: 15),
                  label: const Text('Tekrar Dene'),
                ),
              FilledButton.tonalIcon(
                onPressed: _openExternally,
                style: FilledButton.styleFrom(
                  backgroundColor: Colors.white.withValues(alpha: 0.18),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  minimumSize: const Size(0, 32),
                  visualDensity: VisualDensity.compact,
                  textStyle: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                icon: const Icon(Icons.open_in_new_rounded, size: 15),
                label: const Text('Videoyu Aç'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Tam ekran video oynatma penceresi.
class FullscreenVideoDialog extends StatefulWidget {
  const FullscreenVideoDialog({
    super.key,
    required this.place,
    required this.videos,
    required this.initialIndex,
    this.initialSnapshot,
  });

  final HistoricalPlace place;
  final List<PlaceVideo> videos;
  final int initialIndex;
  final PlaceVideoPlaybackSnapshot? initialSnapshot;

  @override
  State<FullscreenVideoDialog> createState() => _FullscreenVideoDialogState();
}

class _FullscreenVideoDialogState extends State<FullscreenVideoDialog> {
  late final PageController _controller;
  late int _index;
  final Map<int, PlaceVideoSlideController> _slideControllers = {};

  @override
  void initState() {
    super.initState();
    _index = widget.initialIndex.clamp(0, widget.videos.length - 1);
    _controller = PageController(initialPage: _index);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  PlaceVideoSlideController _controllerFor(int index) {
    return _slideControllers.putIfAbsent(index, PlaceVideoSlideController.new);
  }

  void _goTo(int next) {
    if (next < 0 || next >= widget.videos.length || !_controller.hasClients) {
      return;
    }
    _slideControllers[_index]?.captureAndPause();
    _controller.animateToPage(
      next,
      duration: const Duration(milliseconds: 240),
      curve: Curves.easeOutCubic,
    );
  }

  void _closeFullscreen() {
    final snapshot =
        _slideControllers[_index]?.captureAndPause() ??
        const PlaceVideoPlaybackSnapshot();
    Navigator.of(context).pop(
      FullscreenVideoResult(index: _index, snapshot: snapshot),
    );
  }

  @override
  Widget build(BuildContext context) {
    final videos = widget.videos;
    final current = videos[_index];
    final topPadding = MediaQuery.paddingOf(context).top;

    return Dialog.fullscreen(
      backgroundColor: Colors.black,
      child: Focus(
        autofocus: true,
        onKeyEvent: (_, event) {
          if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
            return KeyEventResult.ignored;
          }
          if (event.logicalKey == LogicalKeyboardKey.escape) {
            _closeFullscreen();
            return KeyEventResult.handled;
          }
          if (event.logicalKey == LogicalKeyboardKey.space) {
            _slideControllers[_index]?.togglePlayPause();
            return KeyEventResult.handled;
          }
          if (videos.length > 1 &&
              event.logicalKey == LogicalKeyboardKey.arrowLeft) {
            _goTo((_index - 1 + videos.length) % videos.length);
            return KeyEventResult.handled;
          }
          if (videos.length > 1 &&
              event.logicalKey == LogicalKeyboardKey.arrowRight) {
            _goTo((_index + 1) % videos.length);
            return KeyEventResult.handled;
          }
          return KeyEventResult.ignored;
        },
        child: Stack(
          fit: StackFit.expand,
          children: [
            PageView.builder(
              controller: _controller,
              itemCount: videos.length,
              onPageChanged: (i) {
                if (i != _index) {
                  _slideControllers[_index]?.captureAndPause();
                  setState(() => _index = i);
                }
              },
              itemBuilder: (context, i) => PlaceVideoSlide(
                place: widget.place,
                video: videos[i],
                accent: widget.place.category.color,
                isFullscreen: true,
                slideController: _controllerFor(i),
                initialSnapshot:
                    i == widget.initialIndex ? widget.initialSnapshot : null,
                onToggleFullscreen: _closeFullscreen,
              ),
            ),
            Positioned(
              top: topPadding + 14,
              left: 16,
              right: 16,
              child: Row(
                children: [
                  Flexible(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.62),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.24),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.videocam_rounded,
                            size: 14,
                            color: Colors.white,
                          ),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              videos.length > 1
                                  ? '${current.title.isNotEmpty ? current.title : widget.place.name} • ${_index + 1}/${videos.length}'
                                  : (current.title.isNotEmpty
                                      ? current.title
                                      : widget.place.name),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Tooltip(
                    message: 'Tam ekrandan çık',
                    child: Material(
                      color: Colors.black.withValues(alpha: 0.62),
                      shape: const CircleBorder(),
                      child: InkWell(
                        key: const ValueKey('fullscreen_video_close_button'),
                        customBorder: const CircleBorder(),
                        onTap: _closeFullscreen,
                        child: const Padding(
                          padding: EdgeInsets.all(9),
                          child: Icon(
                            Icons.close_rounded,
                            color: Colors.white,
                            size: 22,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            if (videos.length > 1) ...[
              Positioned(
                left: 14,
                top: 0,
                bottom: 0,
                child: Center(
                  child: Tooltip(
                    message: 'Önceki video',
                    child: Material(
                      color: Colors.black.withValues(alpha: 0.55),
                      shape: const CircleBorder(),
                      child: InkWell(
                        customBorder: const CircleBorder(),
                        onTap: () =>
                            _goTo((_index - 1 + videos.length) % videos.length),
                        child: const Padding(
                          padding: EdgeInsets.all(10),
                          child: Icon(
                            Icons.chevron_left_rounded,
                            color: Colors.white,
                            size: 28,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              Positioned(
                right: 14,
                top: 0,
                bottom: 0,
                child: Center(
                  child: Tooltip(
                    message: 'Sonraki video',
                    child: Material(
                      color: Colors.black.withValues(alpha: 0.55),
                      shape: const CircleBorder(),
                      child: InkWell(
                        customBorder: const CircleBorder(),
                        onTap: () => _goTo((_index + 1) % videos.length),
                        child: const Padding(
                          padding: EdgeInsets.all(10),
                          child: Icon(
                            Icons.chevron_right_rounded,
                            color: Colors.white,
                            size: 28,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
