import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frontend/main.dart';
import 'package:frontend/screens/main_menu_screen.dart';
import 'package:frontend/screens/map_home_screen.dart';
import 'package:frontend/services/app_router.dart';
import 'package:frontend/services/location_service.dart';
import 'package:frontend/services/places_api_service.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:latlong2/latlong.dart';
import 'package:shared_preferences/shared_preferences.dart';

const String _routerTestPlacesJson = '''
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
        utf8.encode(_routerTestPlacesJson),
        200,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );
    });
    return PlacesApiService(
      baseUrl: 'http://localhost:5240',
      client: mockClient,
    );
  }

  test('AppRoutePath URI serileştirme ve ayrıştırma tutarlıdır', () {
    const mapPlace = AppRoutePath(
      path: AppRoutePath.map,
      placeId: 'truva_ati',
    );
    expect(mapPlace.toUri().toString(), '/harita?yer=truva_ati');
    expect(AppRoutePath.fromUri(mapPlace.toUri()), mapPlace);

    const nearby = AppRoutePath(
      path: AppRoutePath.places,
      nearbyMode: true,
    );
    expect(nearby.toUri().toString(), '/duraklar?mod=yakin');
    expect(AppRoutePath.fromUri(nearby.toUri()), nearby);

    const modal = AppRoutePath(
      path: AppRoutePath.profile,
      modalDepth: 1,
    );
    expect(modal.toUri().toString(), '/profil?pencere=1');
    expect(AppRoutePath.fromUri(modal.toUri()), modal);
  });

  testWidgets(
    'Mobil UI tarayıcı Geri (popstate) ile önce pencereyi/detayı kapatır sonra önceki sekmeye döner',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final recordedCalls = <MethodCall>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.navigation,
        (call) async {
          recordedCalls.add(call);
          return null;
        },
      );
      addTearDown(() {
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.navigation,
          null,
        );
      });

      final navController = AppNavigationController(isAdminHost: false);
      final apiService = createMockPlacesApi();
      final locationService = LocationService(
        positionProvider: () async => const LatLng(40.1530, 26.4080),
      );

      await tester.pumpWidget(
        AdimAdimCanakkaleApp(
          enableNetworkTiles: false,
          placesApiService: apiService,
          locationService: locationService,
          navigationController: navController,
        ),
      );
      await tester.pumpAndSettle();

      // 1. Keşfet -> Haritayı Şimdi Aç -> /harita geçmişe yazılmalı (multi-entry)
      await tester.tap(find.byKey(const ValueKey('mobile_discover_open_map')));
      await tester.pumpAndSettle();
      expect(navController.current.path, AppRoutePath.map);
      expect(
        recordedCalls.any((c) => c.method == 'selectMultiEntryHistory'),
        isTrue,
      );

      // 2. Haritada bir durağa dokun -> /harita?yer=truva_ati
      await tester.tap(
        find.byKey(const ValueKey('place_marker_truva_ati')).first,
      );
      await tester.pumpAndSettle();
      expect(navController.current.placeId, 'truva_ati');
      expect(find.byTooltip('Paneli kapat'), findsOneWidget);

      // 3. Tarayıcı Geri -> /harita (detay kutusu kapanır, haritada kalır)
      navController.applyPlatformRoute(
        const AppRoutePath(path: AppRoutePath.map),
      );
      await tester.pumpAndSettle();
      expect(find.byTooltip('Paneli kapat'), findsNothing);
      expect(
        find.byKey(const ValueKey('mobile_map_layer_toggle')),
        findsOneWidget,
      );

      // 4. Tarayıcı Geri -> / (Keşfet sekmesine döner, alt bar geri gelir)
      navController.applyPlatformRoute(const AppRoutePath());
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('mobile_bottom_nav')), findsOneWidget);
      expect(find.text('Tarihimizi Adım Adım Keşfet'), findsOneWidget);

      // 5. Profil -> Giriş Yap bottom sheet -> Tarayıcı Geri ile bottom sheet kapanır
      await tester.tap(find.text('Profil'));
      await tester.pumpAndSettle();
      expect(navController.current.path, AppRoutePath.profile);

      await tester.tap(find.text('Giriş Yap'));
      await tester.pumpAndSettle();
      expect(find.text('E-posta Adresi'), findsOneWidget);
      expect(navController.current.modalDepth, 1);

      navController.applyPlatformRoute(
        const AppRoutePath(path: AppRoutePath.profile),
      );
      await tester.pumpAndSettle();
      expect(find.text('E-posta Adresi'), findsNothing);
      expect(find.text('Profil ve Bilgi'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Masaüstü UI tarayıcı Geri ile önce durak detayını kapatır sonra Ana Menüye döner',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final navController = AppNavigationController(isAdminHost: false);
      final apiService = createMockPlacesApi();

      await tester.pumpWidget(
        AdimAdimCanakkaleApp(
          enableNetworkTiles: false,
          placesApiService: apiService,
          navigationController: navController,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(MainMenuScreen), findsOneWidget);

      // Haritayı aç
      await tester.tap(find.text('Haritayı Şimdi Aç'));
      await tester.pumpAndSettle();
      expect(find.byType(MapHomeScreen), findsOneWidget);
      expect(navController.current.path, AppRoutePath.map);

      // Durak seç -> detay paneli açılır
      await tester.tap(find.byKey(const ValueKey('place_marker_truva_ati')));
      await tester.pumpAndSettle();
      expect(find.text('Tarihçe'), findsOneWidget);
      expect(navController.current.placeId, 'truva_ati');

      // Tarayıcı Geri -> detay paneli kapanır, haritada kalır
      navController.applyPlatformRoute(
        const AppRoutePath(path: AppRoutePath.map),
      );
      await tester.pumpAndSettle();
      expect(find.text('Tarihçe'), findsNothing);
      expect(find.byType(MapHomeScreen), findsOneWidget);

      // Tarayıcı Geri -> Ana Menüye döner
      navController.applyPlatformRoute(const AppRoutePath());
      await tester.pumpAndSettle();
      expect(find.byType(MapHomeScreen), findsNothing);
      expect(find.byType(MainMenuScreen), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
