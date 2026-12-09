import 'package:flutter/material.dart';

import '../models/ar_target.dart';
import '../theme/app_theme.dart';
import '../utils/ar_math.dart';

/// Canlı AR kamera görünümünde [nearbyRadiusMeters] içindeki tüm ikincil hedefleri
/// mesafeye göre ölçeklenen dokunulabilir pin'ler olarak gösterir.
///
/// Bir pin'e dokunulduğunda [onSelectTarget] çağrılarak o durak aktif hedef yapılır.
class ArMultiTargetLayer extends StatefulWidget {
  const ArMultiTargetLayer({
    super.key,
    required this.targets,
    required this.activeTargetId,
    required this.headingDegrees,
    required this.pitchDegrees,
    this.rollDegrees = 0.0,
    required this.horizontalFovDegrees,
    required this.verticalFovDegrees,
    required this.onSelectTarget,
    this.nearbyRadiusMeters = 300.0,
  });

  final List<ArTarget> targets;
  final String? activeTargetId;
  final double headingDegrees;
  final double pitchDegrees;
  final double rollDegrees;
  final double horizontalFovDegrees;
  final double verticalFovDegrees;
  final ValueChanged<ArTarget> onSelectTarget;
  final double nearbyRadiusMeters;

  @override
  State<ArMultiTargetLayer> createState() => _ArMultiTargetLayerState();
}

class _TrackedArPin {
  _TrackedArPin({
    required this.target,
    required this.normX,
    required this.normY,
    required this.scale,
    required this.baseOpacity,
    required this.isVisible,
  });

  ArTarget target;
  double normX;
  double normY;
  double scale;
  double baseOpacity;
  bool isVisible;
}

class _ArMultiTargetLayerState extends State<ArMultiTargetLayer> {
  final Map<String, _TrackedArPin> _trackedPins = {};

  @override
  void initState() {
    super.initState();
    _syncPins();
  }

  @override
  void didUpdateWidget(covariant ArMultiTargetLayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncPins();
  }

  void _syncPins() {
    final visibleIds = <String>{};

    for (final target in widget.targets) {
      if (target.place.id == widget.activeTargetId ||
          target.distanceMeters > widget.nearbyRadiusMeters) {
        continue;
      }

      final relAngle = target.relativeAngle(widget.headingDegrees);
      final relPitch = target.relativePitch(widget.pitchDegrees);
      final projected = ArMath.projectToScreenNormalized(
        relativeYawDegrees: relAngle,
        relativePitchDegrees: relPitch,
        rollDegrees: widget.rollDegrees,
        horizontalFovDegrees: widget.horizontalFovDegrees,
        verticalFovDegrees: widget.verticalFovDegrees,
      );
      final normX = projected.x;
      final normY = projected.y;

      if (projected.isBehindCamera || normX.abs() > 1.05 || normY.abs() > 1.05) {
        continue;
      }

      final scale = ArMath.distanceScaleFactor(
        target.distanceMeters,
        farMeters: widget.nearbyRadiusMeters,
      );
      final baseOpacity = (0.62 + 0.36 * ((scale - 0.64) / 0.41))
          .clamp(0.62, 0.96)
          .toDouble();

      final id = target.place.id;
      visibleIds.add(id);

      final existing = _trackedPins[id];
      if (existing != null) {
        existing
          ..target = target
          ..normX = normX
          ..normY = normY
          ..scale = scale
          ..baseOpacity = baseOpacity
          ..isVisible = true;
      } else {
        _trackedPins[id] = _TrackedArPin(
          target: target,
          normX: normX,
          normY: normY,
          scale: scale,
          baseOpacity: baseOpacity,
          isVisible: true,
        );
      }
    }

    for (final entry in _trackedPins.entries) {
      if (!visibleIds.contains(entry.key)) {
        entry.value.isVisible = false;
      }
    }
  }

