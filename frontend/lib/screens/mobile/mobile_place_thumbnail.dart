import 'package:flutter/material.dart';

import '../../config/api_config.dart';
import '../../models/historical_place.dart';
import '../../theme/app_theme.dart';
import '../../widgets/place_symbol.dart';

/// Mobil kartlar ve liste öğeleri için ortak tarihî yer küçük resmi.
class MobilePlaceThumbnail extends StatelessWidget {
  const MobilePlaceThumbnail({
    super.key,
    required this.place,
    this.iconSize = 26,
  });

  final HistoricalPlace place;
  final double iconSize;

  Widget _fallback() {
    final accent = place.category.color;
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
      child: PlaceSymbol(
        type: place.symbolType,
        size: iconSize,
        color: Colors.white,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final photo = place.photos.isNotEmpty ? place.photos.first : null;
    if (photo == null || photo.assetPath.isEmpty) {
      return _fallback();
    }

    if (photo.isDataUri) {
      final bytes = photo.decodeDataUri();
      if (bytes != null) {
        return Image.memory(
          bytes,
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => _fallback(),
        );
      }
    }

    if (photo.isNetworkImage) {
      return Image.network(
        ApiConfig.resolveMediaUrl(photo.assetPath),
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => _fallback(),
      );
    }

    return Image.asset(
      photo.assetPath,
      fit: BoxFit.cover,
      errorBuilder: (_, _, _) => _fallback(),
    );
  }
}
