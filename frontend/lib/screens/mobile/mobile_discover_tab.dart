import 'package:flutter/material.dart';

import '../../models/historical_place.dart';
import '../../services/auth_controller.dart';
import '../../services/custom_route_storage.dart';
import '../../services/theme_controller.dart';
import '../../theme/app_theme.dart';
import '../../widgets/custom_route_builder_dialog.dart';
import '../../widgets/home_editorial_sections.dart';

/// Telefon ekranları için Keşfet (Ana Sayfa) sekmesi.
/// Masaüstü ana sayfasındaki editöryal içerik bölümlerini mobil düzende sunar.
class MobileDiscoverTab extends StatefulWidget {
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
    required this.onOpenCategoryOnMap,
    required this.onSelectPlace,
    required this.onOpenAllPlaces,
    required this.onOpenProfile,
    this.enableNetworkTiles = true,
    this.onOpenCustomRoute,
  });

  final List<HistoricalPlace> places;
  final bool isLoading;
  final String? errorMessage;
  final AuthController? authController;
  final Future<void> Function() onRefresh;
  final VoidCallback onOpenMap;
  final VoidCallback onStartRoute;
  final VoidCallback onOpenNearby;
  final ValueChanged<PlaceCategory> onOpenCategoryOnMap;
  final ValueChanged<HistoricalPlace> onSelectPlace;
  final VoidCallback onOpenAllPlaces;
  final VoidCallback onOpenProfile;
  final bool enableNetworkTiles;
  final ValueChanged<List<String>>? onOpenCustomRoute;

  @override
  State<MobileDiscoverTab> createState() => _MobileDiscoverTabState();
}

class _MobileDiscoverTabState extends State<MobileDiscoverTab>
    with SingleTickerProviderStateMixin {
  final ScrollController _scrollController = ScrollController();
  final CustomRouteStorage _customRouteStorage = const CustomRouteStorage();
  late final AnimationController _entranceController;

  List<String> _savedCustomRouteIds = const [];

  @override
  void initState() {
    super.initState();
    _entranceController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1450),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _entranceController.forward();
      }
    });
    _loadSavedCustomRoute();
  }

  Future<void> _loadSavedCustomRoute() async {
    final ids = await _customRouteStorage.loadRoutePlaceIds();
    if (!mounted) return;
    setState(() => _savedCustomRouteIds = ids);
  }

  @override
  void dispose() {
    _scrollController.dispose();
    _entranceController.dispose();
    super.dispose();
  }

  Future<void> _openCustomRouteBuilder(BuildContext context) async {
    if (widget.places.isEmpty) {
      await widget.onRefresh();
      if (!context.mounted) return;
    }
    if (widget.places.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Rota oluşturmak için duraklar henüz yüklenmedi.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    final selectedIds = await showDialog<List<String>>(
      context: context,
      builder: (_) => CustomRouteBuilderDialog(
        places: widget.places,
        initialSelectedIds: _savedCustomRouteIds,
        allowNetworkPhotos: widget.enableNetworkTiles,
      ),
    );

    if (!context.mounted || selectedIds == null || selectedIds.isEmpty) return;

    await _customRouteStorage.saveRoutePlaceIds(selectedIds);
    if (!mounted) return;
    setState(() => _savedCustomRouteIds = selectedIds);
    _openSavedCustomRoute(selectedIds);
  }

  void _openSavedCustomRoute(List<String> ids) {
    if (widget.onOpenCustomRoute != null) {
      widget.onOpenCustomRoute!(ids);
      return;
    }
    final byId = {for (final p in widget.places) p.id: p};
    for (final id in ids) {
      final place = byId[id];
      if (place != null) {
        widget.onSelectPlace(place);
        return;
      }
    }
    widget.onStartRoute();
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final themeController = ThemeScope.maybeOf(context);

    return Scaffold(
      backgroundColor: palette.scaffoldBg,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            // Tek satırlı sade üst bar
            Container(
              decoration: BoxDecoration(
                color: palette.pageBg,
                border: Border(
                  bottom: BorderSide(color: palette.border, width: 1),
                ),
              ),
              padding: const EdgeInsets.fromLTRB(16, 10, 12, 10),
              child: Row(
                children: [
                  SizedBox(
                    width: 36,
                    height: 36,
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
                              ? AppColors.skyBlue
                              : palette.heading,
                        ),
                      ),
                    ),
                  ],
                  if (widget.authController != null)
                    ListenableBuilder(
                      listenable: widget.authController!,
                      builder: (context, _) {
                        final user = widget.authController!.user;
                        return IconButton(
                          tooltip: user == null
                              ? 'Giriş Yap / Profil'
                              : user.displayName,
                          onPressed: widget.onOpenProfile,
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

            // Masaüstü ana sayfasından alınan editöryal içerik akışı
            Expanded(
              child: LayoutBuilder(
                builder: (context, viewportConstraints) {
                  return RefreshIndicator(
                    onRefresh: widget.onRefresh,
                    child: SingleChildScrollView(
                      controller: _scrollController,
                      physics: const AlwaysScrollableScrollPhysics(),
                      child: HomeEditorialContent(
                        isWide: false,
                        heroViewportHeight: viewportConstraints.maxHeight,
                        scrollController: _scrollController,
                        entranceController: _entranceController,
                        places: widget.places,
                        isLoadingPlaces: widget.isLoading,
                        placesError: widget.errorMessage,
                        allowNetworkPhotos: widget.enableNetworkTiles,
                        savedCustomRouteIds: _savedCustomRouteIds,
                        onRetryLoadPlaces: widget.onRefresh,
                        onOpenMap: widget.onOpenMap,
                        onExploreNearby: widget.onOpenNearby,
                        onStartGuidedRoute: widget.onStartRoute,
                        onCreateRoute: () => _openCustomRouteBuilder(context),
                        onOpenSavedRoute: _openSavedCustomRoute,
                        onOpenDirectory: widget.onOpenAllPlaces,
                        onSelectPlace: widget.onSelectPlace,
                        onAboutTap: () => showAboutProjectDialog(context),
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
