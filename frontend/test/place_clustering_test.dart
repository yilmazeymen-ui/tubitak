import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frontend/models/historical_place.dart';
import 'package:frontend/screens/mobile/mobile_map_tab.dart';
import 'package:frontend/screens/mobile/mobile_place_bottom_sheet.dart';
import 'package:frontend/utils/place_clustering.dart';
import 'package:latlong2/latlong.dart';

HistoricalPlace _makePlace(
  int index,
  double lat,
  double lng,
) {
  final categories = PlaceCategory.values;
  final symbols = PlaceSymbolType.values;
  return HistoricalPlace(
    id: 'p_$index',
    stopNumber: index + 1,
    name: 'Durak ${index + 1}',
    subtitle: 'Alt başlık',
    category: categories[index % categories.length],
    era: HistoricalEra.ottoman,
    yearLabel: '1900',
    coordinates: LatLng(lat, lng),
    symbolType: symbols[index % symbols.length],
    imageFolder: '',
    photos: const [],
    summary: '',
    history: '',
    culturalNote: '',
    address: '',
    sources: const [],
  );
}

/// Önceki referans O(k³) kümeleme algoritması — optimizasyonun sonuçları
/// birebir koruduğunu doğrulamak için kullanılır.
List<List<String>> _referenceClusterIds(
  List<HistoricalPlace> places,
  double zoom,
) {
  final radius = PlaceClusterer.effectiveRadiusForZoom(zoom);
  final radiusSq = radius * radius;
  final scale = 256.0 * math.pow(2.0, zoom);

  ({double x, double y}) project(LatLng point) {
    final clampedLat = point.latitude.clamp(-85.05112878, 85.05112878);
    final latRad = clampedLat * math.pi / 180.0;
    final x = ((point.longitude + 180.0) / 360.0) * scale;
    final y = (1.0 -
            math.log(math.tan(latRad) + 1.0 / math.cos(latRad)) / math.pi) /
        2.0 *
        scale;
    return (x: x, y: y);
  }

  double distSq(double x1, double y1, double x2, double y2) {
    final dx = x1 - x2;
    final dy = y1 - y2;
    return dx * dx + dy * dy;
  }

  final buckets = <({List<HistoricalPlace> places, double sumX, double sumY})>[];
  for (final place in places) {
    final px = project(place.coordinates);
    var nearestIdx = -1;
    var nearestDistSq = double.infinity;
    for (var i = 0; i < buckets.length; i++) {
      final b = buckets[i];
      final d = distSq(
        px.x,
        px.y,
        b.sumX / b.places.length,
        b.sumY / b.places.length,
      );
      if (d <= radiusSq && d < nearestDistSq) {
        nearestIdx = i;
        nearestDistSq = d;
      }
    }
    if (nearestIdx >= 0) {
      final b = buckets[nearestIdx];
      b.places.add(place);
      buckets[nearestIdx] = (
        places: b.places,
        sumX: b.sumX + px.x,
        sumY: b.sumY + px.y,
      );
    } else {
      buckets.add((places: [place], sumX: px.x, sumY: px.y));
    }
  }

  final mergeRadiusSq = (radius * 0.85) * (radius * 0.85);
  var mergedAny = true;
  while (mergedAny && buckets.length > 1) {
    mergedAny = false;
    for (var i = 0; i < buckets.length && !mergedAny; i++) {
      for (var j = i + 1; j < buckets.length; j++) {
        final a = buckets[i];
        final b = buckets[j];
        final d = distSq(
          a.sumX / a.places.length,
          a.sumY / a.places.length,
          b.sumX / b.places.length,
          b.sumY / b.places.length,
        );
        if (d <= mergeRadiusSq) {
          a.places.addAll(b.places);
          buckets[i] = (
            places: a.places,
            sumX: a.sumX + b.sumX,
            sumY: a.sumY + b.sumY,
          );
          buckets.removeAt(j);
          mergedAny = true;
          break;
        }
      }
    }
  }

  return buckets.map((b) {
    b.places.sort((a, c) => a.stopNumber.compareTo(c.stopNumber));
    return b.places.map((p) => p.id).toList();
  }).toList();
}

