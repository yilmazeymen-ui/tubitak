import 'package:flutter/material.dart';

import '../services/auth_controller.dart';
import '../services/auth_service.dart';
import '../theme/app_theme.dart';
import '../utils/responsive_layout.dart';

Future<void> showAccountDialog(
  BuildContext context, {
  required AuthController authController,
  VoidCallback? onOpenAdminPanel,
}) {
  if (isMobileViewport(context)) {
    final palette = context.palette;
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: palette.cardSurface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) => SizedBox(
        height: MediaQuery.sizeOf(sheetContext).height * 0.88,
        child: AccountDialog(
          authController: authController,
          onOpenAdminPanel: onOpenAdminPanel,
          isBottomSheet: true,
        ),
      ),
    );
  }

  return showDialog<void>(
    context: context,
    builder: (dialogContext) => AccountDialog(
      authController: authController,
      onOpenAdminPanel: onOpenAdminPanel,
    ),
  );
}

class AccountDialog extends StatefulWidget {
  const AccountDialog({
    super.key,
    required this.authController,
    this.onOpenAdminPanel,
    this.isBottomSheet = false,
  });

  final AuthController authController;
  final VoidCallback? onOpenAdminPanel;
  final bool isBottomSheet;

  @override
  State<AccountDialog> createState() => _AccountDialogState();
}

class _AccountDialogState extends State<AccountDialog> {
  final _profileFormKey = GlobalKey<FormState>();
  final _passwordFormKey = GlobalKey<FormState>();

  late final TextEditingController _displayNameController;
  final _currentPasswordController = TextEditingController();
  final _newPasswordController = TextEditingController();
  final _confirmNewPasswordController = TextEditingController();

  bool _isSavingProfile = false;
  String? _profileMessage;
  bool _profileIsError = false;

  bool _isChangingPassword = false;
  bool _obscureCurrent = true;
  bool _obscureNew = true;
  bool _obscureConfirm = true;
  String? _passwordMessage;
  bool _passwordIsError = false;

  bool _isDeleting = false;

  @override
  void initState() {
    super.initState();
    _displayNameController = TextEditingController(
      text: widget.authController.user?.displayName ?? '',
    );
  }

  @override
  void dispose() {
    _displayNameController.dispose();
    _currentPasswordController.dispose();
    _newPasswordController.dispose();
    _confirmNewPasswordController.dispose();
    super.dispose();
  }

  String _formatDate(DateTime? utc) {
    if (utc == null) return '';
    final local = utc.toLocal();
    const months = [
      'Ocak',
      'Şubat',
      'Mart',
      'Nisan',
      'Mayıs',
      'Haziran',
      'Temmuz',
      'Ağustos',
      'Eylül',
      'Ekim',
      'Kasım',
      'Aralık',
    ];
    return '${local.day} ${months[local.month - 1]} ${local.year}';
  }

  Future<void> _saveProfile() async {
    if (!_profileFormKey.currentState!.validate()) return;

    setState(() {
      _isSavingProfile = true;
      _profileMessage = null;
      _profileIsError = false;
    });

    try {
      await widget.authController.updateDisplayName(
        _displayNameController.text.trim(),
      );
      if (!mounted) return;
      setState(() {
        _isSavingProfile = false;
        _profileMessage = 'Görünen adınız güncellendi.';
        _profileIsError = false;
      });
    } on AuthException catch (e) {
      if (!mounted) return;
      setState(() {
        _isSavingProfile = false;
        _profileMessage = e.message;
        _profileIsError = true;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isSavingProfile = false;
        _profileMessage = 'Profil güncellenirken bir hata oluştu.';
        _profileIsError = true;
      });
    }
  }

  Future<void> _changePassword() async {
    if (!_passwordFormKey.currentState!.validate()) return;

    setState(() {
      _isChangingPassword = true;
      _passwordMessage = null;
      _passwordIsError = false;
    });

    try {
      await widget.authController.changePassword(
        currentPassword: _currentPasswordController.text,
        newPassword: _newPasswordController.text,
      );
      if (!mounted) return;
      _currentPasswordController.clear();
      _newPasswordController.clear();
      _confirmNewPasswordController.clear();
      setState(() {
        _isChangingPassword = false;
        _passwordMessage = 'Parolanız başarıyla güncellendi.';
        _passwordIsError = false;
      });
    } on AuthException catch (e) {
      if (!mounted) return;
      setState(() {
        _isChangingPassword = false;
        _passwordMessage = e.message;
        _passwordIsError = true;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isChangingPassword = false;
        _passwordMessage = 'Parola değiştirilirken bir hata oluştu.';
        _passwordIsError = true;
      });
    }
  }

