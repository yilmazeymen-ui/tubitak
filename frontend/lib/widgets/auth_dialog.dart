import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/auth_controller.dart';
import '../services/auth_service.dart';
import '../theme/app_theme.dart';
import '../utils/responsive_layout.dart';
import 'vector_icons.dart';

enum AuthDialogMode { login, register }

Future<bool?> showAuthDialog(
  BuildContext context, {
  required AuthController authController,
  AuthDialogMode initialMode = AuthDialogMode.login,
}) {
  if (isMobileViewport(context)) {
    final palette = context.palette;
    return showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: palette.cardSurface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) => Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(sheetContext).bottom,
        ),
        child: AuthDialog(
          authController: authController,
          initialMode: initialMode,
          isBottomSheet: true,
        ),
      ),
    );
  }

  return showDialog<bool>(
    context: context,
    builder: (dialogContext) => AuthDialog(
      authController: authController,
      initialMode: initialMode,
    ),
  );
}

class AuthDialog extends StatefulWidget {
  const AuthDialog({
    super.key,
    required this.authController,
    this.initialMode = AuthDialogMode.login,
    this.isBottomSheet = false,
  });

  final AuthController authController;
  final AuthDialogMode initialMode;
  final bool isBottomSheet;

  @override
  State<AuthDialog> createState() => _AuthDialogState();
}

class _AuthDialogState extends State<AuthDialog> {
  final _formKey = GlobalKey<FormState>();
  final _displayNameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  final _codeController = TextEditingController();

  late AuthDialogMode _mode;
  bool _isSubmitting = false;
  bool _isResendingCode = false;
  bool _isAwaitingVerificationCode = false;
  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;
  bool _showWhyInfo = false;
  int _resendCooldownSeconds = 0;
  Timer? _resendTimer;
  String? _errorMessage;
  String? _infoMessage;

  @override
  void initState() {
    super.initState();
    _mode = widget.initialMode;
  }

  @override
  void dispose() {
    _resendTimer?.cancel();
    _displayNameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    _codeController.dispose();
    super.dispose();
  }

