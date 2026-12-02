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

  /// Sunucuya yüklenen göreli `/uploads/...` yollarını tam URL'ye dönüştürür.
  static String resolveMediaUrl(String path, {String? customBaseUrl}) {
    final trimmed = path.trim();
    if (trimmed.isEmpty) return trimmed;
    if (trimmed.startsWith('http://') ||
        trimmed.startsWith('https://') ||
        trimmed.startsWith('data:image/')) {
      return trimmed;
    }
    if (trimmed.startsWith('/uploads/')) {
      final base = (customBaseUrl ?? baseUrl).replaceAll(RegExp(r'/+$'), '');
      return '$base$trimmed';
    }
    return trimmed;
  }
}
