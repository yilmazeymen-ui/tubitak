import 'package:flutter/material.dart';

import '../services/app_router.dart';
import '../services/auth_controller.dart';
import '../theme/app_theme.dart';
import 'account_dialog.dart';
import 'auth_dialog.dart';

enum _AccountMenuAction { account, adminPanel, logout }

class AccountActionButton extends StatelessWidget {
  const AccountActionButton({
    super.key,
    required this.authController,
    this.compact = false,
    this.elevated = false,
    this.onDarkSurface = false,
  });

  final AuthController authController;
  final bool compact;
  final bool elevated;
  final bool onDarkSurface;

  void _openAdminPanel(BuildContext context) {
    final nav = AppNavigationScope.readOf(context);
    if (nav != null) {
      nav.openAdmin();
      return;
    }
    Navigator.of(context).pushNamed('/admin');
  }

  Future<void> _openAuth(
    BuildContext context, {
    required AuthDialogMode mode,
  }) async {
    final success = await showAuthDialog(
      context,
      authController: authController,
      initialMode: mode,
    );
    if (success == true && context.mounted) {
      final name = authController.user?.displayName ?? '';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            mode == AuthDialogMode.register
                ? 'Hoş geldiniz, $name! Hesabınız oluşturuldu.'
                : 'Hoş geldiniz, $name!',
          ),
          backgroundColor: AppColors.navy,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: authController,
      builder: (context, _) {
        final user = authController.user;

        if (user == null) {
          if (compact) {
            return _GuestCompactButton(
              elevated: elevated,
              onDarkSurface: onDarkSurface,
              onTap: () => _openAuth(context, mode: AuthDialogMode.login),
            );
          }

          return Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              OutlinedButton(
                onPressed: () => _openAuth(context, mode: AuthDialogMode.login),
                style: OutlinedButton.styleFrom(
                  backgroundColor: onDarkSurface
                      ? Colors.white.withValues(alpha: 0.06)
                      : AppColors.white,
                  foregroundColor:
                      onDarkSurface ? AppColors.white : AppColors.deepBlue,
                  side: BorderSide(
                    color: onDarkSurface
                        ? Colors.white.withValues(alpha: 0.28)
                        : AppColors.primaryBlue,
                    width: 1.3,
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 10,
                  ),
                ),
                child: const Text('Giriş Yap'),
              ),
              const SizedBox(width: 8),
              FilledButton(
                onPressed: () =>
                    _openAuth(context, mode: AuthDialogMode.register),
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 10,
                  ),
                ),
                child: const Text('Hesap Oluştur'),
              ),
            ],
          );
        }

        final palette = context.palette;
        return PopupMenuButton<_AccountMenuAction>(
          tooltip: 'Hesap Menüsü',
          color: palette.cardSurface,
          offset: const Offset(0, 46),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: palette.border),
          ),
          onSelected: (action) async {
            switch (action) {
              case _AccountMenuAction.account:
                await showAccountDialog(
                  context,
                  authController: authController,
                  onOpenAdminPanel: user.isAdmin
                      ? () => _openAdminPanel(context)
                      : null,
                );
              case _AccountMenuAction.adminPanel:
                _openAdminPanel(context);
              case _AccountMenuAction.logout:
                await authController.logout();
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Oturumunuz kapatıldı.'),
                      backgroundColor: AppColors.navy,
                      behavior: SnackBarBehavior.floating,
                    ),
                  );
                }
            }
          },
          itemBuilder: (context) {
            final menuPalette = context.palette;
            return [
              PopupMenuItem<_AccountMenuAction>(
                enabled: false,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      user.displayName,
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        color: menuPalette.heading,
                        fontSize: 14,
                      ),
                    ),
                    Text(
                      user.email,
                      style: TextStyle(
                        color: menuPalette.mutedInk,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              const PopupMenuDivider(),
              PopupMenuItem<_AccountMenuAction>(
                value: _AccountMenuAction.account,
                child: Row(
                  children: [
                    Icon(
                      Icons.manage_accounts_rounded,
                      size: 19,
                      color: menuPalette.primary,
                    ),
                    const SizedBox(width: 10),
                    const Flexible(
                      child: Text(
                        'Hesabım & Ayarlar',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
              if (user.isAdmin)
                PopupMenuItem<_AccountMenuAction>(
                  value: _AccountMenuAction.adminPanel,
                  child: Row(
                    children: [
                      Icon(
                        Icons.admin_panel_settings_rounded,
                        size: 19,
                        color: menuPalette.accentText,
                      ),
                      const SizedBox(width: 10),
                      const Flexible(
                        child: Text(
                          'Yönetim Paneli',
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
              const PopupMenuDivider(),
              PopupMenuItem<_AccountMenuAction>(
                value: _AccountMenuAction.logout,
                child: Row(
                  children: [
                    Icon(
                      Icons.logout_rounded,
                      size: 19,
                      color: menuPalette.errorColor,
                    ),
                    const SizedBox(width: 10),
                    Flexible(
                      child: Text(
                        'Çıkış Yap',
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: menuPalette.errorColor),
                      ),
                    ),
                  ],
                ),
              ),
            ];
          },
          child: Material(
            color: onDarkSurface
                ? Colors.white.withValues(alpha: 0.08)
                : AppColors.white,
            elevation: elevated ? 6 : 0,
            shadowColor: Colors.black.withValues(alpha: 0.22),
            borderRadius: BorderRadius.circular(999),
            child: Container(
              padding: EdgeInsets.fromLTRB(6, 5, compact ? 10 : 12, 5),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(999),
                border: Border.all(
                  color: onDarkSurface
                      ? Colors.white.withValues(alpha: 0.22)
                      : AppColors.primaryBlue.withValues(alpha: 0.35),
                  width: 1.2,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 30,
                    height: 30,
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        colors: [AppColors.skyBlue, AppColors.primaryBlue],
                      ),
                      shape: BoxShape.circle,
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      user.initials,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  if (!compact) ...[
                    const SizedBox(width: 8),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 130),
                      child: Text(
                        user.displayName,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color:
                              onDarkSurface ? AppColors.white : AppColors.navy,
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(width: 4),
                  Icon(
                    Icons.keyboard_arrow_down_rounded,
                    size: 18,
                    color: onDarkSurface
                        ? Colors.white.withValues(alpha: 0.72)
                        : AppColors.mutedInk,
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _GuestCompactButton extends StatelessWidget {
  const _GuestCompactButton({
    required this.elevated,
    required this.onTap,
    this.onDarkSurface = false,
  });

  final bool elevated;
  final VoidCallback onTap;
  final bool onDarkSurface;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: 'Giriş Yap veya Hesap Oluştur',
      child: Material(
        color: onDarkSurface
            ? Colors.white.withValues(alpha: 0.08)
            : AppColors.white,
        elevation: elevated ? 6 : 0,
        shadowColor: Colors.black.withValues(alpha: 0.22),
        borderRadius: BorderRadius.circular(999),
        child: InkWell(
          borderRadius: BorderRadius.circular(999),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(999),
              border: Border.all(
                color: onDarkSurface
                    ? Colors.white.withValues(alpha: 0.22)
                    : AppColors.primaryBlue.withValues(alpha: 0.45),
                width: 1.2,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.person_outline,
                  size: 18,
                  color:
                      onDarkSurface ? AppColors.skyBlue : AppColors.primaryBlue,
                ),
                const SizedBox(width: 6),
                Text(
                  'Giriş / Kayıt',
                  style: TextStyle(
                    color: onDarkSurface ? AppColors.white : AppColors.navy,
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
