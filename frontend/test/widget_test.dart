import 'dart:convert';
import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frontend/main.dart';
import 'package:frontend/models/historical_place.dart';
import 'package:frontend/screens/map_home_screen.dart';
import 'package:frontend/services/places_api_service.dart';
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

      // Açılışta doğrudan Ana Menü, istatistik şeridi ve tarihî yerler vitrini görünmeli
      expect(find.textContaining('Adım Adım Çanakkale'), findsOneWidget);
      expect(find.text('Haritayı Keşfet'), findsOneWidget);
      expect(find.text('Adım Adım Rota Başlat'), findsOneWidget);
      expect(find.text('Tarihî Duraklar'), findsOneWidget);
      expect(find.text('Proje Hakkında'), findsOneWidget);
      expect(find.text('Tarihî yapı'), findsOneWidget);
      expect(find.text('Restore edilmiş yapı'), findsOneWidget);
      expect(find.text('Farklı konum bölgesi'), findsOneWidget);
      expect(find.text('Çanakkale\'nin Tarihî Yerleri'), findsOneWidget);

      // Haritayı Keşfet kartına tıklayınca harita açılmalı, Konum Ekle varsayılan olarak gizli olmalı
      await tester.ensureVisible(find.text('Haritayı Keşfet'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Haritayı Keşfet'));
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

      // Sonraki durağa (Saat Kulesi) geçince Eski arşiv görseli görünmeli
      await tester.tap(find.text('Sonraki Durak'));
      await tester.pumpAndSettle();
      expect(find.text('Eski (1)'), findsOneWidget);
      expect(find.text('Yeni (0)'), findsOneWidget);
      expect(find.text('Eski • Arşiv'), findsOneWidget);

      // Uydu <-> Sokak Haritası geçişi çalışmalı
      expect(find.text('Uydu Görüntüsü: Esri World Imagery'), findsOneWidget);
      await tester.tap(find.text('Sokak Haritası'));
      await tester.pumpAndSettle();
      expect(
        find.text('Harita Verisi: © OpenStreetMap katkıda bulunanlar'),
        findsOneWidget,
      );

      // Ana Menüye Dön butonu ile tekrar menüye dönülebilmeli
      await tester.tap(find.byTooltip('Ana Menüye Dön'));
      await tester.pumpAndSettle();
      expect(find.text('Haritayı Keşfet'), findsOneWidget);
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
      await tester.tap(find.text('Haritayı Şimdi Aç'));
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
    'Ana sayfa tarihî yerler vitrini 3 kart gösterir ve sağ/sol oklarla sayfa değiştirir',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final places = List.generate(
        5,
        (i) => HistoricalPlace(
          id: 'place_${i + 1}',
          stopNumber: i + 1,
          name: 'Tarihî Durak ${i + 1}',
          subtitle: 'Alt başlık',
          category: PlaceCategory.mosque,
          era: HistoricalEra.ottoman,
          yearLabel: '${1850 + i}',
          coordinates: LatLng(40.15 + i * 0.001, 26.40),
          symbolType: PlaceSymbolType.mosque,
          imageFolder: '',
          photos: const [],
          summary: 'Kısa özet ${i + 1}',
          history: '',
          culturalNote: '',
          address: 'Merkez / Çanakkale',
          sources: const [],
        ),
      );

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
                onSelectPlace: (_) {},
                onOpenAllOnMap: () {},
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // İlk sayfada yalnızca ilk 3 kart görünmeli
      expect(find.text('Tarihî Durak 1'), findsOneWidget);
      expect(find.text('Tarihî Durak 2'), findsOneWidget);
      expect(find.text('Tarihî Durak 3'), findsOneWidget);
      expect(find.text('Tarihî Durak 4'), findsNothing);
      expect(find.text('1–3 / 5'), findsOneWidget);

      // Sağ ok ile sonraki sayfaya geç -> 4 ve 5 görünmeli
      await tester.tap(find.byTooltip('Sonraki 3 durak'));
      await tester.pumpAndSettle();
      expect(find.text('Tarihî Durak 4'), findsOneWidget);
      expect(find.text('Tarihî Durak 5'), findsOneWidget);
      expect(find.text('Tarihî Durak 1'), findsNothing);
      expect(find.text('4–5 / 5'), findsOneWidget);

      // Sol ok ile önceki 3 karta dön
      await tester.tap(find.byTooltip('Önceki 3 durak'));
      await tester.pumpAndSettle();
      expect(find.text('Tarihî Durak 1'), findsOneWidget);
      expect(find.text('Tarihî Durak 3'), findsOneWidget);
      expect(find.text('Tarihî Durak 4'), findsNothing);
    },
  );
}
