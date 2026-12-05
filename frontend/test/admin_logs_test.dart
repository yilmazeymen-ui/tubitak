import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frontend/screens/admin/admin_logs_tab.dart';
import 'package:frontend/services/admin_api_service.dart';
import 'package:frontend/theme/app_theme.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  group('AdminLogsTab & AdminApiService audit logs', () {
    testWidgets(
      'loads summary and paged logs, filters by level, opens detail dialog, and exports CSV',
      (tester) async {
        final requestedUris = <Uri>[];
        String? savedCsvName;
        Uint8List? savedCsvBytes;

        final mockClient = MockClient((request) async {
          requestedUris.add(request.url);

          if (request.url.path.endsWith('/api/admin/logs/summary')) {
            return http.Response(
              jsonEncode({
                'totalCount': 42,
                'last24HoursCount': 12,
                'last7DaysCount': 28,
                'failedLoginsLast24Hours': 3,
                'errorsLast24Hours': 1,
                'byCategory': {'Auth': 20, 'Place': 22},
                'byLevel': {'Info': 38, 'Warning': 3, 'Error': 1},
                'recentLogs': [],
              }),
              200,
              headers: {'content-type': 'application/json; charset=utf-8'},
            );
          }

          if (request.url.path.endsWith('/api/admin/logs/export')) {
            return http.Response(
              'Id,Level,Category,Action,Summary\n101,Warning,Auth,Auth.LoginFailed,Hatali sifre\n',
              200,
              headers: {'content-type': 'text/csv; charset=utf-8'},
            );
          }

          if (request.url.path.endsWith('/api/admin/logs/101')) {
            return http.Response(
              jsonEncode({
                'id': 101,
                'createdAtUtc': '2026-12-05T18:30:00Z',
                'level': 'Warning',
                'category': 'Auth',
                'action': 'Auth.LoginFailed',
                'actorEmail': 'test@example.com',
                'actorDisplayName': 'Test Kullanici',
                'actorRole': 'User',
                'summary': 'Hatalı şifre denemesi',
                'detailsJson': '{"attemptCount":3,"locked":false}',
                'ipAddress': '127.0.0.1',
                'userAgent': 'FlutterTest/1.0',
                'httpMethod': 'POST',
                'requestPath': '/api/auth/login',
                'statusCode': 401,
              }),
              200,
              headers: {'content-type': 'application/json; charset=utf-8'},
            );
          }

          if (request.url.path.endsWith('/api/admin/logs')) {
            final levelFilter = request.url.queryParameters['level'];
            final items = [
              {
                'id': 101,
                'createdAtUtc': '2026-12-05T18:30:00Z',
                'level': 'Warning',
                'category': 'Auth',
                'action': 'Auth.LoginFailed',
                'actorEmail': 'test@example.com',
                'actorDisplayName': 'Test Kullanici',
                'summary': 'Hatalı şifre denemesi',
                'ipAddress': '127.0.0.1',
                'statusCode': 401,
              },
              if (levelFilter == null || levelFilter == 'Info')
                {
                  'id': 102,
                  'createdAtUtc': '2026-12-05T19:00:00Z',
                  'level': 'Info',
                  'category': 'Place',
                  'action': 'Place.Approved',
                  'actorEmail': 'admin@example.com',
                  'actorDisplayName': 'Admin',
                  'summary': 'Saat Kulesi onaylandı',
                  'statusCode': 200,
                },
            ];
            return http.Response(
              jsonEncode({
                'items': items,
                'page': 1,
                'pageSize': 25,
                'totalCount': items.length,
                'totalPages': 1,
              }),
              200,
              headers: {'content-type': 'application/json; charset=utf-8'},
            );
          }

          return http.Response('Not found', 404);
        });

        final apiService = AdminApiService(
          token: 'test-jwt',
          baseUrl: 'http://localhost:5000',
          client: mockClient,
        );
        addTearDown(apiService.dispose);

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.lightTheme,
            home: Scaffold(
              body: AdminLogsTab(
                apiService: apiService,
                onUnauthorized: () {},
                onSaveCsvFile: (fileName, bytes) async {
                  savedCsvName = fileName;
                  savedCsvBytes = bytes;
                  return true;
                },
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Özet kartları ve her iki kayıt görünmeli
        expect(find.text('Denetim Kayıtları'), findsOneWidget);
        expect(find.text('42'), findsOneWidget);
        expect(find.text('Hatalı şifre denemesi'), findsOneWidget);
        expect(find.text('Saat Kulesi onaylandı'), findsOneWidget);

        // Uyarı (Warning) seviyesi filtresine geç
        await tester.tap(find.byKey(const ValueKey('admin_logs_level_warning')));
        await tester.pumpAndSettle();

        expect(find.text('Hatalı şifre denemesi'), findsOneWidget);
        expect(find.text('Saat Kulesi onaylandı'), findsNothing);
        expect(
          requestedUris.any(
            (u) =>
                u.path.endsWith('/api/admin/logs') &&
                u.queryParameters['level'] == 'Warning',
          ),
          isTrue,
        );

        // Kayıt satırına tıklayınca detay penceresi açılmalı
        await tester.tap(find.byKey(const ValueKey('admin_log_row_101')));
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey('admin_log_detail_dialog')),
          findsOneWidget,
        );
        expect(find.textContaining('"attemptCount": 3'), findsOneWidget);
        expect(find.textContaining('POST /api/auth/login'), findsOneWidget);

        await tester.tap(find.text('Kapat'));
        await tester.pumpAndSettle();

        // CSV Dışa Aktar
        await tester.tap(
          find.byKey(const ValueKey('admin_logs_export_csv_button')),
        );
        await tester.pumpAndSettle();

        expect(savedCsvName, endsWith('.csv'));
        expect(savedCsvBytes, isNotNull);
        expect(
          utf8.decode(savedCsvBytes!),
          contains('Auth.LoginFailed'),
        );
      },
    );
  });
}
