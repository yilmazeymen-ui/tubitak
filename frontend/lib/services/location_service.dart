import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

import '../models/historical_place.dart';
import '../utils/sensor_filters.dart';

/// Filtrelenmiş canlı konum ölçümü (koordinat + tahmini doğruluk yarıçapı).
class LocationFix {
  const LocationFix({
    required this.location,
    this.accuracyMeters,
    this.speedMps,
    this.headingDegrees,
  });

  final LatLng location;
  final double? accuracyMeters;
  final double? speedMps;
  final double? headingDegrees;
}

class NearbyPlaceEntry {
  const NearbyPlaceEntry({
    required this.place,
    required this.distanceMeters,
  });

  final HistoricalPlace place;
  final double distanceMeters;

  String get formattedDistance {
    if (distanceMeters < 1000) {
      return '${distanceMeters.round()} m';
    }
    final km = distanceMeters / 1000.0;
    return '${km.toStringAsFixed(km >= 10 ? 0 : 1).replaceAll('.', ',')} km';
  }

  /// Yaklaşık yürüyüş süresi (ortalama 4.8 km/sa ≈ 80 m/dk).
  String? get walkingTimeLabel {
    if (distanceMeters > 12000) return null;
    final minutes = (distanceMeters / 80.0).ceil().clamp(1, 180);
    return '~$minutes dk yürüyüş';
  }
}

class LocationLookupException implements Exception {
  const LocationLookupException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Cihaz veya tarayıcı GPS bilgisini alıp Kalman filtresinden geçirir ve
/// tarihî konumlara göre en yakınları sıralar.
class LocationService {
  const LocationService({
    this.positionProvider,
    this.positionStreamProvider,
    this.timeout = const Duration(seconds: 12),
  });

  /// Testlerde veya özel ortamlarda konum sağlayıcısını enjekte etmek için.
  final Future<LatLng> Function()? positionProvider;

  /// Testlerde canlı GPS akışını enjekte etmek için.
  final Stream<LatLng> Function()? positionStreamProvider;
  final Duration timeout;

  static const Distance _distance = Distance();

  static LocationSettings _buildPlatformLocationSettings({
    int distanceFilterMeters = 2,
    LocationAccuracy? accuracyOverride,
    bool forceLocationManager = false,
  }) {
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      return AndroidSettings(
        accuracy: accuracyOverride ?? LocationAccuracy.high,
        distanceFilter: distanceFilterMeters,
        intervalDuration: const Duration(seconds: 1),
        forceLocationManager: forceLocationManager,
      );
    }
    if (!kIsWeb &&
        (defaultTargetPlatform == TargetPlatform.iOS ||
            defaultTargetPlatform == TargetPlatform.macOS)) {
      return AppleSettings(
        accuracy: accuracyOverride ?? LocationAccuracy.bestForNavigation,
        activityType: ActivityType.fitness,
        distanceFilter: distanceFilterMeters,
      );
    }
    return LocationSettings(
      accuracy: accuracyOverride ?? LocationAccuracy.best,
      distanceFilter: distanceFilterMeters,
    );
  }

  Future<LatLng> getCurrentLocation() async {
    if (positionProvider != null) {
      return positionProvider!();
    }

    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        throw const LocationLookupException(
          'Konum servisleri kapalı görünüyor. Cihazınızdan veya tarayıcınızdan konum servisini açıp tekrar deneyin.',
        );
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }

      if (permission == LocationPermission.denied) {
        throw const LocationLookupException(
          'Konum izni verilmedi. En yakın tarihî konumu bulabilmemiz için konum iznine onay verin.',
        );
      }

      if (permission == LocationPermission.deniedForever) {
        throw const LocationLookupException(
          'Konum izni kalıcı olarak reddedilmiş. Tarayıcı veya cihaz ayarlarından konum iznini etkinleştirebilirsiniz.',
        );
      }

      try {
        final position = await Geolocator.getCurrentPosition(
          locationSettings: _buildPlatformLocationSettings(
            distanceFilterMeters: 0,
          ),
        ).timeout(timeout);
        return LatLng(position.latitude, position.longitude);
      } catch (_) {
        // Android'de kapalı alanlarda veya Google Play Services olmayan cihazlarda
        // LocationManager + orta doğruluk ve son bilinen konum yedeğini dene.
        if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
          try {
            final fallbackPos = await Geolocator.getCurrentPosition(
              locationSettings: _buildPlatformLocationSettings(
                distanceFilterMeters: 0,
                accuracyOverride: LocationAccuracy.medium,
                forceLocationManager: true,
              ),
            ).timeout(const Duration(seconds: 6));
            return LatLng(fallbackPos.latitude, fallbackPos.longitude);
          } catch (_) {
            // Son bilinen konuma geç.
          }
        }

        if (!kIsWeb) {
          try {
            final lastKnown = await Geolocator.getLastKnownPosition();
            if (lastKnown != null) {
              return LatLng(lastKnown.latitude, lastKnown.longitude);
            }
          } catch (_) {
            // Asıl hatayı ilet.
          }
        }

