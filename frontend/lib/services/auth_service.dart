import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../config/api_config.dart';
import '../models/admin_models.dart';

class AuthException implements Exception {
  const AuthException(this.message);

  final String message;

  @override
  String toString() => message;
}

class AuthService {
  AuthService({
    String? baseUrl,
    http.Client? client,
    this.timeout = const Duration(seconds: 12),
  })  : baseUrl = baseUrl ?? ApiConfig.baseUrl,
        _client = client ?? http.Client(),
        _ownsClient = client == null;

  static const String _sessionKey = 'adim_adim_admin_session_v1';

  final String baseUrl;
  final http.Client _client;
  final bool _ownsClient;
  final Duration timeout;

  Future<AuthSession?> loadSavedSession() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_sessionKey);
      if (raw == null || raw.isEmpty) return null;

      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return null;

      final session = AuthSession.fromJson(decoded);
      if (session.token.isEmpty || session.isExpired) {
        await clearSession();
        return null;
      }

      return session;
    } catch (_) {
      return null;
    }
  }

  Future<void> saveSession(AuthSession session) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_sessionKey, jsonEncode(session.toJson()));
  }

  Future<void> clearSession() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_sessionKey);
  }

  Future<AuthSession> login({
    required String email,
    required String password,
  }) async {
    final uri = Uri.parse('$baseUrl/api/auth/login');
    try {
      final response = await _client
          .post(
            uri,
            headers: const {
              'Content-Type': 'application/json',
              'Accept': 'application/json',
            },
            body: jsonEncode({
              'email': email.trim(),
              'password': password,
            }),
          )
          .timeout(timeout);

      if (response.statusCode == 401) {
        throw const AuthException('E-posta veya parola hatalı ya da hesap pasif.');
      }

      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw AuthException(_extractError(response, 'Giriş yapılamadı.'));
      }

      final decoded =
          jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
      final session = AuthSession.fromJson(decoded);
      if (!session.user.isAdmin) {
        throw const AuthException(
          'Bu hesap admin yetkisine sahip değil. Yalnızca Admin rolündeki hesaplar panele girebilir.',
        );
      }

      await saveSession(session);
      return session;
    } on AuthException {
      rethrow;
    } on TimeoutException {
      throw const AuthException(
        'Sunucuya bağlanırken zaman aşımı oluştu. Backend sunucusunun çalıştığından emin olun.',
      );
    } on Exception {
      throw AuthException('Sunucuya ($baseUrl) bağlanılamadı.');
    }
  }

  Future<AuthUser?> verifyToken(String token) async {
    final uri = Uri.parse('$baseUrl/api/auth/me');
    try {
      final response = await _client
          .get(
            uri,
            headers: {
              'Accept': 'application/json',
              'Authorization': 'Bearer $token',
            },
          )
          .timeout(timeout);

      if (response.statusCode != 200) {
        return null;
      }

      final decoded =
          jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
      return AuthUser.fromJson(decoded);
    } catch (_) {
      return null;
    }
  }

  String _extractError(http.Response response, String fallback) {
    try {
      final decoded = jsonDecode(utf8.decode(response.bodyBytes));
      if (decoded is Map<String, dynamic> && decoded['message'] is String) {
        return decoded['message'] as String;
      }
    } catch (_) {
      // ignore parse errors
    }
    return '$fallback (HTTP ${response.statusCode})';
  }

  void dispose() {
    if (_ownsClient) {
      _client.close();
    }
  }
}
