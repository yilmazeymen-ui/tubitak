import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:frontend/services/places_api_service.dart';
import 'package:frontend/services/places_cache_storage.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('Offline places cache & PlacesApiService fallback', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
    });

    List<Map<String, dynamic>> sampleServerPayload() => [
          {
            'id': 'saat_kulesi',
            'stopNumber': 1,
            'name': 'Çanakkale Saat Kulesi',
            'subtitle': 'İskele Meydanı',
            'category': 'monument',
            'era': 'ottoman',
            'yearLabel': '1897',
            'latitude': 40.149612,
            'longitude': 26.402049,
            'symbolType': 'clockTower',
            'imageFolder': 'assets/images/saat_kulesi/',
            'photos': [
              {
                'assetPath': 'assets/images/saat_kulesi/1.jpg',
                'caption': '[Eski] 1900 başları',
              },
            ],
            'summary': 'Tarihî saat kulesi.',
            'history': '1897 yılında yapıldı.',
            'culturalNote': 'Buluşma noktası.',
            'address': 'Merkez / Çanakkale',
            'sources': ['Müdürlük'],
            'arEnabled': true,
            'arTriggerRadiusMeters': 180,
            'arHeightMeters': 14.5,
            'arShortGuide': 'Beş katlı tarihî kule.',
          },
          {
            'id': 'uzak_nokta',
            'stopNumber': 2,
            'name': 'Uzak Durak',
            'subtitle': 'Gelibolu',
            'category': 'castle',
            'era': 'ottoman',
            'yearLabel': '1462',
            'latitude': 40.250000,
            'longitude': 26.550000,
            'symbolType': 'castle',
            'imageFolder': '',
            'photos': [],
            'summary': 'Uzak kale.',
            'history': '',
            'culturalNote': '',
            'address': 'Gelibolu',
            'sources': [],
            'arEnabled': true,
            'arTriggerRadiusMeters': 150,
            'arHeightMeters': 8.0,
          },
        ];

    test('saves places on online fetch and serves cached places + AR offline',
        () async {
      var online = true;
      final client = MockClient((request) async {
        if (!online) {
          throw Exception('No internet connection');
        }
        if (request.url.path.endsWith('/api/places')) {
          return http.Response(
            jsonEncode(sampleServerPayload()),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }
        return http.Response('Not found', 404);
      });

      final cache = const PlacesCacheStorage(
        storageKey: 'test_places_cache_v1',
      );
      final api = PlacesApiService(
        baseUrl: 'http://localhost:5000',
        client: client,
        cacheStorage: cache,
      );
      addTearDown(api.dispose);

      // 1. Çevrimiçi çekim: önbelleğe yazılmalı
      final onlinePlaces = await api.fetchPlaces();
      expect(onlinePlaces.length, 2);
      expect(api.lastFetchFromCache, isFalse);
      expect(onlinePlaces.first.arHeightMeters, 14.5);

      final snapshot = await cache.load();
      expect(snapshot, isNotNull);
      expect(snapshot!.places.length, 2);

      // 2. İnternet kesilince fetchPlaces önbellekten dönmeli
      online = false;
      final offlinePlaces = await api.fetchPlaces();
      expect(offlinePlaces.length, 2);
      expect(api.lastFetchFromCache, isTrue);
      expect(offlinePlaces.first.id, 'saat_kulesi');
      expect(offlinePlaces.first.arShortGuide, 'Beş katlı tarihî kule.');

      // 3. İnternet kesilince fetchNearbyArPlaces önbellekten mesafe hesaplamalı
      final nearbyOffline = await api.fetchNearbyArPlaces(
        lat: 40.1493,
        lng: 26.4020,
        radiusMeters: 500,
      );
      expect(api.lastFetchFromCache, isTrue);
      expect(nearbyOffline.length, 1);
      expect(nearbyOffline.first.place.id, 'saat_kulesi');
      expect(nearbyOffline.first.isWithinTriggerRadius, isTrue);
    });

    test('throws PlacesApiException when offline and cache is empty', () async {
      final client = MockClient((_) async {
        throw Exception('Network unreachable');
      });

      final api = PlacesApiService(
        baseUrl: 'http://localhost:5000',
        client: client,
        cacheStorage: const PlacesCacheStorage(
          storageKey: 'empty_cache_test_v1',
        ),
      );
      addTearDown(api.dispose);

      await expectLater(
        api.fetchPlaces(),
        throwsA(isA<PlacesApiException>()),
      );
      expect(api.lastFetchFromCache, isFalse);
    });
  });
}
