import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

/// Masaüstü ve web ortamında fare tekerleği (`PointerScrollEvent`) adımlarını
/// Lenis / artehukuk.com tarzı akıcı, ivmeli ve titreşimsiz kaydırmaya dönüştüren
/// kaydırılabilir görünüm.
///
/// - Tekerlek yakalayıcı (`Listener`), `SingleChildScrollView`'in **içinde**
///   konumlandığı için `PointerSignalResolver` kuyruğunda `Scrollable`'dan önce
///   kayıt olur ve ani zıplamaları pürüzsüz süzülmeye çevirir.
/// - Dokunmatik sürükleme, kaydırma çubuğu (scrollbar) ve klavye gezinmesi
///   doğal fizikle kesintisiz çalışır.
/// - Ekran yenileme hızından bağımsız üstel sönümleme (`1 - e^(-k * dt)`) kullanır
///   ve hedefe oturunca `Ticker`'ı durdurarak boşta CPU harcamaz.
class SmoothWheelScrollView extends StatefulWidget {
  const SmoothWheelScrollView({
    super.key,
    required this.controller,
    required this.child,
    this.physics = const ClampingScrollPhysics(),
    this.padding,
    this.smoothness = 15.0,
    this.wheelMultiplier = 1.15,
    this.showScrollbar = true,
    this.enabled = true,
  });

  final ScrollController controller;
  final Widget child;
  final ScrollPhysics physics;
  final EdgeInsetsGeometry? padding;

  /// Üstel sönümleme katsayısı (daha düşük = daha yumuşak süzülme, daha yüksek = daha keskin).
  final double smoothness;

  /// Tekerlek hareketi çarpanı.
  final double wheelMultiplier;

  final bool showScrollbar;
  final bool enabled;

  @override
  State<SmoothWheelScrollView> createState() => _SmoothWheelScrollViewState();
}

class _SmoothWheelScrollViewState extends State<SmoothWheelScrollView>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  Duration? _lastTickElapsed;
  double? _targetOffset;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_onTick);
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  void _stopGlide() {
    if (_ticker.isActive) {
      _ticker.stop();
    }
    _lastTickElapsed = null;
    _targetOffset = null;
  }

  void _handlePointerSignal(PointerSignalEvent event) {
    if (!widget.enabled) return;
    if (event is! PointerScrollEvent) return;
    if (!widget.controller.hasClients) return;

    // Yatay kaydırmayı engelleme
    final dy = event.scrollDelta.dy;
    final dx = event.scrollDelta.dx;
    if (dy == 0 || dx.abs() > dy.abs()) return;

    final position = widget.controller.position;
    if (position.maxScrollExtent <= position.minScrollExtent) return;

    GestureBinding.instance.pointerSignalResolver.register(event, (resolved) {
      if (!mounted || !widget.controller.hasClients) return;
      final scrollEvent = resolved as PointerScrollEvent;
      final pos = widget.controller.position;
      final base = _ticker.isActive && _targetOffset != null
          ? _targetOffset!
          : pos.pixels;

      final nextTarget =
          (base + scrollEvent.scrollDelta.dy * widget.wheelMultiplier)
              .clamp(pos.minScrollExtent, pos.maxScrollExtent)
              .toDouble();

      _targetOffset = nextTarget;
      if ((nextTarget - pos.pixels).abs() < 0.5) {
        _stopGlide();
        return;
      }

      if (!_ticker.isActive) {
        _lastTickElapsed = null;
        _ticker.start();
      }
    });
  }

  void _onTick(Duration elapsed) {
    if (!mounted || !widget.controller.hasClients || _targetOffset == null) {
      _stopGlide();
      return;
    }

    final pos = widget.controller.position;
    final clampedTarget = _targetOffset!
        .clamp(pos.minScrollExtent, pos.maxScrollExtent)
        .toDouble();
    _targetOffset = clampedTarget;

    final prevElapsed = _lastTickElapsed;
    _lastTickElapsed = elapsed;
    final dtSeconds = prevElapsed == null
        ? (1.0 / 60.0)
        : ((elapsed - prevElapsed).inMicroseconds / 1000000.0)
            .clamp(0.001, 0.05)
            .toDouble();

    final current = pos.pixels;
    final diff = clampedTarget - current;

    if (diff.abs() <= 0.4) {
      widget.controller.jumpTo(clampedTarget);
      _stopGlide();
      return;
    }

    final factor = 1.0 - math.exp(-widget.smoothness * dtSeconds);
    final next = (current + diff * factor)
        .clamp(pos.minScrollExtent, pos.maxScrollExtent)
        .toDouble();

    widget.controller.jumpTo(next);
  }

  @override
  Widget build(BuildContext context) {
    final scrollView = SingleChildScrollView(
      controller: widget.controller,
      physics: widget.physics,
      padding: widget.padding,
      child: Listener(
        behavior: HitTestBehavior.translucent,
        onPointerSignal: _handlePointerSignal,
        onPointerDown: (_) {
          if (_ticker.isActive) {
            _stopGlide();
          }
        },
        child: widget.child,
      ),
    );

    final content = widget.showScrollbar
        ? Scrollbar(
            controller: widget.controller,
            interactive: true,
            child: scrollView,
          )
        : scrollView;

    return NotificationListener<ScrollStartNotification>(
      onNotification: (notification) {
        if (notification.dragDetails != null) {
          _stopGlide();
        }
        return false;
      },
      child: content,
    );
  }
}

