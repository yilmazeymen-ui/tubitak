import 'package:flutter/material.dart';

import '../services/auth_controller.dart';
import '../services/auth_service.dart';
import '../theme/app_theme.dart';
import 'vector_icons.dart';

enum AuthDialogMode { login, register }

Future<bool?> showAuthDialog(
  BuildContext context, {
  required AuthController authController,
  AuthDialogMode initialMode = AuthDialogMode.login,
}) {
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
  });

  final AuthController authController;
  final AuthDialogMode initialMode;

  @override
  State<AuthDialog> createState() => _AuthDialogState();
}

class _AuthDialogState extends State<AuthDialog> {
  final _formKey = GlobalKey<FormState>();
  final _displayNameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  late AuthDialogMode _mode;
  bool _isSubmitting = false;
  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _mode = widget.initialMode;
  }

  @override
  void dispose() {
    _displayNameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  void _switchMode(AuthDialogMode nextMode) {
    if (_mode == nextMode || _isSubmitting) return;
    setState(() {
      _mode = nextMode;
      _errorMessage = null;
    });
  }

  InputDecoration _buildFieldDecoration({
    required String label,
    required AppVectorIconType icon,
    Widget? suffixIcon,
  }) {
    final borderRadius = BorderRadius.circular(14);
    return InputDecoration(
      labelText: label,
      filled: true,
      fillColor: AppColors.iceSurface,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: borderRadius,
        borderSide: const BorderSide(color: AppColors.border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: borderRadius,
        borderSide: const BorderSide(color: AppColors.border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: borderRadius,
        borderSide: const BorderSide(color: AppColors.primaryBlue, width: 1.6),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: borderRadius,
        borderSide: const BorderSide(color: AppColors.errorRed),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: borderRadius,
        borderSide: const BorderSide(color: AppColors.errorRed, width: 1.6),
      ),
      prefixIcon: SizedBox(
        width: 44,
        height: 24,
        child: Center(
          child: AppVectorIcon(
            type: icon,
            size: 19,
            color: AppColors.mutedInk,
          ),
        ),
      ),
      suffixIcon: suffixIcon,
    );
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
      } else {
        await widget.authController.register(
          email: _emailController.text.trim(),
          displayName: _displayNameController.text.trim(),
          password: _passwordController.text,
        );
      }

      if (!mounted) return;
      Navigator.of(context).pop(true);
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
    final isRegister = _mode == AuthDialogMode.register;

    return Dialog(
      backgroundColor: AppColors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: const BorderSide(color: AppColors.border),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 440),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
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
                            style: const TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w800,
                              color: AppColors.navy,
                            ),
                          ),
                          const Text(
                            'Adım Adım Çanakkale',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: AppColors.mutedInk,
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
                      icon: const AppVectorIcon(
                        type: AppVectorIconType.close,
                        size: 18,
                        color: AppColors.mutedInk,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: AppColors.iceSurface,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: AppColors.border),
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
                if (isRegister) ...[
                  TextFormField(
                    key: const ValueKey('auth_display_name_field'),
                    controller: _displayNameController,
                    textInputAction: TextInputAction.next,
                    decoration: _buildFieldDecoration(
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
                    label: 'E-posta Adresi',
                    icon: AppVectorIconType.email,
                  ),
                  validator: (val) {
                    final text = val?.trim() ?? '';
                    if (text.isEmpty || !text.contains('@') || text.length > 256) {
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
                  textInputAction:
                      isRegister ? TextInputAction.next : TextInputAction.done,
                  onFieldSubmitted: isRegister ? null : (_) => _submit(),
                  decoration: _buildFieldDecoration(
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
                        color: AppColors.mutedInk,
                      ),
                    ),
                  ),
                  validator: (val) {
                    if (val == null || val.isEmpty) {
                      return 'Parola zorunludur';
                    }
                    if (isRegister && val.length < 6) {
                      return 'Parola en az 6 karakter olmalıdır';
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
                          color: AppColors.mutedInk,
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
                if (_errorMessage != null) ...[
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.errorRed.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: AppColors.errorRed.withValues(alpha: 0.3),
                      ),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.error_outline_rounded,
                          color: AppColors.errorRed,
                          size: 20,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            _errorMessage!,
                            style: const TextStyle(
                              color: AppColors.errorRed,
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
                            ? 'Hesap Oluşturuluyor...'
                            : 'Giriş Yapılıyor...')
                        : (isRegister ? 'Hesap Oluştur' : 'Giriş Yap'),
                  ),
                ),
                const SizedBox(height: 14),
                const Text(
                  'Hesap oluşturmak isteğe bağlıdır; misafir olarak da haritayı özgürce keşfedebilirsiniz.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 12,
                    height: 1.4,
                    color: AppColors.mutedInk,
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
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: isSelected ? AppColors.primaryBlue : Colors.transparent,
          borderRadius: BorderRadius.circular(999),
        ),
        alignment: Alignment.center,
        child: Text(
          label,
          style: TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w700,
            color: isSelected ? Colors.white : AppColors.mutedInk,
          ),
        ),
      ),
    );
  }
}
