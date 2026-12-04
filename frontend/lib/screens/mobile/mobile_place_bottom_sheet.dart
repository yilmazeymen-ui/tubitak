import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';

/// Mobil harita için takılmasız, tek parmakla kesintisiz sürüklenebilen
/// 3 duraklı alt bilgi kutusu.
///
/// - Widget ağacı yükseklik sınırlarında asla dallanmaz (unmount olmaz),
///   dolayısıyla sürükleme jesti hiçbir yükseklikte kesilmez.
/// - Bırakıldığında her zaman 3 sabit konumdan birine yumuşakça snap'lenir:
///   en alt ([restMinHeightPx]), orta ([initialHeightPx]) veya en üst ([maxHeightFraction]).
/// - [dismissThresholdPx] altına çekilip bırakıldığında (veya en alt sınır
///   altındayken hızlı aşağı fırlatıldığında) 0px'e inip [onDismiss] çağırır.
class MobilePlaceBottomSheet extends StatefulWidget {
  const MobilePlaceBottomSheet({
    super.key,
    required this.builder,
    required this.onDismiss,
    this.restMinHeightPx = 156.0,
    this.dismissThresholdPx = 114.0,
    this.initialHeightPx = 300.0,
    this.maxHeightFraction = 0.92,
    this.minLayoutHeightPx = 110.0,
  });

  final Widget Function(
    BuildContext context,
    ScrollController scrollController,
    ScrollPhysics scrollPhysics,
  ) builder;
  final VoidCallback onDismiss;
  final double restMinHeightPx;
  final double dismissThresholdPx;
  final double initialHeightPx;
  final double maxHeightFraction;
  final double minLayoutHeightPx;

  @override
  State<MobilePlaceBottomSheet> createState() => MobilePlaceBottomSheetState();
}

