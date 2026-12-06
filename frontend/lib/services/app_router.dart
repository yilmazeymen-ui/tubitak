import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:latlong2/latlong.dart';

import '../screens/admin/admin_gate_screen.dart';
import '../screens/main_menu_screen.dart';
import '../screens/map_home_screen.dart';
import '../screens/mobile/mobile_app_shell.dart';
import '../utils/responsive_layout.dart';
import 'auth_controller.dart';
import 'location_service.dart';
import 'places_api_service.dart';

/// Uygulamanın tarayıcı geçmişiyle (URL / hash) senkronize rota tanımı.
@immutable
class AppRoutePath {
  const AppRoutePath({
    this.path = '/',
    this.placeId,
    this.nearbyMode = false,
    this.modalDepth = 0,
  });

  static const String home = '/';
  static const String map = '/harita';
  static const String places = '/duraklar';
  static const String profile = '/profil';
  static const String admin = '/admin';

  final String path;
  final String? placeId;
  final bool nearbyMode;
  final int modalDepth;

  bool get isAdmin => path == admin;
  bool get isMap => path == map;

  int get mobileTabIndex => switch (path) {
        map => 1,
        places => 2,
        profile => 3,
        _ => 0,
      };

  static String pathForMobileTab(int index) => switch (index) {
        1 => map,
        2 => places,
        3 => profile,
        _ => home,
      };

  AppRoutePath copyWith({
    String? path,
    String? placeId,
    bool clearPlaceId = false,
    bool? nearbyMode,
    int? modalDepth,
  }) {
    return AppRoutePath(
      path: path ?? this.path,
      placeId: clearPlaceId ? null : (placeId ?? this.placeId),
      nearbyMode: nearbyMode ?? this.nearbyMode,
      modalDepth: modalDepth ?? this.modalDepth,
    );
  }

  Uri toUri() {
    final query = <String, String>{};
    if (path == map && placeId != null && placeId!.isNotEmpty) {
      query['yer'] = placeId!;
    }
    if (path == places && nearbyMode) {
      query['mod'] = 'yakin';
    }
    if (modalDepth > 0) {
      query['pencere'] = '$modalDepth';
    }
    return Uri(
      path: path,
      queryParameters: query.isEmpty ? null : query,
    );
  }

  factory AppRoutePath.fromUri(Uri uri) {
    final rawPath = uri.path.isEmpty ? '/' : uri.path.toLowerCase();
    final normalizedPath = switch (rawPath) {
      '/harita' || '/map' => map,
      '/duraklar' || '/places' => places,
      '/profil' || '/profile' => profile,
      '/admin' => admin,
      _ => home,
    };

    final yer = uri.queryParameters['yer']?.trim();
    final mod = uri.queryParameters['mod']?.trim().toLowerCase();
    final modalRaw = uri.queryParameters['pencere'];
    final parsedModal = int.tryParse(modalRaw ?? '') ?? 0;

    return AppRoutePath(
      path: normalizedPath,
      placeId: normalizedPath == map && yer != null && yer.isNotEmpty
          ? yer
          : null,
      nearbyMode: normalizedPath == places && mod == 'yakin',
      modalDepth: parsedModal < 0 ? 0 : parsedModal,
    );
  }

  @override
  bool operator ==(Object other) {
    return other is AppRoutePath &&
        other.path == path &&
        other.placeId == placeId &&
        other.nearbyMode == nearbyMode &&
        other.modalDepth == modalDepth;
  }

  @override
  int get hashCode => Object.hash(path, placeId, nearbyMode, modalDepth);

  @override
  String toString() => toUri().toString();
}

/// Masaüstü harita ekranı açılırken tek seferlik geçirilen seçenekler.
class DesktopMapLaunchOptions {
  const DesktopMapLaunchOptions({
    this.initialShowRoute = true,
    this.autoSelectFirstStop = false,
    this.initialPlaceId,
    this.userLocation,
    this.customRoutePlaceIds,
  });

  final bool initialShowRoute;
  final bool autoSelectFirstStop;
  final String? initialPlaceId;
  final LatLng? userLocation;
  final List<String>? customRoutePlaceIds;
}

/// Tüm uygulama için çoklu tarayıcı geçmişi (multi-entry history) destekli
/// navigasyon denetleyicisi.
///
/// Tarayıcıdaki Geri (←) tuşu veya telefon geri hareketi basıldığında kullanıcıyı
/// siteden atmak yerine önce açık pencereleri/detay panellerini kapatır, ardından
/// bir önceki sekme veya ana menüye döner.
class AppNavigationController extends ChangeNotifier {
  AppNavigationController({
    required this.isAdminHost,
    AppRoutePath? initialRoute,
  }) : _current = initialRoute ??
            (isAdminHost
                ? const AppRoutePath(path: AppRoutePath.admin)
                : const AppRoutePath());

