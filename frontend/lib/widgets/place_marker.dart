import 'package:flutter/material.dart';

import '../models/historical_place.dart';
import '../theme/app_theme.dart';
import 'place_symbol.dart';

/// Harita üzerinde her tarihi nokta için gösterilen özel tıklanabilir sembol.
///
/// Haritada üst üste binmeyi önlemek için konum adı etiketi varsayılan olarak
/// gizlidir; yalnızca fare ile sembolün üzerine gelindiğinde veya durak
/// seçiliyken yumuşak animasyonla görünür.
class PlaceMarkerWidget extends StatefulWidget {
  const PlaceMarkerWidget({
    super.key,
    required this.place,
    required this.isSelected,
    required this.onTap,
    this.displayStopNumber,
    this.onHoverChanged,
  });

  final HistoricalPlace place;
  final bool isSelected;
  final VoidCallback onTap;

  /// Kategori filtresi aktifken kendi içinde 1-2-3... sıralamasını göstermek için.
  final int? displayStopNumber;
  final ValueChanged<bool>? onHoverChanged;

  @override
  State<PlaceMarkerWidget> createState() => _PlaceMarkerWidgetState();
}

class _PlaceMarkerWidgetState extends State<PlaceMarkerWidget> {
  bool _isHovered = false;

  void _setHovered(bool value) {
    if (_isHovered == value) return;
    setState(() => _isHovered = value);
    widget.onHoverChanged?.call(value);
  }

  @override
  Widget build(BuildContext context) {
    final accent = widget.place.category.color;
    final showLabel = _isHovered || widget.isSelected;
    final active = showLabel;

    return RepaintBoundary(
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.center,
        children: [
        // Yalnızca sembol dairesi tıklama ve hover algılar; böylece komşu
        // durakların seçilmesini engellemez.
        MouseRegion(
          cursor: SystemMouseCursors.click,
          onEnter: (_) => _setHovered(true),
          onExit: (_) => _setHovered(false),
          child: Semantics(
            button: true,
            label: widget.place.name,
            child: GestureDetector(
              key: ValueKey('place_marker_${widget.place.id}'),
              onTap: widget.onTap,
              child: AnimatedScale(
                scale: widget.isSelected
                    ? 1.15
                    : _isHovered
                        ? 1.08
                        : 1.0,
                duration: const Duration(milliseconds: 170),
                curve: Curves.easeOutCubic,
                child: Stack(
                  clipBehavior: Clip.none,
                  alignment: Alignment.center,
                  children: [
                    if (widget.isSelected)
                      Container(
                        width: 60,
                        height: 60,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: accent.withValues(alpha: 0.25),
                        ),
                      ),
                    Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: accent,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: Colors.white,
                          width: widget.isSelected ? 3.2 : 2.5,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(
                              alpha: active ? 0.36 : 0.24,
                            ),
                            blurRadius: active ? 12 : 7,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: Center(
                        child: PlaceSymbol(
                          type: widget.place.symbolType,
                          size: 25,
                          color: Colors.white,
                        ),
                      ),
                    ),
                    // Durak numarası rozeti
                    Positioned(
                      top: -4,
                      right: -4,
                      child: Container(
                        width: 20,
                        height: 20,
                        decoration: BoxDecoration(
                          color: AppColors.navy,
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 1.5),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          '${widget.displayStopNumber ?? widget.place.stopNumber}',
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
          ),
        ),

        // Yalnızca fare ile üzerine gelindiğinde veya seçiliyse görünen konum etiketi
        if (showLabel)
          Positioned(
            top: 84,
            left: 0,
            right: 0,
            child: IgnorePointer(
              child: Center(
                child: TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0.0, end: 1.0),
                  duration: const Duration(milliseconds: 160),
                  curve: Curves.easeOutCubic,
                  builder: (context, value, child) {
                    return Opacity(
                      opacity: value,
                      child: Transform.translate(
                        offset: Offset(0, (1 - value) * -4),
                        child: child,
                      ),
                    );
                  },
                  child: Builder(
                    builder: (context) {
                      final palette = context.palette;
                      return Container(
                        constraints: const BoxConstraints(maxWidth: 168),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: widget.isSelected
                              ? palette.chipSelectedBg
                              : palette.cardSurface.withValues(alpha: 0.96),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: widget.isSelected
                                ? AppColors.skyBlue
                                : palette.border,
                            width: widget.isSelected ? 1.4 : 1.1,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.28),
                              blurRadius: 8,
                              offset: const Offset(0, 3),
                            ),
                          ],
                        ),
                        child: Text(
                          widget.place.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color:
                                widget.isSelected ? Colors.white : palette.ink,
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
            ),
          ),
      ],
      ),
    );
  }
}
