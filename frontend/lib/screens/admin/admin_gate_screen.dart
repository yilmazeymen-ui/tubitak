import 'package:flutter/material.dart';

import '../../models/admin_models.dart';
import '../../services/app_router.dart';
import '../../services/auth_controller.dart';
import '../../services/auth_service.dart';
import '../../theme/app_theme.dart';
import 'admin_login_screen.dart';
import 'admin_shell_screen.dart';

class AdminGateScreen extends StatefulWidget {
  const AdminGateScreen({
    super.key,
    this.authService,
    this.authController,
  });

  final AuthService? authService;
  final AuthController? authController;

  @override
  State<AdminGateScreen> createState() => _AdminGateScreenState();
}

class _AdminGateScreenState extends State<AdminGateScreen> {
  late final AuthService _authService;
  late final bool _ownsAuthService;

  AuthSession? _session;
  bool _isChecking = true;

  @override
  void initState() {
    super.initState();
    _ownsAuthService = widget.authService == null;
    _authService = widget.authService ?? AuthService();
    _restoreSession();
  }

  @override
  void dispose() {
    if (_ownsAuthService) {
      _authService.dispose();
    }
    super.dispose();
  }

  Future<void> _restoreSession() async {
    final saved = await _authService.loadSavedSession();
    if (!mounted) return;

    if (saved == null) {
      setState(() {
        _session = null;
        _isChecking = false;
      });
      return;
    }

    final verifiedUser = await _authService.verifyToken(saved.token);
    if (!mounted) return;

    if (verifiedUser != null && verifiedUser.isAdmin) {
      final refreshed = AuthSession(
        token: saved.token,
        expiresAtUtc: saved.expiresAtUtc,
        user: verifiedUser,
      );
      await _authService.saveSession(refreshed);
      widget.authController?.setSessionFromExternal(refreshed);
      if (!mounted) return;
      setState(() {
        _session = refreshed;
        _isChecking = false;
      });
    } else {
      if (verifiedUser == null) {
        await _authService.clearSession();
        widget.authController?.setSessionFromExternal(null);
      }
      if (!mounted) return;
      setState(() {
        _session = null;
        _isChecking = false;
      });
    }
  }

  Future<void> _handleLogout() async {
    await _authService.clearSession();
    widget.authController?.setSessionFromExternal(null);
    if (!mounted) return;
    setState(() => _session = null);
  }

  void _backToMainMenu() {
    final nav = AppNavigationScope.readOf(context);
    if (nav != null) {
      nav.closeAdmin();
      return;
    }
    if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    } else {
      Navigator.of(context).pushReplacementNamed('/');
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    if (_isChecking) {
      return Scaffold(
        backgroundColor: palette.pageBg,
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircularProgressIndicator(color: palette.primary),
              const SizedBox(height: 14),
              Text(
                'Yönetici oturumu kontrol ediliyor...',
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  color: palette.heading,
                ),
              ),
            ],
          ),
        ),
      );
    }

    if (_session == null) {
      return AdminLoginScreen(
        authService: _authService,
        onLoginSuccess: (session) {
          widget.authController?.setSessionFromExternal(session);
          setState(() => _session = session);
        },
        onBackToMenu: _backToMainMenu,
      );
    }

    return AdminShellScreen(
      session: _session!,
      onLogout: _handleLogout,
      onBackToMenu: _backToMainMenu,
    );
  }
}
