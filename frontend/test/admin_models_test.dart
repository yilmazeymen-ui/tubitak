import 'package:flutter_test/flutter_test.dart';
import 'package:frontend/config/api_config.dart';
import 'package:frontend/models/admin_models.dart';
import 'package:frontend/models/historical_place.dart';

void main() {
  group('ApiConfig.resolveMediaUrl', () {
    test('resolves relative /uploads/ path against baseUrl', () {
      final url = ApiConfig.resolveMediaUrl(
        '/uploads/places/truva/1.jpg',
        customBaseUrl: 'https://api.example.com/',
      );
      expect(url, 'https://api.example.com/uploads/places/truva/1.jpg');
    });

    test('keeps absolute http/https and data URIs untouched', () {
      expect(
        ApiConfig.resolveMediaUrl('https://cdn.example.com/a.png'),
        'https://cdn.example.com/a.png',
      );
      expect(
        ApiConfig.resolveMediaUrl('data:image/png;base64,AAA'),
        'data:image/png;base64,AAA',
      );
      expect(
        ApiConfig.resolveMediaUrl('assets/images/truva_ati/1.jpg'),
        'assets/images/truva_ati/1.jpg',
      );
    });
  });

  group('PlacePhoto', () {
    test('treats /uploads/ paths as network images', () {
      const photo = PlacePhoto(
        assetPath: '/uploads/places/test/img.jpg',
        caption: 'Test',
      );
      expect(photo.isNetworkImage, isTrue);
      expect(photo.resolvedUrl, endsWith('/uploads/places/test/img.jpg'));
    });
  });

  group('Admin models JSON parsing', () {
    test('parses AdminPlaceItem with photos and sources', () {
      final item = AdminPlaceItem.fromJson({
        'id': 'truva-ati',
        'cityId': 17,
        'cityName': 'Çanakkale',
        'citySlug': 'canakkale',
        'stopNumber': 1,
        'status': 'Approved',
        'isAnonymous': false,
        'submittedByDisplayName': 'Admin',
        'submittedByEmail': 'admin@test.com',
        'createdAtUtc': '2026-12-02T10:00:00Z',
        'name': 'Truva Atı',
        'subtitle': 'Kordon',
        'category': 'monument',
        'era': 'antiquity',
        'yearLabel': '2004',
        'latitude': 40.1519,
        'longitude': 26.4058,
        'symbolType': 'trojanHorse',
        'summary': 'Özet',
        'history': 'Tarihçe',
        'culturalNote': 'Not',
        'address': 'Merkez',
        'photos': [
          {
            'id': 5,
            'assetPath': '/uploads/places/truva-ati/1.jpg',
            'caption': 'Ön görünüm',
            'sortOrder': 1,
          }
        ],
        'sources': ['Kaynak 1'],
      });

      expect(item.id, 'truva-ati');
      expect(item.cityId, 17);
      expect(item.photos.length, 1);
      expect(item.photos.first.isNetworkImage, isTrue);
      expect(item.sources, ['Kaynak 1']);
    });

    test('parses AdminUserItem and CityItem', () {
      final user = AdminUserItem.fromJson({
        'id': '11111111-1111-1111-1111-111111111111',
        'email': 'admin@example.com',
        'displayName': 'Yönetici',
        'role': 'Admin',
        'isActive': true,
        'createdAtUtc': '2026-12-02T10:00:00Z',
        'submissionCount': 4,
      });
      expect(user.isAdmin, isTrue);
      expect(user.submissionCount, 4);

      final city = CityItem.fromJson({
        'id': 17,
        'name': 'Çanakkale',
        'slug': 'canakkale',
        'latitude': 40.1494,
        'longitude': 26.4036,
        'approvedPlaceCount': 5,
      });
      expect(city.id, 17);
      expect(city.approvedPlaceCount, 5);
    });
  });
}