/// Bölüm görünür alana (viewport) girdiğinde bir kez yumuşakça yukarı süzülerek
/// beliren, tamamlandığında GPU `Opacity`/`Transform` katmanını kaldıran editöryal kaplayıcı.
class ScrollRevealSection extends StatefulWidget {
  const ScrollRevealSection({
    super.key,
    required this.scrollController,
    required this.child,
    this.offsetY = 26.0,
    this.duration = const Duration(milliseconds: 420),
    this.triggerViewportFraction = 0.94,
  });

  final ScrollController scrollController;
  final Widget child;
  final double offsetY;
  final Duration duration;
  final double triggerViewportFraction;

  @override
  State<ScrollRevealSection> createState() => _ScrollRevealSectionState();
}

class _ScrollRevealSectionState extends State<ScrollRevealSection>
    with SingleTickerProviderStateMixin {
  late final AnimationController _animController;
  late final Animation<double> _curved;
  bool _revealed = false;
  bool _completed = false;

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: widget.duration,
    )..addStatusListener((status) {
        if (status == AnimationStatus.completed && mounted && !_completed) {
          setState(() => _completed = true);
        }
      });
    _curved = CurvedAnimation(
      parent: _animController,
      curve: Curves.easeOutExpo,
    );
    widget.scrollController.addListener(_checkVisibility);
    WidgetsBinding.instance.addPostFrameCallback((_) => _checkVisibility());
  }

  @override
  void didUpdateWidget(covariant ScrollRevealSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.scrollController != widget.scrollController) {
      oldWidget.scrollController.removeListener(_checkVisibility);
      if (!_revealed) {
        widget.scrollController.addListener(_checkVisibility);
        WidgetsBinding.instance.addPostFrameCallback((_) => _checkVisibility());
      }
    }
  }

  @override
  void dispose() {
    widget.scrollController.removeListener(_checkVisibility);
    _animController.dispose();
    super.dispose();
  }

  void _checkVisibility() {
    if (_revealed || !mounted) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      _reveal(instant: true);
      return;
    }

    final renderObject = context.findRenderObject();
    if (renderObject is! RenderBox || !renderObject.hasSize) return;

    final viewportHeight = MediaQuery.sizeOf(context).height;
    final top = renderObject.localToGlobal(Offset.zero).dy;
    if (top <= viewportHeight * widget.triggerViewportFraction) {
      _reveal(instant: false);
    }
  }

  void _reveal({required bool instant}) {
    if (_revealed) return;
    _revealed = true;
    widget.scrollController.removeListener(_checkVisibility);
    if (instant) {
      _animController.value = 1.0;
      if (mounted) {
        setState(() => _completed = true);
      }
    } else {
      _animController.forward();
    }
  }

  @override
  Widget build(BuildContext context) {
    final isolatedChild = RepaintBoundary(child: widget.child);
    if (_completed) {
      return isolatedChild;
    }

    return AnimatedBuilder(
      animation: _curved,
      child: isolatedChild,
      builder: (context, child) {
        final t = _curved.value.clamp(0.0, 1.0);
        return Opacity(
          opacity: t,
          child: Transform.translate(
            offset: Offset(0, widget.offsetY * (1.0 - t)),
            child: child,
          ),
        );
      },
    );
  }
}