  final bool isAdminHost;
  final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

  AppRoutePath _current;
  DesktopMapLaunchOptions _desktopMapOptions = const DesktopMapLaunchOptions();
  int _desktopMapSessionId = 0;

  /// `true` olduğunda `Router.neglect` kullanarak tarayıcı geçmişine yeni kayıt
  /// eklemeden yalnızca mevcut URL'yi günceller (ör. Önceki/Sonraki durak).
  bool _replaceNextHistoryEntry = false;

  /// Yönetici paneline geçmeden önceki konum (geri dönüldüğünde kullanılır).
  AppRoutePath _routeBeforeAdmin = const AppRoutePath();

  /// Fiziksel geri tuşu (Android/iOS) için uygulama içi geçmiş yığını.
  final List<AppRoutePath> _internalBackStack = [];

  /// Kök Navigator üzerinde açık olan dialog / bottom sheet kayıtları.
  final List<Route<dynamic>> _openModals = [];
  bool _isPoppingModalFromHistory = false;

  AppRoutePath get current => _current;
  DesktopMapLaunchOptions get desktopMapOptions => _desktopMapOptions;
  int get desktopMapSessionId => _desktopMapSessionId;
  bool get replaceNextHistoryEntry => _replaceNextHistoryEntry;

  void consumeReplaceFlag() {
    _replaceNextHistoryEntry = false;
  }

  bool _disposed = false;

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  void _safeNotifyListeners() {
    if (_disposed) return;
    if (SchedulerBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!_disposed) {
          notifyListeners();
        }
      });
      return;
    }
    notifyListeners();
  }

  void _updateRoute(
    AppRoutePath next, {
    bool replace = false,
    bool recordInternalBack = true,
  }) {
    if (_current == next) return;
    if (recordInternalBack && !replace && _current.path != next.path ||
        (recordInternalBack &&
            !replace &&
            (_current.placeId != next.placeId ||
                _current.nearbyMode != next.nearbyMode))) {
      _internalBackStack.add(_current.copyWith(modalDepth: 0));
      if (_internalBackStack.length > 30) {
        _internalBackStack.removeAt(0);
      }
    }
    _replaceNextHistoryEntry = replace;
    _current = next;
    _safeNotifyListeners();
  }

  /// Mobil sekme değişimini tarayıcı geçmişine yazar.
  void setMobileTab(
    int index, {
    bool? nearbyMode,
    String? placeId,
    bool clearPlaceId = false,
    bool replace = false,
  }) {
    final targetPath = AppRoutePath.pathForMobileTab(index);
    final next = AppRoutePath(
      path: targetPath,
      placeId: targetPath == AppRoutePath.map
          ? (clearPlaceId ? null : (placeId ?? _current.placeId))
          : null,
      nearbyMode: targetPath == AppRoutePath.places
          ? (nearbyMode ?? _current.nearbyMode)
          : false,
      modalDepth: _openModals.length,
    );
    _updateRoute(next, replace: replace);
  }

  /// Harita üzerindeki seçili durağı (detay paneli/sheet) geçmişle senkronize eder.
  void setSelectedMapPlace(String? placeId, {bool replace = false}) {
    if (_current.path != AppRoutePath.map) return;
    final normalized =
        (placeId != null && placeId.trim().isNotEmpty) ? placeId.trim() : null;
    if (_current.placeId == normalized) return;
    _updateRoute(
      _current.copyWith(
        placeId: normalized,
        clearPlaceId: normalized == null,
      ),
      replace: replace,
    );
  }

  /// Masaüstü ana menüsünden harita ekranını açar.
  void openDesktopMap({
    bool initialShowRoute = true,
    bool autoSelectFirstStop = false,
    String? initialPlaceId,
    LatLng? userLocation,
    List<String>? customRoutePlaceIds,
  }) {
    _desktopMapSessionId++;
    _desktopMapOptions = DesktopMapLaunchOptions(
      initialShowRoute: initialShowRoute,
      autoSelectFirstStop: autoSelectFirstStop,
      initialPlaceId: initialPlaceId,
      userLocation: userLocation,
      customRoutePlaceIds: customRoutePlaceIds,
    );
    _updateRoute(
      AppRoutePath(
        path: AppRoutePath.map,
        placeId: initialPlaceId,
        modalDepth: _openModals.length,
      ),
    );
  }

  /// Masaüstü harita ekranından ana menüye döner.
  void closeDesktopMap() {
    _updateRoute(
      AppRoutePath(
        path: AppRoutePath.home,
        modalDepth: _openModals.length,
      ),
    );
  }

  /// Yönetim panelini açar.
  void openAdmin() {
    if (!_current.isAdmin) {
      _routeBeforeAdmin = _current.copyWith(modalDepth: 0);
    }
    _updateRoute(
      AppRoutePath(
        path: AppRoutePath.admin,
        modalDepth: _openModals.length,
      ),
    );
  }

  /// Yönetim panelinden bir önceki ekrana döner.
  void closeAdmin() {
    if (isAdminHost) {
      _updateRoute(const AppRoutePath(path: AppRoutePath.home));
      return;
    }
    _updateRoute(
      _routeBeforeAdmin.copyWith(modalDepth: _openModals.length),
    );
  }

  /// Kök Navigator üzerinde bir dialog veya modal bottom sheet açıldığında çağrılır.
  void handleModalPushed(Route<dynamic> route) {
    _openModals.add(route);
    _updateRoute(
      _current.copyWith(modalDepth: _openModals.length),
      replace: false,
      recordInternalBack: false,
    );
  }

  /// Kök Navigator üzerinde bir dialog veya modal bottom sheet kapandığında çağrılır.
  void handleModalPopped(Route<dynamic> route) {
    _openModals.remove(route);
    if (_isPoppingModalFromHistory) {
      return;
    }
    if (_current.modalDepth != _openModals.length) {
      _updateRoute(
        _current.copyWith(modalDepth: _openModals.length),
        replace: true,
        recordInternalBack: false,
      );
    }
  }

  /// Tarayıcı Geri/İleri (`popstate`) veya doğrudan URL değişikliğinde çağrılır.
  void applyPlatformRoute(AppRoutePath incoming) {
    final targetModalDepth = incoming.modalDepth.clamp(0, _openModals.length);
    if (_openModals.length > targetModalDepth) {
      final nav = navigatorKey.currentState;
      if (nav != null) {
        _isPoppingModalFromHistory = true;
        try {
          while (_openModals.length > targetModalDepth && nav.canPop()) {
            nav.pop();
          }
        } finally {
          _isPoppingModalFromHistory = false;
        }
      }
    }

    final resolved = incoming.copyWith(modalDepth: _openModals.length);
    if (_current == resolved) return;
    _replaceNextHistoryEntry = false;
    _current = resolved;
    _safeNotifyListeners();
  }

  /// Android/iOS fiziksel geri tuşu için kademeli geri dönüş.
  Future<bool> handleSystemBack() async {
    final nav = navigatorKey.currentState;
    if (nav != null && _openModals.isNotEmpty && nav.canPop()) {
      nav.pop();
      return true;
    }

    if (_current.isAdmin && !isAdminHost) {
      closeAdmin();
      return true;
    }

    if (_current.isMap && _current.placeId != null) {
      setSelectedMapPlace(null, replace: true);
      return true;
    }

    if (_internalBackStack.isNotEmpty) {
      final prev = _internalBackStack.removeLast();
      _updateRoute(
        prev.copyWith(modalDepth: _openModals.length),
        replace: false,
        recordInternalBack: false,
      );
      return true;
    }

    if (_current.path != AppRoutePath.home && !isAdminHost) {
      _updateRoute(
        AppRoutePath(
          path: AppRoutePath.home,
          modalDepth: _openModals.length,
        ),
        recordInternalBack: false,
      );
      return true;
    }

    if (nav != null && nav.canPop()) {
      return nav.maybePop();
    }

    return false;
  }
}

