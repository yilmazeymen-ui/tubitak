import 'package:flutter/material.dart';

import '../../models/historical_place.dart';
import '../../services/auth_controller.dart';
import '../../services/theme_controller.dart';
import '../../theme/app_theme.dart';
import '../../widgets/map_overlay_controls.dart';
import 'mobile_place_thumbnail.dart';

/// Telefon ekranları için ferah, tek elle kullanılabilir Keşfet (Ana Sayfa) sekmesi.
class MobileDiscoverTab extends StatelessWidget {
  const MobileDiscoverTab({
    super.key,
    required this.places,
    required this.isLoading,
    required this.errorMessage,
    required this.authController,
    required this.onRefresh,
    required this.onOpenMap,
    required this.onStartRoute,
    required this.onOpenNearby,
    this.onOpenArMenu,
    required this.onOpenCategoryOnMap,
    required this.onSelectPlace,
    required this.onOpenAllPlaces,
    required this.onOpenProfile,
  });

  final List<HistoricalPlace> places;
  final bool isLoading;
  final String? errorMessage;
  final AuthController? authController;
  final Future<void> Function() onRefresh;
  final VoidCallback onOpenMap;
  final VoidCallback onStartRoute;
  final VoidCallback onOpenNearby;
  final VoidCallback? onOpenArMenu;
  final ValueChanged<PlaceCategory> onOpenCategoryOnMap;
  final ValueChanged<HistoricalPlace> onSelectPlace;
  final VoidCallback onOpenAllPlaces;
  final VoidCallback onOpenProfile;

  int get _totalPhotos {
    var count = 0;
    for (final p in places) {
      count += p.photos.length;
    }
    return count;
  }

