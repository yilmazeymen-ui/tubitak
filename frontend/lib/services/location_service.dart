import 'dart:async';

import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

import '../models/historical_place.dart';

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

/// Cihaz veya tarayıcı GPS bilgisini alıp tarihî konumlara göre en yakınları sıralar.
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

      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
        ),
      ).timeout(timeout);

      return LatLng(position.latitude, position.longitude);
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

  /// Yürüyüş sırasında canlı konum akışı başlatır.
  Future<Stream<LatLng>> watchLocation({int distanceFilterMeters = 4}) async {
    if (positionStreamProvider != null) {
      return positionStreamProvider!();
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

    return Geolocator.getPositionStream(
      locationSettings: LocationSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: distanceFilterMeters,
      ),
    )
        .where((position) => position.accuracy <= 60.0)
        .map((position) => LatLng(position.latitude, position.longitude));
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
