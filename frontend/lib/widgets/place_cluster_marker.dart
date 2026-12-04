import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../utils/place_clustering.dart';
import 'place_symbol.dart';

/// Uzaklaştırılmış haritada birbirine yaklaşan durakları 2-3 adet yan yana
/// sembol topu ve "+N" sayı rozetiyle özetleyen etkileşimli küme işaretçisi.
class PlaceClusterMarkerWidget extends StatefulWidget {
  const PlaceClusterMarkerWidget({
    super.key,
    required this.cluster,
    required this.containsSelected,
    required this.onTap,
  });

  final PlaceCluster cluster;
  final bool containsSelected;
  final VoidCallback onTap;

  @override
  State<PlaceClusterMarkerWidget> createState() =>
      _PlaceClusterMarkerWidgetState();
}

class _PlaceClusterMarkerWidgetState extends State<PlaceClusterMarkerWidget> {
  bool _isHovered = false;
  late String _tooltipMessage;

  @override
  void initState() {
    super.initState();
    _tooltipMessage = _buildTooltip();
  }

  @override
  void didUpdateWidget(covariant PlaceClusterMarkerWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.cluster, widget.cluster)) {
      _tooltipMessage = _buildTooltip();
    }
  }

  String _buildTooltip() {
    final places = widget.cluster.places;
    final preview = places.take(3).map((p) => p.name).join(', ');
    final remaining = places.length - 3;
    if (remaining > 0) {
      return '$preview ve $remaining konum daha — Yakınlaşmak için tıklayın';
    }
    return '$preview — Yakınlaşmak için tıklayın';
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final reps = widget.cluster.representativePlaces(maxIcons: 3);
    final count = widget.cluster.places.length;
    final active = _isHovered || widget.containsSelected;

    const double ballSize = 34.0;
    const double step = 22.0;
    final double stackWidth =
        reps.isEmpty ? ballSize : ballSize + (reps.length - 1) * step;

    return RepaintBoundary(
      child: Tooltip(
        message: _tooltipMessage,
        waitDuration: const Duration(milliseconds: 260),
        child: Center(
          child: MouseRegion(
            cursor: SystemMouseCursors.click,
            onEnter: (_) => setState(() => _isHovered = true),
            onExit: (_) => setState(() => _isHovered = false),
            child: GestureDetector(
              onTap: widget.onTap,
              child: AnimatedScale(
                scale: _isHovered
                    ? 1.08
                    : widget.containsSelected
                        ? 1.04
                        : 1.0,
                duration: const Duration(milliseconds: 170),
                curve: Curves.easeOutCubic,
                child: Container(
                  padding: const EdgeInsets.fromLTRB(5, 5, 8, 5),
                  decoration: BoxDecoration(
                    color: palette.cardSurface.withValues(alpha: 0.96),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: active
                          ? palette.primary
                          : palette.isDark
                              ? palette.border
                              : AppColors.navy.withValues(alpha: 0.22),
                      width: active ? 2.0 : 1.4,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: (active ? palette.primary : Colors.black)
                            .withValues(
                              alpha: active
                                  ? 0.34
                                  : (palette.isDark ? 0.45 : 0.28),
                            ),
                        blurRadius: active ? 14 : 9,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // 2-3 adet üst üste binen renkli sembol topu
                      SizedBox(
                        width: stackWidth,
                        height: ballSize,
                        child: Stack(
                          clipBehavior: Clip.none,
                          children: [
                            for (var i = 0; i < reps.length; i++)
                              Positioned(
                                left: i * step,
                                top: 0,
                                child: Container(
                                  width: ballSize,
                                  height: ballSize,
                                  decoration: BoxDecoration(
                                    color: reps[i].category.color,
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: palette.cardSurface,
                                      width: 2.2,
                                    ),
                                  ),
                                  child: Center(
                                    child: PlaceSymbol(
                                      type: reps[i].symbolType,
                                      size: 17,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 6),
                      // Kapsanan konum sayısı (+3, +10 vb.)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: active
                              ? palette.primary
                              : palette.isDark
                                  ? palette.elevatedSurface
                                  : AppColors.navy,
                          border: palette.isDark && !active
                              ? Border.all(color: palette.border, width: 1)
                              : null,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          '+$count',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.2,
                            height: 1.0,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
