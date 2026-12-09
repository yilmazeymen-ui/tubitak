import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frontend/models/ar_audio_guide.dart';
import 'package:frontend/models/ar_target.dart';
import 'package:frontend/models/historical_place.dart';
import 'package:frontend/screens/ar/ar_camera_screen.dart';
import 'package:frontend/services/ar_audio_guide_controller.dart';
import 'package:frontend/widgets/ar_direction_arrow.dart';
import 'package:latlong2/latlong.dart';

class _FakeAudioPlaybackAdapter implements ArAudioPlaybackAdapter {
  final _posController = StreamController<Duration>.broadcast();
  final _durController = StreamController<Duration>.broadcast();
  final _completeController = StreamController<void>.broadcast();

  final List<String> playedUrls = [];
  int pauseCount = 0;
  int resumeCount = 0;
  int stopCount = 0;
  double lastVolume = 1.0;

  @override
  Stream<Duration> get onPositionChanged => _posController.stream;

  @override
  Stream<Duration> get onDurationChanged => _durController.stream;

  @override
  Stream<void> get onPlayerComplete => _completeController.stream;

  void emitDuration(Duration duration) => _durController.add(duration);
  void emitPosition(Duration position) => _posController.add(position);
  void emitComplete() => _completeController.add(null);

  @override
  Future<void> playUrl(String url) async {
    playedUrls.add(url);
  }

  @override
  Future<void> pause() async {
    pauseCount++;
  }

  @override
  Future<void> resume() async {
    resumeCount++;
  }

  @override
  Future<void> stop() async {
    stopCount++;
  }

  @override
  Future<void> seek(Duration position) async {
    emitPosition(position);
  }

  @override
  Future<void> setVolume(double volume) async {
    lastVolume = volume;
  }

  @override
  Future<void> dispose() async {
    await _posController.close();
    await _durController.close();
    await _completeController.close();
  }
}

HistoricalPlace _buildSamplePlace({
  String id = 'saat_kulesi',
  String name = 'Çanakkale Saat Kulesi',
  LatLng coords = const LatLng(40.149612, 26.402049),
  int triggerRadius = 150,
  double heightMeters = 12.0,
  ArAudioTrack? track,
  bool autoPlay = true,
  List<ArFocusCue> cues = const [],
}) {
  return HistoricalPlace(
    id: id,
    stopNumber: 2,
    name: name,
    subtitle: 'İskele Meydanı',
    category: PlaceCategory.monument,
    era: HistoricalEra.ottoman,
    yearLabel: '1897',
    coordinates: coords,
    symbolType: PlaceSymbolType.clockTower,
    imageFolder: 'assets/images/saat_kulesi/',
    photos: const [],
    summary: 'Tarihî saat kulesi.',
    history: '1897 yılında inşa edildi.',
    culturalNote: 'Meydanın simgesidir.',
    address: 'Çanakkale Merkez',
    sources: const [],
    arEnabled: true,
    arTriggerRadiusMeters: triggerRadius,
    arHeightMeters: heightMeters,
    arAudioTrack: track,
    arAudioAutoPlay: autoPlay,
    arFocusCues: cues,
  );
}

