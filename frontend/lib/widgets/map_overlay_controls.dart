import 'package:flutter/material.dart';

import '../models/historical_place.dart';
import '../theme/app_theme.dart';
import 'place_symbol.dart';
import 'vector_icons.dart';

/// Harita katman tipi: Kuş bakışı (uydu) veya Sokak haritası.
enum MapLayerMode {
  satellite('Uydu (Kuş Bakışı)', Icons.satellite_alt_rounded),
  street('Sokak Haritası', Icons.map_rounded);

  const MapLayerMode(this.label, this.icon);

  final String label;
  final IconData icon;
}

/// Haritanın üst-sol kısmında yer alan başlık ve arama kartı.
class TopMapBar extends StatelessWidget {
  const TopMapBar({
    super.key,
    required this.searchController,
    required this.searchQuery,
    required this.matchingPlaces,
    required this.onSearchChanged,
    required this.onClearSearch,
    required this.onPlacePicked,
    this.displayStopNumbers = const {},
    this.onBackToMenu,
  });

  final TextEditingController searchController;
  final String searchQuery;
  final List<HistoricalPlace> matchingPlaces;
  final ValueChanged<String> onSearchChanged;
  final VoidCallback onClearSearch;
  final ValueChanged<HistoricalPlace> onPlacePicked;
  final Map<String, int> displayStopNumbers;
  final VoidCallback? onBackToMenu;

  @override
  Widget build(BuildContext context) {
    final isWide = MediaQuery.sizeOf(context).width >= 820;

    return ConstrainedBox(
      constraints: BoxConstraints(maxWidth: isWide ? 372 : double.infinity),
      child: Material(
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
                        final stopNo =
                            displayStopNumbers[place.id] ?? place.stopNumber;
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
                            '$stopNo. ${place.name}',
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
    );
  }
}

/// Haritanın sol kenarında yer alan dikey, ikonlu, durak sayılı ve açılır/kapanır kategori paneli.
class MapCategorySidebar extends StatelessWidget {
  const MapCategorySidebar({
    super.key,
    required this.isExpanded,
    required this.selectedCategory,
    required this.totalCount,
    required this.categoryCounts,
    required this.onToggleExpanded,
    required this.onCategorySelected,
  });

  final bool isExpanded;
  final PlaceCategory? selectedCategory;
  final int totalCount;
  final Map<PlaceCategory, int> categoryCounts;
  final VoidCallback onToggleExpanded;
  final ValueChanged<PlaceCategory?> onCategorySelected;

  @override
  Widget build(BuildContext context) {
    if (!isExpanded) {
      final active = selectedCategory;
      final activeColor = active?.color ?? AppColors.navy;
      final activeCount =
          active == null ? totalCount : (categoryCounts[active] ?? 0);

      return Material(
        color: AppColors.cardSurface.withValues(alpha: 0.96),
        elevation: 6,
        shadowColor: Colors.black.withValues(alpha: 0.2),
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          key: const ValueKey('category_sidebar_toggle'),
          borderRadius: BorderRadius.circular(14),
          onTap: onToggleExpanded,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: active != null
                    ? activeColor.withValues(alpha: 0.45)
                    : AppColors.border,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 26,
                  height: 26,
                  decoration: BoxDecoration(
                    color: activeColor.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  alignment: Alignment.center,
                  child: CategoryVectorIcon(
                    category: active,
                    size: 15,
                    color: activeColor,
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  active?.label ?? 'Kategoriler',
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: AppColors.navy,
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: activeColor,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    '$activeCount',
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                const AppVectorIcon(
                  type: AppVectorIconType.chevronDown,
                  size: 15,
                  color: AppColors.navy,
                ),
              ],
            ),
          ),
        ),
      );
    }

