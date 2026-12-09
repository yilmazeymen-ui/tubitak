import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frontend/main.dart';
import 'package:frontend/models/admin_models.dart';
import 'package:frontend/screens/admin/admin_shell_screen.dart';
import 'package:frontend/screens/mobile/mobile_app_shell.dart';
import 'package:frontend/services/location_service.dart';
import 'package:frontend/services/places_api_service.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:latlong2/latlong.dart';
import 'package:shared_preferences/shared_preferences.dart';

const String _mobileSamplePlacesJson = '''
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
    "photos": [
      {
        "assetPath": "assets/images/truva_ati/1.jpg",
        "caption": "Çanakkale Kordon Boyu'ndaki Truva Atı"
      }
    ],
    "summary": "Dev tahta at heykeli.",
    "history": "2004 yılında çekilen Troy filmi için hazırlandı.",
    "culturalNote": "Kordon yürüyüşünün buluşma noktasıdır.",
    "address": "Cevat Paşa Mah., Merkez / Çanakkale",
    "sources": ["Çanakkale İl Kültür ve Turizm Müdürlüğü"]
  },
  {
    "id": "yali_camii",
    "stopNumber": 2,
    "name": "Yalı Camii",
    "subtitle": "İskele Meydanı • Osmanlı Camii",
    "category": "mosque",
    "era": "ottoman",
    "yearLabel": "1855",
    "latitude": 40.1489,
    "longitude": 26.4015,
    "symbolType": "mosque",
    "imageFolder": "assets/images/yali_camii/",
    "photos": [],
    "summary": "Tarihî sahil camisi.",
    "history": "19. yüzyılda inşa edilmiştir.",
    "culturalNote": "İskele çevresinin önemli simgelerindendir.",
    "address": "Kemalpaşa Mah., Merkez / Çanakkale",
    "sources": ["Çanakkale Belediyesi"]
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
        utf8.encode(_mobileSamplePlacesJson),
        200,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );
    });
    return PlacesApiService(
      baseUrl: 'http://localhost:5240',
      client: mockClient,
    );
  }

  testWidgets(
    'Telefon ekranında (390x844) MobileAppShell 4 sekme ile açılır ve akışlar sorunsuz çalışır',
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

      // Mobil kabuk ve 4 alt sekme görünmeli
      final bottomNav = find.byKey(const ValueKey('mobile_bottom_nav'));
      expect(find.byType(MobileAppShell), findsOneWidget);
      expect(bottomNav, findsOneWidget);
      expect(
        find.descendant(of: bottomNav, matching: find.text('Keşfet')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: bottomNav, matching: find.text('Harita')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: bottomNav, matching: find.text('Duraklar')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: bottomNav, matching: find.text('Profil')),
        findsOneWidget,
      );

      // Keşfet sekmesinde masaüstünden alınan editöryal içerik bölümleri görünmeli
      expect(find.text('Haritayı aç'), findsOneWidget);
      expect(find.text('Çevreni keşfet'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('main_menu_map_placeholder_band')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('main_menu_nearby_placeholder_band')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('main_menu_guided_route_placeholder_band')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('main_menu_custom_route_band')),
        findsOneWidget,
      );
      expect(find.textContaining('Truva Atı'), findsWidgets);

      // Öne çıkan bir durağa tıklayınca Harita sekmesine geçip detay sheet açılmalı
      await tester.ensureVisible(find.text('Truva Atı').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Truva Atı').first);
      await tester.pumpAndSettle();

      expect(find.text('Sonraki'), findsOneWidget);
      expect(find.text('Tümü (1)'), findsOneWidget);
      expect(find.byTooltip('Paneli kapat'), findsOneWidget);
      // Harita sekmesindeyken en alttaki sekme barı gizli, yüzen Ana Menü butonu görünür olmalı
      expect(find.byKey(const ValueKey('mobile_bottom_nav')), findsNothing);
      expect(
        find.byKey(const ValueKey('mobile_map_home_button')),
        findsOneWidget,
      );

      // Detay sheet kapatıldığında sağ alt yuvarlak kontrol butonları ve Ana Menü butonu görünmeli
      await tester.tap(find.byTooltip('Paneli kapat'));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('mobile_map_layer_toggle')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('mobile_map_route_toggle')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('mobile_map_home_button')),
        findsOneWidget,
      );

      // Ana Menü butonuna basınca Keşfet ekranı ve alt sekme çubuğu geri gelmeli
      await tester.tap(find.byKey(const ValueKey('mobile_map_home_button')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('mobile_bottom_nav')), findsOneWidget);

      // Duraklar sekmesine geç ve Yakınımdakiler modunu test et
      await tester.tap(
        find.descendant(of: bottomNav, matching: find.text('Duraklar')),
      );
      await tester.pumpAndSettle();
      expect(find.text('Tüm Duraklar'), findsOneWidget);
      expect(find.text('Yakınımdakiler'), findsWidgets);

      await tester.tap(find.byKey(const ValueKey('mobile_places_mode_nearby')));
      await tester.pumpAndSettle();
      expect(find.text('Truva Atı'), findsWidgets);

      // Profil sekmesine geç ve Proje Hakkında + Giriş Yap bottom sheet'ini test et
      await tester.tap(
        find.descendant(of: bottomNav, matching: find.text('Profil')),
      );
      await tester.pumpAndSettle();
      expect(find.text('Profil ve Bilgi'), findsOneWidget);
      expect(find.text('Projenin Amacı'), findsOneWidget);
      expect(find.text('Giriş Yap'), findsOneWidget);

      await tester.tap(find.text('Giriş Yap'));
      await tester.pumpAndSettle();
      expect(find.text('E-posta Adresi'), findsOneWidget);
    },
  );

  testWidgets(
    'AdminShellScreen telefon ekranında (390x844) taşma olmadan render edilir',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final session = AuthSession(
        token: 'test-token',
        expiresAtUtc: DateTime.now().toUtc().add(const Duration(hours: 2)),
        user: const AuthUser(
          id: 'u1',
          email: 'admin@test.local',
          displayName: 'Test Admin',
          role: 'Admin',
        ),
      );

      await tester.pumpWidget(
        MaterialApp(
          home: AdminShellScreen(
            session: session,
            onLogout: () {},
            onBackToMenu: () {},
          ),
        ),
      );
      await tester.pump();

      expect(find.text('Yönetim Paneli'), findsOneWidget);
      expect(find.byTooltip('Haritaya Dön'), findsOneWidget);
      expect(find.byTooltip('Çıkış'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Mobil Keşfet sekmesinde her bölüm tam pencere yüksekliğinde olur ve kaydırmada snap eder',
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

      final scrollFinder =
          find.byKey(const ValueKey('mobile_discover_snap_scroll'));
      expect(scrollFinder, findsOneWidget);

      final viewportSize = tester.getSize(scrollFinder);
      final expectedSectionHeight = viewportSize.height;
      expect(expectedSectionHeight, greaterThan(500));

      // Tüm ana bölümlerin yüksekliği tam olarak pencere (viewport) yüksekliğine eşit olmalı
      final bandKeys = [
        const ValueKey('main_menu_map_placeholder_band'),
        const ValueKey('main_menu_nearby_placeholder_band'),
        const ValueKey('main_menu_guided_route_placeholder_band'),
        const ValueKey('main_menu_custom_route_band'),
      ];
      for (final key in bandKeys) {
        final size = tester.getSize(find.byKey(key));
        expect(
          size.height,
          closeTo(expectedSectionHeight, 0.5),
          reason: '$key yüksekliği pencere yüksekliğine eşit olmalı',
        );
      }

      final scrollView = tester.widget<SingleChildScrollView>(scrollFinder);
      final controller = scrollView.controller!;
      expect(controller.offset, closeTo(0.0, 0.5));

      // Hafifçe aşağı doğru kaydırıp bırakınca (%15) arada kalmadan 1. bölüme snap olmalı
      await tester.drag(scrollFinder, Offset(0, -expectedSectionHeight * 0.16));
      await tester.pumpAndSettle();
      expect(controller.offset, closeTo(expectedSectionHeight, 1.0));

      // Bir kez daha hafifçe aşağı kaydırınca tam olarak 2. bölüme (2 * expectedSectionHeight) snap olmalı
      await tester.drag(scrollFinder, Offset(0, -expectedSectionHeight * 0.16));
      await tester.pumpAndSettle();
      expect(controller.offset, closeTo(expectedSectionHeight * 2, 1.0));

      // Ölü bölge içindeki çok küçük bir sürüklemede (15px) mevcut 2. bölümde kalmalı
      await tester.drag(scrollFinder, const Offset(0, 15));
      await tester.pumpAndSettle();
      expect(controller.offset, closeTo(expectedSectionHeight * 2, 1.0));

      // Yatay baskın çapraz kaydırmada dikey sayfa oynamamalı (eksen kilidi)
      await tester.drag(scrollFinder, const Offset(-140, 45));
      await tester.pumpAndSettle();
      expect(controller.offset, closeTo(expectedSectionHeight * 2, 1.0));

      // Tarihî Miras Vitrini (6. bölüm) üzerinde yatay kaydırma dikey sayfayı bozmamalı
      final showcaseOffset = expectedSectionHeight * 6;
      controller.jumpTo(showcaseOffset);
      await tester.pumpAndSettle();
      await tester.drag(scrollFinder, const Offset(-140, 40));
      await tester.pumpAndSettle();
      expect(controller.offset, closeTo(showcaseOffset, 1.0));

      // Vitrin üzerinde dikey baskın kaydırma bir sonraki bölüme snap olmalı
      await tester.drag(scrollFinder, const Offset(25, -130));
      await tester.pumpAndSettle();
      expect(controller.offset, closeTo(expectedSectionHeight * 7, 1.0));

      // Son bölüme kadar kaydırıldığında taşma/hata olmamalı
      controller.jumpTo(controller.position.maxScrollExtent);
      await tester.pumpAndSettle();
      expect(
        controller.offset % expectedSectionHeight,
        anyOf(closeTo(0.0, 1.0), closeTo(expectedSectionHeight, 1.0)),
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Küçük telefon ekranında (360x640) mobil Keşfet tam-ekran bölümleri taşma olmadan render edilir',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(360, 640);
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

      final scrollFinder =
          find.byKey(const ValueKey('mobile_discover_snap_scroll'));
      final scrollView = tester.widget<SingleChildScrollView>(scrollFinder);
      final controller = scrollView.controller!;
      final sectionHeight = tester.getSize(scrollFinder).height;

      // Her bir tam-ekran bölümü dolaşıp taşma olmadığını doğrula
      final totalPages =
          (controller.position.maxScrollExtent / sectionHeight).round() + 1;
      expect(totalPages, 8);
      for (var page = 0; page < totalPages; page++) {
        controller.jumpTo(page * sectionHeight);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }
    },
  );
}
