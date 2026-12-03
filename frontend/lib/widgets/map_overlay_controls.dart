import 'package:flutter/material.dart';

import '../models/historical_place.dart';
import '../theme/app_theme.dart';
import 'place_symbol.dart';

/// Harita katman tipi: Kuş bakışı (uydu) veya Sokak haritası.
enum MapLayerMode {
  satellite('Uydu (Kuş Bakışı)', Icons.satellite_alt_rounded),
  street('Sokak Haritası', Icons.map_rounded);

  const MapLayerMode(this.label, this.icon);

  final String label;
  final IconData icon;
}

/// Haritanın üst-sol kısmında yer alan başlık, arama ve kategori filtreleri.
class TopMapBar extends StatelessWidget {
  const TopMapBar({
    super.key,
    required this.searchController,
    required this.searchQuery,
    required this.selectedCategory,
    required this.matchingPlaces,
    required this.onSearchChanged,
    required this.onClearSearch,
    required this.onCategorySelected,
    required this.onPlacePicked,
    this.onBackToMenu,
  });

  final TextEditingController searchController;
  final String searchQuery;
  final PlaceCategory? selectedCategory;
  final List<HistoricalPlace> matchingPlaces;
  final ValueChanged<String> onSearchChanged;
  final VoidCallback onClearSearch;
  final ValueChanged<PlaceCategory?> onCategorySelected;
  final ValueChanged<HistoricalPlace> onPlacePicked;
  final VoidCallback? onBackToMenu;

