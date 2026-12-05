import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frontend/models/historical_place.dart';
import 'package:frontend/screens/ar/ar_camera_screen.dart';
import 'package:frontend/screens/ar/ar_test_menu_screen.dart';
import 'package:frontend/services/location_service.dart';
import 'package:frontend/theme/app_theme.dart';
import 'package:frontend/utils/ar_math.dart';
import 'package:latlong2/latlong.dart';

HistoricalPlace _samplePlace({
  String id = 'saat_kulesi',
  int stopNumber = 2,
  String name = 'Çanakkale Saat Kulesi',
}) {
  return HistoricalPlace(
    id: id,
    stopNumber: stopNumber,
    name: name,
    subtitle: 'İskele Meydanı • Osmanlı Kent Anıtı',
    category: PlaceCategory.monument,
    era: HistoricalEra.ottoman,
    yearLabel: '1897',
    coordinates: const LatLng(40.149612, 26.402049),
    symbolType: PlaceSymbolType.clockTower,
    imageFolder: 'assets/images/saat_kulesi/',
    photos: const [
      PlacePhoto(
        assetPath: 'assets/images/saat_kulesi/1.jpg',
        caption: '[Eski] 1900 başlarında Saat Kulesi',
      ),
    ],
    summary: 'II. Abdülhamid döneminde inşa edilen tarihî saat kulesi.',
    history: '1897 yılında Emili Vitalis bağışı ile yapılmıştır.',
    culturalNote: 'Çanakkale merkezinin buluşma noktasıdır.',
    address: 'Kemalpaşa Mah., Merkez / Çanakkale',
    sources: const ['Çanakkale İl Kültür ve Turizm Müdürlüğü'],
    arEnabled: true,
    arTriggerRadiusMeters: 150,
    arShortGuide: '1897 tarihli beş katlı Saat Kulesi karşınızda.',
  );
}

