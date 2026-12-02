import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frontend/main.dart';
import 'package:frontend/services/places_api_service.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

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
  testWidgets(
    'Adım Adım Çanakkale haritası sunucudan verileri çeker ve sembol detayı görüntülenir',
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

      // Başlık ve sunucudan gelen harita sembolleri ekranda olmalı
      expect(find.text('Adım Adım Çanakkale'), findsOneWidget);
      expect(find.text('Truva Atı'), findsOneWidget);
      expect(find.text('Çanakkale Saat Kulesi'), findsOneWidget);

      // Truva Atı sembolüne tıklandığında detay paneli açılmalı
      await tester.tap(find.text('Truva Atı'));
      await tester.pumpAndSettle();

      expect(find.text('Tarihçe'), findsOneWidget);
      expect(find.text('Sosyal ve Kültürel Önemi'), findsOneWidget);
      expect(find.text('Sonraki Durak'), findsOneWidget);

      // Uydu <-> Sokak Haritası geçişi çalışmalı
      expect(find.text('Uydu Görüntüsü: Esri World Imagery'), findsOneWidget);
      await tester.tap(find.text('Sokak Haritası'));
      await tester.pumpAndSettle();
      expect(
        find.text('Harita Verisi: © OpenStreetMap katkıda bulunanlar'),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'Sunucu hatasında hata mesajı gösterilir ve Tekrar Dene ile veri yüklenir',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      var attempts = 0;
      final mockClient = MockClient((request) async {
        attempts++;
        if (attempts == 1) {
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

      expect(find.text('Durak Verileri Alınamadı'), findsOneWidget);
      expect(find.text('Tekrar Dene'), findsOneWidget);

      await tester.tap(find.text('Tekrar Dene'));
      await tester.pumpAndSettle();

      expect(find.text('Truva Atı'), findsOneWidget);
      expect(find.text('Çanakkale Saat Kulesi'), findsOneWidget);
    },
  );
}