  void _startResendCooldown(int seconds) {
    _resendTimer?.cancel();
    if (seconds <= 0) {
      setState(() => _resendCooldownSeconds = 0);
      return;
    }

    setState(() => _resendCooldownSeconds = seconds);
    _resendTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_resendCooldownSeconds <= 1) {
        timer.cancel();
        setState(() => _resendCooldownSeconds = 0);
      } else {
        setState(() => _resendCooldownSeconds -= 1);
      }
    });
  }

  void _switchMode(AuthDialogMode nextMode) {
    if (_mode == nextMode || _isSubmitting || _isResendingCode) return;
    _resendTimer?.cancel();
    setState(() {
      _mode = nextMode;
      _isAwaitingVerificationCode = false;
      _showWhyInfo = false;
      _resendCooldownSeconds = 0;
      _codeController.clear();
      _errorMessage = null;
      _infoMessage = null;
    });
  }

  void _backToRegistrationDetails() {
    if (_isSubmitting || _isResendingCode) return;
    setState(() {
      _isAwaitingVerificationCode = false;
      _codeController.clear();
      _errorMessage = null;
      _infoMessage = null;
    });
  }

  InputDecoration _buildFieldDecoration({
    required BuildContext context,
    required String label,
    required AppVectorIconType icon,
    Widget? suffixIcon,
  }) {
    final palette = context.palette;
    final borderRadius = BorderRadius.circular(14);
    return InputDecoration(
      labelText: label,
      filled: true,
      fillColor: palette.isDark ? palette.elevatedSurface : palette.pageBg,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: borderRadius,
        borderSide: BorderSide(color: palette.border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: borderRadius,
        borderSide: BorderSide(color: palette.border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: borderRadius,
        borderSide: BorderSide(color: palette.primary, width: 1.6),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: borderRadius,
        borderSide: BorderSide(color: palette.errorColor),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: borderRadius,
        borderSide: BorderSide(color: palette.errorColor, width: 1.6),
      ),
      prefixIcon: SizedBox(
        width: 44,
        height: 24,
        child: Center(
          child: AppVectorIcon(
            type: icon,
            size: 19,
            color: palette.mutedInk,
          ),
        ),
      ),
      suffixIcon: suffixIcon,
    );
  }

  Future<void> _resendCode() async {
    if (_isResendingCode || _isSubmitting || _resendCooldownSeconds > 0) return;

    setState(() {
      _isResendingCode = true;
      _errorMessage = null;
    });

    try {
      final result = await widget.authController.sendRegisterCode(
        email: _emailController.text.trim(),
      );
      if (!mounted) return;
      setState(() {
        _isResendingCode = false;
        _infoMessage = result.message;
      });
      _startResendCooldown(result.resendAfterSeconds);
    } on AuthException catch (e) {
      if (!mounted) return;
      setState(() {
        _isResendingCode = false;
        _errorMessage = e.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isResendingCode = false;
        _errorMessage = 'Doğrulama kodu yeniden gönderilemedi.';
      });
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });

    try {
      if (_mode == AuthDialogMode.login) {
        await widget.authController.login(
          email: _emailController.text.trim(),
          password: _passwordController.text,
        );
        if (!mounted) return;
        Navigator.of(context).pop(true);
      } else if (!_isAwaitingVerificationCode) {
        final result = await widget.authController.sendRegisterCode(
          email: _emailController.text.trim(),
        );
        if (!mounted) return;
        setState(() {
          _isSubmitting = false;
          _isAwaitingVerificationCode = true;
          _infoMessage = result.message;
        });
        _startResendCooldown(result.resendAfterSeconds);
      } else {
        await widget.authController.register(
          email: _emailController.text.trim(),
          displayName: _displayNameController.text.trim(),
          password: _passwordController.text,
          code: _codeController.text.trim(),
        );
        if (!mounted) return;
        Navigator.of(context).pop(true);
      }
    } on AuthException catch (e) {
      if (!mounted) return;
      setState(() {
        _isSubmitting = false;
        _errorMessage = e.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isSubmitting = false;
        _errorMessage = 'İşlem sırasında beklenmeyen bir hata oluştu.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final isRegister = _mode == AuthDialogMode.register;

    final content = SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        widget.isBottomSheet ? 20 : 24,
        widget.isBottomSheet ? 10 : 24,
        widget.isBottomSheet ? 20 : 24,
        widget.isBottomSheet ? 20 : 24,
      ),
      child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [AppColors.skyBlue, AppColors.primaryBlue],
                        ),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      alignment: Alignment.center,
                      child: AppVectorIcon(
                        type: isRegister
                            ? AppVectorIconType.personAdd
                            : AppVectorIconType.login,
                        color: Colors.white,
                        size: 24,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            isRegister ? 'Hesap Oluştur' : 'Giriş Yap',
                            style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w800,
                              color: palette.heading,
                            ),
                          ),
                          Text(
                            'Adım Adım Çanakkale',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: palette.mutedInk,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: _isSubmitting
                          ? null
                          : () => Navigator.of(context).pop(false),
                      tooltip: 'Kapat',
                      icon: AppVectorIcon(
                        type: AppVectorIconType.close,
                        size: 18,
                        color: palette.mutedInk,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: palette.pageBg,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: palette.border),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: _ModeTabButton(
                          label: 'Giriş Yap',
                          isSelected: !isRegister,
                          onTap: () => _switchMode(AuthDialogMode.login),
                        ),
                      ),
                      Expanded(
                        child: _ModeTabButton(
                          label: 'Hesap Oluştur',
                          isSelected: isRegister,
                          onTap: () => _switchMode(AuthDialogMode.register),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                if (isRegister && _isAwaitingVerificationCode) ...[
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: palette.primary.withValues(
                        alpha: palette.isDark ? 0.14 : 0.07,
                      ),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: palette.primary.withValues(alpha: 0.28),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(
                              Icons.mark_email_read_outlined,
                              color: palette.primary,
                              size: 20,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                _emailController.text.trim(),
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w700,
                                  color: palette.heading,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            TextButton(
                              onPressed: _isSubmitting
                                  ? null
                                  : _backToRegistrationDetails,
                              style: TextButton.styleFrom(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 4,
                                ),
                                minimumSize: Size.zero,
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              ),
                              child: const Text(
                                'Düzenle',
                                style: TextStyle(fontSize: 12.5),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          _infoMessage ??
                              'E-posta adresinize gönderilen 6 haneli tek kullanımlık doğrulama kodunu girin.',
                          style: TextStyle(
                            fontSize: 12.5,
                            height: 1.4,
                            color: palette.mutedInk,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    key: const ValueKey('auth_verification_code_field'),
                    controller: _codeController,
                    keyboardType: TextInputType.number,
                    textInputAction: TextInputAction.done,
                    maxLength: 6,
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                    ],
                    onFieldSubmitted: (_) => _submit(),
                    decoration: _buildFieldDecoration(
                      context: context,
                      label: 'Doğrulama Kodu (6 Hane)',
                      icon: AppVectorIconType.lock,
                    ).copyWith(counterText: ''),
                    validator: (val) {
                      final text = val?.trim() ?? '';
                      if (text.length != 6) {
                        return 'Lütfen 6 haneli doğrulama kodunu girin';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 6),
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      onPressed: (_resendCooldownSeconds > 0 ||
                              _isResendingCode ||
                              _isSubmitting)
                          ? null
                          : _resendCode,
                      child: Text(
                        _isResendingCode
                            ? 'Gönderiliyor...'
                            : _resendCooldownSeconds > 0
                                ? 'Tekrar gönder (${_resendCooldownSeconds}sn)'
                                : 'Kodu Tekrar Gönder',
                        style: const TextStyle(fontSize: 13),
                      ),
                    ),
                  ),
                ] else ...[
                  if (isRegister) ...[
                    _WhyWeAskInfoCard(
                      isExpanded: _showWhyInfo,
                      onToggle: () => setState(
                        () => _showWhyInfo = !_showWhyInfo,
                      ),
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      key: const ValueKey('auth_display_name_field'),
                      controller: _displayNameController,
                      textInputAction: TextInputAction.next,
                      decoration: _buildFieldDecoration(
                        context: context,
                        label: 'Görünen Ad',
                        icon: AppVectorIconType.badge,
                      ),
                      validator: (val) {
                        final text = val?.trim() ?? '';
                        if (text.length < 2 || text.length > 100) {
                          return 'Görünen ad 2 ile 100 karakter arasında olmalıdır';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 14),
                  ],
                  TextFormField(
                    key: const ValueKey('auth_email_field'),
                    controller: _emailController,
                    keyboardType: TextInputType.emailAddress,
                    textInputAction: TextInputAction.next,
                    decoration: _buildFieldDecoration(
                      context: context,
                      label: 'E-posta Adresi',
                      icon: AppVectorIconType.email,
                    ),
                    validator: (val) {
                      final text = val?.trim() ?? '';
                      if (text.isEmpty ||
                          !text.contains('@') ||
                          text.length > 256) {
                        return 'Geçerli bir e-posta adresi girin';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    key: const ValueKey('auth_password_field'),
                    controller: _passwordController,
                    obscureText: _obscurePassword,
                    textInputAction: isRegister
                        ? TextInputAction.next
                        : TextInputAction.done,
                    onFieldSubmitted: isRegister ? null : (_) => _submit(),
                    decoration: _buildFieldDecoration(
                      context: context,
                      label: 'Parola',
                      icon: AppVectorIconType.lock,
                      suffixIcon: IconButton(
                        onPressed: () => setState(
                          () => _obscurePassword = !_obscurePassword,
                        ),
                        icon: AppVectorIcon(
                          type: _obscurePassword
                              ? AppVectorIconType.visibility
                              : AppVectorIconType.visibilityOff,
                          size: 19,
                          color: palette.mutedInk,
                        ),
                      ),
                    ),
                    validator: (val) {
                      if (val == null || val.isEmpty) {
                        return 'Parola zorunludur';
                      }
                      if (isRegister) {
                        return AuthService.validatePasswordPolicy(val);
                      }
                      return null;
                    },
                  ),
                  if (isRegister) ...[
                    const SizedBox(height: 14),
                    TextFormField(
                      key: const ValueKey('auth_confirm_password_field'),
                      controller: _confirmPasswordController,
                      obscureText: _obscureConfirmPassword,
                      textInputAction: TextInputAction.done,
                      onFieldSubmitted: (_) => _submit(),
                      decoration: _buildFieldDecoration(
                        context: context,
                        label: 'Parola (Tekrar)',
                        icon: AppVectorIconType.lock,
                        suffixIcon: IconButton(
                          onPressed: () => setState(
                            () => _obscureConfirmPassword =
                                !_obscureConfirmPassword,
                          ),
                          icon: AppVectorIcon(
                            type: _obscureConfirmPassword
                                ? AppVectorIconType.visibility
                                : AppVectorIconType.visibilityOff,
                            size: 19,
                            color: palette.mutedInk,
                          ),
                        ),
                      ),
                      validator: (val) {
                        if (val != _passwordController.text) {
                          return 'Parolalar eşleşmiyor';
                        }
                        return null;
                      },
                    ),
                  ],
                ],
                if (_errorMessage != null) ...[
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: palette.errorColor.withValues(alpha: 0.10),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: palette.errorColor.withValues(alpha: 0.35),
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.error_outline_rounded,
                          color: palette.errorColor,
                          size: 20,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            _errorMessage!,
                            style: TextStyle(
                              color: palette.errorColor,
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 20),
                FilledButton.icon(
                  onPressed: _isSubmitting ? null : _submit,
                  icon: _isSubmitting
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : Icon(
                          isRegister
                              ? Icons.person_add_alt_1_rounded
                              : Icons.login_rounded,
                          size: 19,
                        ),
                  label: Text(
                    _isSubmitting
                        ? (isRegister
                            ? (_isAwaitingVerificationCode
                                ? 'Doğrulanıyor...'
                                : 'Kod Gönderiliyor...')
                            : 'Giriş Yapılıyor...')
                        : (isRegister
                            ? (_isAwaitingVerificationCode
                                ? 'Doğrula ve Hesap Oluştur'
                                : 'Doğrulama Kodu Gönder')
                            : 'Giriş Yap'),
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  'Hesap oluşturmak isteğe bağlıdır; misafir olarak da haritayı özgürce keşfedebilirsiniz.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 12,
                    height: 1.4,
                    color: palette.mutedInk,
                  ),
                ),
              ],
            ),
          ),
    );

    if (widget.isBottomSheet) {
      return SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 10),
            Container(
              width: 38,
              height: 4,
              decoration: BoxDecoration(
                color: palette.border,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Flexible(child: content),
          ],
        ),
      );
    }

    return Dialog(
      backgroundColor: palette.cardSurface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: BorderSide(color: palette.border),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 440),
        child: content,
      ),
    );
  }
}

