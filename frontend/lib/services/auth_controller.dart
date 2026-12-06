import 'package:flutter/foundation.dart';

import '../models/admin_models.dart';
import 'auth_service.dart';

class AuthController extends ChangeNotifier {
  AuthController({AuthService? authService})
      : _authService = authService ?? AuthService(),
        _ownsAuthService = authService == null;

  final AuthService _authService;
  final bool _ownsAuthService;

  AuthSession? _session;
  bool _isInitialized = false;

  AuthService get authService => _authService;
  AuthSession? get session => _session;
  AuthUser? get user => _session?.user;
  bool get isInitialized => _isInitialized;
  bool get isLoggedIn => _session != null && !_session!.isExpired;
  bool get isAdmin => user?.isAdmin ?? false;
  bool get isAdminOrModerator => user?.isAdminOrModerator ?? false;

  Future<void> restoreSession() async {
    final saved = await _authService.loadSavedSession();
    if (saved == null) {
      _session = null;
      _isInitialized = true;
      notifyListeners();
      return;
    }

    // Önce yerel oturumu hızlıca yansıt, ardından sunucuda doğrula
    _session = saved;
    _isInitialized = true;
    notifyListeners();

    final verifiedUser = await _authService.verifyToken(saved.token);
    if (verifiedUser != null) {
      final refreshed = AuthSession(
        token: saved.token,
        expiresAtUtc: saved.expiresAtUtc,
        user: verifiedUser,
      );
      await _authService.saveSession(refreshed);
      _session = refreshed;
      notifyListeners();
    } else {
      await _authService.clearSession();
      _session = null;
      notifyListeners();
    }
  }

  Future<AuthSession> login({
    required String email,
    required String password,
  }) async {
    final session = await _authService.login(
      email: email,
      password: password,
      requireAdmin: false,
    );
    _session = session;
    _isInitialized = true;
    notifyListeners();
    return session;
  }

  Future<RegisterCodeResult> sendRegisterCode({
    required String email,
  }) {
    return _authService.sendRegisterCode(email: email);
  }

  Future<AuthSession> register({
    required String email,
    required String displayName,
    required String password,
    required String code,
  }) async {
    final session = await _authService.register(
      email: email,
      displayName: displayName,
      password: password,
      code: code,
    );
    _session = session;
    _isInitialized = true;
    notifyListeners();
    return session;
  }

  Future<AuthSession> updateDisplayName(String displayName) async {
    final current = _session;
    if (current == null) {
      throw const AuthException('Oturum açık değil.');
    }

    final updated = await _authService.updateProfile(
      token: current.token,
      displayName: displayName,
    );
    _session = updated;
    notifyListeners();
    return updated;
  }

  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    final current = _session;
    if (current == null) {
      throw const AuthException('Oturum açık değil.');
    }

    await _authService.changePassword(
      token: current.token,
      currentPassword: currentPassword,
      newPassword: newPassword,
    );
  }

  Future<void> deleteAccount(String password) async {
    final current = _session;
    if (current == null) {
      throw const AuthException('Oturum açık değil.');
    }

    await _authService.deleteAccount(
      token: current.token,
      password: password,
    );
    _session = null;
    notifyListeners();
  }

  void setSessionFromExternal(AuthSession? session) {
    _session = session;
    _isInitialized = true;
    notifyListeners();
  }

  Future<void> logout() async {
    await _authService.clearSession();
    _session = null;
    notifyListeners();
  }

  @override
  void dispose() {
    if (_ownsAuthService) {
      _authService.dispose();
    }
    super.dispose();
  }
}