        rethrow;
      }
    } on LocationLookupException {
      rethrow;
    } on TimeoutException {
      throw const LocationLookupException(
        'Konum alınırken zaman aşımı oluştu. Lütfen tekrar deneyin.',
      );
    } catch (_) {
      throw const LocationLookupException(
        'Bu cihazda veya tarayıcı oturumunda konum bilgisi alınamadı.',
      );
    }
  }

  /// Yürüyüş sırasında Kalman filtreli ve doğruluk yarıçaplı canlı konum akışı başlatır.
  Future<Stream<LocationFix>> watchLocationFixes({
    int distanceFilterMeters = 2,
    double maxAccuracyMeters = 150.0,
  }) async {
    if (positionStreamProvider != null) {
      return positionStreamProvider!().map(
        (latLng) => LocationFix(location: latLng),
      );
    }
    // Alt sınıflar (ör. test mock'ları) yalnızca watchLocation() metodunu geçersiz
    // kıldıysa geriye dönük uyumluluk için o akışı sarmala.
    if (runtimeType != LocationService) {
      final legacyStream = await watchLocation(
        distanceFilterMeters: distanceFilterMeters,
      );
      return legacyStream.map((latLng) => LocationFix(location: latLng));
    }

    final serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      throw const LocationLookupException(
        'Konum servisleri kapalı görünüyor. Canlı takip için konum servisini açın.',
      );
    }

    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }

    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      throw const LocationLookupException(
        'Canlı konum takibi için konum izni gerekiyor.',
      );
    }

    final kalmanFilter = GpsKalmanFilter(
      maxAccuracyMeters: maxAccuracyMeters,
      initialMaxAccuracyMeters: 500.0,
      processNoiseMps: 1.8,
    );

    final isAndroid =
        !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

    StreamTransformer<Position, LocationFix> buildTransformer() {
      return StreamTransformer<Position, LocationFix>.fromHandlers(
        handleData: (position, sink) {
          final result = kalmanFilter.update(
            GpsMeasurement(
              latitude: position.latitude,
              longitude: position.longitude,
              accuracyMeters: position.accuracy,
              timestamp: position.timestamp,
              speedMps: position.speed >= 0 ? position.speed : null,
              headingDegrees: position.heading >= 0 ? position.heading : null,
            ),
          );
          if (!result.accepted) return;
          sink.add(
            LocationFix(
              location: result.location,
              accuracyMeters: result.accuracyMeters,
              speedMps: position.speed >= 0 ? position.speed : null,
              headingDegrees: position.heading >= 0 ? position.heading : null,
            ),
          );
        },
      );
    }

    if (!isAndroid) {
      return Geolocator.getPositionStream(
        locationSettings: _buildPlatformLocationSettings(
          distanceFilterMeters: distanceFilterMeters,
        ),
      ).transform(buildTransformer());
    }

    // Android'de FusedLocationProvider hata verirse (ör. Play Services yoksa)
    // otomatik olarak platform LocationManager akışına düş.
    late final StreamController<LocationFix> controller;
    StreamSubscription<LocationFix>? activeSub;
    var usingFallback = false;

    void listenStream({required bool forceLocationManager}) {
      activeSub?.cancel();
      activeSub = Geolocator.getPositionStream(
        locationSettings: _buildPlatformLocationSettings(
          distanceFilterMeters: distanceFilterMeters,
          accuracyOverride:
              forceLocationManager ? LocationAccuracy.medium : LocationAccuracy.high,
          forceLocationManager: forceLocationManager,
        ),
      ).transform(buildTransformer()).listen(
        controller.add,
        onError: (Object error, StackTrace stackTrace) {
          if (!usingFallback) {
            usingFallback = true;
            listenStream(forceLocationManager: true);
          } else {
            controller.addError(error, stackTrace);
          }
        },
      );
    }

    controller = StreamController<LocationFix>(
      onListen: () => listenStream(forceLocationManager: false),
      onCancel: () => activeSub?.cancel(),
    );

    return controller.stream;
  }

  /// Yürüyüş sırasında canlı konum akışı başlatır (Kalman filtreli koordinat akışı).
  Future<Stream<LatLng>> watchLocation({int distanceFilterMeters = 2}) async {
    if (positionStreamProvider != null) {
      return positionStreamProvider!();
    }
    final fixes = await watchLocationFixes(
      distanceFilterMeters: distanceFilterMeters,
    );
    return fixes.map((fix) => fix.location);
  }

  /// Verilen [origin] noktasına göre [places] listesini en yakından en uzağa sıralar.
  static List<NearbyPlaceEntry> findNearestPlaces({
    required LatLng origin,
    required List<HistoricalPlace> places,
    int limit = 3,
  }) {
    if (places.isEmpty) return const [];

    final entries = places
        .map(
          (place) => NearbyPlaceEntry(
            place: place,
            distanceMeters: _distance.as(
              LengthUnit.Meter,
              origin,
              place.coordinates,
            ),
          ),
        )
        .toList()
      ..sort((a, b) => a.distanceMeters.compareTo(b.distanceMeters));

    if (limit <= 0 || entries.length <= limit) {
      return entries;
    }
    return entries.sublist(0, limit);
  }
}
