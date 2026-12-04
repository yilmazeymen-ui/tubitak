import 'package:flutter/material.dart';

import '../../models/historical_place.dart';
import '../../services/auth_controller.dart';
import '../../theme/app_theme.dart';
import '../../widgets/account_dialog.dart';
import '../../widgets/auth_dialog.dart';
import '../../widgets/place_symbol.dart';

/// Telefon ekranları için Hesap ve Proje Hakkında sekmesi.
class MobileProfileTab extends StatelessWidget {
  const MobileProfileTab({
    super.key,
    required this.authController,
  });

  final AuthController? authController;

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
    final controller = authController;

    return Scaffold(
      backgroundColor: AppColors.iceSurface,
      appBar: AppBar(
        backgroundColor: AppColors.white,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        title: const Text(
          'Profil ve Bilgi',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: AppColors.navy,
          ),
        ),
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1, color: AppColors.border),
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
                  isAdminOrMod: user.isAdmin ||
                      user.role.toLowerCase() == 'moderator',
                  onOpenAccount: () => showAccountDialog(
                    context,
                    authController: controller,
                  ),
                  onOpenAdmin: () => Navigator.of(context).pushNamed('/admin'),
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
                      Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: [AppColors.skyBlue, AppColors.primaryBlue],
                          ),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        alignment: Alignment.center,
                        child: const PlaceSymbol(
                          type: PlaceSymbolType.trojanHorse,
                          size: 24,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(width: 12),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Adım Adım Çanakkale',
                              style: TextStyle(
                                fontSize: 16.5,
                                fontWeight: FontWeight.w800,
                                color: AppColors.navy,
                              ),
                            ),
                            Text(
                              'TÜBİTAK 2204 • Tarih ve Sosyal Kültür',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: AppColors.primaryBlue,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  const Text(
                    'Projenin Amacı',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: AppColors.navy,
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Çanakkale\'nin tarihî ve kültürel mirasını kuş bakışı etkileşimli harita '
                    'üzerinde görseller, tarihçe metinleri ve adım adım yürüyüş rotalarıyla '
                    'herkes için erişilebilir ve akılda kalıcı biçimde sunmak.',
                    style: TextStyle(
                      fontSize: 13.5,
                      height: 1.5,
                      color: AppColors.ink,
                    ),
                  ),
                  const SizedBox(height: 14),
                  const Text(
                    'Nasıl Kullanılır?',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: AppColors.navy,
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    '• Harita sekmesinde uydu ve sokak görünümü arasında geçiş yapabilirsiniz.\n'
                    '• Sembollere dokunarak eski ve güncel fotoğraflarla tarihçeyi açabilirsiniz.\n'
                    '• Duraklar sekmesinden tüm noktaları arayabilir veya konumunuza en yakın yerleri görebilirsiniz.',
                    style: TextStyle(
                      fontSize: 13,
                      height: 1.5,
                      color: AppColors.mutedInk,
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

class _GuestAccountCard extends StatelessWidget {
  const _GuestAccountCard({
    required this.onLogin,
    required this.onRegister,
  });

  final VoidCallback onLogin;
  final VoidCallback onRegister;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Hesabınız',
              style: TextStyle(
                fontSize: 16.5,
                fontWeight: FontWeight.w800,
                color: AppColors.navy,
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              'Giriş yaparak hesap ayarlarınızı yönetebilir ve yetkiniz varsa yönetim paneline erişebilirsiniz.',
              style: TextStyle(
                fontSize: 13,
                height: 1.45,
                color: AppColors.mutedInk,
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
    required this.onLogout,
  });

  final String displayName;
  final String email;
  final String role;
  final bool isAdminOrMod;
  final VoidCallback onOpenAccount;
  final VoidCallback onOpenAdmin;
  final VoidCallback onLogout;

  @override
  Widget build(BuildContext context) {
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
                  backgroundColor: AppColors.primaryBlue,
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
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: AppColors.navy,
                        ),
                      ),
                      Text(
                        email,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12.5,
                          color: AppColors.mutedInk,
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
                    color: AppColors.softSky,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    role,
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: AppColors.deepBlue,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1, color: AppColors.border),
          ListTile(
            leading: const Icon(
              Icons.manage_accounts_rounded,
              color: AppColors.navy,
            ),
            title: const Text(
              'Hesap Bilgileri',
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: onOpenAccount,
          ),
          if (isAdminOrMod) ...[
            const Divider(height: 1, color: AppColors.border),
            ListTile(
              leading: const Icon(
                Icons.admin_panel_settings_rounded,
                color: AppColors.primaryBlue,
              ),
              title: const Text(
                'Yönetim Paneli',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: onOpenAdmin,
            ),
          ],
          const Divider(height: 1, color: AppColors.border),
          ListTile(
            leading: const Icon(
              Icons.logout_rounded,
              color: AppColors.errorRed,
            ),
            title: const Text(
              'Çıkış Yap',
              style: TextStyle(
                color: AppColors.errorRed,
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