class MobilePlaceBottomSheetState extends State<MobilePlaceBottomSheet>
    with SingleTickerProviderStateMixin {
  final ScrollController _scrollController = ScrollController();
  final ValueNotifier<double> _heightNotifier = ValueNotifier<double>(0);

  late final AnimationController _animController;
  Animation<double>? _heightAnimation;

  bool _initialized = false;
  bool _isExpanded = false;
  bool _isDismissing = false;
  double _lastAvailableHeight = 0;
  double? _dragStartHeight;

  /// Test ve hata ayıklama için mevcut panel yüksekliği (mantıksal piksel).
  double get currentHeight => _heightNotifier.value;

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(vsync: this)
      ..addListener(() {
        final anim = _heightAnimation;
        if (anim != null) {
          _heightNotifier.value = anim.value;
        }
      });
  }

  @override
  void dispose() {
    _animController.dispose();
    _heightNotifier.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  ({
    double maxPx,
    double restMinPx,
    double dismissPx,
    double initialPx,
  }) _computeMetrics(double availableHeight) {
    final safeHeight =
        (availableHeight > 0 && availableHeight.isFinite) ? availableHeight : 600.0;
    final maxPx = safeHeight * widget.maxHeightFraction;
    final restMinPx = widget.restMinHeightPx
        .clamp(132.0, math.max(132.0, safeHeight * 0.38))
        .toDouble();
    final dismissPx = widget.dismissThresholdPx
        .clamp(80.0, math.max(80.0, restMinPx - 28.0))
        .toDouble();
    final initialPx = widget.initialHeightPx
        .clamp(restMinPx, math.max(restMinPx, safeHeight * 0.56))
        .toDouble();
    return (
      maxPx: maxPx,
      restMinPx: restMinPx,
      dismissPx: dismissPx,
      initialPx: initialPx,
    );
  }

  void _setExpanded(bool value) {
    if (_isExpanded == value) return;
    setState(() => _isExpanded = value);
  }

  void _stopAnimation() {
    if (_animController.isAnimating) {
      _animController.stop();
    }
    _isDismissing = false;
  }

  void _animateTo(
    double target, {
    required int durationMs,
    required double maxPx,
    bool dismissAfter = false,
  }) {
    _stopAnimation();
    _isDismissing = dismissAfter;

    final start = _heightNotifier.value;
    if ((start - target).abs() < 0.5) {
      _heightNotifier.value = target;
      if (dismissAfter) {
        widget.onDismiss();
      } else {
        _setExpanded(target >= maxPx - 2.0);
      }
      return;
    }

    _animController.duration = Duration(milliseconds: durationMs);
    _heightAnimation = Tween<double>(begin: start, end: target).animate(
      CurvedAnimation(parent: _animController, curve: Curves.easeOutCubic),
    );
    _animController.forward(from: 0.0).whenCompleteOrCancel(() {
      if (!mounted) return;
      if (_isDismissing && dismissAfter) {
        _isDismissing = false;
        widget.onDismiss();
      } else if (!_animController.isAnimating) {
        _setExpanded(_heightNotifier.value >= maxPx - 2.0);
      }
    });
  }

  void _handleDragStart(DragStartDetails _) {
    _stopAnimation();
    _dragStartHeight = _heightNotifier.value;
  }

  void _handleDragUpdate(DragUpdateDetails details, double maxPx) {
    _dragStartHeight ??= _heightNotifier.value;
    final next = (_heightNotifier.value - details.delta.dy).clamp(0.0, maxPx);
    _heightNotifier.value = next;
  }

  double _nearestDetent(double value, List<double> detents) {
    var target = detents.first;
    var bestDist = (value - target).abs();
    for (final d in detents.skip(1)) {
      final dist = (value - d).abs();
      if (dist < bestDist) {
        bestDist = dist;
        target = d;
      }
    }
    return target;
  }

  void _handleDragEnd(
    double primaryVelocity, {
    required double restMinPx,
    required double dismissPx,
    required double initialPx,
    required double maxPx,
  }) {
    final h = _heightNotifier.value;
    final startH = _dragStartHeight ?? h;
    _dragStartHeight = null;
    final delta = h - startH;

    // Kapanma eşiği altı veya en alt sınırı geçtikten sonra hızlı aşağı fırlatma → kapat.
    if (h < dismissPx || (primaryVelocity > 1100 && h < restMinPx)) {
      _animateTo(0.0, durationMs: 140, maxPx: maxPx, dismissAfter: true);
      return;
    }

    final detents = <double>[restMinPx, initialPx, maxPx];
    const double directionalThresholdPx = 64.0;
    double target;

    if (primaryVelocity < -1400) {
      // Çok hızlı yukarı fırlatma → doğrudan en üst konum.
      target = maxPx;
    } else if (primaryVelocity < -380 || delta >= directionalThresholdPx) {
      // Yukarı yönlü belirgin sürükleme/fırlatma → başlangıç (veya mevcut) üstündeki durak.
      final nextAboveStart = detents.firstWhere(
        (d) => d > startH + 8.0,
        orElse: () => maxPx,
      );
      final nearest = _nearestDetent(h, detents);
      target = math.max(nextAboveStart, nearest);
    } else if (primaryVelocity > 380 || delta <= -directionalThresholdPx) {
      // Aşağı yönlü belirgin sürükleme/fırlatma → başlangıç altındaki durak (kapatmadan).
      final nextBelowStart = detents.lastWhere(
        (d) => d < startH - 8.0,
        orElse: () => restMinPx,
      );
      final nearest = _nearestDetent(h, detents);
      target = math.min(nextBelowStart, nearest);
    } else {
      // Küçük kıpırdatma → 3 sabit konumdan en yakın olana dön.
      target = _nearestDetent(h, detents);
    }

    _animateTo(target, durationMs: 200, maxPx: maxPx);
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final availableHeight = constraints.maxHeight;
        final m = _computeMetrics(availableHeight);

        if (!_initialized) {
          _initialized = true;
          _lastAvailableHeight = availableHeight;
          _heightNotifier.value = m.initialPx;
        } else if ((availableHeight - _lastAvailableHeight).abs() > 0.5) {
          _lastAvailableHeight = availableHeight;
          final clamped = _heightNotifier.value.clamp(0.0, m.maxPx);
          if (clamped != _heightNotifier.value) {
            _heightNotifier.value = clamped;
          }
        }

        final ScrollPhysics listPhysics = _isExpanded
            ? const ClampingScrollPhysics()
            : const NeverScrollableScrollPhysics();

        final palette = context.palette;
        final sheetContent = Material(
          color: palette.cardSurface,
          elevation: 8,
          shadowColor: Colors.black.withValues(alpha: palette.isDark ? 0.45 : 0.22),
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              // Üst tutamak çubuğu: panel tam açık ve içerik kaydırılmış olsa
              // bile doğrudan buradan aşağı sürüklenebilir.
              GestureDetector(
                key: const ValueKey('mobile_sheet_drag_handle'),
                behavior: HitTestBehavior.opaque,
                onVerticalDragStart: _handleDragStart,
                onVerticalDragUpdate: (d) => _handleDragUpdate(d, m.maxPx),
                onVerticalDragEnd: (d) => _handleDragEnd(
                  d.primaryVelocity ?? 0.0,
                  restMinPx: m.restMinPx,
                  dismissPx: m.dismissPx,
                  initialPx: m.initialPx,
                  maxPx: m.maxPx,
                ),
                child: SizedBox(
                  width: double.infinity,
                  height: 28,
                  child: Center(
                    child: Container(
                      width: 42,
                      height: 4,
                      decoration: BoxDecoration(
                        color: palette.border,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                ),
              ),
              Expanded(
                child: NotificationListener<ScrollNotification>(
                  onNotification: (notification) {
                    if (notification.metrics.axis != Axis.vertical) {
                      return false;
                    }
                    if (notification is OverscrollNotification &&
                        notification.overscroll < 0) {
                      // Liste en üstteyken aşağı çekmeye devam edince paneli
                      // aynı kesintisiz parmak hareketiyle küçült.
                      _stopAnimation();
                      _dragStartHeight ??= _heightNotifier.value;
                      final next =
                          (_heightNotifier.value + notification.overscroll)
                              .clamp(0.0, m.maxPx);
                      _heightNotifier.value = next;
                    } else if (notification is ScrollEndNotification &&
                        !_animController.isAnimating &&
                        _heightNotifier.value < m.maxPx - 2.0) {
                      _handleDragEnd(
                        0.0,
                        restMinPx: m.restMinPx,
                        dismissPx: m.dismissPx,
                        initialPx: m.initialPx,
                        maxPx: m.maxPx,
                      );
                    }
                    return false;
                  },
                  child: GestureDetector(
                    behavior: HitTestBehavior.translucent,
                    onVerticalDragStart: _isExpanded ? null : _handleDragStart,
                    onVerticalDragUpdate: _isExpanded
                        ? null
                        : (d) => _handleDragUpdate(d, m.maxPx),
                    onVerticalDragEnd: _isExpanded
                        ? null
                        : (d) => _handleDragEnd(
                              d.primaryVelocity ?? 0.0,
                              restMinPx: m.restMinPx,
                              dismissPx: m.dismissPx,
                              initialPx: m.initialPx,
                              maxPx: m.maxPx,
                            ),
                    child: widget.builder(
                      context,
                      _scrollController,
                      listPhysics,
                    ),
                  ),
                ),
              ),
            ],
          ),
        );

        return Align(
          alignment: Alignment.bottomCenter,
          child: ValueListenableBuilder<double>(
            valueListenable: _heightNotifier,
            builder: (context, height, child) {
              final layoutHeight = math.max(height, widget.minLayoutHeightPx);
              return SizedBox(
                width: double.infinity,
                height: height,
                child: ClipRect(
                  child: OverflowBox(
                    alignment: Alignment.topCenter,
                    minHeight: layoutHeight,
                    maxHeight: layoutHeight,
                    child: child,
                  ),
                ),
              );
            },
            child: sheetContent,
          ),
        );
      },
    );
  }
}