void main() {
  test(
    'PlaceClusterer 300 rastgele durakta referans algoritma ile birebir aynı kümeleri üretir',
    () {
      final rng = math.Random(42);
      final places = List.generate(300, (i) {
        final lat = 40.12 + rng.nextDouble() * 0.06;
        final lng = 26.38 + rng.nextDouble() * 0.06;
        return _makePlace(i, lat, lng);
      });

      for (final zoom in [12.0, 14.0, 15.5, 17.5, 18.5]) {
        final expected = _referenceClusterIds(places, zoom);
        final actual = PlaceClusterer.cluster(places: places, zoom: zoom);

        expect(actual.length, expected.length, reason: 'zoom=$zoom');
        for (var i = 0; i < actual.length; i++) {
          final actualIds = actual[i].places.map((p) => p.id).toList();
          expect(actualIds, expected[i], reason: 'zoom=$zoom cluster=$i');
          expect(actual[i].key, actualIds.join('_'));
        }
      }
    },
  );

  testWidgets(
    'MobileMapTab kamera kaydırma ve zoom değişiminde üst arama çubuğunu yeniden kurmaz',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final places = List.generate(
        20,
        (i) => _makePlace(i, 40.145 + (i % 5) * 0.002, 26.400 + (i ~/ 5) * 0.002),
      );

      await tester.pumpWidget(
        MaterialApp(
          home: MobileMapTab(
            places: places,
            isLoading: false,
            errorMessage: null,
            onRetry: () {},
            enableNetworkTiles: false,
          ),
        ),
      );
      await tester.pumpAndSettle();

      final searchFieldFinder =
          find.byKey(const ValueKey('mobile_map_search_field'));
      expect(searchFieldFinder, findsOneWidget);

      final searchElement = tester.element(searchFieldFinder);
      final initialSearchWidget = searchElement.widget;

      // Haritayı pan + zoom yap (hem kuantize seviye içinde hem seviyesini aşarak).
      final flutterMap = tester.widget<FlutterMap>(find.byType(FlutterMap));
      final controller = flutterMap.mapController!;

      // Küçük zoom değişimi (aynı 0.25 adımı içinde)
      controller.move(const LatLng(40.150, 26.405), 15.05);
      await tester.pump();

      // Büyük zoom değişimi (yeni 0.25 adımına geçiş → sadece MarkerLayer rebuild olmalı)
      controller.move(const LatLng(40.150, 26.405), 13.5);
      await tester.pump();

      // Üst arama çubuğu aynı widget örneğini korumalı (MobileMapTab.build çalışmadı).
      expect(
        identical(tester.element(searchFieldFinder).widget, initialSearchWidget),
        isTrue,
      );
    },
  );

  testWidgets(
    'MobileMapTab detay sheet yüksekliği kısa ve uzun telefon ekranlarında tutarlı piksel boyutu korur',
    (WidgetTester tester) async {
      final places = [
        _makePlace(0, 40.1520, 26.4054),
        _makePlace(1, 40.1489, 26.4015),
      ];

      Future<double> measureInitialHeight(double height) async {
        tester.view.physicalSize = Size(390, height);
        tester.view.devicePixelRatio = 1.0;

        final mapKey = GlobalKey<MobileMapTabState>();
        await tester.pumpWidget(
          MaterialApp(
            home: MobileMapTab(
              key: mapKey,
              places: places,
              isLoading: false,
              errorMessage: null,
              onRetry: () {},
              enableNetworkTiles: false,
            ),
          ),
        );
        await tester.pumpAndSettle();

        mapKey.currentState!.focusPlace(places.first);
        await tester.pumpAndSettle();

        final sheetState = tester.state<MobilePlaceBottomSheetState>(
          find.byType(MobilePlaceBottomSheet),
        );
        return sheetState.currentHeight;
      }

      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final shortInitial = await measureInitialHeight(560);
      final tallInitial = await measureInitialHeight(780);

      expect(shortInitial, closeTo(300.0, 2.0));
      expect(tallInitial, closeTo(300.0, 2.0));
    },
  );

  testWidgets(
    'MobilePlaceBottomSheet tek parmakla 105px sınırını kopmadan geçer ve 3 bölge kuralına uyar',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final places = [
        _makePlace(0, 40.1520, 26.4054),
        _makePlace(1, 40.1489, 26.4015),
      ];

      final mapKey = GlobalKey<MobileMapTabState>();
      await tester.pumpWidget(
        MaterialApp(
          home: MobileMapTab(
            key: mapKey,
            places: places,
            isLoading: false,
            errorMessage: null,
            onRetry: () {},
            enableNetworkTiles: false,
          ),
        ),
      );
      await tester.pumpAndSettle();

      mapKey.currentState!.focusPlace(places.first);
      await tester.pumpAndSettle();

      final sheetFinder = find.byType(MobilePlaceBottomSheet);
      final handleFinder =
          find.byKey(const ValueKey('mobile_sheet_drag_handle'));
      expect(sheetFinder, findsOneWidget);
      expect(find.byKey(const ValueKey('mobile_map_layer_toggle')), findsNothing);

      final sheetState = tester.state<MobilePlaceBottomSheetState>(sheetFinder);
      expect(sheetState.currentHeight, closeTo(300.0, 2.0));

      // 1) Ortadan (~300px) 100px indirip bırak → arada kalmaz, en alt durak (98px, sadece Önceki/Sonraki) snap'lenir
      await tester.drag(handleFinder, const Offset(0, 100));
      await tester.pumpAndSettle();
      expect(sheetFinder, findsOneWidget);
      expect(sheetState.currentHeight, closeTo(98.0, 2.0));

      // 2) En alt duraktan (98px) 20px indirip kapatmadan bırak (78px >= 62px) → yine 98px'e snap'lenir
      await tester.drag(handleFinder, const Offset(0, 20));
      await tester.pumpAndSettle();
      expect(sheetFinder, findsOneWidget);
      expect(sheetState.currentHeight, closeTo(98.0, 2.0));

      // 3) Tek parmakla kesintisiz sürükleme: 94px -> 40px (kapanma sınırını geç!)
      //    -> parmağı kaldırmadan 260px'e çıkar → jest kopmamalı, bırakınca orta durak (300px) snap'lenmeli
      final startPos = tester.getCenter(handleFinder);
      final gesture = await tester.startGesture(startPos);
      await gesture.moveBy(const Offset(0, 27)); // ~67px
      await tester.pump();
      await gesture.moveBy(const Offset(0, 27)); // ~40px
      await tester.pump();
      expect(sheetState.currentHeight, lessThan(50.0));

      await gesture.moveBy(const Offset(0, -220)); // ~260px
      await tester.pump();
      expect(sheetState.currentHeight, greaterThan(230.0));
      await gesture.up();
      await tester.pumpAndSettle();
      expect(sheetFinder, findsOneWidget);
      expect(sheetState.currentHeight, closeTo(300.0, 2.0));

      // 3b) Ortadan (300px) 80px yukarı çekince en üste (%92),
      //     en üstten sadece 80px aşağı çekince doğrudan ortaya (300px) inmeli
      await tester.drag(handleFinder, const Offset(0, -80));
      await tester.pumpAndSettle();
      expect(sheetState.currentHeight, closeTo(844 * 0.92, 2.0));

      await tester.drag(handleFinder, const Offset(0, 80));
      await tester.pumpAndSettle();
      expect(sheetState.currentHeight, closeTo(300.0, 2.0));

      // 4) Eşik altına (< 60px) çekip bırak → kapanmalı ve seçim kalkmalı
      await tester.drag(handleFinder, const Offset(0, 260));
      await tester.pumpAndSettle();

      expect(sheetFinder, findsNothing);
      expect(
        find.byKey(const ValueKey('mobile_map_layer_toggle')),
        findsOneWidget,
      );
    },
  );
}