  void _removePinIfHidden(String id) {
    final entry = _trackedPins[id];
    if (entry != null && !entry.isVisible && mounted) {
      setState(() {
        _trackedPins.remove(id);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_trackedPins.isEmpty) {
      return const SizedBox.shrink();
    }

    // Uzaktan yakına sırala (böylece daha yakın pin'ler üstte çizilir).
    final orderedPins = _trackedPins.values.toList()
      ..sort(
        (a, b) => b.target.distanceMeters.compareTo(a.target.distanceMeters),
      );

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final height = constraints.maxHeight;
        final pinWidgets = <Widget>[];

        for (final entry in orderedPins) {
          final rawX = (width / 2.0) + entry.normX * (width * 0.50);
          final rawY = (height * 0.50) + entry.normY * (height * 0.50);

          final pinX = rawX.clamp(48.0, width - 48.0).toDouble();
          final pinY = rawY.clamp(124.0, height - 180.0).toDouble();
          final id = entry.target.place.id;

          pinWidgets.add(
            Positioned(
              key: ValueKey('ar_pin_pos_$id'),
              left: pinX - 78,
              top: pinY - 34,
              width: 156,
              child: _FadingSecondaryArPin(
                key: ValueKey('ar_pin_fade_$id'),
                target: entry.target,
                scale: entry.scale,
                baseOpacity: entry.baseOpacity,
                isVisible: entry.isVisible,
                onTap: () => widget.onSelectTarget(entry.target),
                onFadeOutComplete: () => _removePinIfHidden(id),
              ),
            ),
          );
        }

        return Stack(children: pinWidgets);
      },
    );
  }
}

class _FadingSecondaryArPin extends StatefulWidget {
  const _FadingSecondaryArPin({
    super.key,
    required this.target,
    required this.scale,
    required this.baseOpacity,
    required this.isVisible,
    required this.onTap,
    required this.onFadeOutComplete,
  });

  final ArTarget target;
  final double scale;
  final double baseOpacity;
  final bool isVisible;
  final VoidCallback onTap;
  final VoidCallback onFadeOutComplete;

  @override
  State<_FadingSecondaryArPin> createState() => _FadingSecondaryArPinState();
}

class _FadingSecondaryArPinState extends State<_FadingSecondaryArPin>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _opacityAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 280),
      reverseDuration: const Duration(milliseconds: 220),
    );
    _opacityAnimation = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    );
    _controller.addStatusListener(_handleStatusChanged);
    if (widget.isVisible) {
      _controller.forward();
    }
  }

  @override
  void didUpdateWidget(covariant _FadingSecondaryArPin oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isVisible && !oldWidget.isVisible) {
      _controller.forward();
    } else if (!widget.isVisible && oldWidget.isVisible) {
      _controller.reverse();
    }
  }

  void _handleStatusChanged(AnimationStatus status) {
    if (status == AnimationStatus.dismissed && !widget.isVisible) {
      widget.onFadeOutComplete();
    }
  }

  @override
  void dispose() {
    _controller.removeStatusListener(_handleStatusChanged);
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      ignoring: !widget.isVisible,
      child: FadeTransition(
        opacity: _opacityAnimation,
        child: Opacity(
          opacity: widget.baseOpacity,
          child: Transform.scale(
            scale: widget.scale,
            alignment: Alignment.bottomCenter,
            child: _SecondaryArPin(
              key: ValueKey('ar_pin_${widget.target.place.id}'),
              target: widget.target,
              onTap: widget.onTap,
            ),
          ),
        ),
      ),
    );
  }
}

class _SecondaryArPin extends StatelessWidget {
  const _SecondaryArPin({
    super.key,
    required this.target,
    required this.onTap,
  });

  final ArTarget target;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final dotColor = target.place.category.color;

    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: AppColors.navy.withValues(alpha: 0.78),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: dotColor.withValues(alpha: 0.8),
                width: 1.2,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.3),
                  blurRadius: 8,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: dotColor,
                  ),
                ),
                const SizedBox(width: 6),
                Flexible(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        target.place.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppColors.white,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          height: 1.1,
                        ),
                      ),
                      Text(
                        target.formattedDistance,
                        style: const TextStyle(
                          color: AppColors.softSky,
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                          height: 1.15,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Container(
            width: 1.6,
            height: 8,
            color: AppColors.softSky.withValues(alpha: 0.65),
          ),
          Container(
            width: 12,
            height: 12,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: dotColor,
              border: Border.all(color: AppColors.white, width: 1.8),
              boxShadow: [
                BoxShadow(
                  color: dotColor.withValues(alpha: 0.7),
                  blurRadius: 8,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
