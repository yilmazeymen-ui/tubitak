import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frontend/config/map_config.dart';
import 'package:frontend/main.dart';
import 'package:frontend/models/admin_models.dart';
import 'package:frontend/screens/admin/admin_login_screen.dart';
import 'package:frontend/screens/admin/admin_shell_screen.dart';
import 'package:frontend/screens/mobile/mobile_app_shell.dart';
import 'package:frontend/services/auth_service.dart';
import 'package:frontend/services/location_service.dart';
import 'package:frontend/services/places_api_service.dart';
import 'package:frontend/services/theme_controller.dart';
import 'package:frontend/theme/app_theme.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:latlong2/latlong.dart';
import 'package:shared_preferences/shared_preferences.dart';

const String _themeTestPlacesJson = '''
[
  {
    "id": "truva_ati",
    "stopNumber": 1,
    "name": "Truva Atı",
    "subtitle": "Kordon Boyu • Antik Miras Simgesi",
    "category": "monument",
    "era": "antiquity",
    "yearLabel": "2004",
    "latitude": 40.1534,
    "longitude": 26.4087,
    "symbolType": "trojanHorse",
    "imageFolder": "assets/images/truva_ati/",
    "photos": [],
    "summary": "Dev tahta at heykeli.",
    "history": "2004 yılında çekilen Troy filmi için hazırlandı.",
    "culturalNote": "Kordon yürüyüşünün buluşma noktasıdır.",
    "address": "Cevat Paşa Mah., Merkez / Çanakkale",
    "sources": ["Çanakkale İl Kültür ve Turizm Müdürlüğü"]
  }
]
''';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  PlacesApiService createMockPlacesApi() {
    final mockClient = MockClient((request) async {
      return http.Response.bytes(
        utf8.encode(_themeTestPlacesJson),
        200,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );
    });
    return PlacesApiService(
      baseUrl: 'http://localhost:5240',
      client: mockClient,
    );
  }

  test('resolveMapTileUrl karanlık modda koyu sokak haritasını, uyduda uyduyu döndürür', () {
    expect(
      resolveMapTileUrl(isSatellite: false, isDarkMode: false),
      lightStreetMapTileUrl,
    );
    expect(
      resolveMapTileUrl(isSatellite: false, isDarkMode: true),
      darkStreetMapTileUrl,
    );
    expect(
      resolveMapTileUrl(isSatellite: true, isDarkMode: false),
      satelliteMapTileUrl,
    );
    expect(
      resolveMapTileUrl(isSatellite: true, isDarkMode: true),
      satelliteMapTileUrl,
    );
    expect(
      resolveMapTileBuilder(isSatellite: false, isDarkMode: false),
      isNull,
    );
    expect(
      resolveMapTileBuilder(isSatellite: false, isDarkMode: true),
      darkModeTileBuilder,
    );
    expect(
      resolveMapTileBuilder(isSatellite: true, isDarkMode: false),
      isNull,
    );
    expect(
      resolveMapTileBuilder(isSatellite: true, isDarkMode: true),
      isNull,
    );
  });

  test('ThemeController ilk açılışta cihaz/tarayıcı temasını kullanır', () async {
    final darkSystemController = ThemeController(
      platformBrightnessProvider: () => Brightness.dark,
    );
    expect(darkSystemController.themeMode, ThemeMode.system);
    expect(darkSystemController.isDark, isTrue);

    await darkSystemController.loadSavedTheme();
    expect(darkSystemController.themeMode, ThemeMode.system);
    expect(darkSystemController.isDark, isTrue);

    await darkSystemController.toggleTheme();
    expect(darkSystemController.themeMode, ThemeMode.light);
    expect(darkSystemController.isDark, isFalse);

    final lightSystemController = ThemeController(
      platformBrightnessProvider: () => Brightness.light,
    );
    expect(lightSystemController.themeMode, ThemeMode.system);
    expect(lightSystemController.isDark, isFalse);
  });

  test('ThemeController tercih değişikliği SharedPreferences üzerine kaydedilir ve geri yüklenir', () async {
    final controller = ThemeController(
      platformBrightnessProvider: () => Brightness.light,
    );
    expect(controller.themeMode, ThemeMode.system);
    expect(controller.isDark, isFalse);

    await controller.toggleTheme();
    expect(controller.isDark, isTrue);
    expect(controller.themeMode, ThemeMode.dark);

    final restored = ThemeController(
      platformBrightnessProvider: () => Brightness.light,
    );
    await restored.loadSavedTheme();
    expect(restored.isDark, isTrue);
    expect(restored.themeMode, ThemeMode.dark);

    await restored.setThemeMode(ThemeMode.light);
    final restoredLight = ThemeController(
      platformBrightnessProvider: () => Brightness.dark,
    );
    await restoredLight.loadSavedTheme();
    expect(restoredLight.isDark, isFalse);
    expect(restoredLight.themeMode, ThemeMode.light);
  });

  testWidgets(
    'İlk açılışta cihaz/tarayıcı karanlık temadaysa uygulama otomatik karanlık modda başlar',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);

      final apiService = createMockPlacesApi();

      await tester.pumpWidget(
        AdimAdimCanakkaleApp(
          enableNetworkTiles: false,
          placesApiService: apiService,
        ),
      );
      await tester.pumpAndSettle();

      BuildContext menuContext() => tester.element(find.text('Haritayı aç'));
      expect(Theme.of(menuContext()).brightness, Brightness.dark);
      expect(menuContext().isDarkMode, isTrue);

      // Manuel geçiş yapıldığında gündüz moduna döner
      await tester.tap(find.byKey(const ValueKey('desktop_theme_toggle')));
      await tester.pumpAndSettle();
      expect(Theme.of(menuContext()).brightness, Brightness.light);
      expect(menuContext().isDarkMode, isFalse);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Mobil UI (390x844) Keşfet, Harita ve Profil sekmelerinden karanlık/gündüz moduna geçebilir',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final apiService = createMockPlacesApi();
      final locationService = LocationService(
        positionProvider: () async => const LatLng(40.1530, 26.4080),
      );

      await tester.pumpWidget(
        AdimAdimCanakkaleApp(
          enableNetworkTiles: false,
          placesApiService: apiService,
          locationService: locationService,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(MobileAppShell), findsOneWidget);

      BuildContext shellContext() => tester.element(find.byType(MobileAppShell));
      expect(Theme.of(shellContext()).brightness, Brightness.light);
      expect(shellContext().isDarkMode, isFalse);

      // 1. Keşfet üst barındaki tema butonuyla karanlık moda geç
      await tester.tap(find.byKey(const ValueKey('mobile_theme_toggle')));
      await tester.pumpAndSettle();
      expect(Theme.of(shellContext()).brightness, Brightness.dark);
      expect(shellContext().isDarkMode, isTrue);

      // 2. Harita sekmesine geç ve haritadaki tema butonuyla gündüz moduna dön
      final bottomNav = find.byKey(const ValueKey('mobile_bottom_nav'));
      await tester.tap(
        find.descendant(of: bottomNav, matching: find.text('Harita')),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('mobile_map_theme_toggle')),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const ValueKey('mobile_map_theme_toggle')));
      await tester.pumpAndSettle();
      expect(Theme.of(shellContext()).brightness, Brightness.light);

      // 3. Haritadan Ana Menü'ye dönüp Profil sekmesindeki Görünüm Modu kartından tekrar karanlık moda geç
      await tester.tap(find.byKey(const ValueKey('mobile_map_home_button')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Profil'));
      await tester.pumpAndSettle();
      expect(find.text('Görünüm Modu'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('mobile_profile_theme_dark')));
      await tester.pumpAndSettle();
      expect(Theme.of(shellContext()).brightness, Brightness.dark);

      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Masaüstü UI (1280x800) üst çubuk ve harita ekranından karanlık/gündüz moduna geçebilir',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final apiService = createMockPlacesApi();

      await tester.pumpWidget(
        AdimAdimCanakkaleApp(
          enableNetworkTiles: false,
          placesApiService: apiService,
        ),
      );
      await tester.pumpAndSettle();

      BuildContext menuContext() => tester.element(find.text('Haritayı aç'));
      expect(Theme.of(menuContext()).brightness, Brightness.light);

      // Ana menü üst çubuğundan karanlık moda geç
      await tester.tap(find.byKey(const ValueKey('desktop_theme_toggle')));
      await tester.pumpAndSettle();
      expect(Theme.of(menuContext()).brightness, Brightness.dark);

      // Haritaya geç ve harita sağ üstteki butondan gündüz moduna dön
      await tester.tap(find.text('Haritayı aç'));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('desktop_map_theme_toggle')),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const ValueKey('desktop_map_theme_toggle')));
      await tester.pumpAndSettle();

      final mapContext = tester.element(
        find.byKey(const ValueKey('desktop_map_theme_toggle')),
      );
      expect(Theme.of(mapContext).brightness, Brightness.light);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Yönetim paneli giriş ve ana ekranı karanlık moda geçer ve kontrastlı renkler kullanır',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final themeController = ThemeController(
        initialMode: ThemeMode.light,
        platformBrightnessProvider: () => Brightness.light,
      );
      addTearDown(themeController.dispose);

      final mockAuthService = AuthService(
        baseUrl: 'http://localhost:5240',
        client: MockClient((_) async => http.Response('{}', 200)),
      );
      addTearDown(mockAuthService.dispose);

      // 1. AdminLoginScreen tema geçişi
      await tester.pumpWidget(
        ThemeScope(
          controller: themeController,
          child: ListenableBuilder(
            listenable: themeController,
            builder: (context, _) => MaterialApp(
              theme: AppTheme.lightTheme,
              darkTheme: AppTheme.darkTheme,
              themeMode: themeController.themeMode,
              home: AdminLoginScreen(
                authService: mockAuthService,
                onLoginSuccess: (_) {},
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('admin_login_theme_toggle')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('admin_login_theme_toggle')));
      await tester.pumpAndSettle();

      final loginTitle = tester.widget<Text>(find.text('Yönetim Paneli'));
      expect(loginTitle.style?.color, AppPalette.dark.heading);
      expect(themeController.isDark, isTrue);

      // 2. AdminShellScreen karanlık mod yüzeyi ve başlık kontrastı
      final session = AuthSession(
        token: 'fake-token',
        expiresAtUtc: DateTime.utc(2099),
        user: AuthUser(
          id: 'admin-1',
          email: 'admin@test.local',
          displayName: 'Test Admin',
          role: 'Admin',
        ),
      );

      await tester.pumpWidget(
        ThemeScope(
          controller: themeController,
          child: ListenableBuilder(
            listenable: themeController,
            builder: (context, _) => MaterialApp(
              theme: AppTheme.lightTheme,
              darkTheme: AppTheme.darkTheme,
              themeMode: themeController.themeMode,
              home: AdminShellScreen(
                session: session,
                onLogout: () {},
                onBackToMenu: () {},
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final shellScaffold = tester.widget<Scaffold>(find.byType(Scaffold).first);
      expect(shellScaffold.backgroundColor, AppPalette.dark.pageBg);

      final shellTitle = tester.widget<Text>(find.text('Yönetim Paneli'));
      expect(shellTitle.style?.color, AppPalette.dark.heading);

      // Chip üzerindeki metin karanlık modda siyah değil açık (heading) renkte olmalı
      final adminChipLabel = find.text('Test Admin (admin@test.local)');
      expect(adminChipLabel, findsOneWidget);
      final chipTextStyle = DefaultTextStyle.of(
        tester.element(adminChipLabel),
      ).style;
      expect(chipTextStyle.color, AppPalette.dark.heading);

      // Admin üst çubuğundan gündüz moduna dön
      expect(find.byKey(const ValueKey('admin_theme_toggle')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('admin_theme_toggle')));
      await tester.pumpAndSettle();

      final lightScaffold = tester.widget<Scaffold>(find.byType(Scaffold).first);
      expect(lightScaffold.backgroundColor, AppPalette.light.pageBg);
      expect(themeController.isDark, isFalse);
      expect(tester.takeException(), isNull);
    },
  );
}
