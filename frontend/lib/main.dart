import 'package:flutter/material.dart';

import 'screens/map_home_screen.dart';
import 'theme/app_theme.dart';

void main() {
  runApp(const AdimAdimCanakkaleApp());
}

class AdimAdimCanakkaleApp extends StatelessWidget {
  const AdimAdimCanakkaleApp({
    super.key,
    this.enableNetworkTiles = true,
  });

  final bool enableNetworkTiles;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Adım Adım Çanakkale',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      home: MapHomeScreen(enableNetworkTiles: enableNetworkTiles),
    );
  }
}
