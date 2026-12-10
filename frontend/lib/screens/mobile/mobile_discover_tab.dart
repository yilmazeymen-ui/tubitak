import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../../models/historical_place.dart';
import '../../services/auth_controller.dart';
import '../../services/custom_route_storage.dart';
import '../../services/theme_controller.dart';
import '../../theme/app_theme.dart';
import '../../widgets/custom_route_builder_dialog.dart';
import '../../widgets/home_background_path.dart';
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
  static const double _dragDeadzonePx = kTouchSlop;

  final ScrollController _scrollController = ScrollController();
  final CustomRouteStorage _customRouteStorage = const CustomRouteStorage();
  late final AnimationController _entranceController;

  List<String> _savedCustomRouteIds = const [];
  int _dragStartPage = 0;
  int? _activePointer;
  Offset? _pointerOrigin;
  Axis? _lockedAxis;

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

  void _handlePointerDown(PointerDownEvent event) {
    if (_activePointer != null) return;
    _activePointer = event.pointer;
    _pointerOrigin = event.position;
    _lockedAxis = null;
    _captureDragStartPage();
  }

  void _handlePointerMove(PointerMoveEvent event) {
    if (event.pointer != _activePointer ||
        _lockedAxis != null ||
        _pointerOrigin == null) {
      return;
    }
    final delta = event.position - _pointerOrigin!;
    if (delta.distance >= _dragDeadzonePx) {
      _lockedAxis =
          delta.dx.abs() > delta.dy.abs() ? Axis.horizontal : Axis.vertical;
    }
  }

  void _handlePointerEnd(int pointer) {
    if (pointer != _activePointer) return;
    _activePointer = null;
    _pointerOrigin = null;
    _lockedAxis = null;
  }

  void _captureDragStartPage() {
    if (!_scrollController.hasClients) return;
    final pos = _scrollController.position;
    if (!pos.hasViewportDimension || pos.viewportDimension <= 0) return;
    _dragStartPage = (pos.pixels / pos.viewportDimension).round();
  }

  void _snapToExactPageBoundary() {
    if (!_scrollController.hasClients) return;
    final pos = _scrollController.position;
    if (!pos.hasViewportDimension || pos.viewportDimension <= 0) return;
    if (pos.isScrollingNotifier.value) return;
    final viewport = pos.viewportDimension;
    final nearestPage = (pos.pixels / viewport).round();
    final exactTarget = (nearestPage * viewport).clamp(
      pos.minScrollExtent,
      pos.maxScrollExtent,
    );
    if ((pos.pixels - exactTarget).abs() > 0.001) {
      _scrollController.jumpTo(exactTarget);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final themeController = ThemeScope.maybeOf(context);

    return Scaffold(
      backgroundColor: palette.scaffoldBg,
      body: Column(
        children: [
          // Tek satırlı sade üst bar (aydınlık modda açık yüzey, karanlık modda koyu)
          Container(
            width: double.infinity,
            decoration: BoxDecoration(
              color: palette.isDark ? palette.navBarBg : palette.cardSurface,
              border: Border(
                bottom: BorderSide(
                  color: palette.isDark ? palette.navBarBorder : palette.border,
                  width: 1,
                ),
              ),
            ),
            child: SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 12, 10),
                child: Row(
                  children: [
                    Image.asset(
                      palette.isDark
                          ? 'assets/images/adim_adim_canakkale_logo_dark.png'
                          : 'assets/images/adim_adim_canakkale_logo.png',
                      height: 38,
                      fit: BoxFit.contain,
                      filterQuality: FilterQuality.high,
                    ),
                    const Spacer(),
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
                            color: palette.isDark
                                ? Colors.white.withValues(alpha: 0.08)
                                : AppColors.primaryBlue.withValues(alpha: 0.08),
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: palette.isDark
                                  ? Colors.white.withValues(alpha: 0.16)
                                  : palette.border,
                            ),
                          ),
                          alignment: Alignment.center,
                          child: Icon(
                            palette.isDark
                                ? Icons.light_mode_rounded
                                : Icons.dark_mode_rounded,
                            size: 18,
                            color: palette.isDark
                                ? AppColors.skyBlue
                                : AppColors.primaryBlue,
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
                                  : (palette.isDark
                                      ? Colors.white.withValues(alpha: 0.12)
                                      : AppColors.primaryBlue
                                          .withValues(alpha: 0.10)),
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
                                      color: palette.isDark
                                          ? AppColors.softSky
                                          : AppColors.primaryBlue,
                                    ),
                            ),
                          );
                        },
                      ),
                  ],
                ),
              ),
            ),
          ),

            // Masaüstü ana sayfasından alınan editöryal içerik akışı
            // Her bölüm tam pencere yüksekliğinde ve kaydırmada bir sonraki bölüme snap olur.
            Expanded(
              child: LayoutBuilder(
                builder: (context, viewportConstraints) {
                  return Listener(
                    behavior: HitTestBehavior.translucent,
                    onPointerDown: _handlePointerDown,
                    onPointerMove: _handlePointerMove,
                    onPointerUp: (e) => _handlePointerEnd(e.pointer),
                    onPointerCancel: (e) => _handlePointerEnd(e.pointer),
                    child: NotificationListener<ScrollNotification>(
                      onNotification: (notification) {
                        if (notification is ScrollStartNotification &&
                            notification.dragDetails != null) {
                          _captureDragStartPage();
                        } else if (notification is ScrollEndNotification) {
                          WidgetsBinding.instance.addPostFrameCallback((_) {
                            if (mounted) _snapToExactPageBoundary();
                          });
                        }
                        return false;
                      },
                      child: RefreshIndicator(
                        onRefresh: widget.onRefresh,
                        child: SingleChildScrollView(
                          key: const ValueKey('mobile_discover_snap_scroll'),
                          controller: _scrollController,
                          physics: _SensitiveSnapScrollPhysics(
                            dragStartPageGetter: () => _dragStartPage,
                            lockedAxisGetter: () => _lockedAxis,
                            parent: const AlwaysScrollableScrollPhysics(),
                          ),
                          child: HomeBackgroundPathLayer(
                            isWide: false,
                            startY: viewportConstraints.maxHeight + 20.0,
                            child: HomeEditorialContent(
                              isWide: false,
                              heroViewportHeight: viewportConstraints.maxHeight,
                              snapSectionsToViewport: true,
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
                              onCreateRoute: () =>
                                  _openCustomRouteBuilder(context),
                              onOpenSavedRoute: _openSavedCustomRoute,
                              onOpenDirectory: widget.onOpenAllPlaces,
                              onSelectPlace: widget.onSelectPlace,
                              onAboutTap: () => showAboutProjectDialog(context),
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
      ),
    );
  }
}

/// Hafif bir dikey kaydırmada dahi bir sonraki/önceki tam-ekran bölüme
/// pürüzsüzce snap olan ve yatay eksen kilitlendiğinde dikey hareketi
/// tamamen engelleyen özel kaydırma fiziği.
class _SensitiveSnapScrollPhysics extends ScrollPhysics {
  const _SensitiveSnapScrollPhysics({
    required this.dragStartPageGetter,
    required this.lockedAxisGetter,
    this.pageChangeThreshold = 0.08,
    this.snapFlingVelocity = 90.0,
    super.parent,
  });

  final int Function() dragStartPageGetter;
  final Axis? Function() lockedAxisGetter;

  /// Sayfa yüksekliğinin bu oranı kadar kaydırıp bırakmak bir sonraki/önceki
  /// bölüme geçiş için yeterlidir.
  final double pageChangeThreshold;

  /// Bu hızın (px/sn) üzerindeki hafif fırlatmalar doğrudan sonraki/önceki
  /// bölüme geçer.
  final double snapFlingVelocity;

  @override
  _SensitiveSnapScrollPhysics applyTo(ScrollPhysics? ancestor) {
    return _SensitiveSnapScrollPhysics(
      dragStartPageGetter: dragStartPageGetter,
      lockedAxisGetter: lockedAxisGetter,
      pageChangeThreshold: pageChangeThreshold,
      snapFlingVelocity: snapFlingVelocity,
      parent: buildParent(ancestor),
    );
  }

  @override
  double applyPhysicsToUserOffset(ScrollMetrics position, double offset) {
    final lockedAxis = lockedAxisGetter();
    if (lockedAxis != Axis.vertical) {
      return 0.0;
    }
    return super.applyPhysicsToUserOffset(position, offset);
  }

  double _targetPixels(ScrollMetrics position, double velocity) {
    final viewport = position.viewportDimension;
    if (viewport <= 0) return position.pixels;

    final maxPage = (position.maxScrollExtent / viewport).round();
    final currentPage = position.pixels / viewport;
    final startPage = dragStartPageGetter().clamp(0, maxPage);
    final delta = currentPage - startPage;

    int targetPage;
    if (velocity.abs() >= snapFlingVelocity) {
      if (velocity > 0) {
        targetPage = delta > 1.0 ? currentPage.ceil() : startPage + 1;
      } else {
        targetPage = delta < -1.0 ? currentPage.floor() : startPage - 1;
      }
    } else if (delta > pageChangeThreshold) {
      targetPage = delta > 1.0 ? currentPage.round() : startPage + 1;
    } else if (delta < -pageChangeThreshold) {
      targetPage = delta < -1.0 ? currentPage.round() : startPage - 1;
    } else {
      targetPage = startPage;
    }

    final clampedPage = targetPage.clamp(0, maxPage);
    return (clampedPage * viewport).clamp(
      position.minScrollExtent,
      position.maxScrollExtent,
    );
  }

  @override
  Simulation? createBallisticSimulation(
    ScrollMetrics position,
    double velocity,
  ) {
    if ((velocity <= 0.0 && position.pixels <= position.minScrollExtent) ||
        (velocity >= 0.0 && position.pixels >= position.maxScrollExtent)) {
      return super.createBallisticSimulation(position, velocity);
    }

    final tolerance = toleranceFor(position);
    final target = _targetPixels(position, velocity);
    if ((target - position.pixels).abs() < tolerance.distance) {
      return null;
    }

    return ScrollSpringSimulation(
      spring,
      position.pixels,
      target,
      velocity,
      tolerance: tolerance,
    );
  }

  @override
  bool get allowImplicitScrolling => false;
}
