import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:video_player/video_player.dart';

import '../models/historical_place.dart';
import '../theme/app_theme.dart';
import '../utils/external_link.dart';

/// Mekan detay panelindeki video karuselinde tek bir videoyu oynatır veya
/// harici video bağlantısı (YouTube/Vimeo vb.) için açma kartı gösterir.
class PlaceVideoSlide extends StatefulWidget {
  const PlaceVideoSlide({
    super.key,
    required this.place,
    required this.video,
    required this.accent,
    this.isFullscreen = false,
  });

  final HistoricalPlace place;
  final PlaceVideo video;
  final Color accent;
  final bool isFullscreen;

  @override
  State<PlaceVideoSlide> createState() => _PlaceVideoSlideState();
}

class _PlaceVideoSlideState extends State<PlaceVideoSlide> {
  VideoPlayerController? _controller;
  bool _isInitializing = false;
  bool _hasError = false;
  bool _isMuted = false;

  @override
  void initState() {
    super.initState();
    if (widget.video.isDirectPlayable) {
      _initializeController();
    }
  }

  @override
  void didUpdateWidget(covariant PlaceVideoSlide oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.video.id != widget.video.id ||
        oldWidget.video.videoUrl != widget.video.videoUrl) {
      _disposeController();
      if (widget.video.isDirectPlayable) {
        _initializeController();
      }
    }
  }

  @override
  void dispose() {
    _disposeController();
    super.dispose();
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
      setState(() {
        _isInitializing = false;
      });
    } catch (_) {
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
              child: widget.isFullscreen
                  ? Center(
                      child: AspectRatio(
                        aspectRatio: ctrl.value.aspectRatio > 0
                            ? ctrl.value.aspectRatio
                            : 16 / 9,
                        child: VideoPlayer(ctrl),
                      ),
                    )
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

          // Alt kontrol şeridi (ilerleme + süre + ses + başlık)
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: Container(
              padding: EdgeInsets.fromLTRB(
                14,
                widget.isFullscreen ? 18 : 22,
                14,
                widget.isFullscreen ? 12 : 8,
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
                            padding: const EdgeInsets.all(2),
                            child: Icon(
                              isPlaying
                                  ? Icons.pause_rounded
                                  : Icons.play_arrow_rounded,
                              color: Colors.white,
                              size: 18,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          '${_formatDuration(ctrl.value.position)} / ${_formatDuration(ctrl.value.duration)}',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const Spacer(),
                        InkWell(
                          onTap: _toggleMute,
                          borderRadius: BorderRadius.circular(999),
                          child: Padding(
                            padding: const EdgeInsets.all(2),
                            child: Icon(
                              _isMuted
                                  ? Icons.volume_off_rounded
                                  : Icons.volume_up_rounded,
                              color: Colors.white,
                              size: 18,
                            ),
                          ),
                        ),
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
  });

  final HistoricalPlace place;
  final List<PlaceVideo> videos;
  final int initialIndex;

  @override
  State<FullscreenVideoDialog> createState() => _FullscreenVideoDialogState();
}

class _FullscreenVideoDialogState extends State<FullscreenVideoDialog> {
  late final PageController _controller;
  late int _index;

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

  void _goTo(int next) {
    if (next < 0 || next >= widget.videos.length || !_controller.hasClients) {
      return;
    }
    _controller.animateToPage(
      next,
      duration: const Duration(milliseconds: 240),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    final videos = widget.videos;
    final current = videos[_index];

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.all(20),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 960, maxHeight: 680),
        child: Material(
          color: Colors.black,
          borderRadius: BorderRadius.circular(18),
          clipBehavior: Clip.antiAlias,
          child: Stack(
            fit: StackFit.expand,
            children: [
              PageView.builder(
                controller: _controller,
                itemCount: videos.length,
                onPageChanged: (i) => setState(() => _index = i),
                itemBuilder: (context, i) => PlaceVideoSlide(
                  place: widget.place,
                  video: videos[i],
                  accent: widget.place.category.color,
                  isFullscreen: true,
                ),
              ),
              Positioned(
                top: 12,
                left: 14,
                right: 14,
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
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
                          Text(
                            videos.length > 1
                                ? '${current.title.isNotEmpty ? current.title : widget.place.name} • ${_index + 1}/${videos.length}'
                                : (current.title.isNotEmpty
                                    ? current.title
                                    : widget.place.name),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Spacer(),
                    Material(
                      color: Colors.black.withValues(alpha: 0.62),
                      shape: const CircleBorder(),
                      child: InkWell(
                        customBorder: const CircleBorder(),
                        onTap: () => Navigator.of(context).pop(),
                        child: const Padding(
                          padding: EdgeInsets.all(8),
                          child: Icon(
                            Icons.close_rounded,
                            color: Colors.white,
                            size: 20,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              if (videos.length > 1) ...[
                Positioned(
                  left: 12,
                  top: 0,
                  bottom: 0,
                  child: Center(
                    child: Material(
                      color: Colors.black.withValues(alpha: 0.55),
                      shape: const CircleBorder(),
                      child: InkWell(
                        customBorder: const CircleBorder(),
                        onTap: () =>
                            _goTo((_index - 1 + videos.length) % videos.length),
                        child: const Padding(
                          padding: EdgeInsets.all(8),
                          child: Icon(
                            Icons.chevron_left_rounded,
                            color: Colors.white,
                            size: 24,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                Positioned(
                  right: 12,
                  top: 0,
                  bottom: 0,
                  child: Center(
                    child: Material(
                      color: Colors.black.withValues(alpha: 0.55),
                      shape: const CircleBorder(),
                      child: InkWell(
                        customBorder: const CircleBorder(),
                        onTap: () => _goTo((_index + 1) % videos.length),
                        child: const Padding(
                          padding: EdgeInsets.all(8),
                          child: Icon(
                            Icons.chevron_right_rounded,
                            color: Colors.white,
                            size: 24,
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
      ),
    );
  }
}
