import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frontend/main.dart';
import 'package:frontend/services/auth_service.dart';
import 'package:frontend/services/places_api_service.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
  });

  group('AuthService', () {
    test('register, updateProfile, changePassword ve deleteAccount akışı',
        () async {
      final expiresAt =
          DateTime.now().toUtc().add(const Duration(hours: 2)).toIso8601String();
      var currentDisplayName = 'Zeynep Demir';

      final mockClient = MockClient((request) async {
        final body = request.body.isNotEmpty
            ? jsonDecode(request.body) as Map<String, dynamic>
            : <String, dynamic>{};

        if (request.url.path == '/api/auth/register/send-code' &&
            request.method == 'POST') {
          expect(body['email'], 'zeynep@example.com');
          return http.Response.bytes(
            utf8.encode(jsonEncode({
              'message': 'Doğrulama kodu e-posta adresinize gönderildi.',
              'expiresInSeconds': 600,
              'resendAfterSeconds': 60,
            })),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }

        if (request.url.path == '/api/auth/register' &&
            request.method == 'POST') {
          expect(body['email'], 'zeynep@example.com');
          expect(body['displayName'], 'Zeynep Demir');
          expect(body['password'], 'secret123');
          expect(body['code'], '123456');
          return http.Response.bytes(
            utf8.encode(jsonEncode({
              'token': 'jwt-token-1',
              'expiresAtUtc': expiresAt,
              'user': {
                'id': '11111111-1111-1111-1111-111111111111',
                'email': 'zeynep@example.com',
                'displayName': currentDisplayName,
                'role': 'User',
                'createdAtUtc': '2026-12-03T10:00:00Z',
              },
            })),
            201,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }

        if (request.url.path == '/api/auth/me' && request.method == 'PUT') {
          expect(request.headers['Authorization'], 'Bearer jwt-token-1');
          currentDisplayName = body['displayName'] as String;
          return http.Response.bytes(
            utf8.encode(jsonEncode({
              'token': 'jwt-token-2',
              'expiresAtUtc': expiresAt,
              'user': {
                'id': '11111111-1111-1111-1111-111111111111',
                'email': 'zeynep@example.com',
                'displayName': currentDisplayName,
                'role': 'User',
                'createdAtUtc': '2026-12-03T10:00:00Z',
              },
            })),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }

        if (request.url.path == '/api/auth/change-password' &&
            request.method == 'POST') {
          expect(request.headers['Authorization'], 'Bearer jwt-token-2');
          expect(body['currentPassword'], 'secret123');
          expect(body['newPassword'], 'newSecret456');
          return http.Response.bytes(
            utf8.encode(jsonEncode({'message': 'Parolanız başarıyla güncellendi.'})),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }

        if (request.url.path == '/api/auth/delete-account' &&
            request.method == 'POST') {
          expect(request.headers['Authorization'], 'Bearer jwt-token-2');
          expect(body['password'], 'newSecret456');
          return http.Response.bytes(
            utf8.encode(jsonEncode({'message': 'Hesabınız kalıcı olarak silindi.'})),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }

        return http.Response('Not Found', 404);
      });

      final authService = AuthService(
        baseUrl: 'http://localhost:5240',
        client: mockClient,
      );

      final codeResult = await authService.sendRegisterCode(
        email: 'zeynep@example.com',
      );
      expect(codeResult.expiresInSeconds, 600);
      expect(codeResult.resendAfterSeconds, 60);

      final registered = await authService.register(
        email: 'zeynep@example.com',
        displayName: 'Zeynep Demir',
        password: 'secret123',
        code: '123456',
      );
      expect(registered.token, 'jwt-token-1');
      expect(registered.user.displayName, 'Zeynep Demir');
      expect(registered.user.isAdmin, isFalse);
      expect(registered.user.initials, 'ZD');

      final saved = await authService.loadSavedSession();
      expect(saved, isNotNull);
      expect(saved!.token, 'jwt-token-1');

      final updated = await authService.updateProfile(
        token: registered.token,
        displayName: 'Zeynep Kaya',
      );
      expect(updated.token, 'jwt-token-2');
      expect(updated.user.displayName, 'Zeynep Kaya');

      await authService.changePassword(
        token: updated.token,
        currentPassword: 'secret123',
        newPassword: 'newSecret456',
      );

      await authService.deleteAccount(
        token: updated.token,
        password: 'newSecret456',
      );
      expect(await authService.loadSavedSession(), isNull);
    });

    test('login requireAdmin:true iken normal kullanıcıyı reddeder', () async {
      final expiresAt =
          DateTime.now().toUtc().add(const Duration(hours: 2)).toIso8601String();
      final mockClient = MockClient((request) async {
        return http.Response.bytes(
          utf8.encode(jsonEncode({
            'token': 'user-token',
            'expiresAtUtc': expiresAt,
            'user': {
              'id': '22222222-2222-2222-2222-222222222222',
              'email': 'uye@example.com',
              'displayName': 'Üye',
              'role': 'User',
            },
          })),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      });

      final authService = AuthService(
        baseUrl: 'http://localhost:5240',
        client: mockClient,
      );

      await expectLater(
        () => authService.login(
          email: 'uye@example.com',
          password: 'password',
          requireAdmin: true,
        ),
        throwsA(isA<AuthException>()),
      );

      final userSession = await authService.login(
        email: 'uye@example.com',
        password: 'password',
        requireAdmin: false,
      );
      expect(userSession.user.displayName, 'Üye');
    });
  });

  testWidgets(
    'Ziyaretçi Ana Menüden hesap oluşturabilir, profilini güncelleyip çıkış yapabilir',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final expiresAt =
          DateTime.now().toUtc().add(const Duration(hours: 2)).toIso8601String();

      final mockAuthClient = MockClient((request) async {
        final body = request.body.isNotEmpty
            ? jsonDecode(request.body) as Map<String, dynamic>
            : <String, dynamic>{};

        if (request.url.path == '/api/auth/register/send-code') {
          expect(body['email'], 'ali@example.com');
          return http.Response.bytes(
            utf8.encode(jsonEncode({
              'message': 'Doğrulama kodu e-posta adresinize gönderildi.',
              'expiresInSeconds': 600,
              'resendAfterSeconds': 60,
            })),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }

        if (request.url.path == '/api/auth/register') {
          expect(body['code'], '654321');
          return http.Response.bytes(
            utf8.encode(jsonEncode({
              'token': 'tok-reg',
              'expiresAtUtc': expiresAt,
              'user': {
                'id': '33333333-3333-3333-3333-333333333333',
                'email': body['email'],
                'displayName': body['displayName'],
                'role': 'User',
                'createdAtUtc': '2026-12-03T10:00:00Z',
              },
            })),
            201,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }

        if (request.url.path == '/api/auth/me' && request.method == 'PUT') {
          return http.Response.bytes(
            utf8.encode(jsonEncode({
              'token': 'tok-upd',
              'expiresAtUtc': expiresAt,
              'user': {
                'id': '33333333-3333-3333-3333-333333333333',
                'email': 'ali@example.com',
                'displayName': body['displayName'],
                'role': 'User',
                'createdAtUtc': '2026-12-03T10:00:00Z',
              },
            })),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }

        return http.Response('Not Found', 404);
      });

      final mockPlacesClient = MockClient((request) async {
        return http.Response('[]', 200);
      });

      final authService = AuthService(
        baseUrl: 'http://localhost:5240',
        client: mockAuthClient,
      );
      final placesService = PlacesApiService(
        baseUrl: 'http://localhost:5240',
        client: mockPlacesClient,
      );

      await tester.pumpWidget(
        AdimAdimCanakkaleApp(
          enableNetworkTiles: false,
          placesApiService: placesService,
          authService: authService,
        ),
      );
      await tester.pumpAndSettle();

      // Misafir durumunda üst menüde Giriş Yap ve Hesap Oluştur görünmeli
      expect(find.text('Giriş Yap'), findsOneWidget);
      expect(find.text('Hesap Oluştur'), findsOneWidget);

      // Hesap Oluştur penceresini aç
      await tester.tap(find.text('Hesap Oluştur'));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Görünen Ad'),
        'Ali Yılmaz',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'E-posta Adresi'),
        'ali@example.com',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Parola'),
        'AliYilmaz1',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Parola (Tekrar)'),
        'AliYilmaz1',
      );

      // 1. Adım: Doğrulama kodu gönder
      await tester.tap(
        find.descendant(
          of: find.byType(Dialog),
          matching: find.widgetWithText(FilledButton, 'Doğrulama Kodu Gönder'),
        ),
      );
      await tester.pumpAndSettle();

      // 2. Adım: 6 haneli doğrulama kodunu gir ve hesabı oluştur
      await tester.enterText(
        find.byKey(const ValueKey('auth_verification_code_field')),
        '654321',
      );
      await tester.tap(
        find.descendant(
          of: find.byType(Dialog),
          matching:
              find.widgetWithText(FilledButton, 'Doğrula ve Hesap Oluştur'),
        ),
      );
      await tester.pumpAndSettle();

      // Artık üst menüde kullanıcı adı görünmeli
      expect(find.text('Ali Yılmaz'), findsOneWidget);

      // Hesap menüsünü aç -> Hesabım & Ayarlar
      await tester.tap(find.text('Ali Yılmaz'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Hesabım & Ayarlar'));
      await tester.pumpAndSettle();

      expect(find.text('Profil Bilgileri'), findsOneWidget);
      expect(find.text('Parola Değiştir'), findsOneWidget);
      expect(find.text('Hesabı Sil'), findsNWidgets(2));

      // Görünen adı güncelle
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Görünen Ad'),
        'Ali Veli',
      );
      await tester.tap(find.text('Kaydet'));
      await tester.pumpAndSettle();

      expect(find.text('Görünen adınız güncellendi.'), findsOneWidget);

      // Çıkış yap
      await tester.tap(find.text('Çıkış Yap'));
      await tester.pumpAndSettle();

      // Tekrar misafir durumuna dönmeli
      expect(find.text('Giriş Yap'), findsOneWidget);
    },
  );
}