  Future<void> _confirmAndDeleteAccount() async {
    final passwordController = TextEditingController();
    final formKey = GlobalKey<FormState>();
    String? error;
    bool submitting = false;

    final deleted = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (confirmContext) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            final dialogPalette = context.palette;
            return AlertDialog(
              backgroundColor: dialogPalette.cardSurface,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
                side: BorderSide(color: dialogPalette.border),
              ),
              title: Row(
                children: [
                  Icon(
                    Icons.warning_amber_rounded,
                    color: dialogPalette.errorColor,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Hesabı Kalıcı Olarak Sil',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: dialogPalette.heading,
                      ),
                    ),
                  ),
                ],
              ),
              content: Form(
                key: formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Hesabınız kalıcı olarak silinecek ve oturumunuz kapatılacaktır. Daha önce eklediğiniz kayıtlar sistemde korunmaya devam eder. Devam etmek için mevcut parolanızı girin.',
                      style: TextStyle(
                        fontSize: 13.5,
                        height: 1.45,
                        color: dialogPalette.ink,
                      ),
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: passwordController,
                      obscureText: true,
                      decoration: const InputDecoration(
                        labelText: 'Mevcut Parola',
                        prefixIcon: Icon(Icons.lock_outline_rounded),
                      ),
                      validator: (val) {
                        if (val == null || val.isEmpty) {
                          return 'Parola zorunludur';
                        }
                        return null;
                      },
                    ),
                    if (error != null) ...[
                      const SizedBox(height: 10),
                      Text(
                        error!,
                        style: const TextStyle(
                          color: AppColors.errorRed,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: submitting
                      ? null
                      : () => Navigator.of(confirmContext).pop(false),
                  child: const Text('Vazgeç'),
                ),
                FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.errorRed,
                  ),
                  onPressed: submitting
                      ? null
                      : () async {
                          if (!formKey.currentState!.validate()) return;
                          setModalState(() {
                            submitting = true;
                            error = null;
                          });
                          try {
                            await widget.authController.deleteAccount(
                              passwordController.text,
                            );
                            if (confirmContext.mounted) {
                              Navigator.of(confirmContext).pop(true);
                            }
                          } on AuthException catch (e) {
                            setModalState(() {
                              submitting = false;
                              error = e.message;
                            });
                          } catch (_) {
                            setModalState(() {
                              submitting = false;
                              error = 'İşlem sırasında bir hata oluştu.';
                            });
                          }
                        },
                  child: Text(
                    submitting ? 'İşleniyor...' : 'Hesabı Sil',
                  ),
                ),
              ],
            );
          },
        );
      },
    );

    passwordController.dispose();

    if (deleted == true && mounted) {
      final messenger = ScaffoldMessenger.maybeOf(context);
      Navigator.of(context).pop();
      messenger?.showSnackBar(
        const SnackBar(
          content: Text('Hesabınız kalıcı olarak silindi ve oturumunuz kapatıldı.'),
          backgroundColor: AppColors.navy,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _logout() async {
    setState(() => _isDeleting = true);
    await widget.authController.logout();
    if (!mounted) return;
    final messenger = ScaffoldMessenger.maybeOf(context);
    Navigator.of(context).pop();
    messenger?.showSnackBar(
      const SnackBar(
        content: Text('Oturumunuz kapatıldı.'),
        backgroundColor: AppColors.navy,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.authController,
      builder: (context, _) {
        final user = widget.authController.user;
        if (user == null) {
          return const SizedBox.shrink();
        }

        final palette = context.palette;
        final memberSince = _formatDate(user.createdAtUtc);

        final content = Column(
          mainAxisSize: MainAxisSize.min,
          children: [
                // Üst Profil Başlığı
                Container(
                  padding: const EdgeInsets.fromLTRB(22, 20, 14, 18),
                  decoration: BoxDecoration(
                    color: palette.pageBg,
                    borderRadius:
                        const BorderRadius.vertical(top: Radius.circular(24)),
                    border: Border(
                      bottom: BorderSide(color: palette.border),
                    ),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 50,
                        height: 50,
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
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Wrap(
                              spacing: 8,
                              runSpacing: 4,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Text(
                                  user.displayName,
                                  style: TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w800,
                                    color: palette.heading,
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 9,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: user.isAdmin
                                        ? palette.primary
                                        : palette.elevatedSurface,
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Text(
                                    user.isAdmin ? 'Yönetici' : 'Üye',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color: user.isAdmin
                                          ? Colors.white
                                          : palette.accentText,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 2),
                            Text(
                              user.email,
                              style: TextStyle(
                                fontSize: 13,
                                color: palette.mutedInk,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            if (memberSince.isNotEmpty) ...[
                              const SizedBox(height: 2),
                              Text(
                                'Üyelik tarihi: $memberSince',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  color: palette.mutedInk,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.of(context).pop(),
                        tooltip: 'Kapat',
                        icon: const Icon(Icons.close_rounded),
                      ),
                    ],
                  ),
                ),

                // İçerik
                Flexible(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(22),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (user.isAdmin && widget.onOpenAdminPanel != null) ...[
                          Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: palette.elevatedSurface,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color:
                                    palette.primary.withValues(alpha: 0.35),
                              ),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.admin_panel_settings_rounded,
                                  color: palette.primary,
                                  size: 24,
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Text(
                                    'Yönetici hesabınızla paneli doğrudan açabilirsiniz.',
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                      color: palette.heading,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                FilledButton(
                                  onPressed: () {
                                    Navigator.of(context).pop();
                                    widget.onOpenAdminPanel!.call();
                                  },
                                  child: const Text('Yönetim Paneli'),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 18),
                        ],

                        // 1. Profil Bilgileri
                        _SectionCard(
                          title: 'Profil Bilgileri',
                          icon: Icons.person_outline_rounded,
                          child: Form(
                            key: _profileFormKey,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                TextFormField(
                                  controller: _displayNameController,
                                  decoration: const InputDecoration(
                                    labelText: 'Görünen Ad',
                                    prefixIcon: Icon(Icons.badge_outlined),
                                  ),
                                  validator: (val) {
                                    final text = val?.trim() ?? '';
                                    if (text.length < 2 || text.length > 100) {
                                      return 'Görünen ad 2 ile 100 karakter arasında olmalıdır';
                                    }
                                    return null;
                                  },
                                ),
                                if (_profileMessage != null) ...[
                                  const SizedBox(height: 10),
                                  _StatusBanner(
                                    message: _profileMessage!,
                                    isError: _profileIsError,
                                  ),
                                ],
                                const SizedBox(height: 12),
                                Align(
                                  alignment: Alignment.centerRight,
                                  child: FilledButton.icon(
                                    onPressed:
                                        _isSavingProfile ? null : _saveProfile,
                                    icon: _isSavingProfile
                                        ? const SizedBox(
                                            width: 16,
                                            height: 16,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                              color: Colors.white,
                                            ),
                                          )
                                        : const Icon(Icons.save_rounded,
                                            size: 18),
                                    label: Text(
                                      _isSavingProfile
                                          ? 'Kaydediliyor...'
                                          : 'Kaydet',
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),

                        const SizedBox(height: 16),

                        // 2. Parola Değiştir
                        _SectionCard(
                          title: 'Parola Değiştir',
                          icon: Icons.lock_outline_rounded,
                          child: Form(
                            key: _passwordFormKey,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                TextFormField(
                                  controller: _currentPasswordController,
                                  obscureText: _obscureCurrent,
                                  decoration: InputDecoration(
                                    labelText: 'Mevcut Parola',
                                    prefixIcon:
                                        const Icon(Icons.lock_outline_rounded),
                                    suffixIcon: IconButton(
                                      onPressed: () => setState(() =>
                                          _obscureCurrent = !_obscureCurrent),
                                      icon: Icon(
                                        _obscureCurrent
                                            ? Icons.visibility_outlined
                                            : Icons.visibility_off_outlined,
                                      ),
                                    ),
                                  ),
                                  validator: (val) {
                                    if (val == null || val.isEmpty) {
                                      return 'Mevcut parola zorunludur';
                                    }
                                    return null;
                                  },
                                ),
                                const SizedBox(height: 12),
                                TextFormField(
                                  controller: _newPasswordController,
                                  obscureText: _obscureNew,
                                  decoration: InputDecoration(
                                    labelText: 'Yeni Parola',
                                    hintText: 'En az 8 karakter (büyük/küçük harf ve rakam)',
                                    prefixIcon:
                                        const Icon(Icons.vpn_key_outlined),
                                    suffixIcon: IconButton(
                                      onPressed: () => setState(
                                          () => _obscureNew = !_obscureNew),
                                      icon: Icon(
                                        _obscureNew
                                            ? Icons.visibility_outlined
                                            : Icons.visibility_off_outlined,
                                      ),
                                    ),
                                  ),
                                  validator: (val) =>
                                      AuthService.validatePasswordPolicy(val),
                                ),
                                const SizedBox(height: 12),
                                TextFormField(
                                  controller: _confirmNewPasswordController,
                                  obscureText: _obscureConfirm,
                                  decoration: InputDecoration(
                                    labelText: 'Yeni Parola (Tekrar)',
                                    prefixIcon:
                                        const Icon(Icons.lock_reset_rounded),
                                    suffixIcon: IconButton(
                                      onPressed: () => setState(() =>
                                          _obscureConfirm = !_obscureConfirm),
                                      icon: Icon(
                                        _obscureConfirm
                                            ? Icons.visibility_outlined
                                            : Icons.visibility_off_outlined,
                                      ),
                                    ),
                                  ),
                                  validator: (val) {
                                    if (val != _newPasswordController.text) {
                                      return 'Yeni parolalar eşleşmiyor';
                                    }
                                    return null;
                                  },
                                ),
                                if (_passwordMessage != null) ...[
                                  const SizedBox(height: 10),
                                  _StatusBanner(
                                    message: _passwordMessage!,
                                    isError: _passwordIsError,
                                  ),
                                ],
                                const SizedBox(height: 12),
                                Align(
                                  alignment: Alignment.centerRight,
                                  child: FilledButton.icon(
                                    onPressed: _isChangingPassword
                                        ? null
                                        : _changePassword,
                                    icon: _isChangingPassword
                                        ? const SizedBox(
                                            width: 16,
                                            height: 16,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                              color: Colors.white,
                                            ),
                                          )
                                        : const Icon(Icons.key_rounded,
                                            size: 18),
                                    label: Text(
                                      _isChangingPassword
                                          ? 'Güncelleniyor...'
                                          : 'Parolayı Güncelle',
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),

                        const SizedBox(height: 16),

                        // 3. Hesabı Sil
                        Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: palette.errorColor.withValues(alpha: 0.07),
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(
                              color: palette.errorColor.withValues(alpha: 0.28),
                            ),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Hesabı Sil',
                                      style: TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w800,
                                        color: palette.errorColor,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      'Hesabınız kalıcı olarak silinir. Daha önce eklediğiniz kayıtlar sistemde korunmaya devam eder.',
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        color: palette.mutedInk,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 12),
                              OutlinedButton(
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: palette.errorColor,
                                  side: BorderSide(
                                    color: palette.errorColor,
                                  ),
                                ),
                                onPressed: _isDeleting
                                    ? null
                                    : _confirmAndDeleteAccount,
                                child: const Text('Hesabı Sil'),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                // Alt Çubuk: Çıkış Yap
                Container(
                  padding: const EdgeInsets.fromLTRB(22, 12, 22, 16),
                  decoration: BoxDecoration(
                    border: Border(
                      top: BorderSide(color: palette.border),
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      OutlinedButton.icon(
                        onPressed: _isDeleting ? null : _logout,
                        icon: const Icon(Icons.logout_rounded, size: 18),
                        label: const Text('Çıkış Yap'),
                      ),
                      TextButton(
                        onPressed: () => Navigator.of(context).pop(),
                        child: const Text('Kapat'),
                      ),
                    ],
                  ),
                ),
              ],
            );

        if (widget.isBottomSheet) {
          return SafeArea(
            top: false,
            child: content,
          );
        }

        return Dialog(
          backgroundColor: palette.cardSurface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
            side: BorderSide(color: palette.border),
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520, maxHeight: 720),
            child: content,
          ),
        );
      },
    );
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({
    required this.title,
    required this.icon,
    required this.child,
  });

  final String title;
  final IconData icon;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: palette.cardSurface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: palette.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(icon, size: 19, color: palette.primary),
              const SizedBox(width: 8),
              Text(
                title,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: palette.heading,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          child,
        ],
      ),
    );
  }
}

class _StatusBanner extends StatelessWidget {
  const _StatusBanner({
    required this.message,
    required this.isError,
  });

  final String message;
  final bool isError;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final color = isError ? palette.errorColor : palette.successColor;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.28)),
      ),
      child: Row(
        children: [
          Icon(
            isError
                ? Icons.error_outline_rounded
                : Icons.check_circle_outline_rounded,
            color: color,
            size: 18,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: TextStyle(
                color: color,
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