void main() {
  group('ArMath', () {
    test('calculates distance and northward bearing accurately', () {
      const target = LatLng(40.149612, 26.402049);
      final southPoint = ArMath.offsetPoint(
        target,
        distanceMeters: 50.0,
        bearingDegrees: 180.0,
      );

      final distance = ArMath.calculateDistanceMeters(southPoint, target);
      final bearing = ArMath.calculateBearingDegrees(southPoint, target);

      expect(distance, closeTo(50.0, 0.5));
      expect(bearing < 1.0 || bearing > 359.0, isTrue);
      expect(ArMath.cardinalDirectionLabel(bearing), 'K');
    });

    test('normalizes shortest relative angle across 0/360 wraparound', () {
      expect(ArMath.normalizeRelativeAngle(10, 350), closeTo(20.0, 0.001));
      expect(ArMath.normalizeRelativeAngle(350, 10), closeTo(-20.0, 0.001));
      expect(ArMath.normalizeRelativeAngle(90, 90), closeTo(0.0, 0.001));
    });

    test('returns expected turn instruction and horizontal projection', () {
      expect(ArMath.turnInstructionLabel(0), 'Tam karşınızda');
      expect(ArMath.turnInstructionLabel(25), 'Hafif sağa dönün');
      expect(ArMath.turnInstructionLabel(-90), 'Sola dönün');
      expect(ArMath.turnInstructionLabel(170), 'Arkanızda — geri dönün');

      expect(
        ArMath.projectHorizontalNormalized(30, horizontalFovDegrees: 60),
        closeTo(1.0, 0.001),
      );
      expect(
        ArMath.projectHorizontalNormalized(-15, horizontalFovDegrees: 60),
        closeTo(-0.5, 0.001),
      );
    });

    test('calculates elevation angle, accelerometer pitch, and vertical projection', () {
      // 1.5 m göz hizasından 12 m yükseklikteki ve 10 m uzaktaki hedef: atan2(10.5, 10) ≈ 46.4°
      final elev = ArMath.calculateElevationAngleDegrees(
        targetHeightMeters: 12.0,
        distanceMeters: 10.0,
      );
      expect(elev, closeTo(46.397, 0.05));

      // Dik tutulan telefon (uygun ufuk bakışı): ax=0, ay=9.8, az=0 => 0°
      expect(
        ArMath.calculatePitchFromAccelerometer(ax: 0, ay: 9.8, az: 0),
        closeTo(0.0, 0.01),
      );
      // Yukarı bakan kamera (az < 0) => pozitif pitch (+45°)
      expect(
        ArMath.calculatePitchFromAccelerometer(ax: 0, ay: 7.0, az: -7.0),
        closeTo(45.0, 0.01),
      );
      // Yere bakan kamera (az > 0) => negatif pitch (-45°)
      expect(
        ArMath.calculatePitchFromAccelerometer(ax: 0, ay: 7.0, az: 7.0),
        closeTo(-45.0, 0.01),
      );

      // Hedef üstte (+37°) ve vFOV=74° => üst kenar (-1.0)
      expect(
        ArMath.projectVerticalNormalized(37.0, verticalFovDegrees: 74.0),
        closeTo(-1.0, 0.001),
      );
      expect(ArMath.verticalInstructionLabel(20.0), 'Yukarı bakın');
      expect(ArMath.verticalInstructionLabel(-20.0), 'Aşağı bakın');
      expect(ArMath.verticalInstructionLabel(5.0), 'Dikey hizalı');
    });
  });

  group('AR UI Flow', () {
    testWidgets(
      'ArTestMenuScreen shows proximity banner on simulate and opens ArCameraScreen',
      (tester) async {
        final place = _samplePlace();

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.lightTheme,
            home: ArTestMenuScreen(
              places: [place],
              enableHardwareCamera: false,
            ),
          ),
        );

        expect(find.text('AR Deneme Menüsü'), findsOneWidget);
        expect(find.byKey(const ValueKey('ar_test_proximity_banner')),
            findsNothing);

        // Yakınlaşma simülasyonu başlatılınca AR Aç banner'ı görünmeli
        await tester.tap(find.byKey(const ValueKey('ar_simulate_saat_kulesi')));
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey('ar_test_proximity_banner')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('ar_proximity_open_camera_button')),
          findsOneWidget,
        );

        // AR Aç butonuna tıklayınca ArCameraScreen açılmalı
        await tester.tap(
          find.byKey(const ValueKey('ar_proximity_open_camera_button')),
        );
        await tester.pumpAndSettle();

        expect(find.byType(ArCameraScreen), findsOneWidget);
        expect(
          find.byKey(const ValueKey('ar_sim_panel_toggle')),
          findsOneWidget,
        );
        expect(find.byKey(const ValueKey('ar_time_window_toggle')),
            findsOneWidget);
      },
    );

    testWidgets(
      'ArCameraScreen aligns target card and toggles Zaman Penceresi',
      (tester) async {
        final place = _samplePlace();

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.lightTheme,
            home: ArCameraScreen(
              places: [place],
              initialPlace: place,
              simulationMode: true,
              initialSimulatedDistanceMeters: 35,
              enableHardwareCamera: false,
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Simülasyon kontrollerini aç ve Hedefe Çevir ile kartı ortala
        await tester.tap(find.byKey(const ValueKey('ar_sim_panel_toggle')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Hedefe Çevir'));
        await tester.pumpAndSettle();

        expect(find.text('Tam karşınızda'), findsOneWidget);
        expect(
          find.text('1897 tarihli beş katlı Saat Kulesi karşınızda.'),
          findsOneWidget,
        );

        // Zaman Penceresi açılabilmeli
        await tester.tap(find.byKey(const ValueKey('ar_time_window_toggle')));
        await tester.pumpAndSettle();

        expect(find.text('Zaman Penceresi Açık'), findsOneWidget);
        expect(find.text('Şeffaflık'), findsOneWidget);
      },
    );

    testWidgets(
      'Odama AR Noktası Koy button creates a 5m room test point and shows proximity banner',
      (tester) async {
        final place = _samplePlace();

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.lightTheme,
            home: ArTestMenuScreen(
              places: [place],
              locationService: LocationService(
                positionProvider: () async => const LatLng(40.1500, 26.4000),
              ),
              enableHardwareCamera: false,
            ),
          ),
        );

        await tester.tap(find.byKey(const ValueKey('ar_place_in_room_button')));
        await tester.pumpAndSettle();

        expect(find.text('Deneme Noktası'), findsOneWidget);
        expect(
          find.byKey(const ValueKey('ar_test_proximity_banner')),
          findsOneWidget,
        );
      },
    );
  });
}