    final selectedCount = selectedCategory == null
        ? totalCount
        : (categoryCounts[selectedCategory] ?? 0);
    final visibleCategories = PlaceCategory.values
        .where(
          (c) => (categoryCounts[c] ?? 0) > 0 || selectedCategory == c,
        )
        .toList(growable: false);

    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 256),
      child: Material(
        color: AppColors.cardSurface.withValues(alpha: 0.96),
        elevation: 6,
        shadowColor: Colors.black.withValues(alpha: 0.2),
        borderRadius: BorderRadius.circular(18),
        clipBehavior: Clip.antiAlias,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Panel başlığı — tüm başlık satırı tıklanarak açılıp kapanır
            Tooltip(
              message: 'Kategorileri Gizle',
              child: InkWell(
                key: const ValueKey('category_sidebar_toggle'),
                onTap: onToggleExpanded,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 10, 10, 10),
                  child: Row(
                    children: [
                      Container(
                        width: 26,
                        height: 26,
                        decoration: BoxDecoration(
                          color: AppColors.softSky,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        alignment: Alignment.center,
                        child: const AppVectorIcon(
                          type: AppVectorIconType.allCategories,
                          size: 14,
                          color: AppColors.deepBlue,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Text(
                              'Kategoriler',
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w800,
                                color: AppColors.navy,
                                height: 1.1,
                              ),
                            ),
                            if (selectedCategory != null)
                              Text(
                                selectedCount > 0
                                    ? 'Kendi içinde 1–$selectedCount sıralı'
                                    : 'Bu kategoride durak yok',
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w600,
                                  color: selectedCategory!.color,
                                ),
                              ),
                          ],
                        ),
                      ),
                      Container(
                        width: 26,
                        height: 26,
                        decoration: BoxDecoration(
                          color: AppColors.iceSurface,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: AppColors.border),
                        ),
                        alignment: Alignment.center,
                        child: const AppVectorIcon(
                          type: AppVectorIconType.chevronUp,
                          size: 14,
                          color: AppColors.navy,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const Divider(height: 1, color: AppColors.border),

            // Dikey kategori butonları listesi
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(8),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _CategorySidebarItem(
                      itemKey: const ValueKey('category_filter_all'),
                      category: null,
                      label: 'Tümü',
                      count: totalCount,
                      selected: selectedCategory == null,
                      accentColor: AppColors.navy,
                      onTap: () => onCategorySelected(null),
                    ),
                    for (final category in visibleCategories) ...[
                      const SizedBox(height: 4),
                      _CategorySidebarItem(
                        itemKey: ValueKey('category_filter_${category.name}'),
                        category: category,
                        label: category.label,
                        count: categoryCounts[category] ?? 0,
                        selected: selectedCategory == category,
                        accentColor: category.color,
                        onTap: () => onCategorySelected(
                          selectedCategory == category ? null : category,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CategorySidebarItem extends StatelessWidget {
  const _CategorySidebarItem({
    required this.itemKey,
    required this.category,
    required this.label,
    required this.count,
    required this.selected,
    required this.accentColor,
    required this.onTap,
  });

  final Key itemKey;
  final PlaceCategory? category;
  final String label;
  final int count;
  final bool selected;
  final Color accentColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isEmpty = count == 0 && !selected;

    return Material(
      color: selected ? accentColor : Colors.transparent,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        key: itemKey,
        borderRadius: BorderRadius.circular(12),
        hoverColor: selected
            ? accentColor.withValues(alpha: 0.92)
            : accentColor.withValues(alpha: 0.08),
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: selected
                  ? accentColor
                  : Colors.transparent,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  color: selected
                      ? Colors.white.withValues(alpha: 0.22)
                      : accentColor.withValues(alpha: isEmpty ? 0.07 : 0.13),
                  borderRadius: BorderRadius.circular(8),
                ),
                alignment: Alignment.center,
                child: CategoryVectorIcon(
                  category: category,
                  size: 16,
                  color: selected
                      ? Colors.white
                      : (isEmpty
                          ? AppColors.mutedInk.withValues(alpha: 0.55)
                          : accentColor),
                ),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: selected ? FontWeight.w800 : FontWeight.w700,
                    color: selected
                        ? Colors.white
                        : (isEmpty
                            ? AppColors.mutedInk.withValues(alpha: 0.72)
                            : AppColors.ink),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Container(
                constraints: const BoxConstraints(minWidth: 24),
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: selected
                      ? Colors.white.withValues(alpha: 0.24)
                      : AppColors.iceSurface,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color: selected
                        ? Colors.white.withValues(alpha: 0.35)
                        : AppColors.border,
                  ),
                ),
                alignment: Alignment.center,
                child: Text(
                  '$count',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: selected
                        ? Colors.white
                        : (isEmpty
                            ? AppColors.mutedInk.withValues(alpha: 0.6)
                            : AppColors.navy),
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

/// Her tarihî yapı kategorisi için vektör (Canvas) ikon bileşeni.
class CategoryVectorIcon extends StatelessWidget {
  const CategoryVectorIcon({
    super.key,
    required this.category,
    required this.size,
    required this.color,
  });

  final PlaceCategory? category;
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return switch (category) {
      null => AppVectorIcon(
          type: AppVectorIconType.allCategories,
          size: size,
          color: color,
        ),
      PlaceCategory.mosque => PlaceSymbol(
          type: PlaceSymbolType.mosque,
          size: size,
          color: color,
        ),
      PlaceCategory.churchSynagogue => AppVectorIcon(
          type: AppVectorIconType.churchSynagogue,
          size: size,
          color: color,
        ),
      PlaceCategory.stateBuilding => AppVectorIcon(
          type: AppVectorIconType.monument,
          size: size,
          color: color,
        ),
      PlaceCategory.civilStructure => AppVectorIcon(
          type: AppVectorIconType.civilStructure,
          size: size,
          color: color,
        ),
      PlaceCategory.castle => PlaceSymbol(
          type: PlaceSymbolType.castle,
          size: size,
          color: color,
        ),
      PlaceCategory.bazaar => PlaceSymbol(
          type: PlaceSymbolType.bazaar,
          size: size,
          color: color,
        ),
      PlaceCategory.cemetery => AppVectorIcon(
          type: AppVectorIconType.cemetery,
          size: size,
          color: color,
        ),
      PlaceCategory.monument => AppVectorIcon(
          type: AppVectorIconType.obeliskMonument,
          size: size,
          color: color,
        ),
    };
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
        const SizedBox(height: 12),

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
      ],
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