  @override
  Widget build(BuildContext context) {
    final isWide = MediaQuery.sizeOf(context).width >= 820;

    return ConstrainedBox(
      constraints: BoxConstraints(maxWidth: isWide ? 470 : double.infinity),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          // Marka ve arama kartı
          Material(
            color: AppColors.cardSurface.withValues(alpha: 0.96),
            elevation: 6,
            shadowColor: Colors.black.withValues(alpha: 0.2),
            borderRadius: BorderRadius.circular(18),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      if (onBackToMenu != null) ...[
                        Tooltip(
                          message: 'Ana Menüye Dön',
                          child: Material(
                            color: AppColors.softSky,
                            borderRadius: BorderRadius.circular(10),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(10),
                              onTap: onBackToMenu,
                              child: const SizedBox(
                                width: 36,
                                height: 36,
                                child: Icon(
                                  Icons.arrow_back_rounded,
                                  size: 20,
                                  color: AppColors.navy,
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                      ],
                      Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: AppColors.navy,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        alignment: Alignment.center,
                        child: const PlaceSymbol(
                          type: PlaceSymbolType.trojanHorse,
                          size: 22,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(width: 10),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Adım Adım Çanakkale',
                              style: TextStyle(
                                fontSize: 16.5,
                                fontWeight: FontWeight.w800,
                                color: AppColors.navy,
                                height: 1.1,
                              ),
                            ),
                            SizedBox(height: 2),
                            Text(
                              'TÜBİTAK 2204 • Tarih ve Sosyal Kültür Haritası',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: AppColors.mutedInk,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: searchController,
                    onChanged: onSearchChanged,
                    decoration: InputDecoration(
                      hintText: 'Truva Atı, Saat Kulesi, Yalı Camii ara...',
                      isDense: true,
                      prefixIcon: const Icon(
                        Icons.search_rounded,
                        color: AppColors.navy,
                        size: 20,
                      ),
                      suffixIcon: searchQuery.isNotEmpty
                          ? IconButton(
                              onPressed: onClearSearch,
                              icon: const Icon(Icons.close_rounded, size: 18),
                              tooltip: 'Aramayı temizle',
                            )
                          : null,
                    ),
                  ),

                  // Arama sonuç önerileri
                  if (searchQuery.trim().isNotEmpty) ...[
                    const SizedBox(height: 8),
                    if (matchingPlaces.isEmpty)
                      const Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 4,
                        ),
                        child: Text(
                          'Aramanızla eşleşen tarihi nokta bulunamadı.',
                          style: TextStyle(
                            fontSize: 12.5,
                            color: AppColors.mutedInk,
                          ),
                        ),
                      )
                    else
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxHeight: 180),
                        child: ListView.separated(
                          shrinkWrap: true,
                          itemCount: matchingPlaces.length,
                          separatorBuilder: (_, _) =>
                              const Divider(height: 1, color: AppColors.border),
                          itemBuilder: (context, index) {
                            final place = matchingPlaces[index];
                            return ListTile(
                              dense: true,
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 6,
                              ),
                              leading: CircleAvatar(
                                radius: 16,
                                backgroundColor: place.category.color,
                                child: PlaceSymbol(
                                  type: place.symbolType,
                                  size: 16,
                                  color: Colors.white,
                                ),
                              ),
                              title: Text(
                                place.name,
                                style: const TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              subtitle: Text(
                                '${place.category.label} • ${place.yearLabel}',
                                style: const TextStyle(fontSize: 11.5),
                              ),
                              onTap: () => onPlacePicked(place),
                            );
                          },
                        ),
                      ),
                  ],
                ],
              ),
            ),
          ),

          const SizedBox(height: 10),

          // Kategori filtre chipleri
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _FilterPill(
                  label: 'Tümü',
                  selected: selectedCategory == null,
                  accentColor: AppColors.navy,
                  onTap: () => onCategorySelected(null),
                ),
                ...PlaceCategory.values.map(
                  (category) => Padding(
                    padding: const EdgeInsets.only(left: 8),
                    child: _FilterPill(
                      label: category.label,
                      selected: selectedCategory == category,
                      accentColor: category.color,
                      onTap: () => onCategorySelected(
                        selectedCategory == category ? null : category,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Harita sağ/alt kontrolleri: (opsiyonel) Konum Ekle, Uydu/Harita geçişi, Rota, Zoom ve Merkez.
class MapActionButtons extends StatelessWidget {
  const MapActionButtons({
    super.key,
    required this.layerMode,
    required this.showRoute,
    required this.isPickingLocation,
    required this.onToggleAddLocation,
    required this.onToggleLayer,
    required this.onToggleRoute,
    required this.onZoomIn,
    required this.onZoomOut,
    required this.onResetCenter,
    this.showAddLocation = false,
  });

  final MapLayerMode layerMode;
  final bool showRoute;
  final bool isPickingLocation;
  final VoidCallback onToggleAddLocation;
  final VoidCallback onToggleLayer;
  final VoidCallback onToggleRoute;
  final VoidCallback onZoomIn;
  final VoidCallback onZoomOut;
  final VoidCallback onResetCenter;
  final bool showAddLocation;

  @override
  Widget build(BuildContext context) {
    final nextLayer = layerMode == MapLayerMode.satellite
        ? MapLayerMode.street
        : MapLayerMode.satellite;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        // Yeni Konum Ekle butonu (yalnızca showAddLocation açıkken gösterilir)
        if (showAddLocation) ...[
          _FloatingMapPillButton(
            icon: isPickingLocation
                ? Icons.close_rounded
                : Icons.add_location_alt_rounded,
            label: isPickingLocation ? 'Seçimi İptal Et' : 'Konum Ekle',
            isActive: true,
            activeColor: isPickingLocation
                ? AppColors.errorRed
                : AppColors.primaryBlue,
            onTap: onToggleAddLocation,
          ),
          const SizedBox(height: 8),
        ],

        // Uydu (Kuş Bakışı) <-> Sokak Haritası butonu
        _FloatingMapPillButton(
          icon: nextLayer.icon,
          label: layerMode == MapLayerMode.satellite
              ? 'Sokak Haritası'
              : 'Kuş Bakışı (Uydu)',
          isActive: layerMode == MapLayerMode.satellite,
          onTap: onToggleLayer,
        ),
        const SizedBox(height: 8),

        // Adım Adım Rota çizgisi aç/kapa
        _FloatingMapPillButton(
          icon: Icons.route_rounded,
          label: showRoute ? 'Rotayı Gizle' : 'Adım Adım Rota',
          isActive: showRoute,
          onTap: onToggleRoute,
        ),
        const SizedBox(height: 12),

        // Zoom ve Merkez grubu
        Material(
          color: AppColors.cardSurface.withValues(alpha: 0.96),
          elevation: 5,
          shadowColor: Colors.black.withValues(alpha: 0.2),
          borderRadius: BorderRadius.circular(14),
          clipBehavior: Clip.antiAlias,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _SquareIconButton(
                icon: Icons.add_rounded,
                tooltip: 'Yakınlaştır',
                onTap: onZoomIn,
              ),
              const Divider(height: 1, thickness: 1, color: AppColors.border),
              _SquareIconButton(
                icon: Icons.remove_rounded,
                tooltip: 'Uzaklaştır',
                onTap: onZoomOut,
              ),
              const Divider(height: 1, thickness: 1, color: AppColors.border),
              _SquareIconButton(
                icon: Icons.center_focus_strong_rounded,
                tooltip: 'Çanakkale merkezine dön',
                onTap: onResetCenter,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _FilterPill extends StatelessWidget {
  const _FilterPill({
    required this.label,
    required this.selected,
    required this.accentColor,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final Color accentColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected
          ? accentColor
          : AppColors.cardSurface.withValues(alpha: 0.96),
      elevation: selected ? 4 : 2,
      shadowColor: Colors.black.withValues(alpha: 0.16),
      borderRadius: BorderRadius.circular(22),
      child: InkWell(
        borderRadius: BorderRadius.circular(22),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            border: Border.all(
              color: selected ? accentColor : AppColors.border,
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: selected ? Colors.white : AppColors.ink,
            ),
          ),
        ),
      ),
    );
  }
}

class _FloatingMapPillButton extends StatelessWidget {
  const _FloatingMapPillButton({
    required this.icon,
    required this.label,
    required this.isActive,
    required this.onTap,
    this.activeColor = AppColors.navy,
  });

  final IconData icon;
  final String label;
  final bool isActive;
  final VoidCallback onTap;
  final Color activeColor;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: isActive
          ? activeColor
          : AppColors.cardSurface.withValues(alpha: 0.96),
      elevation: 5,
      shadowColor: Colors.black.withValues(alpha: 0.22),
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: 18,
                color: isActive ? Colors.white : AppColors.navy,
              ),
              const SizedBox(width: 8),
              Text(
                label,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: isActive ? Colors.white : AppColors.ink,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SquareIconButton extends StatelessWidget {
  const _SquareIconButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        child: SizedBox(
          width: 44,
          height: 44,
          child: Icon(icon, color: AppColors.navy, size: 22),
        ),
      ),
    );
  }
}
