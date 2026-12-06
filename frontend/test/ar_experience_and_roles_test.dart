import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frontend/models/admin_models.dart';
import 'package:frontend/models/ar_audio_guide.dart';
import 'package:frontend/models/historical_place.dart';
import 'package:frontend/screens/ar/ar_camera_screen.dart';
import 'package:frontend/screens/ar/ar_test_menu_screen.dart';
import 'package:frontend/screens/mobile/mobile_app_shell.dart';
import 'package:frontend/screens/mobile/mobile_map_tab.dart';
import 'package:frontend/services/ar_audio_guide_controller.dart';
import 'package:frontend/services/ar_sensor_controller.dart';
import 'package:frontend/services/auth_controller.dart';
import 'package:frontend/services/location_service.dart';
import 'package:frontend/services/places_api_service.dart';
import 'package:frontend/theme/app_theme.dart';
import 'package:frontend/utils/ar_math.dart';
import 'package:frontend/widgets/ar_calibration_sheet.dart';
import 'package:frontend/widgets/place_detail_panel.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:latlong2/latlong.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeAudioAdapter implements ArAudioPlaybackAdapter {
  final _posController = StreamController<Duration>.broadcast();
  final _durController = StreamController<Duration>.broadcast();
  final _completeController = StreamController<void>.broadcast();

  final List<String> playedUrls = [];
  int pauseCount = 0;
  int stopCount = 0;

  @override
  Stream<Duration> get onPositionChanged => _posController.stream;

  @override
  Stream<Duration> get onDurationChanged => _durController.stream;

  @override
  Stream<void> get onPlayerComplete => _completeController.stream;

  @override
  Future<void> playUrl(String url) async {
    playedUrls.add(url);
    _durController.add(const Duration(seconds: 90));
  }

  @override
  Future<void> pause() async {
    pauseCount++;
  }

  @override
  Future<void> resume() async {}

  @override
  Future<void> stop() async {
    stopCount++;
  }

  @override
  Future<void> seek(Duration position) async {
    _posController.add(position);
  }

  @override
  Future<void> setVolume(double volume) async {}

  @override
  Future<void> dispose() async {
    await _posController.close();
    await _durController.close();
    await _completeController.close();
  }
}

class _StreamLocationService extends LocationService {
  _StreamLocationService(this._stream, this._initial);

  final Stream<LatLng> _stream;
  final LatLng _initial;

  @override
  Future<LatLng> getCurrentLocation() async => _initial;

  @override
  Future<Stream<LatLng>> watchLocation({int distanceFilterMeters = 5}) async =>
      _stream;
}

HistoricalPlace _placeWithOptionalAudio({required bool withAudio}) {
  return HistoricalPlace(
    id: withAudio ? 'truva_ati' : 'saat_kulesi',
    stopNumber: withAudio ? 1 : 2,
    name: withAudio ? 'Truva Atı' : 'Çanakkale Saat Kulesi',
    subtitle: 'Kordon Boyu',
    category: PlaceCategory.monument,
    era: HistoricalEra.republic,
    yearLabel: '2004',
    coordinates: const LatLng(40.149612, 26.402049),
    symbolType: PlaceSymbolType.trojanHorse,
    imageFolder: '',
    photos: const [],
    summary: 'Çanakkale Kordon simgesi.',
    history: 'Tarihçe metni.',
    culturalNote: '',
    address: 'Kordon Boyu',
    sources: const [],
    arEnabled: true,
    arTriggerRadiusMeters: 150,
    arAudioTrack: withAudio
        ? const ArAudioTrack(
            id: 1,
            title: 'Truva Atı Sesli Anlatım',
            audioUrl: 'https://example.com/audio/truva.mp3',
            durationSeconds: 90,
          )
        : null,
  );
}

PlacesApiService _buildMockPlacesApi() {
  final client = MockClient((request) async {
    return http.Response(
      jsonEncode([
        {
          'id': 'truva_ati',
          'stopNumber': 1,
          'name': 'Truva Atı',
          'subtitle': 'Kordon Boyu',
          'category': 'monument',
          'era': 'republic',
          'yearLabel': '2004',
          'latitude': 40.149612,
          'longitude': 26.402049,
          'symbolType': 'trojanHorse',
          'imageFolder': '',
          'photos': [],
          'summary': 'Dev tahta at heykeli.',
          'history': 'Tarihçe.',
          'culturalNote': '',
          'address': 'Kordon',
          'sources': [],
          'arEnabled': true,
          'arTriggerRadiusMeters': 150,
        },
      ]),
      200,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );
  });
  return PlacesApiService(client: client, baseUrl: 'http://localhost:5000');
}