/// Uygulama genelinde [AppNavigationController] erişimi sağlayan kapsam.
class AppNavigationScope extends InheritedNotifier<AppNavigationController> {
  const AppNavigationScope({
    super.key,
    required AppNavigationController controller,
    required super.child,
  }) : super(notifier: controller);

  static AppNavigationController? maybeOf(BuildContext context) {
    return context
        .dependOnInheritedWidgetOfExactType<AppNavigationScope>()
        ?.notifier;
  }

  /// Dinleyici eklemeden (sadece aksiyon çağırmak için) controller'ı döner.
  static AppNavigationController? readOf(BuildContext context) {
    return context
        .getInheritedWidgetOfExactType<AppNavigationScope>()
        ?.notifier;
  }
}

class _ModalHistoryObserver extends NavigatorObserver {
  _ModalHistoryObserver(this.controller);

  final AppNavigationController controller;

  bool _isTrackedModal(Route<dynamic> route) {
    return route is DialogRoute || route is ModalBottomSheetRoute;
  }

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (_isTrackedModal(route)) {
      controller.handleModalPushed(route);
    }
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (_isTrackedModal(route)) {
      controller.handleModalPopped(route);
    }
  }

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (_isTrackedModal(route)) {
      controller.handleModalPopped(route);
    }
  }
}

class AppRouteInformationParser extends RouteInformationParser<AppRoutePath> {
  const AppRouteInformationParser();

  @override
  Future<AppRoutePath> parseRouteInformation(
    RouteInformation routeInformation,
  ) {
    return SynchronousFuture<AppRoutePath>(
      AppRoutePath.fromUri(routeInformation.uri),
    );
  }

