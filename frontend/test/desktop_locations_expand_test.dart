import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frontend/main.dart';
import 'package:frontend/services/places_api_service.dart';
import 'package:frontend/widgets/desktop_home_content.dart';
import 'package:frontend/widgets/home_editorial_sections.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

String _buildSamplePlacesJson(int count) {
  final list = List.generate(count, (i) {
    final num = i + 1;
    return {
      'id': 'place_$num',
      'stopNumber': num,
      'name': 'Tarihî Durak $num',
      'subtitle': 'Alt Başlık $num',
      'category': i.isEven ? 'monument' : 'mosque',
      'era': 'ottoman',
      'yearLabel': '${1850 + num}',
      'latitude': 40.15 + num * 0.001,
      'longitude': 26.40 + num * 0.001,
      'symbolType': 'clockTower',
      'imageFolder': 'assets/images/saat_kulesi/',
      'photos': [
        {
          'assetPath': 'assets/images/saat_kulesi/1.jpg',
          'caption': 'Kapak $num',
        },
      ],
      'summary': 'Özet $num',
      'history': 'Tarihçe $num',
      'culturalNote': 'Not $num',
      'address': 'Merkez / Çanakkale',
      'sources': ['Test Kaynağı'],
    };
  });
  return jsonEncode(list);
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets(
    'Daha Fazla 2. satırdan başlar, tıklanınca Hero ve alt bölümler gizlenir, arama çubuğu beyaz alana iner',
    (WidgetTester tester) async {
      // 1280px genişlikte padding sonrası 1216px -> crossAxisCount = 4
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final payload = _buildSamplePlacesJson(9);
      final mockClient = MockClient((request) async {
        return http.Response.bytes(
          utf8.encode(payload),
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

      // 1. Daraltılmış durumda: 1 tam satır (4 kart) + 2. satır önizlemesinde "Daha Fazla"
      expect(
        find.byKey(const ValueKey('desktop_locations_collapsed')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('desktop_locations_show_more_button')),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('desktop_place_card_place_4')), findsOneWidget);
      expect(find.byKey(const ValueKey('desktop_place_card_place_5')), findsNothing);

      // Hero ve alt editöryal içerik görünür, arama çubuğu Hero alt sınırında (top == 390 - 26)
      expect(find.byKey(const ValueKey('desktop_hero_section')), findsOneWidget);
      expect(find.byType(HomeEditorialContent), findsOneWidget);
      final collapsedHomeTop =
          tester.getTopLeft(find.byType(DesktopHomeContent)).dy;
      final collapsedSearchTop = tester
          .getTopLeft(find.byKey(const ValueKey('desktop_floating_search_wrapper')))
          .dy;
      expect(collapsedSearchTop - collapsedHomeTop, closeTo(364.0, 1.0));

      // Başlangıçta kategoriler kapalı olmalı
      expect(find.text('Tümü'), findsNothing);

      // 2. "Daha Fazla"ya tıklamadan önce sayfayı biraz aşağı kaydır (örn. 240px)
      final scrollableState = tester.state<ScrollableState>(
        find.byType(Scrollable).first,
      );
      scrollableState.position.jumpTo(240.0);
      await tester.pumpAndSettle();
      expect(scrollableState.position.pixels, closeTo(240.0, 1.0));

      // "Daha Fazla"ya tıkla ve ara karede butonun aşağı doğru kaydığını doğrula
      final showMoreFinder = find.byKey(
        const ValueKey('desktop_locations_show_more_button'),
      );
      await tester.ensureVisible(showMoreFinder);
      final offsetBeforeExpand = scrollableState.position.pixels;
      expect(offsetBeforeExpand, greaterThan(100.0));
      final initialButtonTop = tester.getTopLeft(showMoreFinder).dy;
      await tester.tap(showMoreFinder);

      // Animasyon ortasında (180ms) butonun aşağı doğru hareket etmiş olması gerekir
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 180));
      final midMoreButton = find.text('Daha Fazla');
      expect(midMoreButton, findsOneWidget);
      final midButtonTop = tester.getTopLeft(midMoreButton).dy;
      expect(midButtonTop, greaterThan(initialButtonTop));

      await tester.pumpAndSettle();
      expect(scrollableState.position.pixels, closeTo(0.0, 1.0));

      // "Daha Fazla"ya basınca kategoriler de açılmış olmalı
      expect(find.text('Tümü'), findsOneWidget);

      // Hero kapanmış, alt editöryal içerik gizlenmiş, tüm 9 durak listelenmiş olmalı
      expect(find.byKey(const ValueKey('desktop_hero_section')), findsNothing);
      expect(find.byType(HomeEditorialContent), findsNothing);
      expect(
        find.byKey(const ValueKey('desktop_locations_expanded')),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('desktop_place_card_place_9')), findsOneWidget);
      expect(
        find.byKey(const ValueKey('desktop_locations_show_less_button')),
        findsOneWidget,
      );

      // Arama çubuğu tamamen beyaz bölüm içinde (üstten 24px boşlukla)
      final expandedHomeTop =
          tester.getTopLeft(find.byType(DesktopHomeContent)).dy;
      final expandedSearchTop = tester
          .getTopLeft(find.byKey(const ValueKey('desktop_floating_search_wrapper')))
          .dy;
      expect(expandedSearchTop - expandedHomeTop, closeTo(24.0, 1.0));

      // 3. Genişletilmiş modda 0 sonuç veren arama yapılsa bile "Daha Az Göster" erişilebilir kalmalı
      await tester.enterText(
        find.byKey(const ValueKey('desktop_home_search_field')),
        'eslesmeyen-arama-terimi',
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('desktop_locations_show_less_button')),
        findsOneWidget,
      );

      // 4. Aramayı temizlemeden "Daha Az Göster"e tıkla -> Hero ve alt bölümler geri dönmeli,
      //    ve kaydırma konumu sitenin en tepesine (0) değil "Daha Fazla"ya tıklandığı konuma dönmeli
      await tester.ensureVisible(
        find.byKey(const ValueKey('desktop_locations_show_less_button')),
      );
      await tester.tap(
        find.byKey(const ValueKey('desktop_locations_show_less_button')),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('desktop_hero_section')), findsOneWidget);
      expect(find.byType(HomeEditorialContent), findsOneWidget);
      expect(
        scrollableState.position.pixels,
        closeTo(offsetBeforeExpand, 1.0),
      );
      // Başta kapalı olduğu için "Daha Az Göster"e basınca kategoriler de kapanmalı
      expect(find.text('Tümü'), findsNothing);

      // 5. Kategorileri önceden manuel aç -> "Daha Fazla" -> "Daha Az Göster" sonrası açık kalmalı
      await tester.enterText(
        find.byKey(const ValueKey('desktop_home_search_field')),
        '',
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey('desktop_categories_toggle_button')),
      );
      await tester.pumpAndSettle();
      expect(find.text('Tümü'), findsOneWidget);

      await tester.ensureVisible(
        find.byKey(const ValueKey('desktop_locations_show_more_button')),
      );
      await tester.tap(
        find.byKey(const ValueKey('desktop_locations_show_more_button')),
      );
      await tester.pumpAndSettle();
      expect(find.text('Tümü'), findsOneWidget);

      await tester.ensureVisible(
        find.byKey(const ValueKey('desktop_locations_show_less_button')),
      );
      await tester.tap(
        find.byKey(const ValueKey('desktop_locations_show_less_button')),
      );
      await tester.pumpAndSettle();
      expect(find.text('Tümü'), findsOneWidget);

      // 6. Üst menüdeki "Duraklar" (navbar_link_directory) eski diyaloğu açmak yerine
      //    doğrudan genişletilmiş Duraklar görünümünü açmalı
      await tester.tap(find.byKey(const ValueKey('navbar_link_directory')));
      await tester.pumpAndSettle();

      expect(find.byType(Dialog), findsNothing);
      expect(find.byKey(const ValueKey('desktop_hero_section')), findsNothing);
      expect(find.byType(HomeEditorialContent), findsNothing);
      expect(
        find.byKey(const ValueKey('desktop_locations_expanded')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('desktop_locations_show_less_button')),
        findsOneWidget,
      );

      // 7. Genişletilmiş görünüm açıkken tekrar "Duraklar"a basınca menü kapanmalı
      await tester.tap(find.byKey(const ValueKey('navbar_link_directory')));
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('desktop_hero_section')), findsOneWidget);
      expect(find.byType(HomeEditorialContent), findsOneWidget);
      expect(
        find.byKey(const ValueKey('desktop_locations_collapsed')),
        findsOneWidget,
      );
    },
  );
}