  Map<PlaceCategory, int> get _categoryCounts {
    final counts = <PlaceCategory, int>{};
    for (final p in places) {
      counts[p.category] = (counts[p.category] ?? 0) + 1;
    }
    return counts;
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final themeController = ThemeScope.maybeOf(context);
    final categoryCounts = _categoryCounts;
    final availableCategories = PlaceCategory.values
        .where((c) => (categoryCounts[c] ?? 0) > 0)
        .toList(growable: false);

    return Scaffold(
      backgroundColor: palette.pageBg,
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          color: palette.primary,
          onRefresh: onRefresh,
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              // 1. Tek satırlı sade üst bar
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                  child: Row(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                          color: palette.cardSurface,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: palette.border),
                        ),
                        alignment: Alignment.center,
                        child: Image.asset(
                          'assets/images/app_icon.png',
                          fit: BoxFit.contain,
                          filterQuality: FilterQuality.high,
                          color: palette.isDark ? palette.heading : null,
                          colorBlendMode:
                              palette.isDark ? BlendMode.srcIn : null,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Adım Adım Çanakkale',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w800,
                                color: palette.heading,
                                height: 1.1,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Tarih ve Kültür Rehberi',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: palette.mutedInk,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (themeController != null) ...[
                        IconButton(
                          key: const ValueKey('mobile_theme_toggle'),
                          tooltip: palette.isDark
                              ? 'Gündüz Moduna Geç'
                              : 'Karanlık Moda Geç',
                          onPressed: themeController.toggleTheme,
                          icon: Container(
                            width: 34,
                            height: 34,
                            decoration: BoxDecoration(
                              color: palette.cardSurface,
                              shape: BoxShape.circle,
                              border: Border.all(color: palette.border),
                            ),
                            alignment: Alignment.center,
                            child: Icon(
                              palette.isDark
                                  ? Icons.light_mode_rounded
                                  : Icons.dark_mode_rounded,
                              size: 18,
                              color: palette.isDark
                                  ? const Color(0xFFFFCA28)
                                  : palette.heading,
                            ),
                          ),
                        ),
                      ],
                      if (authController != null)
                        ListenableBuilder(
                          listenable: authController!,
                          builder: (context, _) {
                            final user = authController!.user;
                            return IconButton(
                              tooltip: user == null
                                  ? 'Giriş Yap / Profil'
                                  : user.displayName,
                              onPressed: onOpenProfile,
                              icon: CircleAvatar(
                                radius: 17,
                                backgroundColor: user != null
                                    ? palette.primary
                                    : palette.elevatedSurface,
                                child: user != null
                                    ? Text(
                                        user.displayName.isNotEmpty
                                            ? user.displayName[0].toUpperCase()
                                            : 'K',
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontWeight: FontWeight.w800,
                                          fontSize: 13,
                                        ),
                                      )
                                    : Icon(
                                        Icons.person_outline,
                                        size: 19,
                                        color: palette.heading,
                                      ),
                              ),
                            );
                          },
                        ),
                    ],
                  ),
                ),
              ),

              // 2. Kompakt Hero Kartı (tek ana aksiyon + 2 hızlı kısayol)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 6, 16, 14),
                  child: Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          palette.heroGradientStart,
                          palette.heroGradientEnd,
                        ],
                      ),
                      borderRadius: BorderRadius.circular(22),
                      border: palette.isDark
                          ? Border.all(color: palette.border)
                          : null,
                      boxShadow: [
                        BoxShadow(
                          color: palette.shadowColor.withValues(
                            alpha: palette.isDark ? 0.38 : 0.22,
                          ),
                          blurRadius: 18,
                          offset: const Offset(0, 8),
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Tarihimizi Adım Adım Keşfet',
                          style: TextStyle(
                            fontFamily: 'PlayfairDisplay',
                            fontSize: 24,
                            fontWeight: FontWeight.w600,
                            color: Colors.white,
                            height: 1.15,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Kuş bakışı harita, eski-yeni arşiv fotoğrafları ve yürüyüş rotalarıyla Çanakkale mirasını gez.',
                          style: TextStyle(
                            fontSize: 13,
                            height: 1.45,
                            color: Colors.white.withValues(alpha: 0.84),
                          ),
                        ),
                        const SizedBox(height: 16),
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton.icon(
                            key: const ValueKey('mobile_discover_open_map'),
                            onPressed: onOpenMap,
                            style: FilledButton.styleFrom(
                              backgroundColor: AppColors.skyBlue,
                              foregroundColor: AppColors.deepSea,
                              padding: const EdgeInsets.symmetric(vertical: 13),
                              textStyle: const TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            icon: const Icon(Icons.map_rounded, size: 19),
                            label: const Text('Haritayı Şimdi Aç'),
                          ),
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: _HeroQuickPill(
                                key: const ValueKey(
                                  'mobile_discover_start_route',
                                ),
                                icon: Icons.route_rounded,
                                label: 'Rota Başlat',
                                onTap: onStartRoute,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: _HeroQuickPill(
                                key: const ValueKey(
                                  'mobile_discover_nearby',
                                ),
                                icon: Icons.my_location_rounded,
                                label: 'Yakınımdakiler',
                                onTap: onOpenNearby,
                              ),
                            ),
                          ],
                        ),
                        if (onOpenArMenu != null) ...[
                          const SizedBox(height: 10),
                          SizedBox(
                            width: double.infinity,
                            child: _HeroQuickPill(
                              key: const ValueKey('mobile_discover_ar_menu'),
                              icon: Icons.view_in_ar_rounded,
                              label: 'AR Kamera & Deneme Menüsü',
                              onTap: onOpenArMenu!,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),

              // 3. Tek satır kompakt istatistik rozetleri
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                  child: Row(
                    children: [
                      Expanded(
                        child: _CompactStatChip(
                          value: isLoading && places.isEmpty
                              ? '—'
                              : '${places.length}',
                          label: 'Durak',
                          icon: Icons.place_rounded,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _CompactStatChip(
                          value: isLoading && places.isEmpty
                              ? '—'
                              : '$_totalPhotos',
                          label: 'Görsel',
                          icon: Icons.photo_library_rounded,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _CompactStatChip(
                          value: isLoading && places.isEmpty
                              ? '—'
                              : '${availableCategories.length}',
                          label: 'Kategori',
                          icon: Icons.category_rounded,
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // 4. Hızlı Kategori Çipleri
              if (availableCategories.isNotEmpty) ...[
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                    child: Text(
                      'Kategoriler',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: palette.heading,
                      ),
                    ),
                  ),
                ),
                SliverToBoxAdapter(
                  child: SizedBox(
                    height: 44,
                    child: ListView.separated(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      scrollDirection: Axis.horizontal,
                      itemCount: availableCategories.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 8),
                      itemBuilder: (context, index) {
                        final category = availableCategories[index];
                        final count = categoryCounts[category] ?? 0;
                        final catColor = palette.readableAccent(category.color);
                        return Material(
                          color: palette.cardSurface,
                          borderRadius: BorderRadius.circular(999),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(999),
                            onTap: () => onOpenCategoryOnMap(category),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 8,
                              ),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(color: palette.border),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  CategoryVectorIcon(
                                    category: category,
                                    size: 16,
                                    color: catColor,
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    category.label,
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w700,
                                      color: palette.heading,
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 6,
                                      vertical: 1,
                                    ),
                                    decoration: BoxDecoration(
                                      color: catColor.withValues(
                                        alpha: palette.isDark ? 0.22 : 0.14,
                                      ),
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                    child: Text(
                                      '$count',
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w800,
                                        color: catColor,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
                const SliverToBoxAdapter(child: SizedBox(height: 18)),
              ],

              // 5. Öne Çıkan Tarihî Yerler (yatay kaydırılabilir kartlar)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 12, 10),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Öne Çıkan Duraklar',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: palette.heading,
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: onOpenAllPlaces,
                        child: const Text('Tümünü Gör'),
                      ),
                    ],
                  ),
                ),
              ),

              if (isLoading && places.isEmpty)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 36),
                    child: Center(
                      child: CircularProgressIndicator(
                        color: palette.primary,
                      ),
                    ),
                  ),
                )
              else if (places.isEmpty && errorMessage != null)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          children: [
                            Icon(
                              Icons.cloud_off_rounded,
                              color: palette.errorColor,
                              size: 32,
                            ),
                            const SizedBox(height: 8),
                            Text(
                              errorMessage!,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 13,
                                color: palette.mutedInk,
                              ),
                            ),
                            const SizedBox(height: 12),
                            OutlinedButton.icon(
                              onPressed: onRefresh,
                              icon: const Icon(Icons.refresh_rounded, size: 17),
                              label: const Text('Tekrar Dene'),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                )
              else
                SliverToBoxAdapter(
                  child: SizedBox(
                    height: 238,
                    child: ListView.separated(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      scrollDirection: Axis.horizontal,
                      itemCount: places.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 12),
                      itemBuilder: (context, index) {
                        final place = places[index];
                        return _MobileFeaturedPlaceCard(
                          place: place,
                          onTap: () => onSelectPlace(place),
                        );
                      },
                    ),
                  ),
                ),

              const SliverToBoxAdapter(child: SizedBox(height: 24)),
            ],
          ),
        ),
      ),
    );
  }
}

