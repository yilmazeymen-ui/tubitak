/// Backend API temel URL yapılandırması.
///
/// Çalıştırırken `--dart-define=API_BASE_URL=http://<ip>:5240` ile değiştirilebilir.
class ApiConfig {
  const ApiConfig._();

  static const String _defaultBaseUrl = 'https://api.adimadimcanakkale.com.tr';
  static const String _envBaseUrl = String.fromEnvironment('API_BASE_URL');

  static String get baseUrl {
    if (_envBaseUrl.isNotEmpty) {
      return _envBaseUrl.endsWith('/')
          ? _envBaseUrl.substring(0, _envBaseUrl.length - 1)
          : _envBaseUrl;
    }

    return _defaultBaseUrl;
  }
}
