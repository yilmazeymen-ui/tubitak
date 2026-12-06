import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frontend/main.dart';
import 'package:frontend/models/historical_place.dart';
import 'package:frontend/services/places_api_service.dart';
import 'package:frontend/widgets/custom_route_builder_dialog.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:latlong2/latlong.dart';
import 'package:shared_preferences/shared_preferences.dart';

HistoricalPlace _makePlace({
  required String id,
  required int stopNumber,
  required String name,
  required LatLng coords,
  PlaceCategory category = PlaceCategory.monument,
}) {
  return HistoricalPlace(
    id: id,
    stopNumber: stopNumber,
    name: name,
    subtitle: 'Merkez',
    category: category,
    era: HistoricalEra.ottoman,
    yearLabel: '1897',
    coordinates: coords,
    symbolType: PlaceSymbolType.clockTower,
    imageFolder: '',
    photos: const [],
    summary: '$name özeti.',
    history: '$name tarihçesi.',
    culturalNote: '',
    address: 'Merkez / Çanakkale',
    sources: const [],
  );
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('CustomRoutePlanner', () {
    test('optimizes stop order with nearest-neighbor and reduces distance', () {
      final a = _makePlace(
        id: 'a',
        stopNumber: 1,
        name: 'Durak A',
        coords: const LatLng(40.1460, 26.4000),
      );
      final b = _makePlace(
        id: 'b',
        stopNumber: 2,
        name: 'Durak B',
        coords: const LatLng(40.1475, 26.4010),
      );
      final c = _makePlace(
        id: 'c',
        stopNumber: 3,
        name: 'Durak C',
        coords: const LatLng(40.1530, 26.4080),
      );

      final scrambled = [a, c, b];
      final rawDistance =
          CustomRoutePlanner.calculateTotalDistanceMeters(scrambled);
      final optimized =
          CustomRoutePlanner.optimizeOrderNearestNeighbor(scrambled);
      final optDistance =
          CustomRoutePlanner.calculateTotalDistanceMeters(optimized);

      expect(optimized.map((p) => p.id).toList(), ['a', 'b', 'c']);
      expect(optDistance, lessThan(rawDistance));
      expect(CustomRoutePlanner.estimateWalkingMinutes(optDistance), greaterThan(0));
    });
  });

  group('MainMenuScreen -> CustomRouteBuilderDialog -> MapHomeScreen flow', () {
    testWidgets(
      'creates a personal route from main menu and launches it on MapHomeScreen',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final payload = jsonEncode([
          {
            'id': 'truva_ati',
            'stopNumber': 1,
            'name': 'Truva Atı',
            'subtitle': 'Kordon Boyu',
            'category': 'monument',
            'era': 'antiquity',
            'yearLabel': '2004',
            'latitude': 40.1534,
            'longitude': 26.4087,
            'symbolType': 'trojanHorse',
            'imageFolder': '',
            'photos': [],
            'summary': 'Kordon simgesi.',
            'history': 'Film yapımı.',
            'culturalNote': '',
            'address': 'Merkez',
            'sources': [],
          },
          {
            'id': 'saat_kulesi',
            'stopNumber': 2,
            'name': 'Saat Kulesi',
            'subtitle': 'İskele Meydanı',
            'category': 'monument',
            'era': 'ottoman',
            'yearLabel': '1897',
            'latitude': 40.1496,
            'longitude': 26.4020,
            'symbolType': 'clockTower',
            'imageFolder': '',
            'photos': [],
            'summary': 'Osmanlı anıtı.',
            'history': '1897 yapımı.',
            'culturalNote': '',
            'address': 'Merkez',
            'sources': [],
          },
          {
            'id': 'cimenlik_kalesi',
            'stopNumber': 3,
            'name': 'Çimenlik Kalesi',
            'subtitle': 'Boğaz Kıyısı',
            'category': 'castle',
            'era': 'ottoman',
            'yearLabel': '1462',
            'latitude': 40.1469,
            'longitude': 26.3991,
            'symbolType': 'castle',
            'imageFolder': '',
            'photos': [],
            'summary': 'Fatih kalesi.',
            'history': '1462 yapımı.',
            'culturalNote': '',
            'address': 'Merkez',
            'sources': [],
          },
        ]);

        final mockClient = MockClient((request) async {
          if (request.url.path == '/api/places') {
            return http.Response.bytes(
              utf8.encode(payload),
              200,
              headers: {'content-type': 'application/json; charset=utf-8'},
            );
          }
          return http.Response('Not found', 404);
        });

        final apiService = PlacesApiService(
          baseUrl: 'http://localhost:5240',
          client: mockClient,
        );
        addTearDown(apiService.dispose);

        await tester.pumpWidget(
          AdimAdimCanakkaleApp(
            enableNetworkTiles: false,
            placesApiService: apiService,
          ),
        );
        await tester.pumpAndSettle();

        // "Nereleri Görmek İstiyorsun?" bölümü ana menüde görünmeli
        final createRouteButton =
            find.byKey(const ValueKey('main_menu_create_route_button'));
        expect(find.text('Nereleri Görmek İstiyorsun?'), findsOneWidget);
        expect(createRouteButton, findsOneWidget);

        await Scrollable.ensureVisible(
          tester.element(createRouteButton),
          alignment: 0.5,
        );
        await tester.pumpAndSettle();
        await tester.tap(createRouteButton);
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey('custom_route_builder_dialog')),
          findsOneWidget,
        );

        // 2 durak seç: Truva Atı ve Çimenlik Kalesi
        await tester.tap(
          find.byKey(const ValueKey('custom_route_catalog_truva_ati')),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const ValueKey('custom_route_catalog_cimenlik_kalesi')),
        );
        await tester.pumpAndSettle();

        expect(find.text('Senin Rotan (2 durak)'), findsOneWidget);

        // Rotayı Haritada Başlat
        await tester.tap(
          find.byKey(const ValueKey('custom_route_start_button')),
        );
        await tester.pumpAndSettle();

        // Haritada Kişisel Rota bandı görünmeli ve yalnızca seçili 2 durak gösterilmeli
        expect(
          find.byKey(const ValueKey('map_custom_route_banner')),
          findsOneWidget,
        );
        expect(find.text('Kişisel Rota · 2 Durak'), findsOneWidget);

        // "Tüm Duraklar"a basınca kişisel rota temizlenmeli
        await tester.tap(
          find.byKey(const ValueKey('map_clear_custom_route_button')),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey('map_custom_route_banner')),
          findsNothing,
        );
      },
    );

    testWidgets(
      'shows place photo preview card and switches photos on desktop and mobile',
      (tester) async {
        final placesWithPhotos = [
          HistoricalPlace(
            id: 'saat_kulesi',
            stopNumber: 1,
            name: 'Çanakkale Saat Kulesi',
            subtitle: 'İskele Meydanı',
            category: PlaceCategory.monument,
            era: HistoricalEra.ottoman,
            yearLabel: '1897',
            coordinates: const LatLng(40.1496, 26.4048),
            symbolType: PlaceSymbolType.clockTower,
            imageFolder: 'assets/images/saat_kulesi/',
            photos: const [
              PlacePhoto(
                assetPath: 'assets/images/saat_kulesi/1.jpg',
                caption: '[Eski] Saat Kulesi 1900',
              ),
              PlacePhoto(
                assetPath: 'assets/images/saat_kulesi/2.jpg',
                caption: '[Yeni] Saat Kulesi Günümüz',
              ),
            ],
            summary: '1897 tarihli simge kule.',
            history: 'Tarihçe.',
            culturalNote: '',
            address: 'Merkez',
            sources: const [],
          ),
          HistoricalPlace(
            id: 'cimenlik_kalesi',
            stopNumber: 2,
            name: 'Çimenlik Kalesi',
            subtitle: 'Boğaz Girişi',
            category: PlaceCategory.castle,
            era: HistoricalEra.ottoman,
            yearLabel: '1462',
            coordinates: const LatLng(40.1460, 26.4000),
            symbolType: PlaceSymbolType.castle,
            imageFolder: 'assets/images/cimenlik_kalesi/',
            photos: const [
              PlacePhoto(
                assetPath: 'assets/images/cimenlik_kalesi/1.jpg',
                caption: '[Eski] Kale-i Sultaniye',
              ),
            ],
            summary: 'Fatih Sultan Mehmed tarafından yaptırılan kale.',
            history: 'Tarihçe.',
            culturalNote: '',
            address: 'Merkez',
            sources: const [],
          ),
        ];

        // 1. Desktop (1280x900)
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: CustomRouteBuilderDialog(
                places: placesWithPhotos,
                allowNetworkPhotos: false,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey('custom_route_preview_card')),
          findsOneWidget,
        );
        expect(find.text('1 / 2'), findsOneWidget);
        expect(find.text('Eski'), findsOneWidget);
        expect(find.text('Saat Kulesi 1900'), findsOneWidget);

        // Sonraki fotoğrafa geç
        await tester.tap(
          find.byKey(const ValueKey('custom_route_preview_next')),
        );
        await tester.pumpAndSettle();
        expect(find.text('2 / 2'), findsOneWidget);
        expect(find.text('Yeni'), findsOneWidget);
        expect(find.text('Saat Kulesi Günümüz'), findsOneWidget);

        // Diğer durağın önizleme butonuna bas
        await tester.tap(
          find.byKey(const ValueKey('custom_route_preview_btn_cimenlik_kalesi')),
        );
        await tester.pumpAndSettle();
        expect(find.text('Kale-i Sultaniye'), findsOneWidget);

        // 2. Mobile (390x844) overflow kontrolü
        tester.view.physicalSize = const Size(390, 844);
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('custom_route_preview_card')),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      },
    );
  });
}
