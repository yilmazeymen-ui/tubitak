import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import '../config/api_config.dart';
import '../models/admin_models.dart';
import '../models/ar_audio_guide.dart';

class AdminApiException implements Exception {
  const AdminApiException(this.message, {this.statusCode});

  final String message;
  final int? statusCode;

  @override
  String toString() => message;
}

class PhotoUploadPayload {
  const PhotoUploadPayload({
    required this.bytes,
    required this.filename,
    this.caption = '',
  });

  final Uint8List bytes;
  final String filename;
  final String caption;
}

class VideoUploadPayload {
  const VideoUploadPayload({
    required this.bytes,
    required this.filename,
    this.title = '',
    this.caption = '',
    this.durationSeconds,
  });

  final Uint8List bytes;
  final String filename;
  final String title;
  final String caption;
  final double? durationSeconds;
}

class AdminApiService {
  AdminApiService({
    required this.token,
    String? baseUrl,
    http.Client? client,
    this.timeout = const Duration(seconds: 20),
  })  : baseUrl = baseUrl ?? ApiConfig.baseUrl,
        _client = client ?? http.Client(),
        _ownsClient = client == null;

  final String token;
  final String baseUrl;
  final http.Client _client;
  final bool _ownsClient;
  final Duration timeout;

  Map<String, String> get _jsonHeaders => {
        'Accept': 'application/json',
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      };

  Map<String, String> get _authHeaders => {
        'Accept': 'application/json',
        'Authorization': 'Bearer $token',
      };

  // --- Mekanlar & Öneriler ---

