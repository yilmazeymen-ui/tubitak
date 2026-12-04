import 'package:flutter/material.dart';

import 'screens/admin/admin_gate_screen.dart';
import 'screens/main_menu_screen.dart';
import 'screens/mobile/mobile_app_shell.dart';
import 'services/auth_controller.dart';
import 'services/auth_service.dart';
import 'services/location_service.dart';
import 'services/places_api_service.dart';
import 'theme/app_theme.dart';
import 'utils/responsive_layout.dart';

void main() {
  runApp(const AdimAdimCanakkaleApp());
}

class AdimAdimCanakkaleApp extends StatefulWidget {
  const AdimAdimCanakkaleApp({
    super.key,
    this.enableNetworkTiles = true,
    this.placesApiService,
    this.authService,
    this.locationService,
  });

  final bool enableNetworkTiles;
  final PlacesApiService? placesApiService;
  final AuthService? authService;
  final LocationService? locationService;

  @override
  State<AdimAdimCanakkaleApp> createState() => _AdimAdimCanakkaleAppState();
}

class _AdimAdimCanakkaleAppState extends State<AdimAdimCanakkaleApp> {
  late final AuthController _authController;

  bool get _isAdminHost =>
      Uri.base.host.toLowerCase().startsWith('admin.');

  @override
  void initState() {
    super.initState();
    _authController = AuthController(authService: widget.authService);
    _authController.restoreSession();
  }

  @override
  void dispose() {
    _authController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: _isAdminHost
          ? 'Yönetim Paneli — Adım Adım Çanakkale'
          : 'Adım Adım Çanakkale',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      initialRoute: _isAdminHost ? '/admin' : '/',
      routes: {
        '/': (routeContext) => isMobileViewport(routeContext)
            ? MobileAppShell(
                enableNetworkTiles: widget.enableNetworkTiles,
                apiService: widget.placesApiService,
                authController: _authController,
                locationService: widget.locationService,
              )
            : MainMenuScreen(
                enableNetworkTiles: widget.enableNetworkTiles,
                apiService: widget.placesApiService,
                authController: _authController,
                locationService: widget.locationService,
              ),
        '/admin': (_) => AdminGateScreen(
              authService: _authController.authService,
              authController: _authController,
            ),
      },
    );
  }
}
