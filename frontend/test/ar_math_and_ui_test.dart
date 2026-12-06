import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frontend/models/historical_place.dart';
import 'package:frontend/screens/ar/ar_camera_screen.dart';
import 'package:frontend/screens/ar/ar_test_menu_screen.dart';
import 'package:frontend/screens/mobile/mobile_map_tab.dart';
import 'package:frontend/services/ar_sensor_controller.dart';
import 'package:frontend/services/location_service.dart';
import 'package:frontend/theme/app_theme.dart';
import 'package:frontend/utils/ar_math.dart';
import 'package:frontend/widgets/place_detail_panel.dart';
import 'package:latlong2/latlong.dart';

HistoricalPlace _samplePlace({
  String id = 'saat_kulesi',
  int stopNumber = 2,
  String name = 'Çanakkale Saat Kulesi',
  LatLng coordinates = const LatLng(40.149612, 26.402049),
  List<PlacePhoto>? photos,
  String? arShortGuide,
}) {
  return HistoricalPlace(
    id: id,
    stopNumber: stopNumber,
    name: name,
    subtitle: 'İskele Meydanı • Osmanlı Kent Anıtı',
    category: PlaceCategory.monument,
    era: HistoricalEra.ottoman,
    yearLabel: '1897',
    coordinates: coordinates,
    symbolType: PlaceSymbolType.clockTower,
    imageFolder: 'assets/images/saat_kulesi/',
    photos: photos ??
        const [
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
    arShortGuide:
        arShortGuide ?? '1897 tarihli beş katlı Saat Kulesi karşınızda.',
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

    test('scales nearby AR pins smoothly with distance', () {
      final near = ArMath.distanceScaleFactor(15.0);
      final mid = ArMath.distanceScaleFactor(150.0);
      final far = ArMath.distanceScaleFactor(300.0);
      final beyond = ArMath.distanceScaleFactor(900.0);

      expect(near, closeTo(1.05, 0.001));
      expect(mid, lessThan(near));
      expect(mid, greaterThan(far));
      expect(far, closeTo(0.64, 0.001));
      expect(beyond, closeTo(far, 0.001));
    });

    test('computes perspective depth scale and depth gate distances monotonically', () {
      final veryClose = ArMath.projectDepthScale(1.0);
      final close = ArMath.projectDepthScale(5.0);
      final mid = ArMath.projectDepthScale(25.0);
      final far = ArMath.projectDepthScale(150.0);

      expect(veryClose, closeTo(0.88, 0.001));
      expect(close, closeTo(0.5, 0.001));
      expect(mid, closeTo(0.1, 0.001));
      expect(far, closeTo(0.035, 0.001));
      expect(veryClose, greaterThan(close));
      expect(close, greaterThan(mid));
      expect(mid, greaterThan(far));

      expect(ArMath.generateDepthGateDistances(3.0), isEmpty);
      expect(ArMath.generateDepthGateDistances(20.0), [5.0, 10.0, 15.0]);
      expect(
        ArMath.generateDepthGateDistances(80.0),
        [5.0, 10.0, 15.0, 20.0, 25.0, 30.0, 35.0, 40.0, 45.0, 50.0, 75.0],
      );
      expect(
        ArMath.generateDepthGateDistances(500.0).length,
        lessThanOrEqualTo(16),
      );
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

    testWidgets(
      'ArCameraScreen renders selectable multi-target pins within 300m without top radar strip',
      (tester) async {
        const origin = LatLng(40.1490, 26.4020);
        final primary = _samplePlace(
          id: 'saat_kulesi',
          stopNumber: 1,
          name: 'Çanakkale Saat Kulesi',
          coordinates: ArMath.offsetPoint(
            origin,
            distanceMeters: 40,
            bearingDegrees: 0,
          ),
          arShortGuide: 'Birincil durak açıklaması.',
        );
        final secondaryNear = _samplePlace(
          id: 'yali_camii',
          stopNumber: 2,
          name: 'Yalı Camii',
          coordinates: ArMath.offsetPoint(
            origin,
            distanceMeters: 110,
            bearingDegrees: 14,
          ),
          arShortGuide: 'İkincil durak açıklaması.',
        );
        final farAway = _samplePlace(
          id: 'cimenlik_kalesi',
          stopNumber: 3,
          name: 'Çimenlik Kalesi',
          coordinates: ArMath.offsetPoint(
            origin,
            distanceMeters: 620,
            bearingDegrees: 6,
          ),
          arShortGuide: 'Uzak durak açıklaması.',
        );

        final controller = ArSensorController(
          places: [primary, secondaryNear, farAway],
          initialSimulationMode: true,
          initialSimulatedLocation: origin,
          initialHeadingDegrees: 0,
          initialPitchDegrees: 0,
          initialTargetPlaceId: primary.id,
        );
        addTearDown(controller.dispose);

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.lightTheme,
            home: ArCameraScreen(
              places: [primary, secondaryNear, farAway],
              initialPlace: primary,
              simulationMode: true,
              enableHardwareCamera: false,
              sensorController: controller,
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Üst 360° pusula/radar şeridi kaldırılmış olmalı
        expect(find.byKey(const ValueKey('ar_radar_strip')), findsNothing);

        // Yakın ikincil durak pin'i ekranda görünmeli, 620m'deki uzak durak görünmemeli
        expect(find.byKey(const ValueKey('ar_pin_yali_camii')), findsOneWidget);
        expect(
          find.byKey(const ValueKey('ar_pin_cimenlik_kalesi')),
          findsNothing,
        );

        // İkincil pin'e dokunulduğunda aktif hedef Yalı Camii olmalı
        await tester.tap(find.byKey(const ValueKey('ar_pin_yali_camii')));
        await tester.pumpAndSettle();

        expect(controller.activeTarget?.place.id, 'yali_camii');
        expect(find.text('İkincil durak açıklaması.'), findsOneWidget);
        // Eski birincil durak artık ikincil pin olarak ekranda kalmalı
        expect(
          find.byKey(const ValueKey('ar_pin_saat_kulesi')),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'Time Window supports gallery switching, Before/After split mode, and AR memory capture',
      (tester) async {
        final place = _samplePlace(
          photos: const [
            PlacePhoto(
              assetPath: 'assets/images/saat_kulesi/1.jpg',
              caption: '[Eski] 1900 başlarında Saat Kulesi',
            ),
            PlacePhoto(
              assetPath: 'assets/images/saat_kulesi/2.jpg',
              caption: '[Eski] 1920’lerde İskele Meydanı',
            ),
          ],
        );

        String? savedFileName;
        Uint8List? savedBytes;

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.lightTheme,
            home: ArCameraScreen(
              places: [place],
              initialPlace: place,
              simulationMode: true,
              enableHardwareCamera: false,
              onSaveMemoryFile: (name, bytes) async {
                savedFileName = name;
                savedBytes = bytes;
                return true;
              },
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Zaman Penceresini aç
        await tester.tap(find.byKey(const ValueKey('ar_time_window_toggle')));
        await tester.pumpAndSettle();

        expect(find.text('1/2'), findsOneWidget);
        expect(find.textContaining('1900 başlarında'), findsOneWidget);

        // Galeri geçişi: 2. arşiv fotoğrafına geç
        await tester.tap(
          find.byKey(const ValueKey('ar_time_window_next_photo')),
        );
        await tester.pumpAndSettle();

        expect(find.text('2/2'), findsOneWidget);
        expect(find.textContaining('1920’lerde'), findsOneWidget);

        // Eski / Yeni Perde moduna geç ve tutamacı sürükle
        await tester.tap(
          find.byKey(const ValueKey('ar_time_window_mode_split')),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey('ar_time_window_split_handle')),
          findsOneWidget,
        );
        expect(find.text('ESKİ'), findsOneWidget);
        expect(find.text('GÜNÜMÜZ'), findsOneWidget);

        await tester.drag(
          find.byKey(const ValueKey('ar_time_window_split_handle')),
          const Offset(80, 0),
        );
        await tester.pumpAndSettle();

        // AR Anı Fotoğrafı Yakala & PNG Kaydet
        // Not: RenderRepaintBoundary.toImage / toByteData gerçek motor iş parçacığında çalışır.
        await tester.tap(
          find.byKey(const ValueKey('ar_capture_memory_button')),
        );
        await tester.pump();
        for (var i = 0; i < 10; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 120)),
          );
          await tester.pump();
          if (find
              .byKey(const ValueKey('ar_memory_preview_dialog'))
              .evaluate()
              .isNotEmpty) {
            break;
          }
        }
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey('ar_memory_preview_dialog')),
          findsOneWidget,
        );

        await tester.tap(find.byKey(const ValueKey('ar_memory_save_button')));
        await tester.pumpAndSettle();

        expect(savedFileName, isNotNull);
        expect(savedFileName, endsWith('.png'));
        expect(savedBytes, isNotNull);
        // Geçerli PNG dosya imzası (89 50 4E 47)
        expect(savedBytes!.length, greaterThan(8));
        expect(savedBytes!.sublist(0, 4), [0x89, 0x50, 0x4E, 0x47]);
      },
    );

    testWidgets(
      'ArCameraScreen pauses sensors on background lifecycle and resumes on foreground',
      (tester) async {
        final place = _samplePlace();
        final controller = ArSensorController(
          places: [place],
          initialSimulationMode: true,
          initialSimulatedLocation: place.coordinates,
          initialTargetPlaceId: place.id,
        );
        addTearDown(controller.dispose);

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.lightTheme,
            home: ArCameraScreen(
              places: [place],
              initialPlace: place,
              simulationMode: true,
              enableHardwareCamera: false,
              sensorController: controller,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(controller.isPaused, isFalse);

        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
        await tester.pump();
        expect(controller.isPaused, isTrue);

        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.resumed,
        );
        await tester.pump();
        expect(controller.isPaused, isFalse);
      },
    );

    testWidgets(
      'MobileMapTab triggers dismissible AR proximity banner on live GPS walk and opens AR from PlaceDetailPanel',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final place = _samplePlace();
        final farLocation = ArMath.offsetPoint(
          place.coordinates,
          distanceMeters: 600,
          bearingDegrees: 180,
        );
        final nearLocation = ArMath.offsetPoint(
          place.coordinates,
          distanceMeters: 45,
          bearingDegrees: 180,
        );

        final locationStreamController = StreamController<LatLng>.broadcast();
        addTearDown(locationStreamController.close);

        final mapKey = GlobalKey<MobileMapTabState>();

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.lightTheme,
            home: Scaffold(
              body: MobileMapTab(
                key: mapKey,
                places: [place],
                isLoading: false,
                errorMessage: null,
                onRetry: () {},
                enableNetworkTiles: false,
                enableHardwareArCamera: false,
                locationService: LocationService(
                  positionProvider: () async => farLocation,
                  positionStreamProvider: () => locationStreamController.stream,
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Canlı konum takibini başlat (önce 600 m uzakta — banner çıkmamalı)
        await tester.tap(
          find.byKey(const ValueKey('mobile_map_live_location_toggle')),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('mobile_map_ar_proximity_banner')),
          findsNothing,
        );

        // Kullanıcı yürüyerek 45 m mesafeye yaklaşınca AR yakınlaşma banner'ı görünmeli
        locationStreamController.add(nearLocation);
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey('mobile_map_ar_proximity_banner')),
          findsOneWidget,
        );

        // Kapat (onDismiss) butonuna tıklayınca banner gizlenmeli
        await tester.tap(
          find.byKey(const ValueKey('ar_proximity_dismiss_button')),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('mobile_map_ar_proximity_banner')),
          findsNothing,
        );

        // Durak detay panelini aç, yukarı çek ve doğrudan "AR ile Yön Bul" ile ArCameraScreen'e geç
        mapKey.currentState!.focusPlace(place, notifyRouter: false);
        await tester.pumpAndSettle();

        await tester.drag(
          find.byType(PlaceDetailPanel),
          const Offset(0, -360),
        );
        await tester.pumpAndSettle();

        final openArBtn =
            find.byKey(const ValueKey('place_detail_open_ar_button'));
        expect(openArBtn, findsOneWidget);

        await tester.ensureVisible(openArBtn);
        await tester.tap(openArBtn);
        await tester.pumpAndSettle();

        expect(find.byType(ArCameraScreen), findsOneWidget);
      },
    );

    testWidgets(
      'ArCameraScreen renders visual 3D depth corridor by default and toggles via debug button',
      (tester) async {
        final place = _samplePlace();

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.lightTheme,
            home: ArCameraScreen(
              places: [place],
              initialPlace: place,
              simulationMode: true,
              initialSimulatedDistanceMeters: 35.0,
              enableHardwareCamera: false,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey('ar_debug_corner_lines')),
          findsOneWidget,
        );

        await tester.tap(find.byKey(const ValueKey('ar_debug_lines_toggle')));
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey('ar_debug_corner_lines')),
          findsNothing,
        );

        await tester.tap(find.byKey(const ValueKey('ar_debug_lines_toggle')));
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey('ar_debug_corner_lines')),
          findsOneWidget,
        );
      },
    );
  });
}
