import 'package:flutter/material.dart';

import '../../models/historical_place.dart';
import '../../services/auth_controller.dart';
import '../../services/theme_controller.dart';
import '../../theme/app_theme.dart';

/// Telefon ekranları için Keşfet (Ana Sayfa) sekmesi.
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
  final ValueChanged<PlaceCategory> onOpenCategoryOnMap;
  final ValueChanged<HistoricalPlace> onSelectPlace;
  final VoidCallback onOpenAllPlaces;
  final VoidCallback onOpenProfile;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final themeController = ThemeScope.maybeOf(context);

    return Scaffold(
      backgroundColor: palette.pageBg,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            // Tek satırlı sade üst bar
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: Row(
                children: [
                  SizedBox(
                    width: 38,
                    height: 38,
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
          ],
        ),
      ),
    );
  }
}
