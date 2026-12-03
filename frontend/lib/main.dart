import 'package:flutter/material.dart';

import 'screens/admin/admin_gate_screen.dart';
import 'screens/main_menu_screen.dart';
import 'services/location_service.dart';
import 'services/places_api_service.dart';
import 'theme/app_theme.dart';

void main() {
  runApp(const AdimAdimCanakkaleApp());
}

class AdimAdimCanakkaleApp extends StatelessWidget {
  const AdimAdimCanakkaleApp({
    super.key,
    this.enableNetworkTiles = true,
    this.placesApiService,
    this.locationService,
  });

  final bool enableNetworkTiles;
  final PlacesApiService? placesApiService;
  final LocationService? locationService;

  bool get _isAdminHost =>
      Uri.base.host.toLowerCase().startsWith('admin.');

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
        '/': (_) => MainMenuScreen(
              enableNetworkTiles: enableNetworkTiles,
              apiService: placesApiService,
              locationService: locationService,
            ),
        '/admin': (_) => const AdminGateScreen(),
      },
    );
  }
}
