import 'dart:convert';
import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frontend/main.dart';
import 'package:frontend/models/historical_place.dart';
import 'package:frontend/screens/map_home_screen.dart';
import 'package:frontend/services/location_service.dart';
import 'package:frontend/services/places_api_service.dart';
import 'package:frontend/services/walking_route_service.dart';
import 'package:frontend/theme/app_theme.dart';
import 'package:frontend/utils/place_clustering.dart';
import 'package:frontend/widgets/home_stats_and_showcase.dart';
import 'package:frontend/widgets/place_cluster_marker.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:latlong2/latlong.dart';
import 'package:shared_preferences/shared_preferences.dart';

const String _sampleApiResponse = '''
[
  {
    "id": "truva_ati",
    "stopNumber": 1,
    "name": "Truva Atı",
    "subtitle": "Kordon Boyu • Antik Miras Simgesi",
    "category": "monument",
    "era": "antiquity",
    "yearLabel": "2004 (Film Yapımı)",
    "latitude": 40.1534,
    "longitude": 26.4087,
    "symbolType": "trojanHorse",
    "imageFolder": "assets/images/truva_ati/",
    "photos": [
      {
        "assetPath": "assets/images/truva_ati/1.jpg",
        "caption": "Çanakkale Kordon Boyu'ndaki Truva Atı görünümü"
      }
    ],
    "summary": "Dev tahta at heykeli.",
    "history": "2004 yılında çekilen Troy filmi için hazırlandı.",
    "culturalNote": "Kordon yürüyüşünün buluşma noktasıdır.",
    "address": "Cevat Paşa Mah., Merkez / Çanakkale",
    "sources": ["Çanakkale İl Kültür ve Turizm Müdürlüğü"]
  },
  {
    "id": "saat_kulesi",
    "stopNumber": 2,
    "name": "Çanakkale Saat Kulesi",
    "subtitle": "İskele Meydanı • Osmanlı Kent Anıtı",
    "category": "clockTower",
    "era": "ottoman",
    "yearLabel": "1897",
    "latitude": 40.149612,
    "longitude": 26.402049,
    "symbolType": "clockTower",
    "imageFolder": "assets/images/saat_kulesi/",
    "photos": [
      {
        "assetPath": "assets/images/saat_kulesi/1.jpg",
        "caption": "Çanakkale Saat Kulesi genel cephe görünümü"
      },
      {
        "assetPath": "assets/images/saat_kulesi/2.jpg",
        "caption": "[Yeni] Çanakkale Saat Kulesi günümüz görünümü"
      }
    ],
    "summary": "II. Abdülhamid döneminde inşa edilen kule.",
    "history": "1897 yılında inşa edilmiştir.",
    "culturalNote": "Feribot iskelesine birkaç adım mesafededir.",
    "address": "Kemalpaşa Mah., Saat Kulesi Meydanı, Merkez / Çanakkale",
    "sources": ["Çanakkale Belediyesi Kent Rehberi"]
  }
]
''';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets(
    'Uygulama Ana Menü ile açılır, haritaya geçip sunucu verilerini ve sembol detayını gösterir',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final mockClient = MockClient((request) async {
        expect(request.url.path, '/api/places');
        return http.Response.bytes(
          utf8.encode(_sampleApiResponse),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      });

      final apiService = PlacesApiService(
        baseUrl: 'http://localhost:5240',
        client: mockClient,
      );

      await tester.pumpWidget(
        AdimAdimCanakkaleApp(
          enableNetworkTiles: false,
          placesApiService: apiService,
        ),
      );
      await tester.pumpAndSettle();

      // Açılışta doğrudan Ana Menü ve tarihî yerler vitrini görünmeli;
      // masaüstünde AR Deneme Menüsü kartı ve 4 sütunlu istatistik şeridi yer almamalı.
      expect(
        find.textContaining('Çanakkale\'yi Adım Adım Öğrenelim!'),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('navbar_link_map')), findsOneWidget);
      expect(find.byKey(const ValueKey('navbar_link_nearby')), findsOneWidget);
      expect(
        find.byKey(const ValueKey('navbar_link_guided_route')),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('navbar_link_route')), findsOneWidget);
      expect(
        find.byKey(const ValueKey('navbar_link_directory')),
        findsOneWidget,
      );
      expect(find.text('Haritayı Keşfet'), findsNothing);
      expect(find.text('Adım Adım Rota Başlat'), findsNothing);
      expect(find.text('Tarihî Duraklar'), findsNothing);
      expect(find.text('Proje Hakkında'), findsOneWidget);
      expect(find.text('AR Canlı Tanıtım & Deneme Menüsü'), findsNothing);
      expect(find.text('Tarihî yapı'), findsNothing);
      expect(find.text('Restore edilmiş yapı'), findsNothing);
      expect(find.text('Farklı konum bölgesi'), findsNothing);
      expect(find.text('Çanakkale\'nin Tarihî Yerleri'), findsOneWidget);

      // Üst çubuktaki Harita linkine tıklayınca harita açılmalı, Konum Ekle varsayılan olarak gizli olmalı
      await tester.tap(find.byKey(const ValueKey('navbar_link_map')));
      await tester.pumpAndSettle();

      expect(find.text('Konum Ekle'), findsNothing);
      final truvaMarker = find.byKey(const ValueKey('place_marker_truva_ati'));
      final saatMarker = find.byKey(const ValueKey('place_marker_saat_kulesi'));
      expect(truvaMarker, findsOneWidget);
      expect(saatMarker, findsOneWidget);

      // Varsayılan durumda harita üzerindeki isim etiketleri gizli olmalı
      expect(find.text('Truva Atı'), findsNothing);
      expect(find.text('Çanakkale Saat Kulesi'), findsNothing);

      // Fare ile sembolün üzerine gelince isim etiketi görünmeli
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: Offset.zero);
      addTearDown(mouse.removePointer);
      await mouse.moveTo(tester.getCenter(truvaMarker));
      await tester.pumpAndSettle();
      expect(find.text('Truva Atı'), findsOneWidget);

      // Truva Atı sembolüne tıklandığında detay paneli açılmalı
      await tester.tap(truvaMarker);
      await tester.pumpAndSettle();

      expect(find.text('Tarihçe'), findsOneWidget);
      expect(find.text('Sosyal ve Kültürel Önemi'), findsNothing);
      expect(
        find.text('Kordon yürüyüşünün buluşma noktasıdır.'),
        findsOneWidget,
      );
      expect(find.text('Sonraki Durak'), findsOneWidget);

      // Eski / Yeni dönem sekmeleri ve rozetleri doğru çalışmalı
      expect(find.text('Tümü (1)'), findsOneWidget);
      expect(find.text('Eski (0)'), findsOneWidget);
      expect(find.text('Yeni (1)'), findsOneWidget);
      expect(find.text('Yeni • Günümüz'), findsOneWidget);

      await tester.tap(find.text('Eski (0)'));
      await tester.pumpAndSettle();
      expect(find.text('Eski (Arşiv) Görseli Yok'), findsOneWidget);

      await tester.tap(find.text('Tüm Görselleri Gör'));
      await tester.pumpAndSettle();
      expect(find.text('Yeni • Günümüz'), findsOneWidget);

      // Sonraki durağa (Saat Kulesi) geçince Eski (1) ve Yeni (1) sekmeleri birlikte görünmeli
      await tester.tap(find.text('Sonraki Durak'));
      await tester.pumpAndSettle();
      expect(find.text('Tümü (2)'), findsOneWidget);
      expect(find.text('Eski (1)'), findsOneWidget);
      expect(find.text('Yeni (1)'), findsOneWidget);
      expect(find.text('Eski • Arşiv'), findsOneWidget);

      await tester.tap(find.text('Yeni (1)'));
      await tester.pumpAndSettle();
      expect(find.text('Yeni • Günümüz'), findsOneWidget);

      // Uydu <-> Sokak Haritası geçişi çalışmalı (alt-sol ipucu ve kaynak yazıları gizli olmalı)
      expect(
        find.text('Bir sembole tıklayarak görselleri ve tarihçeyi inceleyin'),
        findsNothing,
      );
      expect(find.text('Uydu Görüntüsü: Esri World Imagery'), findsNothing);
      expect(find.text('Sokak Haritası'), findsOneWidget);
      await tester.tap(find.text('Sokak Haritası'));
      await tester.pumpAndSettle();
      expect(find.text('Kuş Bakışı (Uydu)'), findsOneWidget);

      // Ana Menüye Dön butonu ile tekrar menüye dönülebilmeli
      await tester.tap(find.byTooltip('Ana Menüye Dön'));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('navbar_link_map')), findsOneWidget);
    },
  );

  testWidgets(
    'Sunucu hatasında hata mesajı gösterilir ve Tekrar Dene ile veri yüklenir',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      var serverDown = true;
      final mockClient = MockClient((request) async {
        if (serverDown) {
          return http.Response('Internal Server Error', 500);
        }
        return http.Response.bytes(
          utf8.encode(_sampleApiResponse),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      });

      final apiService = PlacesApiService(
        baseUrl: 'http://localhost:5240',
        client: mockClient,
      );

      await tester.pumpWidget(
        AdimAdimCanakkaleApp(
          enableNetworkTiles: false,
          placesApiService: apiService,
        ),
      );
      await tester.pumpAndSettle();

      // Menüden haritaya geç
      await tester.tap(find.text('Haritayı aç'));
      await tester.pumpAndSettle();

      expect(find.text('Durak Verileri Alınamadı'), findsOneWidget);
      expect(find.text('Tekrar Dene'), findsOneWidget);

      // Sunucu ayağa kalktıktan sonra Tekrar Dene çalışmalı
      serverDown = false;
      await tester.tap(find.text('Tekrar Dene'));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('place_marker_truva_ati')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('place_marker_saat_kulesi')),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'Konum Ekle ile haritadan nokta seçilip yeni durak eklenebilir',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final mockClient = MockClient((request) async {
        return http.Response.bytes(
          utf8.encode(_sampleApiResponse),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      });

      final apiService = PlacesApiService(
        baseUrl: 'http://localhost:5240',
        client: mockClient,
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: MapHomeScreen(
            enableNetworkTiles: false,
            enableAddLocation: true,
            apiService: apiService,
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Konum Ekle butonuna tıkla -> harita seçim modu açılmalı
      await tester.tap(find.text('Konum Ekle'));
      await tester.pumpAndSettle();
      expect(
        find.text('Haritada yeni konum eklemek istediğiniz noktaya tıklayın'),
        findsOneWidget,
      );

      // Harita üzerinde boş bir noktaya tıkla (double-tap süresi sonrası onTap tetiklenir)
      await tester.tapAt(const Offset(640, 420));
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();
      expect(find.text('Yeni Konum Ekle'), findsOneWidget);

      // Sıra ve Konum Adı bilgilerini doldurup ekle
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Konum Adı *'),
        'Kilitbahir Kalesi',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Kısa Özet Yazısı'),
        'Boğazın Avrupa yakasındaki tarihî savunma kalesi.',
      );

      await tester.tap(find.text('Haritaya Ekle'));
      await tester.pumpAndSettle();

      // Yeni eklenen durak haritada ve detay panelinde görünmeli
      expect(find.text('Kilitbahir Kalesi'), findsAtLeastNWidgets(1));
      expect(find.text('Durak 3'), findsOneWidget);
    },
  );

  test('PlacePhoto Eski/Yeni sınıflandırma ve etiket temizleme kuralları doğru çalışır', () {
    // Gömülü Çimenlik Kalesi 1.jpg (1915) -> Eski, 2.jpg (2019) -> Yeni
    expect(
      const PlacePhoto(
        assetPath: 'assets/images/cimenlik_kalesi/1.jpg',
        caption: 'Çimenlik Kalesi Boğaz cephesi',
      ).period,
      PhotoPeriod.old,
    );
    expect(
      const PlacePhoto(
        assetPath: 'assets/images/cimenlik_kalesi/2.jpg',
        caption: 'Çimenlik Kalesi Boğaz cephesi',
      ).period,
      PhotoPeriod.current,
    );

    // Sunucudan yüklenen /uploads/ görseli açıklama boşsa Yeni kabul edilir
    expect(
      const PlacePhoto(
        assetPath: '/uploads/places/truva_ati/abc123.jpg',
        caption: '',
      ).period,
      PhotoPeriod.current,
    );

    // Açık [Eski] / [Yeni] etiketleri önceliklidir ve ekranda temizlenir
    const taggedOld = PlacePhoto(
      assetPath: '/uploads/places/fatih_camii/abc.jpg',
      caption: '[Eski] 1930lar Fatih Camii',
    );
    expect(taggedOld.period, PhotoPeriod.old);
    expect(taggedOld.displayCaption, '1930lar Fatih Camii');

    // Türkçe İŞGAL ve 1930lar/2019 tarih ipuçları
    expect(
      PlacePhoto.resolvePeriod(
        assetPath: '/uploads/places/ermeni_kilisesi/img.jpg',
        caption: 'İŞGAL dönemi görünümü',
      ),
      PhotoPeriod.old,
    );
    expect(
      PlacePhoto.resolvePeriod(
        assetPath: '/uploads/places/saat_kulesi/1_saat_kulesi_1930lar.jpg',
        caption: '',
      ),
      PhotoPeriod.old,
    );
    expect(
      PlacePhoto.applyPeriodTag('[Yeni] Saat Kulesi', PhotoPeriod.old),
      '[Eski] Saat Kulesi',
    );
  });

  test('PlaceClusterer uzaklaşmada durakları birleştirir ve farklı sembolleri öne çıkarır', () {
    HistoricalPlace buildPlace(
      String id,
      int stop,
      PlaceSymbolType symbol,
      double lat,
      double lng,
    ) {
      return HistoricalPlace(
        id: id,
        stopNumber: stop,
        name: 'Durak $stop',
        subtitle: '',
        category: PlaceCategory.monument,
        era: HistoricalEra.ottoman,
        yearLabel: '1900',
        coordinates: LatLng(lat, lng),
        symbolType: symbol,
        imageFolder: '',
        photos: const [],
        summary: '',
        history: '',
        culturalNote: '',
        address: '',
        sources: const [],
      );
    }

    final mixedPlaces = [
      buildPlace('p1', 1, PlaceSymbolType.trojanHorse, 40.1520, 26.4054),
      buildPlace('p2', 2, PlaceSymbolType.clockTower, 40.1496, 26.4020),
      buildPlace('p3', 3, PlaceSymbolType.mosque, 40.1486, 26.4005),
      buildPlace('p4', 4, PlaceSymbolType.castle, 40.1464, 26.3992),
    ];

    // Uzak zoom seviyesinde (12.5) hepsi tek kümede birleşmeli
    final zoomedOut = PlaceClusterer.cluster(places: mixedPlaces, zoom: 12.5);
    expect(zoomedOut.length, 1);
    expect(zoomedOut.first.isCluster, isTrue);
    expect(zoomedOut.first.places.length, 4);
    expect(zoomedOut.first.representativePlaces(maxIcons: 3).length, 3);
    expect(
      zoomedOut.first
          .representativePlaces(maxIcons: 3)
          .map((p) => p.symbolType)
          .toSet()
          .length,
      3,
    );

    // Aynı sembollü duraklarda en fazla 2 üst üste top gösterilmeli
    final mosquesOnly = [
      buildPlace('m1', 1, PlaceSymbolType.mosque, 40.1496, 26.4020),
      buildPlace('m2', 2, PlaceSymbolType.mosque, 40.1497, 26.4022),
      buildPlace('m3', 3, PlaceSymbolType.mosque, 40.1498, 26.4024),
    ];
    final mosqueCluster =
        PlaceClusterer.cluster(places: mosquesOnly, zoom: 14.0);
    expect(mosqueCluster.length, 1);
    expect(mosqueCluster.first.representativePlaces(maxIcons: 3).length, 2);

    // En yakın sokak seviyesinde (18.5) ~25m mesafedeki duraklar ayrışmalı
    final zoomedIn = PlaceClusterer.cluster(places: mosquesOnly, zoom: 18.5);
    expect(zoomedIn.length, 3);
    expect(zoomedIn.every((c) => !c.isCluster), isTrue);
  });

  testWidgets(
    'Harita uzaklaştırıldığında yakın duraklar +N küme rozetinde birleşir ve tıklayınca açılır',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final mockClient = MockClient((request) async {
        return http.Response.bytes(
          utf8.encode(_sampleApiResponse),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      });

      final apiService = PlacesApiService(
        baseUrl: 'http://localhost:5240',
        client: mockClient,
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: MapHomeScreen(
            enableNetworkTiles: false,
            apiService: apiService,
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Başlangıç zoom'unda (15.2) iki durak ayrı görünmeli
      expect(
        find.byKey(const ValueKey('place_marker_truva_ati')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('place_marker_saat_kulesi')),
        findsOneWidget,
      );
      expect(find.byType(PlaceClusterMarkerWidget), findsNothing);

      // 2 kez uzaklaştır -> zoom ~13.2, iki durak tek "+2" kümesinde birleşmeli
      await tester.tap(find.byTooltip('Uzaklaştır'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Uzaklaştır'));
      await tester.pumpAndSettle();

      expect(find.byType(PlaceClusterMarkerWidget), findsOneWidget);
      expect(find.text('+2'), findsOneWidget);

      // Kümeye tıklayınca harita yakınlaşıp durakları tekrar ayırmalı
      await tester.tap(find.byType(PlaceClusterMarkerWidget));
      await tester.pumpAndSettle();

      expect(find.byType(PlaceClusterMarkerWidget), findsNothing);
      expect(
        find.byKey(const ValueKey('place_marker_truva_ati')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('place_marker_saat_kulesi')),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'Ana sayfa tarihî yerler vitrini yalnızca görselli kayıtları fotoğraf bazlı listeler, ortadaki görseli büyütür ve ok/tıklama ile geçer',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      // 1x1 şeffaf PNG veri URI'si
      const samplePngDataUri =
          'data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==';

      HistoricalPlace? selectedPlace;
      final places = [
        // 2 görselli yer -> şeritte 2 ayrı öğe olmalı (slot 0 ve 1)
        const HistoricalPlace(
          id: 'place_1',
          stopNumber: 1,
          name: 'Tarihî Durak 1',
          subtitle: 'Alt başlık',
          category: PlaceCategory.mosque,
          era: HistoricalEra.ottoman,
          yearLabel: '1850',
          coordinates: LatLng(40.15, 26.40),
          symbolType: PlaceSymbolType.mosque,
          imageFolder: '',
          photos: [
            PlacePhoto(assetPath: samplePngDataUri, caption: 'Görsel 1'),
            PlacePhoto(assetPath: samplePngDataUri, caption: 'Görsel 2'),
          ],
          summary: 'Kısa özet 1',
          history: '',
          culturalNote: '',
          address: 'Merkez / Çanakkale',
          sources: [],
        ),
        // Görselsiz yer -> vitrinde hiç yer almamalı
        const HistoricalPlace(
          id: 'place_empty',
          stopNumber: 2,
          name: 'Görselsiz Durak',
          subtitle: 'Alt başlık',
          category: PlaceCategory.mosque,
          era: HistoricalEra.ottoman,
          yearLabel: '1860',
          coordinates: LatLng(40.151, 26.40),
          symbolType: PlaceSymbolType.mosque,
          imageFolder: '',
          photos: [],
          summary: 'Kısa özet boş',
          history: '',
          culturalNote: '',
          address: 'Merkez / Çanakkale',
          sources: [],
        ),
        // 1 görselli yer -> slot 2
        const HistoricalPlace(
          id: 'place_3',
          stopNumber: 3,
          name: 'Tarihî Durak 3',
          subtitle: 'Alt başlık',
          category: PlaceCategory.mosque,
          era: HistoricalEra.ottoman,
          yearLabel: '1870',
          coordinates: LatLng(40.152, 26.40),
          symbolType: PlaceSymbolType.mosque,
          imageFolder: '',
          photos: [
            PlacePhoto(assetPath: samplePngDataUri, caption: 'Görsel 3'),
          ],
          summary: 'Kısa özet 3',
          history: '',
          culturalNote: '',
          address: 'Merkez / Çanakkale',
          sources: [],
        ),
      ];

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: Scaffold(
            body: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: HomePlacesShowcase(
                places: places,
                isLoading: false,
                errorMessage: null,
                onRetry: () {},
                onSelectPlace: (place) => selectedPlace = place,
                onOpenAllOnMap: () {},
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Görsellerin altında yalnızca aktif yerin ismi görünmeli, özet/meta yazıları olmamalı
      expect(find.text('Tarihî Durak 1'), findsOneWidget);
      expect(find.text('Kısa özet 1'), findsNothing);
      expect(find.textContaining('DURAK 1'), findsNothing);

      // Toplam 3 görsel slotu (0, 1, 2) olmalı; görselsiz yer eklenmemeli
      expect(find.byKey(const ValueKey('fan_slot_0')), findsOneWidget);
      expect(find.byKey(const ValueKey('fan_slot_1')), findsOneWidget);
      expect(find.byKey(const ValueKey('fan_slot_2')), findsOneWidget);
      expect(find.byKey(const ValueKey('fan_slot_3')), findsNothing);

      // Ortadaki görsel yanındaki görselden daha büyük olmalı
      final centerSize = tester.getSize(find.byKey(const ValueKey('fan_slot_0')));
      final sideSize = tester.getSize(find.byKey(const ValueKey('fan_slot_1')));
      expect(centerSize.width, greaterThan(sideSize.width));
      expect(centerSize.height, greaterThan(sideSize.height));

      // Sağ ok ile 1. yerin 2. görseline geç (isim hâlâ Tarihî Durak 1)
      await tester.tap(find.byKey(const ValueKey('showcase_next_button')));
      await tester.pumpAndSettle();
      expect(find.text('Tarihî Durak 1'), findsOneWidget);

      // Sağ ok ile 3. görsele geç -> görselsiz yer atlanıp Tarihî Durak 3 gelmeli
      await tester.tap(find.byKey(const ValueKey('showcase_next_button')));
      await tester.pumpAndSettle();
      expect(find.text('Tarihî Durak 3'), findsOneWidget);
      expect(find.text('Görselsiz Durak'), findsNothing);

      // Ortadaki seçili görsele tıklayınca onSelectPlace tetiklenmeli
      await tester.tap(find.byKey(const ValueKey('fan_slot_2')));
      await tester.pumpAndSettle();
      expect(selectedPlace?.id, 'place_3');

      // Sol ok ile önceki görsele dön
      await tester.tap(find.byKey(const ValueKey('showcase_prev_button')));
      await tester.pumpAndSettle();
      expect(find.text('Tarihî Durak 1'), findsOneWidget);
    },
  );

  testWidgets(
    'Sol kategori paneli tüm başlıkları gösterir, açılıp kapanır ve seçili kategoride 1-2-3 sıralama uygular',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      const multiCategoryResponse = '''
[
  {
    "id": "truva_ati",
    "stopNumber": 1,
    "name": "Truva Atı",
    "subtitle": "Kordon Boyu",
    "category": "monument",
    "era": "antiquity",
    "yearLabel": "2004",
    "latitude": 40.1534,
    "longitude": 26.4087,
    "symbolType": "trojanHorse",
    "imageFolder": "",
    "photos": [],
    "summary": "Özet",
    "history": "Tarihçe",
    "culturalNote": "",
    "address": "Merkez / Çanakkale",
    "sources": []
  },
  {
    "id": "yali_camii",
    "stopNumber": 3,
    "name": "Yalı Camii",
    "subtitle": "Osmanlı Camii",
    "category": "mosque",
    "era": "ottoman",
    "yearLabel": "1854",
    "latitude": 40.1515,
    "longitude": 26.4025,
    "symbolType": "mosque",
    "imageFolder": "",
    "photos": [],
    "summary": "Özet",
    "history": "Tarihçe",
    "culturalNote": "",
    "address": "Merkez / Çanakkale",
    "sources": []
  },
  {
    "id": "fatih_camii",
    "stopNumber": 6,
    "name": "Fatih Camii ve Haziresi",
    "subtitle": "1462 Osmanlı Camii",
    "category": "mosque",
    "era": "ottoman",
    "yearLabel": "1462",
    "latitude": 40.1470,
    "longitude": 26.4045,
    "symbolType": "mosque",
    "imageFolder": "",
    "photos": [],
    "summary": "Özet",
    "history": "Tarihçe",
    "culturalNote": "",
    "address": "Fevzipaşa / Çanakkale",
    "sources": []
  },
  {
    "id": "ermeni_kilisesi",
    "stopNumber": 8,
    "name": "Aziz Surp Kevork Ermeni Kilisesi",
    "subtitle": "1873 Tarihli Kilise",
    "category": "churchSynagogue",
    "era": "ottoman",
    "yearLabel": "1873",
    "latitude": 40.1455,
    "longitude": 26.4070,
    "symbolType": "castle",
    "imageFolder": "",
    "photos": [],
    "summary": "Özet",
    "history": "Tarihçe",
    "culturalNote": "",
    "address": "Fevzipaşa / Çanakkale",
    "sources": []
  },
  {
    "id": "tifli_camii",
    "stopNumber": 10,
    "name": "Tıflı Camii",
    "subtitle": "II. Abdülhamid Dönemi Camii",
    "category": "mosque",
    "era": "ottoman",
    "yearLabel": "1889",
    "latitude": 40.1525,
    "longitude": 26.4120,
    "symbolType": "mosque",
    "imageFolder": "",
    "photos": [],
    "summary": "Özet",
    "history": "Tarihçe",
    "culturalNote": "",
    "address": "Fevzipaşa / Çanakkale",
    "sources": []
  },
  {
    "id": "madam_hettie_konagi",
    "stopNumber": 15,
    "name": "Madam Hettie Konağı",
    "subtitle": "Tarihî Sahil Konağı",
    "category": "civilStructure",
    "era": "ottoman",
    "yearLabel": "1902",
    "latitude": 40.1540,
    "longitude": 26.4040,
    "symbolType": "castle",
    "imageFolder": "",
    "photos": [],
    "summary": "Özet",
    "history": "Tarihçe",
    "culturalNote": "",
    "address": "Kordon / Çanakkale",
    "sources": []
  },
  {
    "id": "yesilbas_dede_turbesi",
    "stopNumber": 18,
    "name": "Yeşilbaş Dede Türbesi",
    "subtitle": "Tarihî Açık Türbe",
    "category": "cemetery",
    "era": "ottoman",
    "yearLabel": "19. yy",
    "latitude": 40.1490,
    "longitude": 26.4105,
    "symbolType": "mosque",
    "imageFolder": "",
    "photos": [],
    "summary": "Özet",
    "history": "Tarihçe",
    "culturalNote": "",
    "address": "Merkez / Çanakkale",
    "sources": []
  }
]
''';

      final mockClient = MockClient((request) async {
        return http.Response.bytes(
          utf8.encode(multiCategoryResponse),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      });

      final apiService = PlacesApiService(
        baseUrl: 'http://localhost:5240',
        client: mockClient,
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: MapHomeScreen(
            enableNetworkTiles: false,
            apiService: apiService,
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Sol dikey panelde yalnızca veride durağı bulunan kategoriler + Tümü görünmeli
      expect(find.text('Kategoriler'), findsOneWidget);
      expect(find.text('Tümü'), findsOneWidget);
      const presentCategories = {
        PlaceCategory.monument,
        PlaceCategory.mosque,
        PlaceCategory.churchSynagogue,
        PlaceCategory.civilStructure,
        PlaceCategory.cemetery,
      };
      for (final category in PlaceCategory.values) {
        if (presentCategories.contains(category)) {
          expect(find.text(category.label), findsOneWidget);
        } else {
          expect(find.text(category.label), findsNothing);
        }
      }

      // "Camiler" seçildiğinde yalnızca 3 cami kalmalı ve kendi içinde 1-2-3 sıralanmalı
      await tester.tap(find.byKey(const ValueKey('category_filter_mosque')));
      await tester.pumpAndSettle();

      expect(find.text('Kendi içinde 1–3 sıralı'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('place_marker_truva_ati')),
        findsNothing,
      );
      expect(
        find.byKey(const ValueKey('place_marker_ermeni_kilisesi')),
        findsNothing,
      );

      final yaliMarker = find.byKey(const ValueKey('place_marker_yali_camii'));
      final fatihMarker =
          find.byKey(const ValueKey('place_marker_fatih_camii'));
      final tifliMarker =
          find.byKey(const ValueKey('place_marker_tifli_camii'));
      expect(yaliMarker, findsOneWidget);
      expect(fatihMarker, findsOneWidget);
      expect(tifliMarker, findsOneWidget);

      // Harita pin rozetlerinde genel sıra (3, 6, 10) yerine kategori içi sıra (1, 2, 3) görünmeli
      expect(
        find.descendant(of: yaliMarker, matching: find.text('1')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: fatihMarker, matching: find.text('2')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: tifliMarker, matching: find.text('3')),
        findsOneWidget,
      );

      // 2. sıradaki Fatih Camii'ne (genel durak 6) tıklanınca detay panelinde "Durak 2" görünmeli
      await tester.tap(fatihMarker);
      await tester.pumpAndSettle();
      expect(find.text('Durak 2'), findsOneWidget);

      // Sonraki Durak -> Tıflı Camii (genel durak 10) "Durak 3" olarak açılmalı
      await tester.tap(find.text('Sonraki Durak'));
      await tester.pumpAndSettle();
      expect(find.text('Durak 3'), findsOneWidget);
      expect(find.text('Tıflı Camii'), findsAtLeastNWidgets(1));

      // "Kilise & Sinagog" seçilince sunucuda monument gelen Ermeni Kilisesi otomatik eşlenip Durak 1 olarak görünmeli
      await tester.tap(
        find.byKey(const ValueKey('category_filter_churchSynagogue')),
      );
      await tester.pumpAndSettle();

      final churchMarker =
          find.byKey(const ValueKey('place_marker_ermeni_kilisesi'));
      expect(churchMarker, findsOneWidget);
      expect(
        find.descendant(of: churchMarker, matching: find.text('1')),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('place_marker_yali_camii')), findsNothing);

      // Sol panel daraltılıp tekrar açılabilmeli
      await tester.tap(find.byKey(const ValueKey('category_sidebar_toggle')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('category_filter_mosque')), findsNothing);

      await tester.tap(find.byKey(const ValueKey('category_sidebar_toggle')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('category_filter_mosque')),
        findsOneWidget,
      );

      // "Tümü" seçilince genel durak numaralarına (örn. Fatih Camii = 6) geri dönülmeli
      await tester.tap(find.byKey(const ValueKey('category_filter_all')));
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('place_marker_fatih_camii')),
          matching: find.text('6'),
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'Ana menüdeki Çevreyi Keşfet butonu en yakın tarihî konumları bulur ve haritada açar',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      const placesResponse = '''
[
  {
    "id": "truva_ati",
    "stopNumber": 1,
    "name": "Truva Atı",
    "subtitle": "Kordon Boyu",
    "category": "monument",
    "era": "antiquity",
    "yearLabel": "2004",
    "latitude": 40.1534,
    "longitude": 26.4087,
    "symbolType": "trojanHorse",
    "imageFolder": "",
    "photos": [],
    "summary": "Dev tahta at heykeli.",
    "history": "Tarihçe",
    "culturalNote": "",
    "address": "Kordon / Çanakkale",
    "sources": []
  },
  {
    "id": "saat_kulesi",
    "stopNumber": 2,
    "name": "Çanakkale Saat Kulesi",
    "subtitle": "İskele Meydanı",
    "category": "clockTower",
    "era": "ottoman",
    "yearLabel": "1897",
    "latitude": 40.149612,
    "longitude": 26.402049,
    "symbolType": "clockTower",
    "imageFolder": "",
    "photos": [],
    "summary": "1897 tarihli saat kulesi.",
    "history": "Tarihçe",
    "culturalNote": "",
    "address": "İskele / Çanakkale",
    "sources": []
  },
  {
    "id": "yali_camii",
    "stopNumber": 3,
    "name": "Yalı Camii",
    "subtitle": "Tarihî Merkez",
    "category": "mosque",
    "era": "ottoman",
    "yearLabel": "1854",
    "latitude": 40.14896,
    "longitude": 26.40238,
    "symbolType": "mosque",
    "imageFolder": "",
    "photos": [],
    "summary": "19. yüzyıl Osmanlı camii.",
    "history": "Tarihçe",
    "culturalNote": "",
    "address": "Kemalpaşa / Çanakkale",
    "sources": []
  },
  {
    "id": "nara_kalesi",
    "stopNumber": 4,
    "name": "Nara Kalesi",
    "subtitle": "Nara Burnu",
    "category": "castle",
    "era": "ottoman",
    "yearLabel": "1807",
    "latitude": 40.1955,
    "longitude": 26.4088,
    "symbolType": "castle",
    "imageFolder": "",
    "photos": [],
    "summary": "Boğaz savunma kalesi.",
    "history": "Tarihçe",
    "culturalNote": "",
    "address": "Nara / Çanakkale",
    "sources": []
  }
]
''';

      final mockClient = MockClient((request) async {
        return http.Response.bytes(
          utf8.encode(placesResponse),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      });

      final apiService = PlacesApiService(
        baseUrl: 'http://localhost:5240',
        client: mockClient,
      );

      // Saat Kulesi'ne çok yakın bir konum ver (en yakın: Saat Kulesi, 2.: Yalı Camii, 3.: Truva Atı)
      final mockLocationService = LocationService(
        positionProvider: () async => const LatLng(40.1497, 26.4021),
      );

      await tester.pumpWidget(
        AdimAdimCanakkaleApp(
          enableNetworkTiles: false,
          placesApiService: apiService,
          locationService: mockLocationService,
        ),
      );
      await tester.pumpAndSettle();

      final exploreNearbyBtn =
          find.byKey(const ValueKey('menu_explore_nearby_button'));
      expect(exploreNearbyBtn, findsOneWidget);
      expect(
        find.descendant(
          of: exploreNearbyBtn,
          matching: find.text('Çevreni keşfet'),
        ),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('navbar_link_map')), findsOneWidget);
      expect(find.byKey(const ValueKey('navbar_link_nearby')), findsOneWidget);
      expect(find.byKey(const ValueKey('navbar_link_route')), findsOneWidget);
      expect(
        find.byKey(const ValueKey('navbar_link_directory')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('school_about_project_button')),
        findsOneWidget,
      );

      await tester.tap(exploreNearbyBtn);
      await tester.pumpAndSettle();

      // Diyalogda en yakın 3 konum görünmeli, çok uzaktaki 4. konum (Nara Kalesi) görünmemeli
      final nearbyDialog = find.byType(Dialog);
      expect(nearbyDialog, findsOneWidget);
      expect(
        find.descendant(of: nearbyDialog, matching: find.text('EN YAKIN KONUM')),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: nearbyDialog,
          matching: find.text('Çanakkale Saat Kulesi'),
        ),
        findsAtLeastNWidgets(1),
      );
      expect(
        find.descendant(of: nearbyDialog, matching: find.text('Yalı Camii')),
        findsAtLeastNWidgets(1),
      );
      expect(
        find.descendant(of: nearbyDialog, matching: find.text('Truva Atı')),
        findsAtLeastNWidgets(1),
      );
      expect(
        find.descendant(of: nearbyDialog, matching: find.text('Nara Kalesi')),
        findsNothing,
      );

      // Haritada Göster -> haritayı açıp Saat Kulesi detayını ve kullanıcı konum işaretçisini göstermeli
      await tester.tap(find.byKey(const ValueKey('nearby_show_closest_on_map')));
      await tester.pumpAndSettle();

      expect(find.text('1897 tarihli saat kulesi.'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('user_location_marker')),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'Çevreyi Keşfet konum hatasında Çanakkale Merkez\'den Hesapla seçeneğini sunar',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final mockClient = MockClient((request) async {
        return http.Response.bytes(
          utf8.encode(_sampleApiResponse),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      });

      final apiService = PlacesApiService(
        baseUrl: 'http://localhost:5240',
        client: mockClient,
      );

      final failingLocationService = LocationService(
        positionProvider: () async =>
            throw const LocationLookupException('Konum izni verilmedi.'),
      );

      await tester.pumpWidget(
        AdimAdimCanakkaleApp(
          enableNetworkTiles: false,
          placesApiService: apiService,
          locationService: failingLocationService,
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('menu_explore_nearby_button')));
      await tester.pumpAndSettle();

      expect(find.text('Konum Bilgisine Ulaşılamadı'), findsOneWidget);
      expect(find.text('Çanakkale Merkez\'den Hesapla'), findsOneWidget);

      await tester.tap(find.text('Çanakkale Merkez\'den Hesapla'));
      await tester.pumpAndSettle();

      expect(find.text('EN YAKIN KONUM'), findsOneWidget);
      expect(find.text('Çanakkale Saat Kulesi'), findsAtLeastNWidgets(1));
    },
  );

  test(
    'WalkingRouteService sokak geometrisini çözümler, önbellekler ve hata durumunda yedek döner',
    () async {
      var requestCount = 0;
      final mockClient = MockClient((request) async {
        requestCount++;
        expect(request.url.queryParameters['geometries'], 'geojson');
        return http.Response(
          jsonEncode({
            'code': 'Ok',
            'routes': [
              {
                'distance': 759.2,
                'duration': 607.5,
                'geometry': {
                  'type': 'LineString',
                  'coordinates': [
                    [26.4087, 40.1534],
                    [26.4060, 40.1520],
                    [26.4035, 40.1506],
                    [26.402049, 40.149612],
                  ],
                },
              },
            ],
          }),
          200,
        );
      });

      final service = WalkingRouteService(client: mockClient);
      const waypoints = [
        LatLng(40.1534, 26.4087),
        LatLng(40.149612, 26.402049),
      ];

      final first = await service.fetchWalkingRoute(waypoints);
      expect(first.isStreetSnapped, isTrue);
      expect(first.points.length, 4);
      expect(first.distanceMeters, closeTo(759.2, 0.1));
      expect(requestCount, 1);

      // İkinci çağrı önbellekten dönmeli (ek ağ isteği yapılmamalı)
      final second = await service.fetchWalkingRoute(waypoints);
      expect(second.points.length, 4);
      expect(requestCount, 1);

      // Sunucu hatasında düz bağlantı yedeği dönmeli
      final failingService = WalkingRouteService(
        client: MockClient((_) async => http.Response('Error', 503)),
      );
      final fallback = await failingService.fetchWalkingRoute(waypoints);
      expect(fallback.isStreetSnapped, isFalse);
      expect(fallback.points.length, 2);
    },
  );

  testWidgets(
    'MapHomeScreen rota çizgisinde kuş uçuşu yerine yaya sokak geometrisini çizer',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final placesClient = MockClient((request) async {
        return http.Response.bytes(
          utf8.encode(_sampleApiResponse),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      });

      final routingClient = MockClient((request) async {
        return http.Response(
          jsonEncode({
            'code': 'Ok',
            'routes': [
              {
                'distance': 810.0,
                'duration': 620.0,
                'geometry': {
                  'type': 'LineString',
                  'coordinates': [
                    [26.4087, 40.1534],
                    [26.4071, 40.1528],
                    [26.4050, 40.1516],
                    [26.4032, 40.1504],
                    [26.402049, 40.149612],
                  ],
                },
              },
            ],
          }),
          200,
        );
      });

      final apiService = PlacesApiService(
        baseUrl: 'http://localhost:5240',
        client: placesClient,
      );
      final walkingRouteService = WalkingRouteService(client: routingClient);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: MapHomeScreen(
            enableNetworkTiles: false,
            apiService: apiService,
            walkingRouteService: walkingRouteService,
          ),
        ),
      );
      await tester.pumpAndSettle();

      final polylineLayer =
          tester.widget<PolylineLayer>(find.byType(PolylineLayer));
      expect(polylineLayer.polylines.length, 1);
      // 2 durak olmasına rağmen sokak kıvrımlarıyla 5 noktalı rota çizilmeli
      expect(polylineLayer.polylines.first.points.length, 5);
    },
  );
}
