import 'package:flutter/material.dart';

import '../../services/app_router.dart';
import '../../services/auth_controller.dart';
import '../../services/theme_controller.dart';
import '../../theme/app_theme.dart';
import '../../widgets/account_dialog.dart';
import '../../widgets/auth_dialog.dart';

/// Telefon ekranları için Hesap, Tema Tercihi ve Proje Hakkında sekmesi.
class MobileProfileTab extends StatelessWidget {
  const MobileProfileTab({
    super.key,
    required this.authController,
    this.onOpenArTestMenu,
  });

  final AuthController? authController;
  final VoidCallback? onOpenArTestMenu;

  Future<void> _openAuth(
    BuildContext context, {
    required AuthDialogMode mode,
  }) async {
    final controller = authController;
    if (controller == null) return;

    final success = await showAuthDialog(
      context,
      authController: controller,
      initialMode: mode,
    );
    if (success == true && context.mounted) {
      final name = controller.user?.displayName ?? '';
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
    final palette = context.palette;
    final controller = authController;
    final themeController = ThemeScope.maybeOf(context);

    return Scaffold(
      backgroundColor: palette.pageBg,
      appBar: AppBar(
        backgroundColor: palette.cardSurface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        title: Text(
          'Profil ve Bilgi',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: palette.heading,
          ),
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Divider(height: 1, color: palette.border),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
        children: [
          if (controller != null)
            ListenableBuilder(
              listenable: controller,
              builder: (context, _) {
                final user = controller.user;
                if (user == null) {
                  return _GuestAccountCard(
                    onLogin: () =>
                        _openAuth(context, mode: AuthDialogMode.login),
                    onRegister: () =>
                        _openAuth(context, mode: AuthDialogMode.register),
                  );
                }
                return _SignedInAccountCard(
                  displayName: user.displayName,
                  email: user.email,
                  role: user.role,
                  isAdminOrMod: user.isAdminOrModerator,
                  onOpenAccount: () => showAccountDialog(
                    context,
                    authController: controller,
                  ),
                  onOpenAdmin: () {
                    final nav = AppNavigationScope.readOf(context);
                    if (nav != null) {
                      nav.openAdmin();
                    } else {
                      Navigator.of(context).pushNamed('/admin');
                    }
                  },
                  onOpenArTestMenu: onOpenArTestMenu,
                  onLogout: () async {
                    await controller.logout();
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Hesabınızdan çıkış yapıldı.'),
                        backgroundColor: AppColors.navy,
                        behavior: SnackBarBehavior.floating,
                      ),
                    );
                  },
                );
              },
            ),

          if (controller != null) const SizedBox(height: 16),

          // Görünüm / Tema Kartı
          if (themeController != null) ...[
            _ThemeModeCard(themeController: themeController),
            const SizedBox(height: 16),
          ],

          // Proje Hakkında Kartı
          Card(
            margin: EdgeInsets.zero,
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      SizedBox(
                        width: 40,
                        height: 40,
                        child: Image.asset(
                          'assets/images/app_icon.png',
                          fit: BoxFit.contain,
                          filterQuality: FilterQuality.high,
                          color: palette.isDark ? palette.heading : null,
                          colorBlendMode:
                              palette.isDark ? BlendMode.srcIn : null,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Adım Adım Çanakkale',
                              style: TextStyle(
                                fontSize: 16.5,
                                fontWeight: FontWeight.w800,
                                color: palette.heading,
                              ),
                            ),
                            Text(
                              'TÜBİTAK 2204 • Tarih ve Sosyal Kültür',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: palette.accentText,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'Projenin Amacı',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: palette.heading,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Çanakkale\'nin tarihî ve kültürel mirasını kuş bakışı etkileşimli harita '
                    'üzerinde görseller, tarihçe metinleri ve adım adım yürüyüş rotalarıyla '
                    'herkes için erişilebilir ve akılda kalıcı biçimde sunmak.',
                    style: TextStyle(
                      fontSize: 13.5,
                      height: 1.5,
                      color: palette.ink,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'Nasıl Kullanılır?',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: palette.heading,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '• Harita sekmesinde uydu ve sokak görünümü arasında geçiş yapabilirsiniz.\n'
                    '• Sembollere dokunarak eski ve güncel fotoğraflarla tarihçeyi açabilirsiniz.\n'
                    '• Duraklar sekmesinden tüm noktaları arayabilir veya konumunuza en yakın yerleri görebilirsiniz.',
                    style: TextStyle(
                      fontSize: 13,
                      height: 1.5,
                      color: palette.mutedInk,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ThemeModeCard extends StatelessWidget {
  const _ThemeModeCard({required this.themeController});

  final ThemeController themeController;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final isDark = themeController.isDark;

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: palette.elevatedSurface,
                    borderRadius: BorderRadius.circular(11),
                  ),
                  alignment: Alignment.center,
                  child: Icon(
                    isDark
                        ? Icons.dark_mode_rounded
                        : Icons.light_mode_rounded,
                    size: 20,
                    color: isDark ? AppColors.skyBlue : palette.primary,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Görünüm Modu',
                        style: TextStyle(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w800,
                          color: palette.heading,
                        ),
                      ),
                      Text(
                        'Karanlık modda sokak haritası da koyu stile geçer.',
                        style: TextStyle(
                          fontSize: 12,
                          color: palette.mutedInk,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                color: palette.pageBg,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: palette.border),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: _ThemeOptionButton(
                      key: const ValueKey('mobile_profile_theme_light'),
                      icon: Icons.light_mode_rounded,
                      label: 'Gündüz',
                      selected: !isDark,
                      onTap: () =>
                          themeController.setThemeMode(ThemeMode.light),
                    ),
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: _ThemeOptionButton(
                      key: const ValueKey('mobile_profile_theme_dark'),
                      icon: Icons.dark_mode_rounded,
                      label: 'Karanlık',
                      selected: isDark,
                      onTap: () => themeController.setThemeMode(ThemeMode.dark),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ThemeOptionButton extends StatelessWidget {
  const _ThemeOptionButton({
    super.key,
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Material(
      color: selected ? palette.chipSelectedBg : Colors.transparent,
      borderRadius: BorderRadius.circular(9),
      child: InkWell(
        borderRadius: BorderRadius.circular(9),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 10),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 16,
                color: selected ? Colors.white : palette.mutedInk,
              ),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: selected ? Colors.white : palette.heading,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _GuestAccountCard extends StatelessWidget {
  const _GuestAccountCard({
    required this.onLogin,
    required this.onRegister,
  });

  final VoidCallback onLogin;
  final VoidCallback onRegister;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Hesabınız',
              style: TextStyle(
                fontSize: 16.5,
                fontWeight: FontWeight.w800,
                color: palette.heading,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Giriş yaparak hesap ayarlarınızı yönetebilir ve yetkiniz varsa yönetim paneline erişebilirsiniz.',
              style: TextStyle(
                fontSize: 13,
                height: 1.45,
                color: palette.mutedInk,
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: FilledButton(
                    onPressed: onLogin,
                    child: const Text('Giriş Yap'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton(
                    onPressed: onRegister,
                    child: const Text('Hesap Oluştur'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _SignedInAccountCard extends StatelessWidget {
  const _SignedInAccountCard({
    required this.displayName,
    required this.email,
    required this.role,
    required this.isAdminOrMod,
    required this.onOpenAccount,
    required this.onOpenAdmin,
    this.onOpenArTestMenu,
    required this.onLogout,
  });

  final String displayName;
  final String email;
  final String role;
  final bool isAdminOrMod;
  final VoidCallback onOpenAccount;
  final VoidCallback onOpenAdmin;
  final VoidCallback? onOpenArTestMenu;
  final VoidCallback onLogout;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Card(
      margin: EdgeInsets.zero,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 24,
                  backgroundColor: palette.primary,
                  child: Text(
                    displayName.isNotEmpty ? displayName[0].toUpperCase() : 'K',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        displayName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: palette.heading,
                        ),
                      ),
                      Text(
                        email,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12.5,
                          color: palette.mutedInk,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: palette.elevatedSurface,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    role,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: palette.accentText,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Divider(height: 1, color: palette.border),
          ListTile(
            leading: Icon(
              Icons.manage_accounts_rounded,
              color: palette.heading,
            ),
            title: const Text(
              'Hesap Bilgileri',
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: onOpenAccount,
          ),
          if (isAdminOrMod) ...[
            Divider(height: 1, color: palette.border),
            ListTile(
              leading: Icon(
                Icons.admin_panel_settings_rounded,
                color: palette.primary,
              ),
              title: const Text(
                'Yönetim Paneli',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: onOpenAdmin,
            ),
            if (onOpenArTestMenu != null) ...[
              Divider(height: 1, color: palette.border),
              ListTile(
                key: const ValueKey('mobile_profile_ar_test_menu'),
                leading: Icon(
                  Icons.view_in_ar_rounded,
                  color: palette.primary,
                ),
                title: const Text(
                  'AR Deneme Menüsü',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: Text(
                  'Yönetici ve moderatör test araçları',
                  style: TextStyle(
                    fontSize: 12,
                    color: palette.mutedInk,
                  ),
                ),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: onOpenArTestMenu,
              ),
            ],
          ],
          Divider(height: 1, color: palette.border),
          ListTile(
            leading: Icon(
              Icons.logout_rounded,
              color: palette.errorColor,
            ),
            title: Text(
              'Çıkış Yap',
              style: TextStyle(
                color: palette.errorColor,
                fontWeight: FontWeight.w700,
              ),
            ),
            onTap: onLogout,
          ),
        ],
      ),
    );
  }
}
