import 'package:flutter/foundation.dart';

/// Backend API temel URL yapılandırması.
///
/// Çalıştırırken `--dart-define=API_BASE_URL=http://<ip>:5240` ile değiştirilebilir.
class ApiConfig {
  const ApiConfig._();

  static const String _envBaseUrl = String.fromEnvironment('API_BASE_URL');

  static String get baseUrl {
    if (_envBaseUrl.isNotEmpty) {
      return _envBaseUrl.endsWith('/')
          ? _envBaseUrl.substring(0, _envBaseUrl.length - 1)
          : _envBaseUrl;
    }

    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      return 'http://10.0.2.2:5240';
    }

    return 'http://localhost:5240';
  }
}
