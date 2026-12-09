import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../config/api_config.dart';
import '../models/historical_place.dart';
import '../theme/app_theme.dart';
import 'place_symbol.dart';
import 'vector_icons.dart';

/// Ana ekranın altında yer alan, editöryal serif (Playfair Display) rakamlı
/// 4 sütunlu istatistik şeridi.
class HomeStatsStrip extends StatelessWidget {
  const HomeStatsStrip({
    super.key,
    required this.places,
    required this.isLoading,
  });

  final List<HistoricalPlace> places;
  final bool isLoading;

  int get _restoredCount {
    return places.where((place) {
      final text =
          '${place.summary} ${place.history} ${place.culturalNote}'.toLowerCase();
      return text.contains('restore') ||
          text.contains('restorasyon') ||
          text.contains('onarım') ||
          text.contains('onaril');
    }).length;
  }

  int get _distinctRegionsCount {
    if (places.isEmpty) return 0;
    final regions = <String>{};
    for (final place in places) {
      final addr = place.address.trim();
      if (addr.isNotEmpty) {
        final primaryPart = addr.split(',').first.trim().toLowerCase();
        if (primaryPart.isNotEmpty) {
          regions.add(primaryPart);
          continue;
        }
      }
      regions.add(
        '${place.coordinates.latitude.toStringAsFixed(3)},'
        '${place.coordinates.longitude.toStringAsFixed(3)}',
      );
    }
    return regions.length;
  }

  int get _totalPhotosCount {
    var total = 0;
    for (final place in places) {
      total += place.photos.length;
    }
    return total;
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final isWide = MediaQuery.sizeOf(context).width >= 760;

    final items = [
      _StatItemData(
        value: isLoading && places.isEmpty ? '—' : '${places.length}',
        label: 'Tarihî yapı',
      ),
      _StatItemData(
        value: isLoading && places.isEmpty ? '—' : '$_restoredCount',
        label: 'Restore edilmiş yapı',
      ),
      _StatItemData(
        value: isLoading && places.isEmpty ? '—' : '$_distinctRegionsCount',
        label: 'Farklı konum bölgesi',
      ),
      _StatItemData(
        value: isLoading && places.isEmpty
            ? '—'
            : (_totalPhotosCount > 0 ? '$_totalPhotosCount' : 'GPS'),
        label: _totalPhotosCount > 0
            ? 'Tarihî görsel & konum'
            : 'Kuş bakışı harita',
      ),
    ];

    return Container(
      decoration: BoxDecoration(
        border: Border(
          top: BorderSide(color: palette.border, width: 1),
          bottom: BorderSide(color: palette.border, width: 1),
        ),
      ),
      padding: EdgeInsets.symmetric(
        horizontal: isWide ? 4 : 8,
        vertical: isWide ? 30 : 22,
      ),
      child: isWide
          ? IntrinsicHeight(
              child: Row(
                children: [
                  for (var i = 0; i < items.length; i++) ...[
                    Expanded(
                      child: _StatColumn(item: items[i], isWide: true),
                    ),
                    if (i < items.length - 1)
                      VerticalDivider(
                        width: 1,
                        thickness: 1,
                        indent: 6,
                        endIndent: 6,
                        color: palette.border,
                      ),
                  ],
                ],
              ),
            )
          : Column(
              children: [
                IntrinsicHeight(
                  child: Row(
                    children: [
                      Expanded(child: _StatColumn(item: items[0], isWide: false)),
                      VerticalDivider(
                        width: 1,
                        thickness: 1,
                        color: palette.border,
                      ),
                      Expanded(child: _StatColumn(item: items[1], isWide: false)),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  child: Divider(height: 1, thickness: 1, color: palette.border),
                ),
                IntrinsicHeight(
                  child: Row(
                    children: [
                      Expanded(child: _StatColumn(item: items[2], isWide: false)),
                      VerticalDivider(
                        width: 1,
                        thickness: 1,
                        color: palette.border,
                      ),
                      Expanded(child: _StatColumn(item: items[3], isWide: false)),
                    ],
                  ),
                ),
              ],
            ),
    );
  }
}

class _StatItemData {
  const _StatItemData({
    required this.value,
    required this.label,
  });

  final String value;
  final String label;
}

class _StatColumn extends StatelessWidget {
  const _StatColumn({
    required this.item,
    required this.isWide,
  });

  final _StatItemData item;
  final bool isWide;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            item.value,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'PlayfairDisplay',
              fontSize: isWide ? 44 : 34,
              fontWeight: FontWeight.w500,
              color: palette.heading,
              height: 1.05,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            item.label,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: isWide ? 13 : 12,
              fontWeight: FontWeight.w600,
              color: palette.mutedInk,
            ),
          ),
        ],
      ),
    );
  }
}