class _HeroQuickPill extends StatelessWidget {
  const _HeroQuickPill({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white.withValues(alpha: 0.14),
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 17, color: AppColors.skyBlue),
              const SizedBox(width: 7),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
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

class _CompactStatChip extends StatelessWidget {
  const _CompactStatChip({
    required this.value,
    required this.label,
    required this.icon,
  });

  final String value;
  final String label;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      decoration: BoxDecoration(
        color: palette.cardSurface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: palette.border),
      ),
      child: Row(
        children: [
          Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              color: palette.elevatedSurface,
              borderRadius: BorderRadius.circular(9),
            ),
            alignment: Alignment.center,
            child: Icon(icon, size: 16, color: palette.primary),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: palette.heading,
                    height: 1.05,
                  ),
                ),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: palette.mutedInk,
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

class _MobileFeaturedPlaceCard extends StatelessWidget {
  const _MobileFeaturedPlaceCard({
    required this.place,
    required this.onTap,
  });

  final HistoricalPlace place;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final accent = palette.readableAccent(place.category.color);
    return SizedBox(
      width: 224,
      child: Material(
        color: palette.cardSurface,
        borderRadius: BorderRadius.circular(18),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: palette.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  height: 126,
                  width: double.infinity,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      MobilePlaceThumbnail(place: place, iconSize: 32),
                      Positioned(
                        top: 8,
                        left: 8,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.navy.withValues(alpha: 0.86),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            'Durak ${place.stopNumber}',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          place.category.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: accent,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          place.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: palette.heading,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Expanded(
                          child: Text(
                            place.summary,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              height: 1.38,
                              color: palette.mutedInk,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