void main() {
  group('resolveActiveFocusCue', () {
    const cues = [
      ArFocusCue(
        id: 1,
        startSeconds: 10.0,
        endSeconds: 22.0,
        title: 'Saat Kadranı',
        instructionText: 'Yukarıdaki saat kadranına bakın.',
        latitude: 40.149612,
        longitude: 26.402049,
        heightMeters: 12.0,
      ),
      ArFocusCue(
        id: 2,
        startSeconds: 30.0,
        title: 'Yalı Camii',
        instructionText: 'Sağ taraftaki Yalı Camii yönüne dönün.',
        targetType: ArFocusTargetType.place,
        targetPlaceId: 'yali_camii',
        targetPlaceName: 'Yalı Camii',
        latitude: 40.148960,
        longitude: 26.402380,
        heightMeters: 10.0,
      ),
    ];

    test('returns null before first cue start', () {
      expect(resolveActiveFocusCue(cues, 4.5), isNull);
    });

    test('returns first cue during its interval', () {
      final active = resolveActiveFocusCue(cues, 15.0);
      expect(active?.id, 1);
      expect(active?.title, 'Saat Kadranı');
    });

    test('returns null after cue endSeconds until next cue', () {
      expect(resolveActiveFocusCue(cues, 25.0), isNull);
    });

    test('returns second cue from startSeconds onward when endSeconds is null', () {
      final active = resolveActiveFocusCue(cues, 48.0);
      expect(active?.id, 2);
      expect(active?.title, 'Yalı Camii');
    });
  });

  group('ArTarget.fromFocusCue', () {
    test('resolves customPoint GPS and height override', () {
      final host = _buildSamplePlace();
      const cue = ArFocusCue(
        id: 1,
        startSeconds: 5.0,
        title: 'Giriş Çeşmesi',
        instructionText: 'Zemin kattaki çeşmeye bakın.',
        targetType: ArFocusTargetType.customPoint,
        latitude: 40.149700,
        longitude: 26.402100,
        heightMeters: 1.5,
      );

      final target = ArTarget.fromFocusCue(
        cue: cue,
        hostPlace: host,
        userLocation: const LatLng(40.149500, 26.402000),
      );

      expect(target, isNotNull);
      expect(target!.isFocusCueOverride, isTrue);
      expect(target.displayName, 'Giriş Çeşmesi');
      expect(target.displayGuide, 'Zemin kattaki çeşmeye bakın.');
      expect(target.effectiveHeightMeters, 1.5);
    });

    test('resolves registered target place from allPlaces', () {
      final host = _buildSamplePlace();
      final other = _buildSamplePlace(
        id: 'yali_camii',
        name: 'Yalı Camii',
        coords: const LatLng(40.148960, 26.402380),
        heightMeters: 10.0,
      );
      const cue = ArFocusCue(
        id: 2,
        startSeconds: 20.0,
        title: 'Yalı Camii',
        targetType: ArFocusTargetType.place,
        targetPlaceId: 'yali_camii',
      );

      final target = ArTarget.fromFocusCue(
        cue: cue,
        hostPlace: host,
        userLocation: const LatLng(40.149500, 26.402000),
        allPlaces: [host, other],
      );

      expect(target, isNotNull);
      expect(target!.place.id, 'yali_camii');
      expect(target.effectiveHeightMeters, 10.0);
    });
  });

  group('ArAudioGuideController', () {
    test('auto-starts audio when entering trigger radius and switches active cue', () async {
      final adapter = _FakeAudioPlaybackAdapter();
      final controller = ArAudioGuideController(adapter: adapter);

      const track = ArAudioTrack(
        id: 7,
        title: 'Saat Kulesi Anlatım',
        audioUrl: '/uploads/audio/saat.mp3',
        durationSeconds: 60.0,
      );
      const cues = [
        ArFocusCue(
          id: 11,
          startSeconds: 12.0,
          title: 'Saat Kadranı',
          instructionText: 'Kadrana bakın.',
          latitude: 40.149612,
          longitude: 26.402049,
          heightMeters: 12.0,
        ),
      ];
      final place = _buildSamplePlace(track: track, cues: cues, autoPlay: true);

      // Önce yarıçap dışında: başlamamalı
      controller.onProximityUpdated(
        ArTarget(
          place: place,
          distanceMeters: 220.0,
          bearingDegrees: 0.0,
          isWithinTriggerRadius: false,
        ),
      );
      await Future<void>.delayed(Duration.zero);
      expect(adapter.playedUrls, isEmpty);
      expect(controller.isPlaying, isFalse);

      // Yarıçap içine girince otomatik başlamalı
      controller.onProximityUpdated(
        ArTarget(
          place: place,
          distanceMeters: 45.0,
          bearingDegrees: 0.0,
          isWithinTriggerRadius: true,
        ),
      );
      await Future<void>.delayed(Duration.zero);
      expect(adapter.playedUrls.length, 1);
      expect(controller.isPlaying, isTrue);

      // Saniye 15'e gelince aktif odak noktası devreye girmeli
      adapter.emitPosition(const Duration(seconds: 15));
      await Future<void>.delayed(Duration.zero);
      expect(controller.activeFocusCue?.title, 'Saat Kadranı');

      // Tekrar yakınlık bildirimi aynı oturumda sesi baştan başlatmamalı
      await controller.pause();
      controller.onProximityUpdated(
        ArTarget(
          place: place,
          distanceMeters: 30.0,
          bearingDegrees: 0.0,
          isWithinTriggerRadius: true,
        ),
      );
      await Future<void>.delayed(Duration.zero);
      expect(adapter.playedUrls.length, 1);

      controller.dispose();
    });

    test('does not auto-start when arAudioAutoPlay is false', () async {
      final adapter = _FakeAudioPlaybackAdapter();
      final controller = ArAudioGuideController(adapter: adapter);

      const track = ArAudioTrack(
        id: 8,
        title: 'Manuel Ses',
        audioUrl: '/uploads/audio/manuel.mp3',
        durationSeconds: 40.0,
      );
      final place = _buildSamplePlace(track: track, autoPlay: false);

      controller.onProximityUpdated(
        ArTarget(
          place: place,
          distanceMeters: 20.0,
          bearingDegrees: 0.0,
          isWithinTriggerRadius: true,
        ),
      );
      await Future<void>.delayed(Duration.zero);
      expect(adapter.playedUrls, isEmpty);
      expect(controller.isPlaying, isFalse);

      controller.dispose();
    });
  });

  testWidgets('ArCameraScreen places compass above audio bar and omits top focus banner', (tester) async {
    final adapter = _FakeAudioPlaybackAdapter();
    const track = ArAudioTrack(
      id: 9,
      title: 'Saat Kulesi Sesli Tur',
      audioUrl: '/uploads/audio/tur.mp3',
      durationSeconds: 60.0,
    );
    const cues = [
      ArFocusCue(
        id: 21,
        startSeconds: 8.0,
        title: 'Saat Kadranı',
        instructionText: 'Yukarıdaki kesme taş kadrana bakın.',
        latitude: 40.149612,
        longitude: 26.402049,
        heightMeters: 12.0,
      ),
    ];
    final place = _buildSamplePlace(track: track, cues: cues, autoPlay: true);

    await tester.pumpWidget(
      MaterialApp(
        home: ArCameraScreen(
          places: [place],
          initialPlace: place,
          simulationMode: true,
          initialSimulatedDistanceMeters: 35.0,
          enableHardwareCamera: false,
          audioPlaybackAdapter: adapter,
        ),
      ),
    );
    await tester.pumpAndSettle();

    final audioBarFinder = find.byKey(const ValueKey('ar_audio_guide_bar'));
    final compassFinder = find.byType(ArDirectionArrow);
    expect(audioBarFinder, findsOneWidget);
    expect(compassFinder, findsOneWidget);
    expect(find.text('Saat Kulesi Sesli Tur'), findsOneWidget);
    expect(adapter.playedUrls.length, 1);

    // Pusula üstte, ses oynatma kutucuğu altta olmalı
    expect(
      tester.getTopLeft(compassFinder).dy,
      lessThan(tester.getTopLeft(audioBarFinder).dy),
    );

    // 10. saniyeye geçildiğinde üst odak banner'ı görünmemeli, ancak AR hedefi odak noktasına dönmeli
    adapter.emitDuration(const Duration(seconds: 60));
    adapter.emitPosition(const Duration(seconds: 10));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('ar_focus_cue_banner')), findsNothing);
    expect(find.textContaining('Saat Kadranı'), findsWidgets);
  });

  testWidgets('AR anchored focus cue fades in when active and fades out when ended', (tester) async {
    final adapter = _FakeAudioPlaybackAdapter();
    const track = ArAudioTrack(
      id: 10,
      title: 'Saat Kulesi Sesli Tur',
      audioUrl: '/uploads/audio/tur.mp3',
      durationSeconds: 60.0,
    );
    const cues = [
      ArFocusCue(
        id: 22,
        startSeconds: 8.0,
        endSeconds: 15.0,
        title: 'Saat Kadranı',
        instructionText: 'Yukarıdaki kesme taş kadrana bakın.',
        latitude: 40.149612,
        longitude: 26.402049,
        heightMeters: 12.0,
      ),
    ];
    final place = _buildSamplePlace(track: track, cues: cues, autoPlay: true);

    await tester.pumpWidget(
      MaterialApp(
        home: ArCameraScreen(
          places: [place],
          initialPlace: place,
          simulationMode: true,
          initialSimulatedDistanceMeters: 35.0,
          enableHardwareCamera: false,
          audioPlaybackAdapter: adapter,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('Saat Kadranı'), findsNothing);

    // Odak başladığında animasyon ortasında opaklık 0 ile 1 arasında olmalı (fade-in)
    adapter.emitDuration(const Duration(seconds: 60));
    adapter.emitPosition(const Duration(seconds: 10));
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 120));

    final cueTextFinder = find.textContaining('Saat Kadranı').first;
    expect(cueTextFinder, findsOneWidget);
    final fadeInWidget = tester.widget<FadeTransition>(
      find.ancestor(of: cueTextFinder, matching: find.byType(FadeTransition)).first,
    );
    expect(fadeInWidget.opacity.value, greaterThan(0.0));
    expect(fadeInWidget.opacity.value, lessThan(1.0));

    await tester.pumpAndSettle();
    expect(fadeInWidget.opacity.value, closeTo(1.0, 0.001));

    // Odak bittiğinde anında kaybolmak yerine fade-out ile silinmeli
    adapter.emitPosition(const Duration(seconds: 18));
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(cueTextFinder, findsOneWidget);
    final fadeOutWidget = tester.widget<FadeTransition>(
      find.ancestor(of: cueTextFinder, matching: find.byType(FadeTransition)).first,
    );
    expect(fadeOutWidget.opacity.value, greaterThan(0.0));
    expect(fadeOutWidget.opacity.value, lessThan(1.0));

    await tester.pumpAndSettle();
    expect(find.textContaining('Saat Kadranı'), findsNothing);
  });
}
