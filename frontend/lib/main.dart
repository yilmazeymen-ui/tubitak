import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:fvp/fvp.dart' as fvp;

import 'services/app_router.dart';
import 'services/auth_controller.dart';
import 'services/auth_service.dart';
import 'services/location_service.dart';
import 'services/places_api_service.dart';
import 'services/theme_controller.dart';
import 'theme/app_theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  if (!kIsWeb) {
    fvp.registerWith(
      options: const {
        'platforms': ['linux', 'windows'],
      },
    );
  }
  runApp(const AdimAdimCanakkaleApp());
}

class AdimAdimCanakkaleApp extends StatefulWidget {
  const AdimAdimCanakkaleApp({
    super.key,
    this.enableNetworkTiles = true,
    this.placesApiService,
    this.authService,
    this.locationService,
    this.themeController,
    this.navigationController,
  });

  final bool enableNetworkTiles;
  final PlacesApiService? placesApiService;
  final AuthService? authService;
  final LocationService? locationService;
  final ThemeController? themeController;
  final AppNavigationController? navigationController;

  @override
  State<AdimAdimCanakkaleApp> createState() => _AdimAdimCanakkaleAppState();
}

class _AdimAdimCanakkaleAppState extends State<AdimAdimCanakkaleApp> {
  late final AuthController _authController;
  late final ThemeController _themeController;
  late final bool _ownsThemeController;
  late final AppNavigationController _navigationController;
  late final bool _ownsNavigationController;
  late final AppRouterDelegate _routerDelegate;
  late final PlatformRouteInformationProvider _routeInformationProvider;
  final AppRouteInformationParser _routeInformationParser =
      const AppRouteInformationParser();

  bool get _isAdminHost =>
      Uri.base.host.toLowerCase().startsWith('admin.');

  @override
  void initState() {
    super.initState();
    _authController = AuthController(authService: widget.authService);
    _authController.restoreSession();

    _ownsThemeController = widget.themeController == null;
    _themeController = widget.themeController ?? ThemeController();
    if (_ownsThemeController) {
      _themeController.loadSavedTheme();
    }

    final initialUri = _isAdminHost
        ? Uri(path: AppRoutePath.admin)
        : Uri.parse(
            WidgetsBinding.instance.platformDispatcher.defaultRouteName,
          );
    _ownsNavigationController = widget.navigationController == null;
    _navigationController = widget.navigationController ??
        AppNavigationController(
          isAdminHost: _isAdminHost,
          initialRoute: AppRoutePath.fromUri(initialUri),
        );

    _routeInformationProvider = PlatformRouteInformationProvider(
      initialRouteInformation: RouteInformation(
        uri: _navigationController.current.toUri(),
      ),
    );
    _routerDelegate = AppRouterDelegate(
      controller: _navigationController,
      authController: _authController,
      enableNetworkTiles: widget.enableNetworkTiles,
      placesApiService: widget.placesApiService,
      locationService: widget.locationService,
    );
  }

  @override
  void dispose() {
    _routerDelegate.dispose();
    _routeInformationProvider.dispose();
    if (_ownsNavigationController) {
      _navigationController.dispose();
    }
    _authController.dispose();
    if (_ownsThemeController) {
      _themeController.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ThemeScope(
      controller: _themeController,
      child: ListenableBuilder(
        listenable: _themeController,
        builder: (context, _) {
          return MaterialApp.router(
            title: _isAdminHost
                ? 'Yönetim Paneli — Adım Adım Çanakkale'
                : 'Adım Adım Çanakkale',
            debugShowCheckedModeBanner: false,
            scrollBehavior: const _AppScrollBehavior(),
            theme: AppTheme.lightTheme,
            darkTheme: AppTheme.darkTheme,
            themeMode: _themeController.themeMode,
            routerDelegate: _routerDelegate,
            routeInformationParser: _routeInformationParser,
            routeInformationProvider: _routeInformationProvider,
          );
        },
      ),
    );
  }
}

class _AppScrollBehavior extends MaterialScrollBehavior {
  const _AppScrollBehavior();

  @override
  Set<PointerDeviceKind> get dragDevices => const {
        PointerDeviceKind.touch,
        PointerDeviceKind.stylus,
        PointerDeviceKind.invertedStylus,
        PointerDeviceKind.trackpad,
      };
}
