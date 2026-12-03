import 'dart:async';
import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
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

class RegisterCodeResult {
  const RegisterCodeResult({
    required this.message,
    required this.expiresInSeconds,
    required this.resendAfterSeconds,
  });

  final String message;
  final int expiresInSeconds;
  final int resendAfterSeconds;

  factory RegisterCodeResult.fromJson(Map<String, dynamic> json) {
    return RegisterCodeResult(
      message: (json['message'] as String?) ??
          'Doğrulama kodu e-posta adresinize gönderildi.',
      expiresInSeconds: (json['expiresInSeconds'] as num?)?.toInt() ?? 600,
      resendAfterSeconds: (json['resendAfterSeconds'] as num?)?.toInt() ?? 60,
    );
  }
}

class AuthService {
  AuthService({
    String? baseUrl,
    http.Client? client,
    FlutterSecureStorage? secureStorage,
    this.timeout = const Duration(seconds: 12),
  })  : baseUrl = baseUrl ?? ApiConfig.baseUrl,
        _client = client ?? http.Client(),
        _ownsClient = client == null,
        _secureStorage = secureStorage ?? const FlutterSecureStorage();

  static const String _sessionKey = 'adim_adim_auth_session_v1';
  static const String _legacyAdminSessionKey = 'adim_adim_admin_session_v1';

  static String? validatePasswordPolicy(String? password) {
    if (password == null || password.length < 8) {
      return 'Parola en az 8 karakter olmalıdır';
    }
    if (password.length > 128) {
      return 'Parola en fazla 128 karakter olabilir';
    }
    final hasUpper = RegExp(r'[A-Z]').hasMatch(password);
    final hasLower = RegExp(r'[a-z]').hasMatch(password);
    final hasDigit = RegExp(r'[0-9]').hasMatch(password);
    if (!hasUpper || !hasLower || !hasDigit) {
      return 'Parola en az 1 büyük harf, 1 küçük harf ve 1 rakam içermelidir';
    }
    return null;
  }

  final String baseUrl;
  final http.Client _client;
  final bool _ownsClient;
  final FlutterSecureStorage _secureStorage;
  final Duration timeout;

  Future<AuthSession?> loadSavedSession() async {
    try {
      String? raw = await _secureStorage.read(key: _sessionKey);
      var migratedFromPrefs = false;

      if (raw == null || raw.isEmpty) {
        final prefs = await SharedPreferences.getInstance();
        raw = prefs.getString(_sessionKey) ??
            prefs.getString(_legacyAdminSessionKey);
        if (raw != null && raw.isNotEmpty) {
          migratedFromPrefs = true;
        }
      }

      if (raw == null || raw.isEmpty) return null;

      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return null;

      final session = AuthSession.fromJson(decoded);
      if (session.token.isEmpty || session.isExpired) {
        await clearSession();
        return null;
      }

      if (migratedFromPrefs) {
        await saveSession(session);
      }

      return session;
    } catch (_) {
      return null;
    }
  }

  Future<void> saveSession(AuthSession session) async {
    await _secureStorage.write(
      key: _sessionKey,
      value: jsonEncode(session.toJson()),
    );
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_sessionKey);
    await prefs.remove(_legacyAdminSessionKey);
  }

  Future<void> clearSession() async {
    await _secureStorage.delete(key: _sessionKey);
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_sessionKey);
    await prefs.remove(_legacyAdminSessionKey);
  }

  Future<RegisterCodeResult> sendRegisterCode({
    required String email,
  }) async {
    final uri = Uri.parse('$baseUrl/api/auth/register/send-code');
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
            }),
          )
          .timeout(timeout);

      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw AuthException(
          _extractError(response, 'Doğrulama kodu gönderilemedi.'),
        );
      }

      final decoded =
          jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
      return RegisterCodeResult.fromJson(decoded);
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

  Future<AuthSession> register({
    required String email,
    required String displayName,
    required String password,
    required String code,
  }) async {
    final uri = Uri.parse('$baseUrl/api/auth/register');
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
              'displayName': displayName.trim(),
              'password': password,
              'code': code.trim(),
            }),
          )
          .timeout(timeout);

      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw AuthException(_extractError(response, 'Kayıt oluşturulamadı.'));
      }

      final decoded =
          jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
      final session = AuthSession.fromJson(decoded);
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

  Future<AuthSession> login({
    required String email,
    required String password,
    bool requireAdmin = false,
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
      if (requireAdmin && !session.user.isAdmin) {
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

  Future<AuthSession> updateProfile({
    required String token,
    required String displayName,
  }) async {
    final uri = Uri.parse('$baseUrl/api/auth/me');
    try {
      final response = await _client
          .put(
            uri,
            headers: {
              'Content-Type': 'application/json',
              'Accept': 'application/json',
              'Authorization': 'Bearer $token',
            },
            body: jsonEncode({
              'displayName': displayName.trim(),
            }),
          )
          .timeout(timeout);

      if (response.statusCode == 401) {
        throw const AuthException('Oturumunuzun süresi dolmuş. Lütfen tekrar giriş yapın.');
      }

      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw AuthException(_extractError(response, 'Profil güncellenemedi.'));
      }

      final decoded =
          jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
      final session = AuthSession.fromJson(decoded);
      await saveSession(session);
      return session;
    } on AuthException {
      rethrow;
    } on TimeoutException {
      throw const AuthException(
        'Sunucuya bağlanırken zaman aşımı oluştu.',
      );
    } on Exception {
      throw AuthException('Sunucuya ($baseUrl) bağlanılamadı.');
    }
  }

  Future<void> changePassword({
    required String token,
    required String currentPassword,
    required String newPassword,
  }) async {
    final uri = Uri.parse('$baseUrl/api/auth/change-password');
    try {
      final response = await _client
          .post(
            uri,
            headers: {
              'Content-Type': 'application/json',
              'Accept': 'application/json',
              'Authorization': 'Bearer $token',
            },
            body: jsonEncode({
              'currentPassword': currentPassword,
              'newPassword': newPassword,
            }),
          )
          .timeout(timeout);

      if (response.statusCode == 401) {
        throw const AuthException('Oturumunuzun süresi dolmuş. Lütfen tekrar giriş yapın.');
      }

      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw AuthException(_extractError(response, 'Parola güncellenemedi.'));
      }
    } on AuthException {
      rethrow;
    } on TimeoutException {
      throw const AuthException(
        'Sunucuya bağlanırken zaman aşımı oluştu.',
      );
    } on Exception {
      throw AuthException('Sunucuya ($baseUrl) bağlanılamadı.');
    }
  }

  Future<void> deactivateAccount({
    required String token,
    required String password,
  }) async {
    final uri = Uri.parse('$baseUrl/api/auth/deactivate');
    try {
      final response = await _client
          .post(
            uri,
            headers: {
              'Content-Type': 'application/json',
              'Accept': 'application/json',
              'Authorization': 'Bearer $token',
            },
            body: jsonEncode({
              'password': password,
            }),
          )
          .timeout(timeout);

      if (response.statusCode == 401) {
        throw const AuthException('Oturumunuzun süresi dolmuş. Lütfen tekrar giriş yapın.');
      }

      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw AuthException(_extractError(response, 'Hesap pasife alınamadı.'));
      }

      await clearSession();
    } on AuthException {
      rethrow;
    } on TimeoutException {
      throw const AuthException(
        'Sunucuya bağlanırken zaman aşımı oluştu.',
      );
    } on Exception {
      throw AuthException('Sunucuya ($baseUrl) bağlanılamadı.');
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