AuthController _authControllerForRole(String role) {
  final controller = AuthController();
  controller.setSessionFromExternal(
    AuthSession(
      token: 'fake-token',
      expiresAtUtc: DateTime.now().toUtc().add(const Duration(hours: 2)),
      user: AuthUser(
        id: 'u1',
        email: '$role@example.com',
        displayName: 'Test $role',
        role: role,
      ),
    ),
  );
  return controller;
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('AR Test Menu Role Access', () {
    testWidgets(
      'Normal User cannot see AR Test Menu in Discover, Map, or Profile',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final auth = _authControllerForRole('User');
        final api = _buildMockPlacesApi();
        addTearDown(auth.dispose);
        addTearDown(api.dispose);

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.lightTheme,
            home: MobileAppShell(
              enableNetworkTiles: false,
              apiService: api,
              authController: auth,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byKey(const ValueKey('mobile_discover_ar_menu')),
            findsNothing);

        await tester.tap(find.text('Profil'));
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('mobile_profile_ar_test_menu')),
            findsNothing);

        await tester.tap(find.text('Harita'));
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('mobile_map_ar_button')), findsNothing);
      },
    );

    testWidgets(
      'Moderator and Admin can open AR Test Menu from Profile tab',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        for (final role in ['Moderator', 'Admin']) {
          final auth = _authControllerForRole(role);
          final api = _buildMockPlacesApi();
          addTearDown(auth.dispose);
          addTearDown(api.dispose);

          await tester.pumpWidget(
            MaterialApp(
              theme: AppTheme.lightTheme,
              home: MobileAppShell(
                enableNetworkTiles: false,
                apiService: api,
                authController: auth,
              ),
            ),
          );
          await tester.pumpAndSettle();

          await tester.tap(find.text('Profil'));
          await tester.pumpAndSettle();

          final arMenuTile =
              find.byKey(const ValueKey('mobile_profile_ar_test_menu'));
          expect(arMenuTile, findsOneWidget);

          await tester.tap(arMenuTile);
          await tester.pumpAndSettle();
          expect(find.byType(ArTestMenuScreen), findsOneWidget);

          // Geri dön
          await tester.pageBack();
          await tester.pumpAndSettle();
        }
      },
    );
  });

  group('Map Proximity AR & Camera-Free Audio Experience', () {
    testWidgets(
      'Approaching a place with audio offers both AR Anlatım and Sesli Dinle; Sesli Dinle plays without opening camera',
      (tester) async {
        final place = _placeWithOptionalAudio(withAudio: true);
        final farLocation = ArMath.offsetPoint(
          place.coordinates,
          distanceMeters: 600,
          bearingDegrees: 180,
        );
        final nearLocation = ArMath.offsetPoint(
          place.coordinates,
          distanceMeters: 40,
          bearingDegrees: 180,
        );

        final locationStream = StreamController<LatLng>.broadcast();
        final audioAdapter = _FakeAudioAdapter();
        final mapKey = GlobalKey<MobileMapTabState>();
        addTearDown(locationStream.close);

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.lightTheme,
            home: MobileMapTab(
              key: mapKey,
              places: [place],
              isLoading: false,
              errorMessage: null,
              onRetry: () {},
              enableNetworkTiles: false,
              enableHardwareArCamera: false,
              audioPlaybackAdapter: audioAdapter,
              locationService:
                  _StreamLocationService(locationStream.stream, farLocation),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Harita açıldığında kullanıcı konumu mavi nokta olarak görünmeli
        expect(
          find.byKey(const ValueKey('mobile_user_location_marker')),
          findsOneWidget,
        );

        // Konum butonuna dokununca (uzaktayken banner yok)
        await tester.tap(
          find.byKey(const ValueKey('mobile_map_live_location_toggle')),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('mobile_map_ar_proximity_banner')),
          findsNothing,
        );

        // Uzaktayken detay panelinde AR butonu gizli olmalı
        mapKey.currentState!.focusPlace(place, notifyRouter: false);
        await tester.pumpAndSettle();
        expect(find.byType(PlaceDetailPanel), findsOneWidget);
        expect(
          find.byKey(const ValueKey('place_detail_open_ar_button')),
          findsNothing,
        );
        mapKey.currentState!.clearSelectedPlace(notifyRouter: false);
        await tester.pumpAndSettle();

        // Esere yaklaş -> hem AR Anlatım hem Sesli Dinle görünmeli
        locationStream.add(nearLocation);
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey('mobile_map_ar_proximity_banner')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('ar_proximity_open_camera_button')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('ar_proximity_listen_audio_button')),
          findsOneWidget,
        );

        // Sesli Dinle'ye bas -> kamera açılmadan harita içi oynatıcı açılır
        await tester.tap(
          find.byKey(const ValueKey('ar_proximity_listen_audio_button')),
        );
        await tester.pumpAndSettle();

        expect(find.byType(ArCameraScreen), findsNothing);
        expect(
          find.byKey(const ValueKey('map_audio_guide_player')),
          findsOneWidget,
        );
        expect(audioAdapter.playedUrls, hasLength(1));

        // Kapat'a bas -> oynatıcı kapanır ve ses durdurulur
        await tester.tap(find.byKey(const ValueKey('map_audio_close_button')));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('map_audio_guide_player')),
          findsNothing,
        );
        expect(audioAdapter.stopCount, greaterThanOrEqualTo(1));
      },
    );

    testWidgets(
      'Approaching a place without audio track hides Sesli Dinle and shows only AR Anlatım',
      (tester) async {
        final place = _placeWithOptionalAudio(withAudio: false);
        final nearLocation = ArMath.offsetPoint(
          place.coordinates,
          distanceMeters: 35,
          bearingDegrees: 180,
        );

        final locationStream = StreamController<LatLng>.broadcast();
        addTearDown(locationStream.close);

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.lightTheme,
            home: MobileMapTab(
              places: [place],
              isLoading: false,
              errorMessage: null,
              onRetry: () {},
              enableNetworkTiles: false,
              enableHardwareArCamera: false,
              locationService:
                  _StreamLocationService(locationStream.stream, nearLocation),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(
          find.byKey(const ValueKey('mobile_map_live_location_toggle')),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey('ar_proximity_open_camera_button')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('ar_proximity_listen_audio_button')),
          findsNothing,
        );
      },
    );
  });

  group('AR Calibration & Clean Live Camera UI', () {
    testWidgets(
      'Live ArCameraScreen hides debug tools and opens AR Calibration sheet to align and reset',
      (tester) async {
        final place = _placeWithOptionalAudio(withAudio: true);
        final userLocation = ArMath.offsetPoint(
          place.coordinates,
          distanceMeters: 40,
          bearingDegrees: 180,
        );
        final sensorController = ArSensorController(
          places: [place],
          initialSimulationMode: false,
          initialSimulatedLocation: userLocation,
          initialHeadingDegrees: 25.0,
          initialPitchDegrees: 0.0,
          initialTargetPlaceId: place.id,
        );
        addTearDown(sensorController.dispose);

        final audioAdapter = _FakeAudioAdapter();

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.lightTheme,
            home: ArCameraScreen(
              places: [place],
              initialPlace: place,
              simulationMode: false,
              enableHardwareCamera: false,
              audioPlaybackAdapter: audioAdapter,
              sensorController: sensorController,
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Canlı modda hata ayıklama çizgileri ve debug butonu gizli olmalı
        expect(find.byKey(const ValueKey('ar_debug_corner_lines')), findsNothing);
        expect(find.byKey(const ValueKey('ar_debug_lines_toggle')), findsNothing);

        // Kalibrasyon menüsünü aç
        await tester.tap(find.byKey(const ValueKey('ar_calibration_button')));
        await tester.pumpAndSettle();

        expect(find.byType(ArCalibrationSheet), findsOneWidget);

        // Tek dokunuşla esere hizala
        await tester.tap(
          find.byKey(const ValueKey('ar_calibration_align_button')),
        );
        await tester.pumpAndSettle();

        expect(sensorController.hasCalibrationOffset, isTrue);

        // Sıfırla
        await tester.tap(
          find.byKey(const ValueKey('ar_calibration_reset_button')),
        );
        await tester.pumpAndSettle();

        expect(sensorController.hasCalibrationOffset, isFalse);
        expect(sensorController.headingOffsetDegrees, 0.0);
        expect(sensorController.pitchOffsetDegrees, 0.0);
        expect(sensorController.fovScale, 1.0);
      },
    );

    testWidgets(
      'Pre-launch Figure-8 calibration menu blocks audio narration until AR is started',
      (tester) async {
        final place = _placeWithOptionalAudio(withAudio: true);
        final userLocation = ArMath.offsetPoint(
          place.coordinates,
          distanceMeters: 25,
          bearingDegrees: 180,
        );
        final sensorController = ArSensorController(
          places: [place],
          initialSimulationMode: false,
          initialSimulatedLocation: userLocation,
          initialHeadingDegrees: 0.0,
          initialPitchDegrees: 0.0,
          initialTargetPlaceId: place.id,
        );
        addTearDown(sensorController.dispose);

        final audioAdapter = _FakeAudioAdapter();

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.lightTheme,
            home: ArCameraScreen(
              places: [place],
              initialPlace: place,
              simulationMode: false,
              enableHardwareCamera: false,
              showPreLaunchCalibration: true,
              audioPlaybackAdapter: audioAdapter,
              sensorController: sensorController,
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 100));

        // 8 çizme ön kalibrasyon menüsü ve animasyonu görünür olmalı; anlatım başlamamış olmalı
        expect(
          find.byKey(const ValueKey('ar_figure_eight_calibration_overlay')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('ar_figure_eight_animation')),
          findsOneWidget,
        );
        expect(audioAdapter.playedUrls, isEmpty);

        // "AR'ı Başlat" butonuna dokunulunca menü kapanmalı ve sesli anlatım başlamalı
        await tester.tap(find.byKey(const ValueKey('ar_prelaunch_start_button')));
        await tester.pump(const Duration(milliseconds: 100));

        expect(
          find.byKey(const ValueKey('ar_figure_eight_calibration_overlay')),
          findsNothing,
        );
        expect(audioAdapter.playedUrls.length, 1);
      },
    );

    testWidgets(
      'Audio narration does NOT auto-start when hardware camera cannot open',
      (tester) async {
        final place = _placeWithOptionalAudio(withAudio: true);
        final userLocation = ArMath.offsetPoint(
          place.coordinates,
          distanceMeters: 25,
          bearingDegrees: 180,
        );
        final sensorController = ArSensorController(
          places: [place],
          initialSimulationMode: false,
          initialSimulatedLocation: userLocation,
          initialHeadingDegrees: 0.0,
          initialPitchDegrees: 0.0,
          initialTargetPlaceId: place.id,
        );
        addTearDown(sensorController.dispose);

        final audioAdapter = _FakeAudioAdapter();

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.lightTheme,
            home: ArCameraScreen(
              places: [place],
              initialPlace: place,
              simulationMode: false,
              enableHardwareCamera: true,
              audioPlaybackAdapter: audioAdapter,
              sensorController: sensorController,
            ),
          ),
        );
        // Platform kanalından kamera hatası (MissingPluginException) dönmesini bekle
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await tester.pump();

        // Kamera açılamadığı için sesli anlatım başlamamış ve tekrar dene butonu görünmüş olmalı
        expect(audioAdapter.playedUrls, isEmpty);
        expect(
          find.byKey(const ValueKey('ar_prelaunch_retry_camera_button')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('ar_prelaunch_continue_without_camera')),
          findsOneWidget,
        );

        // Kullanıcı açıkça "Kamerasız Devam Et" seçerse anlatım başlamalı
        await tester.tap(
          find.byKey(const ValueKey('ar_prelaunch_continue_without_camera')),
        );
        await tester.pump(const Duration(milliseconds: 100));

        expect(audioAdapter.playedUrls.length, 1);
      },
    );

    test(
      'ArSensorController.isAccuracySufficientForDirectStart gates Figure-8 prompt by GPS accuracy',
      () {
        final place = _placeWithOptionalAudio(withAudio: false);

        final unknownGps = ArSensorController(
          places: [place],
          initialSimulationMode: false,
          initialGpsAccuracyMeters: null,
        );
        addTearDown(unknownGps.dispose);
        expect(unknownGps.isAccuracySufficientForDirectStart, isFalse);

        final poorGps = ArSensorController(
          places: [place],
          initialSimulationMode: false,
          initialGpsAccuracyMeters: 24.0,
        );
        addTearDown(poorGps.dispose);
        expect(poorGps.isAccuracySufficientForDirectStart, isFalse);

        final accurateGps = ArSensorController(
          places: [place],
          initialSimulationMode: false,
          initialGpsAccuracyMeters: 7.0,
        );
        addTearDown(accurateGps.dispose);
        expect(accurateGps.isAccuracySufficientForDirectStart, isTrue);
      },
    );
  });
}