  Future<List<AdminPlaceItem>> fetchSubmissions({
    String? status,
    int? cityId,
  }) async {
    final query = <String, String>{};
    if (status != null && status.isNotEmpty) query['status'] = status;
    if (cityId != null) query['cityId'] = '$cityId';

    final uri = Uri.parse('$baseUrl/api/admin/submissions')
        .replace(queryParameters: query.isEmpty ? null : query);

    final response = await _send(() => _client.get(uri, headers: _authHeaders));
    final list = _decodeList(response);
    return list
        .map((e) => AdminPlaceItem.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<AdminPlaceItem> createPlace(Map<String, dynamic> payload) async {
    final uri = Uri.parse('$baseUrl/api/admin/places');
    final response = await _send(
      () => _client.post(
        uri,
        headers: _jsonHeaders,
        body: jsonEncode(payload),
      ),
    );
    return AdminPlaceItem.fromJson(_decodeMap(response));
  }

  Future<AdminPlaceItem> updatePlace(
    String id,
    Map<String, dynamic> payload,
  ) async {
    final uri = Uri.parse('$baseUrl/api/admin/submissions/$id');
    final response = await _send(
      () => _client.put(
        uri,
        headers: _jsonHeaders,
        body: jsonEncode(payload),
      ),
    );
    return AdminPlaceItem.fromJson(_decodeMap(response));
  }

  Future<AdminPlaceItem> approveSubmission(
    String id, {
    int? stopNumber,
  }) async {
    final uri = Uri.parse('$baseUrl/api/admin/submissions/$id/approve');
    final response = await _send(
      () => _client.post(
        uri,
        headers: _jsonHeaders,
        body: jsonEncode({
          if (stopNumber != null && stopNumber > 0) 'stopNumber': stopNumber,
        }),
      ),
    );
    return AdminPlaceItem.fromJson(_decodeMap(response));
  }

  Future<AdminPlaceItem> rejectSubmission(
    String id, {
    required String reason,
  }) async {
    final uri = Uri.parse('$baseUrl/api/admin/submissions/$id/reject');
    final response = await _send(
      () => _client.post(
        uri,
        headers: _jsonHeaders,
        body: jsonEncode({'reason': reason.trim()}),
      ),
    );
    return AdminPlaceItem.fromJson(_decodeMap(response));
  }

  Future<void> deletePlace(String id) async {
    final uri = Uri.parse('$baseUrl/api/admin/places/$id');
    await _send(() => _client.delete(uri, headers: _authHeaders));
  }

  // --- Fotoğraf Yönetimi ---

  Future<List<AdminPhotoItem>> uploadPhotos(
    String placeId,
    List<PhotoUploadPayload> photos,
  ) async {
    final uri = Uri.parse('$baseUrl/api/submissions/$placeId/photos');
    final request = http.MultipartRequest('POST', uri)
      ..headers['Authorization'] = 'Bearer $token'
      ..headers['Accept'] = 'application/json';

    for (var i = 0; i < photos.length; i++) {
      final item = photos[i];
      request.files.add(
        http.MultipartFile.fromBytes(
          'files',
          item.bytes,
          filename: item.filename,
        ),
      );
      if (item.caption.trim().isNotEmpty) {
        request.fields['caption'] = item.caption.trim();
      }
    }

    try {
      final streamed = await _client.send(request).timeout(
            const Duration(seconds: 60),
          );
      final response = await http.Response.fromStream(streamed);
      _ensureSuccess(response);
      final list = _decodeList(response);
      return list
          .map((e) => AdminPhotoItem.fromJson(e as Map<String, dynamic>))
          .toList();
    } on AdminApiException {
      rethrow;
    } on TimeoutException {
      throw const AdminApiException('Fotoğraf yüklenirken zaman aşımı oluştu.');
    } on Exception catch (e) {
      throw AdminApiException(
        'Fotoğraf yüklenemedi ($baseUrl). Bağlantı, CORS veya boyut limiti engellemiş olabilir: $e',
      );
    }
  }

  Future<AdminPhotoItem> addExternalPhoto(
    String placeId, {
    required String url,
    String? caption,
  }) async {
    final uri = Uri.parse('$baseUrl/api/admin/places/$placeId/photos/external');
    final response = await _send(
      () => _client.post(
        uri,
        headers: _jsonHeaders,
        body: jsonEncode({
          'url': url.trim(),
          'caption': caption?.trim() ?? '',
        }),
      ),
    );
    return AdminPhotoItem.fromJson(_decodeMap(response));
  }

  Future<AdminPhotoItem> updatePhoto(
    String placeId,
    int photoId, {
    String? caption,
    int? sortOrder,
  }) async {
    final uri = Uri.parse('$baseUrl/api/admin/places/$placeId/photos/$photoId');
    final response = await _send(
      () => _client.put(
        uri,
        headers: _jsonHeaders,
        body: jsonEncode({
          'caption': ?caption?.trim(),
          'sortOrder': ?sortOrder,
        }),
      ),
    );
    return AdminPhotoItem.fromJson(_decodeMap(response));
  }

  Future<void> deletePhoto(String placeId, int photoId) async {
    final uri = Uri.parse('$baseUrl/api/submissions/$placeId/photos/$photoId');
    await _send(() => _client.delete(uri, headers: _authHeaders));
  }

  // --- Video Yönetimi ---

  Future<List<AdminVideoItem>> uploadVideos(
    String placeId,
    List<VideoUploadPayload> videos,
  ) async {
    final uri = Uri.parse('$baseUrl/api/admin/places/$placeId/videos/upload');
    final request = http.MultipartRequest('POST', uri)
      ..headers['Authorization'] = 'Bearer $token'
      ..headers['Accept'] = 'application/json';

    for (final item in videos) {
      request.files.add(
        http.MultipartFile.fromBytes(
          'files',
          item.bytes,
          filename: item.filename,
        ),
      );
      if (item.title.trim().isNotEmpty) {
        request.fields['title'] = item.title.trim();
      }
      if (item.caption.trim().isNotEmpty) {
        request.fields['caption'] = item.caption.trim();
      }
      if (item.durationSeconds != null && item.durationSeconds! > 0) {
        request.fields['durationSeconds'] =
            item.durationSeconds!.toStringAsFixed(2);
      }
    }

    try {
      final streamed = await _client.send(request).timeout(
            const Duration(minutes: 10),
          );
      final response = await http.Response.fromStream(streamed);
      _ensureSuccess(response);
      final list = _decodeList(response);
      return list
          .map((e) => AdminVideoItem.fromJson(e as Map<String, dynamic>))
          .toList();
    } on AdminApiException {
      rethrow;
    } on TimeoutException {
      throw const AdminApiException('Video yüklenirken zaman aşımı oluştu.');
    } on Exception catch (e) {
      throw AdminApiException(
        'Video yüklenemedi ($baseUrl). Bağlantı, CORS veya boyut limiti engellemiş olabilir: $e',
      );
    }
  }

  Future<AdminVideoItem> addExternalVideo(
    String placeId, {
    required String title,
    required String videoUrl,
    String? caption,
    double? durationSeconds,
  }) async {
    final uri = Uri.parse('$baseUrl/api/admin/places/$placeId/videos/external');
    final response = await _send(
      () => _client.post(
        uri,
        headers: _jsonHeaders,
        body: jsonEncode({
          'title': title.trim(),
          'videoUrl': videoUrl.trim(),
          'caption': caption?.trim() ?? '',
          if (durationSeconds != null && durationSeconds > 0)
            'durationSeconds': durationSeconds,
        }),
      ),
    );
    return AdminVideoItem.fromJson(_decodeMap(response));
  }

  Future<AdminVideoItem> updateVideo(
    String placeId,
    int videoId, {
    String? title,
    String? caption,
    double? durationSeconds,
    int? sortOrder,
  }) async {
    final uri = Uri.parse('$baseUrl/api/admin/places/$placeId/videos/$videoId');
    final response = await _send(
      () => _client.put(
        uri,
        headers: _jsonHeaders,
        body: jsonEncode({
          'title': ?title?.trim(),
          'caption': ?caption?.trim(),
          if (durationSeconds != null && durationSeconds > 0)
            'durationSeconds': durationSeconds,
          'sortOrder': ?sortOrder,
        }),
      ),
    );
    return AdminVideoItem.fromJson(_decodeMap(response));
  }

  Future<void> deleteVideo(String placeId, int videoId) async {
    final uri = Uri.parse('$baseUrl/api/admin/places/$placeId/videos/$videoId');
    await _send(() => _client.delete(uri, headers: _authHeaders));
  }

  // --- Kullanıcı Yönetimi ---

  Future<List<AdminUserItem>> fetchUsers({
    String? search,
    String? role,
  }) async {
    final query = <String, String>{};
    if (search != null && search.trim().isNotEmpty) {
      query['search'] = search.trim();
    }
    if (role != null && role.isNotEmpty) {
      query['role'] = role;
    }

    final uri = Uri.parse('$baseUrl/api/admin/users')
        .replace(queryParameters: query.isEmpty ? null : query);

    final response = await _send(() => _client.get(uri, headers: _authHeaders));
    final list = _decodeList(response);
    return list
        .map((e) => AdminUserItem.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<void> updateUserRole(String userId, String role) async {
    final uri = Uri.parse('$baseUrl/api/admin/users/$userId/role');
    await _send(
      () => _client.post(
        uri,
        headers: _jsonHeaders,
        body: jsonEncode({'role': role}),
      ),
    );
  }

  Future<void> deleteUser(String userId) async {
    final uri = Uri.parse('$baseUrl/api/admin/users/$userId');
    await _send(() => _client.delete(uri, headers: _authHeaders));
  }

  // --- Şehir Yönetimi ---

  Future<List<CityItem>> fetchCities() async {
    final uri = Uri.parse('$baseUrl/api/cities');
    final response = await _send(() => _client.get(uri, headers: _authHeaders));
    final list = _decodeList(response);
    return list
        .map((e) => CityItem.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<CityItem> updateCity(
    int cityId, {
    required String name,
    required String slug,
    required double latitude,
    required double longitude,
  }) async {
    final uri = Uri.parse('$baseUrl/api/admin/cities/$cityId');
    final response = await _send(
      () => _client.put(
        uri,
        headers: _jsonHeaders,
        body: jsonEncode({
          'name': name.trim(),
          'slug': slug.trim().toLowerCase(),
          'latitude': latitude,
          'longitude': longitude,
        }),
      ),
    );
    return CityItem.fromJson(_decodeMap(response));
  }

  // --- AR Ses Kütüphanesi & Odak Zaman Çizelgesi ---

  Future<List<ArAudioTrack>> fetchAudioTracks() async {
    final uri = Uri.parse('$baseUrl/api/admin/ar/audio-tracks');
    final response = await _send(() => _client.get(uri, headers: _authHeaders));
    final list = _decodeList(response);
    return list
        .map((e) => ArAudioTrack.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<ArAudioTrack> uploadAudioTrack({
    required Uint8List bytes,
    required String filename,
    required String title,
    String? description,
    double? durationSeconds,
  }) async {
    final uri = Uri.parse('$baseUrl/api/admin/ar/audio-tracks/upload');
    final request = http.MultipartRequest('POST', uri)
      ..headers['Authorization'] = 'Bearer $token'
      ..headers['Accept'] = 'application/json'
      ..fields['title'] = title.trim();

    if (description != null && description.trim().isNotEmpty) {
      request.fields['description'] = description.trim();
    }
    if (durationSeconds != null && durationSeconds > 0) {
      request.fields['durationSeconds'] = durationSeconds.toStringAsFixed(2);
    }

    request.files.add(
      http.MultipartFile.fromBytes(
        'file',
        bytes,
        filename: filename,
      ),
    );

    try {
      final streamed = await _client.send(request).timeout(
            const Duration(seconds: 60),
          );
      final response = await http.Response.fromStream(streamed);
      _ensureSuccess(response);
      return ArAudioTrack.fromJson(_decodeMap(response));
    } on AdminApiException {
      rethrow;
    } on TimeoutException {
      throw const AdminApiException('Ses dosyası yüklenirken zaman aşımı oluştu.');
    } on Exception {
      throw AdminApiException('Sunucuya ($baseUrl) bağlanılamadı.');
    }
  }

  Future<ArAudioTrack> addExternalAudioTrack({
    required String title,
    required String audioUrl,
    String? description,
    double? durationSeconds,
  }) async {
    final uri = Uri.parse('$baseUrl/api/admin/ar/audio-tracks/external');
    final response = await _send(
      () => _client.post(
        uri,
        headers: _jsonHeaders,
        body: jsonEncode({
          'title': title.trim(),
          'audioUrl': audioUrl.trim(),
          if (description != null && description.trim().isNotEmpty)
            'description': description.trim(),
          if (durationSeconds != null && durationSeconds > 0)
            'durationSeconds': durationSeconds,
        }),
      ),
    );
    return ArAudioTrack.fromJson(_decodeMap(response));
  }

  Future<ArAudioTrack> updateAudioTrack(
    int id, {
    required String title,
    String? description,
    double? durationSeconds,
  }) async {
    final uri = Uri.parse('$baseUrl/api/admin/ar/audio-tracks/$id');
    final response = await _send(
      () => _client.put(
        uri,
        headers: _jsonHeaders,
        body: jsonEncode({
          'title': title.trim(),
          'description':
              description?.trim().isEmpty == true ? null : description?.trim(),
          if (durationSeconds != null && durationSeconds > 0)
            'durationSeconds': durationSeconds,
        }),
      ),
    );
    return ArAudioTrack.fromJson(_decodeMap(response));
  }

  Future<void> deleteAudioTrack(int id) async {
    final uri = Uri.parse('$baseUrl/api/admin/ar/audio-tracks/$id');
    await _send(() => _client.delete(uri, headers: _authHeaders));
  }

  Future<AdminArPlaceGuide> fetchPlaceArGuide(String placeId) async {
    final uri = Uri.parse('$baseUrl/api/admin/ar/places/$placeId/guide');
    final response = await _send(() => _client.get(uri, headers: _authHeaders));
    return AdminArPlaceGuide.fromJson(_decodeMap(response));
  }

  Future<AdminArPlaceGuide> savePlaceArGuide(
    String placeId, {
    required bool arEnabled,
    required int arTriggerRadiusMeters,
    required double arHeightMeters,
    String? arShortGuide,
    int? arAudioTrackId,
    required bool arAudioAutoPlay,
    required List<ArFocusCue> focusCues,
  }) async {
    final uri = Uri.parse('$baseUrl/api/admin/ar/places/$placeId/guide');
    final response = await _send(
      () => _client.put(
        uri,
        headers: _jsonHeaders,
        body: jsonEncode({
          'arEnabled': arEnabled,
          'arTriggerRadiusMeters': arTriggerRadiusMeters,
          'arHeightMeters': arHeightMeters,
          'arShortGuide': arShortGuide?.trim().isEmpty == true
              ? null
              : arShortGuide?.trim(),
          'arAudioTrackId': arAudioTrackId,
          'arAudioAutoPlay': arAudioAutoPlay,
          'focusCues': focusCues.map((c) => c.toSaveInputJson()).toList(),
        }),
      ),
    );
    return AdminArPlaceGuide.fromJson(_decodeMap(response));
  }

  // --- Denetim Kayıtları (Audit Logs) ---

  Future<PagedAuditLogsResult> fetchAuditLogs({
    int page = 1,
    int pageSize = 25,
    String? category,
    String? level,
    String? search,
  }) async {
    final query = <String, String>{
      'page': '$page',
      'pageSize': '$pageSize',
    };
    if (category != null && category.trim().isNotEmpty) {
      query['category'] = category.trim();
    }
    if (level != null && level.trim().isNotEmpty) {
      query['level'] = level.trim();
    }
    if (search != null && search.trim().isNotEmpty) {
      query['search'] = search.trim();
    }

    final uri = Uri.parse('$baseUrl/api/admin/logs')
        .replace(queryParameters: query);
    final response = await _send(() => _client.get(uri, headers: _authHeaders));
    return PagedAuditLogsResult.fromJson(_decodeMap(response));
  }

  Future<AdminAuditLogSummary> fetchAuditLogSummary({
    int recentLimit = 10,
  }) async {
    final uri = Uri.parse('$baseUrl/api/admin/logs/summary')
        .replace(queryParameters: {'recentLimit': '$recentLimit'});
    final response = await _send(() => _client.get(uri, headers: _authHeaders));
    return AdminAuditLogSummary.fromJson(_decodeMap(response));
  }

  Future<AdminAuditLogDetail> fetchAuditLogDetail(int id) async {
    final uri = Uri.parse('$baseUrl/api/admin/logs/$id');
    final response = await _send(() => _client.get(uri, headers: _authHeaders));
    return AdminAuditLogDetail.fromJson(_decodeMap(response));
  }

  Future<Uint8List> exportAuditLogsCsv({
    String? category,
    String? level,
    String? search,
  }) async {
    final query = <String, String>{};
    if (category != null && category.trim().isNotEmpty) {
      query['category'] = category.trim();
    }
    if (level != null && level.trim().isNotEmpty) {
      query['level'] = level.trim();
    }
    if (search != null && search.trim().isNotEmpty) {
      query['search'] = search.trim();
    }

    final uri = Uri.parse('$baseUrl/api/admin/logs/export')
        .replace(queryParameters: query.isEmpty ? null : query);
    final response = await _send(
      () => _client.get(
        uri,
        headers: {
          'Accept': 'text/csv, application/json',
          'Authorization': 'Bearer $token',
        },
      ),
    );
    return response.bodyBytes;
  }

  // --- Yardımcılar ---

  Future<http.Response> _send(Future<http.Response> Function() fn) async {
    try {
      final response = await fn().timeout(timeout);
      _ensureSuccess(response);
      return response;
    } on AdminApiException {
      rethrow;
    } on TimeoutException {
      throw const AdminApiException('Sunucuya bağlanırken zaman aşımı oluştu.');
    } on Exception {
      throw AdminApiException('Sunucuya ($baseUrl) bağlanılamadı.');
    }
  }

  void _ensureSuccess(http.Response response) {
    if (response.statusCode >= 200 && response.statusCode < 300) return;

    if (response.statusCode == 401) {
      throw const AdminApiException(
        'Oturumunuz sona ermiş veya yetkisiz. Lütfen tekrar giriş yapın.',
        statusCode: 401,
      );
    }
    if (response.statusCode == 403) {
      throw const AdminApiException(
        'Bu işlem için Admin yetkisi gerekiyor.',
        statusCode: 403,
      );
    }

    var message = 'İstek başarısız oldu (HTTP ${response.statusCode}).';
    try {
      final decoded = jsonDecode(utf8.decode(response.bodyBytes));
      if (decoded is Map<String, dynamic> && decoded['message'] is String) {
        message = decoded['message'] as String;
      }
    } catch (_) {
      // keep default message
    }
    throw AdminApiException(message, statusCode: response.statusCode);
  }

  List<dynamic> _decodeList(http.Response response) {
    final decoded = jsonDecode(utf8.decode(response.bodyBytes));
    if (decoded is! List<dynamic>) {
      throw const AdminApiException('Sunucu yanıt formatı beklenenden farklı.');
    }
    return decoded;
  }

  Map<String, dynamic> _decodeMap(http.Response response) {
    final decoded = jsonDecode(utf8.decode(response.bodyBytes));
    if (decoded is! Map<String, dynamic>) {
      throw const AdminApiException('Sunucu yanıt formatı beklenenden farklı.');
    }
    return decoded;
  }

  void dispose() {
    if (_ownsClient) {
      _client.close();
    }
  }
}