class _ModeTabButton extends StatelessWidget {
  const _ModeTabButton({
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: isSelected ? palette.primary : Colors.transparent,
          borderRadius: BorderRadius.circular(999),
        ),
        alignment: Alignment.center,
        child: Text(
          label,
          style: TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w700,
            color: isSelected ? Colors.white : palette.mutedInk,
          ),
        ),
      ),
    );
  }
}

class _WhyWeAskInfoCard extends StatelessWidget {
  const _WhyWeAskInfoCard({
    required this.isExpanded,
    required this.onToggle,
  });

  final bool isExpanded;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final accent = palette.isDark ? palette.skyAccent : palette.primary;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: palette.isDark ? 0.10 : 0.06),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: accent.withValues(alpha: isExpanded ? 0.45 : 0.25),
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Material(
            color: Colors.transparent,
            child: InkWell(
              key: const ValueKey('auth_why_info_toggle'),
              onTap: onToggle,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.info_outline_rounded,
                      size: 18,
                      color: accent,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Neden bu bilgileri istiyoruz?',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: palette.heading,
                        ),
                      ),
                    ),
                    AnimatedRotation(
                      turns: isExpanded ? 0.5 : 0.0,
                      duration: const Duration(milliseconds: 200),
                      child: Icon(
                        Icons.keyboard_arrow_down_rounded,
                        size: 20,
                        color: accent,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          AnimatedCrossFade(
            firstChild: const SizedBox.shrink(),
            secondChild: Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Divider(
                    height: 1,
                    color: accent.withValues(alpha: 0.22),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'Sitemizde durak ve içerik eklemelerini düzenli tutabilmek, yapılan yüklemeleri kontrol edip gerektiğinde sizinle iletişime geçebilmek için e-posta doğrulaması istiyoruz.',
                    style: TextStyle(
                      fontSize: 12.5,
                      height: 1.5,
                      color: palette.ink,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Mahremiyetiniz için gerçek adınız yerine takma ad (kullanıcı adı) seçebilir ve ana e-postanız olmayan bir e-posta adresi kullanabilirsiniz. Telefon numarası gibi kişisel bilgileri talep etmeyerek hesabınızı anonim tutuyoruz.',
                    style: TextStyle(
                      fontSize: 12.5,
                      height: 1.5,
                      color: palette.mutedInk,
                    ),
                  ),
                ],
              ),
            ),
            crossFadeState: isExpanded
                ? CrossFadeState.showSecond
                : CrossFadeState.showFirst,
            duration: const Duration(milliseconds: 220),
          ),
        ],
      ),
    );
  }
}