  @override
  RouteInformation restoreRouteInformation(AppRoutePath configuration) {
    return RouteInformation(uri: configuration.toUri());
  }
}

class AppRouterDelegate extends RouterDelegate<AppRoutePath>
    with ChangeNotifier {
  AppRouterDelegate({
    required this.controller,
    required this.authController,
    required this.enableNetworkTiles,
    this.placesApiService,
    this.locationService,
  }) : _modalObserver = _ModalHistoryObserver(controller) {
    controller.addListener(_onControllerChanged);
  }

  final AppNavigationController controller;
  final AuthController authController;
  final bool enableNetworkTiles;
  final PlacesApiService? placesApiService;
  final LocationService? locationService;
  final _ModalHistoryObserver _modalObserver;

  BuildContext? _routerContext;

  void _onControllerChanged() {
    final ctx = _routerContext;
    if (controller.replaceNextHistoryEntry && ctx != null && ctx.mounted) {
      controller.consumeReplaceFlag();
      Router.neglect(ctx, notifyListeners);
      return;
    }
    controller.consumeReplaceFlag();
    notifyListeners();
  }

  @override
  void dispose() {
    controller.removeListener(_onControllerChanged);
    super.dispose();
  }

  @override
  AppRoutePath get currentConfiguration => controller.current;

  @override
  Future<void> setNewRoutePath(AppRoutePath configuration) {
    controller.applyPlatformRoute(configuration);
    return SynchronousFuture<void>(null);
  }

  @override
  Future<bool> popRoute() => controller.handleSystemBack();

  @override
  Widget build(BuildContext context) {
    _routerContext = context;
    final route = controller.current;
    final isMobile = isMobileViewport(context);

    final pages = <Page<dynamic>>[];

    if (controller.isAdminHost && route.isAdmin) {
      pages.add(
        MaterialPage<void>(
          key: const ValueKey('page_admin_root'),
          child: AdminGateScreen(
            authService: authController.authService,
            authController: authController,
          ),
        ),
      );
    } else if (isMobile) {
      pages.add(
        MaterialPage<void>(
          key: const ValueKey('page_mobile_shell'),
          child: MobileAppShell(
            enableNetworkTiles: enableNetworkTiles,
            apiService: placesApiService,
            authController: authController,
            locationService: locationService,
            navigationController: controller,
          ),
        ),
      );
      if (route.isAdmin) {
        pages.add(
          MaterialPage<void>(
            key: const ValueKey('page_admin'),
            child: AdminGateScreen(
              authService: authController.authService,
              authController: authController,
            ),
          ),
        );
      }
    } else {
      pages.add(
        MaterialPage<void>(
          key: const ValueKey('page_main_menu'),
          child: MainMenuScreen(
            enableNetworkTiles: enableNetworkTiles,
            apiService: placesApiService,
            authController: authController,
            locationService: locationService,
            navigationController: controller,
          ),
        ),
      );

      if (route.isMap) {
        final opts = controller.desktopMapOptions;
        pages.add(
          MaterialPage<void>(
            key: ValueKey('page_desktop_map_${controller.desktopMapSessionId}'),
            child: MapHomeScreen(
              enableNetworkTiles: enableNetworkTiles,
              apiService: placesApiService,
              authController: authController,
              navigationController: controller,
              initialShowRoute: opts.initialShowRoute,
              autoSelectFirstStop: opts.autoSelectFirstStop,
              initialPlaceId: opts.initialPlaceId ?? route.placeId,
              userLocation: opts.userLocation,
              initialCustomRoutePlaceIds: opts.customRoutePlaceIds,
              onBackToMenu: controller.closeDesktopMap,
            ),
          ),
        );
      } else if (route.isAdmin) {
        pages.add(
          MaterialPage<void>(
            key: const ValueKey('page_admin'),
            child: AdminGateScreen(
              authService: authController.authService,
              authController: authController,
            ),
          ),
        );
      }
    }

    return AppNavigationScope(
      controller: controller,
      child: Navigator(
        key: controller.navigatorKey,
        observers: [_modalObserver],
        pages: pages,
        onDidRemovePage: (page) {
          if (page.key == const ValueKey('page_admin')) {
            controller.closeAdmin();
          } else if (page.key is ValueKey<String> &&
              (page.key! as ValueKey<String>)
                  .value
                  .startsWith('page_desktop_map_')) {
            controller.closeDesktopMap();
          }
        },
        onGenerateRoute: (settings) {
          if (settings.name == AppRoutePath.admin) {
            return MaterialPageRoute<void>(
              settings: settings,
              builder: (_) => AdminGateScreen(
                authService: authController.authService,
                authController: authController,
              ),
            );
          }
          return null;
        },
      ),
    );
  }
}
