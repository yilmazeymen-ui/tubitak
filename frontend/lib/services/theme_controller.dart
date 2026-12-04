import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Uygulamanın gündüz / karanlık tema tercihini yönetir ve cihazda/tarayıcıda saklar.
/// Kayıtlı bir tercih yoksa ilk açılışta cihaz/tarayıcı tema ayarını kullanır.
class ThemeController extends ChangeNotifier {
  ThemeController({
    ThemeMode initialMode = ThemeMode.system,
    Brightness Function()? platformBrightnessProvider,
  })  : _themeMode = initialMode,
        _platformBrightnessProvider =
            platformBrightnessProvider ?? _defaultPlatformBrightness;

  static const String _storageKey = 'adim_adim_theme_mode_v1';

  static Brightness _defaultPlatformBrightness() {
    try {
      return WidgetsBinding.instance.platformDispatcher.platformBrightness;
    } catch (_) {
      return PlatformDispatcher.instance.platformBrightness;
    }
  }

  final Brightness Function() _platformBrightnessProvider;

  ThemeMode _themeMode;

  ThemeMode get themeMode => _themeMode;

  bool get isDark {
    if (_themeMode == ThemeMode.system) {
      return _platformBrightnessProvider() == Brightness.dark;
    }
    return _themeMode == ThemeMode.dark;
  }

  Future<void> loadSavedTheme() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getString(_storageKey);
      if (saved == 'dark' && _themeMode != ThemeMode.dark) {
        _themeMode = ThemeMode.dark;
        notifyListeners();
      } else if (saved == 'light' && _themeMode != ThemeMode.light) {
        _themeMode = ThemeMode.light;
        notifyListeners();
      }
    } catch (_) {
      // Test veya kısıtlı depolama ortamında varsayılan tema korunur.
    }
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    if (_themeMode == mode) return;
    _themeMode = mode;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      if (mode == ThemeMode.system) {
        await prefs.remove(_storageKey);
      } else {
        await prefs.setString(
          _storageKey,
          mode == ThemeMode.dark ? 'dark' : 'light',
        );
      }
    } catch (_) {
      // Depolama hatası tema geçişini engellemez.
    }
  }

  Future<void> toggleTheme() {
    return setThemeMode(isDark ? ThemeMode.light : ThemeMode.dark);
  }
}

/// Uygulama ağacındaki herhangi bir bileşenin [ThemeController]'a erişmesini sağlar.
class ThemeScope extends InheritedNotifier<ThemeController> {
  const ThemeScope({
    super.key,
    required ThemeController controller,
    required super.child,
  }) : super(notifier: controller);

  static ThemeController? maybeOf(BuildContext context) {
    return context.dependOnInheritedWidgetOfExactType<ThemeScope>()?.notifier;
  }

  static ThemeController of(BuildContext context) {
    final controller = maybeOf(context);
    assert(controller != null, 'ThemeScope bulunamadı.');
    return controller!;
  }
}