/// Ana sayfada Çanakkale'nin tarihî yerlerini veritabanındaki tüm görsellerle
/// sağa ve sola açılan, ortadaki seçili görselin büyüdüğü sade vitrin halinde sergiler.
class HomePlacesShowcase extends StatefulWidget {
  const HomePlacesShowcase({
    super.key,
    required this.places,
    required this.isLoading,
    required this.errorMessage,
    required this.onRetry,
    required this.onSelectPlace,
    required this.onOpenAllOnMap,
  });

  final List<HistoricalPlace> places;
  final bool isLoading;
  final String? errorMessage;
  final VoidCallback onRetry;
  final ValueChanged<HistoricalPlace> onSelectPlace;
  final VoidCallback onOpenAllOnMap;

  @override
  State<HomePlacesShowcase> createState() => _HomePlacesShowcaseState();
}

class _HomePlacesShowcaseState extends State<HomePlacesShowcase>
    with SingleTickerProviderStateMixin {
  late final AnimationController _animController;
  Animation<double>? _positionAnimation;

  double _position = 0.0;
  int _activeIndex = 0;
  int? _hoveredSlotKey;

  /// Görsellerin doğal en/boy oranlarını (width / height) önbellekte tutar.
  final Map<String, double> _photoAspectRatios = {};
  final Set<String> _resolvingKeys = {};
  final Set<String> _failedPhotoKeys = {};
  final List<(ImageStream, ImageStreamListener)> _activeStreams = [];

  List<_ShowcasePhotoItem> _buildPhotoItems() {
    final items = <_ShowcasePhotoItem>[];
    for (final place in widget.places) {
      for (var i = 0; i < place.photos.length; i++) {
        final photo = place.photos[i];
        final key = photo.assetPath.trim();
        if (key.isEmpty || _failedPhotoKeys.contains(key)) continue;
        items.add(
          _ShowcasePhotoItem(
            id: '${place.id}_$i',
            place: place,
            photo: photo,
          ),
        );
      }
    }
    return items;
  }

  bool _isCircularFor(int count) => count >= 7;

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 360),
    )..addListener(() {
        final anim = _positionAnimation;
        if (anim != null) {
          setState(() {
            _position = anim.value;
          });
        }
      });
  }

  @override
  void didUpdateWidget(covariant HomePlacesShowcase oldWidget) {
    super.didUpdateWidget(oldWidget);
    final count = _buildPhotoItems().length;
    if (count == 0) {
      _activeIndex = 0;
      _position = 0.0;
      return;
    }
    if (_activeIndex >= count) {
      _activeIndex = count - 1;
      _position = _activeIndex.toDouble();
    }
  }

  @override
  void dispose() {
    for (final (stream, listener) in _activeStreams) {
      stream.removeListener(listener);
    }
    _activeStreams.clear();
    _animController.dispose();
    super.dispose();
  }

  ImageProvider? _imageProviderFor(PlacePhoto? photo) {
    if (photo == null || photo.assetPath.isEmpty) return null;
    if (photo.isDataUri) {
      final bytes = photo.decodeDataUri();
      if (bytes != null) return MemoryImage(bytes);
      return null;
    }
    if (photo.isNetworkImage) {
      return NetworkImage(ApiConfig.resolveMediaUrl(photo.assetPath));
    }
    return AssetImage(photo.assetPath);
  }

  void _ensureAspectRatioResolved(PlacePhoto photo) {
    final key = photo.assetPath.trim();
    if (key.isEmpty ||
        _photoAspectRatios.containsKey(key) ||
        _resolvingKeys.contains(key) ||
        _failedPhotoKeys.contains(key)) {
      return;
    }

    final provider = _imageProviderFor(photo);
    if (provider == null) return;

    _resolvingKeys.add(key);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        _resolvingKeys.remove(key);
        return;
      }
      final stream = provider.resolve(const ImageConfiguration());
      late final ImageStreamListener listener;
      listener = ImageStreamListener(
        (ImageInfo info, bool _) {
          final w = info.image.width.toDouble();
          final h = info.image.height.toDouble();
          if (w > 0 && h > 0) {
            final ratio = w / h;
            if (mounted && _photoAspectRatios[key] != ratio) {
              setState(() {
                _photoAspectRatios[key] = ratio;
              });
            } else {
              _photoAspectRatios[key] = ratio;
            }
          }
          stream.removeListener(listener);
          _activeStreams.removeWhere((e) => e.$1 == stream && e.$2 == listener);
          _resolvingKeys.remove(key);
        },
        onError: (_, _) {
          stream.removeListener(listener);
          _activeStreams.removeWhere((e) => e.$1 == stream && e.$2 == listener);
          _resolvingKeys.remove(key);
          if (mounted && !_failedPhotoKeys.contains(key)) {
            setState(() {
              _failedPhotoKeys.add(key);
              final remaining = _buildPhotoItems().length;
              if (remaining == 0) {
                _activeIndex = 0;
                _position = 0.0;
              } else if (_activeIndex >= remaining) {
                _activeIndex = remaining - 1;
                _position = _activeIndex.toDouble();
              }
            });
          } else {
            _failedPhotoKeys.add(key);
          }
        },
      );
      _activeStreams.add((stream, listener));
      stream.addListener(listener);
    });
  }

  double _aspectRatioFor(PlacePhoto photo) {
    final key = photo.assetPath.trim();
    if (key.isEmpty) return 1.25;
    final cached = _photoAspectRatios[key];
    if (cached != null) return cached.clamp(0.35, 4.5);
    return 1.35;
  }

  int _wrapIndex(int raw, int count) {
    if (count <= 0) return 0;
    return ((raw % count) + count) % count;
  }

  void _animateToPosition(double targetPosition, int targetActiveIndex) {
    final start = _position;
    if ((targetPosition - start).abs() < 0.001) {
      setState(() {
        _position = targetPosition;
        _activeIndex = targetActiveIndex;
      });
      return;
    }

    _activeIndex = targetActiveIndex;
    _positionAnimation = Tween<double>(
      begin: start,
      end: targetPosition,
    ).animate(
      CurvedAnimation(
        parent: _animController,
        curve: Curves.easeOutCubic,
      ),
    );
    _animController
      ..stop()
      ..reset()
      ..forward();
  }

  void _stepBy(int delta) {
    final count = _buildPhotoItems().length;
    if (count <= 1) return;

    if (_isCircularFor(count)) {
      final targetPos = _position.roundToDouble() + delta;
      final nextIndex = _wrapIndex(targetPos.round(), count);
      _animateToPosition(targetPos, nextIndex);
    } else {
      final nextIndex = (_activeIndex + delta).clamp(0, count - 1);
      if (nextIndex == _activeIndex) return;
      _animateToPosition(nextIndex.toDouble(), nextIndex);
    }
  }

  void _handleDragUpdate(DragUpdateDetails details, double dragUnit) {
    final count = _buildPhotoItems().length;
    if (count <= 1) return;

    _animController.stop();
    final deltaPos = -details.delta.dx / dragUnit;
    setState(() {
      if (_isCircularFor(count)) {
        _position += deltaPos;
        _activeIndex = _wrapIndex(_position.round(), count);
      } else {
        _position = (_position + deltaPos).clamp(0.0, (count - 1).toDouble());
        _activeIndex = _position.round().clamp(0, count - 1);
      }
    });
  }

  void _handleDragEnd(DragEndDetails details) {
    final count = _buildPhotoItems().length;
    if (count <= 1) return;

    final velocity = details.primaryVelocity ?? 0.0;
    var targetPos = _position.roundToDouble();
    if (velocity.abs() > 260) {
      targetPos += velocity < 0 ? 1.0 : -1.0;
    }

    if (_isCircularFor(count)) {
      final nextIndex = _wrapIndex(targetPos.round(), count);
      _animateToPosition(targetPos, nextIndex);
    } else {
      final clamped = targetPos.clamp(0.0, (count - 1).toDouble());
      _animateToPosition(clamped, clamped.round());
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final places = widget.places;
    final photoItems = _buildPhotoItems();
    final width = MediaQuery.sizeOf(context).width;
    final isWide = width >= 760;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Bölüm başlığı (editöryal 1080px hizalaması korunur)
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1080),
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: isWide ? 36 : 20),
              child: Wrap(
                spacing: 12,
                runSpacing: 10,
                alignment: isWide
                    ? WrapAlignment.spaceBetween
                    : WrapAlignment.center,
                crossAxisAlignment: isWide
                    ? WrapCrossAlignment.end
                    : WrapCrossAlignment.center,
                children: [
                  Column(
                    crossAxisAlignment: isWide
                        ? CrossAxisAlignment.start
                        : CrossAxisAlignment.center,
                    children: [
                      Text(
                        'TARİHÎ MİRAS VİTRİNİ',
                        textAlign: isWide ? TextAlign.left : TextAlign.center,
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.6,
                          color: palette.primary,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Çanakkale\'nin Tarihî Yerleri',
                        textAlign: isWide ? TextAlign.left : TextAlign.center,
                        style: TextStyle(
                          fontFamily: 'PlayfairDisplay',
                          fontSize: isWide ? 30 : 24,
                          fontWeight: FontWeight.w600,
                          color: palette.heading,
                          height: 1.15,
                        ),
                      ),
                    ],
                  ),
                  OutlinedButton.icon(
                    onPressed: widget.onOpenAllOnMap,
                    style: OutlinedButton.styleFrom(
                      backgroundColor: Colors.transparent,
                      foregroundColor: palette.accentText,
                      side: BorderSide(color: palette.border, width: 1),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(3),
                      ),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 12,
                      ),
                      textStyle: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.4,
                      ),
                    ),
                    icon: AppVectorIcon(
                      type: AppVectorIconType.foldedMap,
                      size: 16,
                      color: palette.accentText,
                    ),
                    label: const Text('Tümünü Haritada Gör'),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 20),

        if (widget.isLoading && places.isEmpty)
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1080),
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: isWide ? 36 : 20),
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 36),
                  decoration: BoxDecoration(
                    color: palette.cardSurface,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: palette.border),
                  ),
                  child: Column(
                    children: [
                      CircularProgressIndicator(
                        strokeWidth: 2.6,
                        color: palette.primary,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'Tarihî yerler yükleniyor...',
                        style: TextStyle(
                          fontSize: 13.5,
                          color: palette.mutedInk,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          )
        else if (places.isEmpty && widget.errorMessage != null)
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1080),
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: isWide ? 36 : 20),
                child: Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: palette.cardSurface,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: palette.border),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.cloud_off_rounded,
                        color: palette.errorColor,
                        size: 26,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          widget.errorMessage!,
                          style: TextStyle(
                            fontSize: 13,
                            color: palette.mutedInk,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      OutlinedButton.icon(
                        onPressed: widget.onRetry,
                        icon: const Icon(Icons.refresh_rounded, size: 16),
                        label: const Text('Yenile'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          )
        else if (photoItems.isNotEmpty)
          LayoutBuilder(
            builder: (context, constraints) {
              final totalW = constraints.maxWidth;
              final screenH = MediaQuery.sizeOf(context).height;
              final count = photoItems.length;
              final isCircular = _isCircularFor(count);
              final safeActiveIndex = _activeIndex.clamp(0, count - 1);
              final activeItem = photoItems[safeActiveIndex];
              final isMobile = totalW < 620;

              final arrowSlotWidth = isMobile ? 0.0 : 48.0;
              final trackW = isMobile
                  ? totalW
                  : math.max(
                      200.0,
                      math.min(totalW - arrowSlotWidth * 2, 1040.0),
                    );

              final maxCenterHeight = isMobile
                  ? (screenH < 700 ? 250.0 : 310.0)
                  : trackW >= 900
                      ? 330.0
                      : 280.0;
              final minCenterHeight = isMobile ? maxCenterHeight * 0.68 : 0.0;
              final maxCenterWidth = isMobile
                  ? trackW * 0.72
                  : math.min(
                      trackW * 0.62,
                      trackW >= 900 ? 580.0 : 400.0,
                    );
              final sideBaseWidth = isMobile
                  ? (trackW >= 400 ? 48.0 : 42.0)
                  : trackW >= 900
                      ? 68.0
                      : 54.0;
              final gap = isMobile ? (trackW >= 380 ? 8.0 : 7.0) : 7.0;
              final halfVisible = isMobile
                  ? 3
                  : trackW >= 1060
                      ? 8
                      : trackW >= 740
                          ? 6
                          : 4;

              Size naturalCenterSizeFor(_ShowcasePhotoItem item) {
                final aspect = _aspectRatioFor(item.photo);
                var w = maxCenterHeight * aspect;
                var h = maxCenterHeight;
                if (w > maxCenterWidth) {
                  w = maxCenterWidth;
                  h = w / aspect;
                }
                if (isMobile && h < minCenterHeight) {
                  h = minCenterHeight;
                }
                return Size(w, h);
              }

              // Merkez boyutlarını geçiş sırasında iki komşu görsel arasında yumuşak harmanla
              final loRaw = _position.floor();
              final hiRaw = _position.ceil();
              final blendT = _position - loRaw;
              final loItem = photoItems[isCircular
                  ? _wrapIndex(loRaw, count)
                  : loRaw.clamp(0, count - 1)];
              final hiItem = photoItems[isCircular
                  ? _wrapIndex(hiRaw, count)
                  : hiRaw.clamp(0, count - 1)];
              final loCenterSize = naturalCenterSizeFor(loItem);
              final hiCenterSize = naturalCenterSizeFor(hiItem);
              final blendedCenterW = loCenterSize.width +
                  (hiCenterSize.width - loCenterSize.width) * blendT;
              final blendedCenterH = loCenterSize.height +
                  (hiCenterSize.height - loCenterSize.height) * blendT;

              final sideBaseHeight = isMobile
                  ? blendedCenterH * 0.86
                  : math.min(
                      maxCenterHeight * 0.74,
                      blendedCenterH * 0.86,
                    );

              double sideWidthForDistance(double absD) {
                if (absD <= 1.0) return sideBaseWidth;
                return math.max(
                  isMobile ? 24.0 : 20.0,
                  sideBaseWidth * math.pow(isMobile ? 0.84 : 0.87, absD - 1.0),
                );
              }

              double sideHeightForDistance(double absD) {
                final distFromFirst = math.max(0.0, absD - 1.0);
                final factor = isMobile
                    ? (1.0 - 0.10 * distFromFirst).clamp(0.45, 1.0)
                    : (1.0 - 0.115 * distFromFirst).clamp(0.28, 1.0);
                return sideBaseHeight * factor;
              }

              // Mesafe -> merkezden X uzaklığı tablosu (sabit aralık, sıfır çakışma)
              final maxSteps = halfVisible + 3;
              final cumOffsets = List<double>.filled(maxSteps + 1, 0.0);
              cumOffsets[1] = blendedCenterW / 2 + gap + sideBaseWidth / 2;
              for (var i = 2; i <= maxSteps; i++) {
                cumOffsets[i] = cumOffsets[i - 1] +
                    sideWidthForDistance((i - 1).toDouble()) / 2 +
                    gap +
                    sideWidthForDistance(i.toDouble()) / 2;
              }

              double xOffsetForDistance(double absD) {
                if (absD <= 0.0) return 0.0;
                final lo = absD.floor();
                if (lo >= maxSteps) {
                  final extra = absD - maxSteps;
                  return cumOffsets[maxSteps] +
                      extra * (sideWidthForDistance(maxSteps.toDouble()) + gap);
                }
                final t = absD - lo;
                return cumOffsets[lo] + (cumOffsets[lo + 1] - cumOffsets[lo]) * t;
              }

              final slots = <_FanStripSlot>[];
              if (isCircular) {
                final baseIndex = _position.round();
                for (var k = -halfVisible - 1; k <= halfVisible + 1; k++) {
                  final rawSlot = baseIndex + k;
                  final dist = rawSlot - _position;
                  if (dist.abs() > halfVisible + 1.2) continue;
                  final itemIdx = _wrapIndex(rawSlot, count);
                  final item = photoItems[itemIdx];
                  _ensureAspectRatioResolved(item.photo);
                  slots.add(
                    _FanStripSlot(
                      slotId: rawSlot,
                      itemIndex: itemIdx,
                      item: item,
                      distance: dist,
                    ),
                  );
                }
              } else {
                for (var i = 0; i < count; i++) {
                  final dist = i - _position;
                  if (dist.abs() > halfVisible + 1.2) continue;
                  final item = photoItems[i];
                  _ensureAspectRatioResolved(item.photo);
                  slots.add(
                    _FanStripSlot(
                      slotId: i,
                      itemIndex: i,
                      item: item,
                      distance: dist,
                    ),
                  );
                }
              }

              // En uzaktakiler altta, ortadaki en üstte çizilsin
              slots.sort(
                (a, b) => b.distance.abs().compareTo(a.distance.abs()),
              );

              final trackHeight = maxCenterHeight + 16;
              final canGoPrev = count > 1 && (isCircular || safeActiveIndex > 0);
              final canGoNext =
                  count > 1 && (isCircular || safeActiveIndex < count - 1);

              final trackWidget = SizedBox(
                width: trackW,
                height: trackHeight,
                child: RawGestureDetector(
                  behavior: HitTestBehavior.opaque,
                  gestures: <Type, GestureRecognizerFactory>{
                    _AxisLockedHorizontalDragRecognizer:
                        GestureRecognizerFactoryWithHandlers<
                            _AxisLockedHorizontalDragRecognizer>(
                      () => _AxisLockedHorizontalDragRecognizer(
                        deadzonePx: kTouchSlop,
                      ),
                      (_AxisLockedHorizontalDragRecognizer instance) {
                        instance.onUpdate = (d) => _handleDragUpdate(
                              d,
                              sideBaseWidth + gap,
                            );
                        instance.onEnd = _handleDragEnd;
                      },
                    ),
                  },
                  child: ClipRect(
                    child: Stack(
                      clipBehavior: Clip.hardEdge,
                      children: [
                        for (final slot in slots)
                          Builder(
                            builder: (context) {
                              final absD = slot.distance.abs();
                              final naturalSize =
                                  naturalCenterSizeFor(slot.item);
                              final double itemW;
                              final double itemH;
                              if (absD < 1.0) {
                                final t =
                                    Curves.easeOutCubic.transform(absD);
                                itemW = naturalSize.width +
                                    (sideBaseWidth - naturalSize.width) * t;
                                final sideH1 = sideHeightForDistance(1.0);
                                itemH = naturalSize.height +
                                    (sideH1 - naturalSize.height) * t;
                              } else {
                                itemW = sideWidthForDistance(absD);
                                itemH = sideHeightForDistance(absD);
                              }

                              final centerX = trackW / 2 +
                                  (slot.distance >= 0 ? 1 : -1) *
                                      xOffsetForDistance(absD);
                              final left = centerX - itemW / 2;
                              final top = (trackHeight - itemH) / 2;

                              if (left + itemW < -40 || left > trackW + 40) {
                                return const SizedBox.shrink();
                              }

                              final isCenter = absD < 0.35;
                              final isHovered =
                                  _hoveredSlotKey == slot.slotId;
                              final baseOpacity = isCenter
                                  ? 1.0
                                  : (0.90 - 0.075 * absD).clamp(0.40, 0.88);
                              final effectiveOpacity = isHovered
                                  ? math.min(1.0, baseOpacity + 0.14)
                                  : baseOpacity;

                              return Positioned(
                                key: ValueKey(
                                  'fan_slot_${slot.slotId}',
                                ),
                                left: left,
                                top: top,
                                width: itemW,
                                height: itemH,
                                child: _ShowcaseFanStrip(
                                  item: slot.item,
                                  isCenter: isCenter,
                                  isHovered: isHovered,
                                  opacity: effectiveOpacity,
                                  onHoverChanged: (hovering) {
                                    setState(() {
                                      if (hovering) {
                                        _hoveredSlotKey = slot.slotId;
                                      } else if (_hoveredSlotKey ==
                                          slot.slotId) {
                                        _hoveredSlotKey = null;
                                      }
                                    });
                                  },
                                  onTap: () {
                                    if (isCenter) {
                                      widget.onSelectPlace(
                                        slot.item.place,
                                      );
                                    } else {
                                      _animateToPosition(
                                        slot.slotId.toDouble(),
                                        slot.itemIndex,
                                      );
                                    }
                                  },
                                ),
                              );
                            },
                          ),
                      ],
                    ),
                  ),
                ),
              );

              return Column(
                children: [
                  if (isMobile)
                    SizedBox(
                      width: trackW,
                      height: trackHeight,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          trackWidget,
                          Positioned(
                            left: 6,
                            child: _ShowcaseNavArrowButton(
                              key: const ValueKey('showcase_prev_button'),
                              icon: Icons.chevron_left_rounded,
                              semanticLabel: 'Önceki görsel',
                              enabled: canGoPrev,
                              compact: true,
                              overlay: true,
                              onTap: () => _stepBy(-1),
                            ),
                          ),
                          Positioned(
                            right: 6,
                            child: _ShowcaseNavArrowButton(
                              key: const ValueKey('showcase_next_button'),
                              icon: Icons.chevron_right_rounded,
                              semanticLabel: 'Sonraki görsel',
                              enabled: canGoNext,
                              compact: true,
                              overlay: true,
                              onTap: () => _stepBy(1),
                            ),
                          ),
                        ],
                      ),
                    )
                  else
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        SizedBox(
                          width: arrowSlotWidth,
                          child: Center(
                            child: _ShowcaseNavArrowButton(
                              key: const ValueKey('showcase_prev_button'),
                              icon: Icons.chevron_left_rounded,
                              semanticLabel: 'Önceki görsel',
                              enabled: canGoPrev,
                              compact: false,
                              onTap: () => _stepBy(-1),
                            ),
                          ),
                        ),
                        trackWidget,
                        SizedBox(
                          width: arrowSlotWidth,
                          child: Center(
                            child: _ShowcaseNavArrowButton(
                              key: const ValueKey('showcase_next_button'),
                              icon: Icons.chevron_right_rounded,
                              semanticLabel: 'Sonraki görsel',
                              enabled: canGoNext,
                              compact: false,
                              onTap: () => _stepBy(1),
                            ),
                          ),
                        ),
                      ],
                    ),

                  SizedBox(height: isMobile ? 14 : 10),

                  // Sadece seçili görselin ait olduğu yerin ismi (görselin hemen altında)
                  Padding(
                    padding: EdgeInsets.symmetric(horizontal: isWide ? 36 : 20),
                    child: Align(
                      alignment: Alignment.center,
                      child: MouseRegion(
                        cursor: SystemMouseCursors.click,
                        child: GestureDetector(
                          onTap: () => widget.onSelectPlace(activeItem.place),
                          child: AnimatedSwitcher(
                            duration: const Duration(milliseconds: 220),
                            switchInCurve: Curves.easeOutCubic,
                            switchOutCurve: Curves.easeInCubic,
                            child: Text(
                              activeItem.place.name,
                              key: ValueKey(
                                'showcase_name_${activeItem.place.id}',
                              ),
                              textAlign: TextAlign.center,
                              maxLines: isWide ? 1 : 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontFamily: 'PlayfairDisplay',
                                fontSize: isWide ? 24 : 20,
                                fontWeight: FontWeight.w600,
                                color: palette.heading,
                                height: 1.2,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
      ],
    );
  }
}

class _ShowcasePhotoItem {
  const _ShowcasePhotoItem({
    required this.id,
    required this.place,
    required this.photo,
  });

  final String id;
  final HistoricalPlace place;
  final PlacePhoto photo;
}

class _FanStripSlot {
  const _FanStripSlot({
    required this.slotId,
    required this.itemIndex,
    required this.item,
    required this.distance,
  });

  final int slotId;
  final int itemIndex;
  final _ShowcasePhotoItem item;
  final double distance;
}

class _ShowcaseFanStrip extends StatelessWidget {
  const _ShowcaseFanStrip({
    required this.item,
    required this.isCenter,
    required this.isHovered,
    required this.opacity,
    required this.onHoverChanged,
    required this.onTap,
  });

  final _ShowcasePhotoItem item;
  final bool isCenter;
  final bool isHovered;
  final double opacity;
  final ValueChanged<bool> onHoverChanged;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final accent = item.place.category.color;
    final borderColor = isCenter
        ? (palette.isDark
            ? Colors.white.withValues(alpha: 0.78)
            : palette.primary)
        : (isHovered
            ? palette.accentText.withValues(alpha: 0.65)
            : palette.border.withValues(alpha: 0.35));
    final cut = isCenter ? 10.0 : 6.0;
    final chamferRadius = BorderRadius.only(
      topLeft: Radius.circular(cut),
      bottomRight: Radius.circular(cut),
    );
    final clipShape = BeveledRectangleBorder(borderRadius: chamferRadius);
    final borderShape = BeveledRectangleBorder(
      borderRadius: chamferRadius,
      side: BorderSide(
        color: borderColor,
        width: isCenter ? 1.5 : 1.0,
      ),
    );

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => onHoverChanged(true),
      onExit: (_) => onHoverChanged(false),
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          decoration: isCenter
              ? ShapeDecoration(
                  shape: clipShape,
                  shadows: [
                    BoxShadow(
                      color: Colors.black.withValues(
                        alpha: palette.isDark ? 0.45 : 0.22,
                      ),
                      blurRadius: 24,
                      offset: const Offset(0, 10),
                    ),
                  ],
                )
              : null,
          foregroundDecoration: ShapeDecoration(shape: borderShape),
          child: ClipPath(
            clipper: ShapeBorderClipper(shape: clipShape),
            child: Opacity(
              opacity: opacity,
              child: AnimatedScale(
                scale: isCenter && isHovered ? 1.04 : 1.0,
                duration: const Duration(milliseconds: 260),
                curve: Curves.easeOutCubic,
                child: _ShowcasePhoto(
                  place: item.place,
                  photo: item.photo,
                  accent: accent,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ShowcaseNavArrowButton extends StatefulWidget {
  const _ShowcaseNavArrowButton({
    super.key,
    required this.icon,
    required this.semanticLabel,
    required this.enabled,
    required this.compact,
    this.overlay = false,
    required this.onTap,
  });

  final IconData icon;
  final String semanticLabel;
  final bool enabled;
  final bool compact;
  final bool overlay;
  final VoidCallback onTap;

  @override
  State<_ShowcaseNavArrowButton> createState() =>
      _ShowcaseNavArrowButtonState();
}

class _ShowcaseNavArrowButtonState extends State<_ShowcaseNavArrowButton> {
  bool _isHovered = false;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final size = widget.compact ? 34.0 : 44.0;
    final activeHover = widget.enabled && _isHovered;
    final accentColor = palette.isDark ? palette.skyAccent : palette.primary;

    return Semantics(
      label: widget.semanticLabel,
      button: true,
      enabled: widget.enabled,
      child: MouseRegion(
        cursor: widget.enabled
            ? SystemMouseCursors.click
            : SystemMouseCursors.basic,
        onEnter: (_) => setState(() => _isHovered = true),
        onExit: (_) => setState(() => _isHovered = false),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.enabled ? widget.onTap : null,
          child: Container(
            width: size,
            height: size,
            decoration: widget.overlay
                ? BoxDecoration(
                    color: Colors.black.withValues(
                      alpha: widget.enabled ? 0.44 : 0.20,
                    ),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: Colors.white.withValues(
                        alpha: widget.enabled ? 0.24 : 0.10,
                      ),
                      width: 1.0,
                    ),
                  )
                : null,
            child: Center(
              child: AnimatedScale(
                scale: activeHover ? 1.16 : 1.0,
                duration: const Duration(milliseconds: 150),
                curve: Curves.easeOutCubic,
                child: Icon(
                  widget.icon,
                  size: widget.overlay
                      ? 22
                      : (widget.compact ? 28 : 34),
                  shadows: widget.overlay
                      ? null
                      : [
                          Shadow(
                            color: Colors.black.withValues(alpha: 0.45),
                            blurRadius: 8,
                          ),
                        ],
                  color: !widget.enabled
                      ? (widget.overlay
                          ? Colors.white.withValues(alpha: 0.30)
                          : palette.mutedInk.withValues(alpha: 0.25))
                      : activeHover
                          ? accentColor
                          : (widget.overlay
                              ? Colors.white.withValues(alpha: 0.92)
                              : palette.heading.withValues(alpha: 0.85)),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ShowcasePhoto extends StatelessWidget {
  const _ShowcasePhoto({
    required this.place,
    required this.photo,
    required this.accent,
  });

  final HistoricalPlace place;
  final PlacePhoto? photo;
  final Color accent;

  Widget _fallback() {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            AppColors.navy,
            Color.lerp(AppColors.navy, accent, 0.55) ?? accent,
          ],
        ),
      ),
      alignment: Alignment.center,
      child: Container(
        width: 58,
        height: 58,
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.14),
          shape: BoxShape.circle,
          border: Border.all(
            color: Colors.white.withValues(alpha: 0.32),
            width: 1.4,
          ),
        ),
        alignment: Alignment.center,
        child: PlaceSymbol(
          type: place.symbolType,
          size: 30,
          color: Colors.white,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final current = photo;
    if (current == null || current.assetPath.isEmpty) {
      return _fallback();
    }

    if (current.isDataUri) {
      final bytes = current.decodeDataUri();
      if (bytes != null) {
        return Image.memory(
          bytes,
          width: double.infinity,
          height: double.infinity,
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => _fallback(),
        );
      }
    }

    if (current.isNetworkImage) {
      final resolvedUrl = ApiConfig.resolveMediaUrl(current.assetPath);
      return Image.network(
        resolvedUrl,
        width: double.infinity,
        height: double.infinity,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => _fallback(),
      );
    }

    return Image.asset(
      current.assetPath,
      width: double.infinity,
      height: double.infinity,
      fit: BoxFit.cover,
      errorBuilder: (_, _, _) => _fallback(),
    );
  }
}

/// Yatay vitrin kaydırmasında belirli bir ölü bölge (deadzone) aşılana kadar
/// bekleyen, eşik geçildiğinde hareket yatay baskınsa yatay sürüklemeyi kabul
/// eden, dikey baskınsa hemen reddedip dikey sayfa kaydırmasına devreden
/// yön kilitli recognizer.
class _AxisLockedHorizontalDragRecognizer
    extends HorizontalDragGestureRecognizer {
  _AxisLockedHorizontalDragRecognizer({
    this.deadzonePx = 20.0,
  });

  final double deadzonePx;

  Offset? _origin;
  bool _axisDecided = false;
  bool _horizontalChosen = false;

  @override
  void addAllowedPointer(PointerDownEvent event) {
    _origin = event.position;
    _axisDecided = false;
    _horizontalChosen = false;
    super.addAllowedPointer(event);
  }

  @override
  bool hasSufficientGlobalDistanceToAccept(
    PointerDeviceKind pointerDeviceKind,
    double? deviceTouchSlop,
  ) {
    return _axisDecided && _horizontalChosen;
  }

  @override
  void handleEvent(PointerEvent event) {
    if (event is PointerMoveEvent && !_axisDecided && _origin != null) {
      final delta = event.position - _origin!;
      if (delta.distance >= deadzonePx) {
        _axisDecided = true;
        _horizontalChosen = delta.dx.abs() >= delta.dy.abs();
        if (!_horizontalChosen) {
          resolve(GestureDisposition.rejected);
          return;
        }
      }
    }
    super.handleEvent(event);
  }

  @override
  void didStopTrackingLastPointer(int pointer) {
    _origin = null;
    _axisDecided = false;
    _horizontalChosen = false;
    super.didStopTrackingLastPointer(pointer);
  }
}
