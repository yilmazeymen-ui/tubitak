import 'package:flutter/material.dart';

import '../models/historical_place.dart';
import '../theme/app_theme.dart';
import 'place_symbol.dart';

/// Harita üzerinde her tarihi nokta için gösterilen özel tıklanabilir sembol.
class PlaceMarkerWidget extends StatefulWidget {
  const PlaceMarkerWidget({
    super.key,
    required this.place,
    required this.isSelected,
    required this.onTap,
  });

  final HistoricalPlace place;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  State<PlaceMarkerWidget> createState() => _PlaceMarkerWidgetState();
}

class _PlaceMarkerWidgetState extends State<PlaceMarkerWidget> {
  bool _isHovered = false;

  @override
  Widget build(BuildContext context) {
    final accent = widget.place.category.color;
    final active = widget.isSelected || _isHovered;

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedScale(
          scale: widget.isSelected
              ? 1.15
              : _isHovered
                  ? 1.07
                  : 1.0,
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOutCubic,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Stack(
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
                            alpha: active ? 0.35 : 0.24,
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
                        '${widget.place.stopNumber}',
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
              const SizedBox(height: 4),
              // Okunaklı konum etiketi (uydu ve harita üstünde net)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: widget.isSelected
                      ? AppColors.navy
                      : Colors.white.withValues(alpha: 0.94),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: widget.isSelected
                        ? AppColors.antiqueGold
                        : AppColors.navy.withValues(alpha: 0.16),
                    width: widget.isSelected ? 1.4 : 1,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.2),
                      blurRadius: 6,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Text(
                  widget.place.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: widget.isSelected ? Colors.white : AppColors.ink,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
