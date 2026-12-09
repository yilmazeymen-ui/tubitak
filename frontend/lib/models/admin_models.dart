import '../config/api_config.dart';

class AuthUser {
  const AuthUser({
    required this.id,
    required this.email,
    required this.displayName,
    required this.role,
    this.createdAtUtc,
  });

  factory AuthUser.fromJson(Map<String, dynamic> json) {
    return AuthUser(
      id: json['id']?.toString() ?? '',
      email: json['email'] as String? ?? '',
      displayName: json['displayName'] as String? ?? '',
      role: json['role'] as String? ?? 'User',
      createdAtUtc: json['createdAtUtc'] != null
          ? DateTime.tryParse(json['createdAtUtc'].toString())
          : null,
    );
  }

  final String id;
  final String email;
  final String displayName;
  final String role;
  final DateTime? createdAtUtc;

  bool get isAdmin => role.toLowerCase() == 'admin';
  bool get isModerator => role.toLowerCase() == 'moderator';
  bool get isAdminOrModerator => isAdmin || isModerator;

  String get initials {
    final trimmed = displayName.trim();
    if (trimmed.isEmpty) {
      return email.isNotEmpty ? email[0].toUpperCase() : '?';
    }
    final parts = trimmed.split(RegExp(r'\s+'));
    if (parts.length == 1) {
      return parts.first.substring(0, parts.first.length >= 2 ? 2 : 1).toUpperCase();
    }
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'email': email,
        'displayName': displayName,
        'role': role,
        if (createdAtUtc != null)
          'createdAtUtc': createdAtUtc!.toUtc().toIso8601String(),
      };
}

class AuthSession {
  const AuthSession({
    required this.token,
    required this.expiresAtUtc,
    required this.user,
  });

  factory AuthSession.fromJson(Map<String, dynamic> json) {
    return AuthSession(
      token: json['token'] as String? ?? '',
      expiresAtUtc: DateTime.tryParse(json['expiresAtUtc'] as String? ?? '') ??
          DateTime.now().toUtc().add(const Duration(hours: 1)),
      user: AuthUser.fromJson(json['user'] as Map<String, dynamic>? ?? const {}),
    );
  }

  final String token;
  final DateTime expiresAtUtc;
  final AuthUser user;

  bool get isExpired => DateTime.now().toUtc().isAfter(expiresAtUtc);

  Map<String, dynamic> toJson() => {
        'token': token,
        'expiresAtUtc': expiresAtUtc.toUtc().toIso8601String(),
        'user': user.toJson(),
      };
}

class CityItem {
  const CityItem({
    required this.id,
    required this.name,
    required this.slug,
    required this.latitude,
    required this.longitude,
    required this.approvedPlaceCount,
  });

  factory CityItem.fromJson(Map<String, dynamic> json) {
    return CityItem(
      id: (json['id'] as num).toInt(),
      name: json['name'] as String? ?? '',
      slug: json['slug'] as String? ?? '',
      latitude: (json['latitude'] as num).toDouble(),
      longitude: (json['longitude'] as num).toDouble(),
      approvedPlaceCount: (json['approvedPlaceCount'] as num?)?.toInt() ?? 0,
    );
  }

  final int id;
  final String name;
  final String slug;
  final double latitude;
  final double longitude;
  final int approvedPlaceCount;
}

class AdminPhotoItem {
  const AdminPhotoItem({
    required this.id,
    required this.assetPath,
    required this.caption,
    required this.sortOrder,
  });

  factory AdminPhotoItem.fromJson(Map<String, dynamic> json) {
    return AdminPhotoItem(
      id: (json['id'] as num).toInt(),
      assetPath: json['assetPath'] as String? ?? '',
      caption: json['caption'] as String? ?? '',
      sortOrder: (json['sortOrder'] as num?)?.toInt() ?? 1,
    );
  }

  final int id;
  final String assetPath;
  final String caption;
  final int sortOrder;

  bool get isNetworkImage =>
      assetPath.startsWith('http://') ||
      assetPath.startsWith('https://') ||
      assetPath.startsWith('/uploads/');

  String resolvedUrl({String? customBaseUrl}) =>
      ApiConfig.resolveMediaUrl(assetPath, customBaseUrl: customBaseUrl);
}

class AdminVideoItem {
  const AdminVideoItem({
    required this.id,
    required this.title,
    required this.videoUrl,
    required this.caption,
    this.durationSeconds,
    this.fileSizeBytes,
    this.contentType,
    required this.sortOrder,
  });

  factory AdminVideoItem.fromJson(Map<String, dynamic> json) {
    return AdminVideoItem(
      id: (json['id'] as num?)?.toInt() ?? 0,
      title: json['title'] as String? ?? '',
      videoUrl: json['videoUrl'] as String? ?? '',
      caption: json['caption'] as String? ?? '',
      durationSeconds: (json['durationSeconds'] as num?)?.toDouble(),
      fileSizeBytes: (json['fileSizeBytes'] as num?)?.toInt(),
      contentType: json['contentType'] as String?,
      sortOrder: (json['sortOrder'] as num?)?.toInt() ?? 1,
    );
  }

  final int id;
  final String title;
  final String videoUrl;
  final String caption;
  final double? durationSeconds;
  final int? fileSizeBytes;
  final String? contentType;
  final int sortOrder;

  bool get isLocalUpload => videoUrl.startsWith('/uploads/');

  String resolvedUrl({String? customBaseUrl}) =>
      ApiConfig.resolveMediaUrl(videoUrl, customBaseUrl: customBaseUrl);

  String? get formattedFileSize {
    final bytes = fileSizeBytes;
    if (bytes == null || bytes <= 0) return null;
    if (bytes < 1024 * 1024) {
      return '${(bytes / 1024).toStringAsFixed(0)} KB';
    }
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }
}

class AdminPlaceItem {
  const AdminPlaceItem({
    required this.id,
    required this.cityId,
    required this.cityName,
    required this.citySlug,
    required this.stopNumber,
    required this.status,
    required this.isAnonymous,
    this.submittedByUserId,
    this.submittedByDisplayName,
    this.submittedByEmail,
    this.reviewedByUserId,
    this.reviewedByDisplayName,
    this.rejectionReason,
    required this.createdAtUtc,
    this.updatedAtUtc,
    this.reviewedAtUtc,
    required this.name,
    required this.subtitle,
    required this.category,
    required this.era,
    required this.yearLabel,
    required this.latitude,
    required this.longitude,
    required this.symbolType,
    required this.summary,
    required this.history,
    required this.culturalNote,
    required this.address,
    required this.photos,
    this.videos = const [],
    required this.sources,
    this.arHeightMeters = 2.0,
    this.arEnabled = true,
    this.arTriggerRadiusMeters = 150,
    this.arShortGuide,
    this.arAudioTrackId,
    this.arAudioAutoPlay = true,
    this.arFocusCueCount = 0,
  });

  factory AdminPlaceItem.fromJson(Map<String, dynamic> json) {
    final photosJson = json['photos'] as List<dynamic>? ?? const [];
    final videosJson = json['videos'] as List<dynamic>? ?? const [];
    final sourcesJson = json['sources'] as List<dynamic>? ?? const [];

    return AdminPlaceItem(
      id: json['id'] as String? ?? '',
      cityId: (json['cityId'] as num?)?.toInt() ?? 17,
      cityName: json['cityName'] as String? ?? '',
      citySlug: json['citySlug'] as String? ?? '',
      stopNumber: (json['stopNumber'] as num?)?.toInt() ?? 0,
      status: json['status'] as String? ?? 'Pending',
      isAnonymous: json['isAnonymous'] as bool? ?? false,
      submittedByUserId: json['submittedByUserId']?.toString(),
      submittedByDisplayName: json['submittedByDisplayName'] as String?,
      submittedByEmail: json['submittedByEmail'] as String?,
      reviewedByUserId: json['reviewedByUserId']?.toString(),
      reviewedByDisplayName: json['reviewedByDisplayName'] as String?,
      rejectionReason: json['rejectionReason'] as String?,
      createdAtUtc: DateTime.tryParse(json['createdAtUtc'] as String? ?? '') ??
          DateTime.now().toUtc(),
      updatedAtUtc: json['updatedAtUtc'] != null
          ? DateTime.tryParse(json['updatedAtUtc'] as String)
          : null,
      reviewedAtUtc: json['reviewedAtUtc'] != null
          ? DateTime.tryParse(json['reviewedAtUtc'] as String)
          : null,
      name: json['name'] as String? ?? '',
      subtitle: json['subtitle'] as String? ?? '',
      category: json['category'] as String? ?? 'monument',
      era: json['era'] as String? ?? 'ottoman',
      yearLabel: json['yearLabel'] as String? ?? '',
      latitude: (json['latitude'] as num?)?.toDouble() ?? 40.1494,
      longitude: (json['longitude'] as num?)?.toDouble() ?? 26.4036,
      symbolType: json['symbolType'] as String? ?? 'trojanHorse',
      summary: json['summary'] as String? ?? '',
      history: json['history'] as String? ?? '',
      culturalNote: json['culturalNote'] as String? ?? '',
      address: json['address'] as String? ?? '',
      photos: photosJson
          .map((e) => AdminPhotoItem.fromJson(e as Map<String, dynamic>))
          .toList(),
      videos: videosJson
          .map((e) => AdminVideoItem.fromJson(e as Map<String, dynamic>))
          .toList(),
      sources: sourcesJson.map((e) => e.toString()).toList(),
      arHeightMeters: (json['arHeightMeters'] as num?)?.toDouble() ?? 2.0,
      arEnabled: json['arEnabled'] as bool? ?? true,
      arTriggerRadiusMeters:
          (json['arTriggerRadiusMeters'] as num?)?.toInt() ?? 150,
      arShortGuide: json['arShortGuide'] as String?,
      arAudioTrackId: (json['arAudioTrackId'] as num?)?.toInt(),
      arAudioAutoPlay: json['arAudioAutoPlay'] as bool? ?? true,
      arFocusCueCount: (json['arFocusCueCount'] as num?)?.toInt() ?? 0,
    );
  }

  final String id;
  final int cityId;
  final String cityName;
  final String citySlug;
  final int stopNumber;
  final String status;
  final bool isAnonymous;
  final String? submittedByUserId;
  final String? submittedByDisplayName;
  final String? submittedByEmail;
  final String? reviewedByUserId;
  final String? reviewedByDisplayName;
  final String? rejectionReason;
  final DateTime createdAtUtc;
  final DateTime? updatedAtUtc;
  final DateTime? reviewedAtUtc;
  final String name;
  final String subtitle;
  final String category;
  final String era;
  final String yearLabel;
  final double latitude;
  final double longitude;
  final String symbolType;
  final String summary;
  final String history;
  final String culturalNote;
  final String address;
  final List<AdminPhotoItem> photos;
  final List<AdminVideoItem> videos;
  final List<String> sources;
  final double arHeightMeters;
  final bool arEnabled;
  final int arTriggerRadiusMeters;
  final String? arShortGuide;
  final int? arAudioTrackId;
  final bool arAudioAutoPlay;
  final int arFocusCueCount;
}

class AdminUserItem {
  const AdminUserItem({
    required this.id,
    required this.email,
    required this.displayName,
    required this.role,
    required this.createdAtUtc,
    required this.submissionCount,
  });

  factory AdminUserItem.fromJson(Map<String, dynamic> json) {
    return AdminUserItem(
      id: json['id']?.toString() ?? '',
      email: json['email'] as String? ?? '',
      displayName: json['displayName'] as String? ?? '',
      role: json['role'] as String? ?? 'User',
      createdAtUtc: DateTime.tryParse(json['createdAtUtc'] as String? ?? '') ??
          DateTime.now().toUtc(),
      submissionCount: (json['submissionCount'] as num?)?.toInt() ?? 0,
    );
  }

  final String id;
  final String email;
  final String displayName;
  final String role;
  final DateTime createdAtUtc;
  final int submissionCount;

  bool get isAdmin => role.toLowerCase() == 'admin';
  bool get isModerator => role.toLowerCase() == 'moderator';
  bool get isAdminOrModerator => isAdmin || isModerator;
}

class AdminAuditLogItem {
  const AdminAuditLogItem({
    required this.id,
    required this.createdAtUtc,
    required this.level,
    required this.category,
    required this.action,
    required this.summary,
    this.actorUserId,
    this.actorEmail,
    this.actorDisplayName,
    this.actorRole,
    this.targetType,
    this.targetId,
    this.targetDisplayName,
    this.ipAddress,
    this.statusCode,
  });

  factory AdminAuditLogItem.fromJson(Map<String, dynamic> json) {
    return AdminAuditLogItem(
      id: (json['id'] as num?)?.toInt() ?? 0,
      createdAtUtc: DateTime.tryParse(json['createdAtUtc'] as String? ?? '') ??
          DateTime.now().toUtc(),
      level: json['level'] as String? ?? 'Info',
      category: json['category'] as String? ?? 'System',
      action: json['action'] as String? ?? '',
      summary: json['summary'] as String? ?? '',
      actorUserId: json['actorUserId']?.toString(),
      actorEmail: json['actorEmail'] as String?,
      actorDisplayName: json['actorDisplayName'] as String?,
      actorRole: json['actorRole'] as String?,
      targetType: json['targetType'] as String?,
      targetId: json['targetId'] as String?,
      targetDisplayName: json['targetDisplayName'] as String?,
      ipAddress: json['ipAddress'] as String?,
      statusCode: (json['statusCode'] as num?)?.toInt(),
    );
  }

  final int id;
  final DateTime createdAtUtc;
  final String level;
  final String category;
  final String action;
  final String summary;
  final String? actorUserId;
  final String? actorEmail;
  final String? actorDisplayName;
  final String? actorRole;
  final String? targetType;
  final String? targetId;
  final String? targetDisplayName;
  final String? ipAddress;
  final int? statusCode;
}

class AdminAuditLogDetail extends AdminAuditLogItem {
  const AdminAuditLogDetail({
    required super.id,
    required super.createdAtUtc,
    required super.level,
    required super.category,
    required super.action,
    required super.summary,
    super.actorUserId,
    super.actorEmail,
    super.actorDisplayName,
    super.actorRole,
    super.targetType,
    super.targetId,
    super.targetDisplayName,
    super.ipAddress,
    super.statusCode,
    this.detailsJson,
    this.userAgent,
    this.httpMethod,
    this.requestPath,
  });

  factory AdminAuditLogDetail.fromJson(Map<String, dynamic> json) {
    return AdminAuditLogDetail(
      id: (json['id'] as num?)?.toInt() ?? 0,
      createdAtUtc: DateTime.tryParse(json['createdAtUtc'] as String? ?? '') ??
          DateTime.now().toUtc(),
      level: json['level'] as String? ?? 'Info',
      category: json['category'] as String? ?? 'System',
      action: json['action'] as String? ?? '',
      summary: json['summary'] as String? ?? '',
      actorUserId: json['actorUserId']?.toString(),
      actorEmail: json['actorEmail'] as String?,
      actorDisplayName: json['actorDisplayName'] as String?,
      actorRole: json['actorRole'] as String?,
      targetType: json['targetType'] as String?,
      targetId: json['targetId'] as String?,
      targetDisplayName: json['targetDisplayName'] as String?,
      ipAddress: json['ipAddress'] as String?,
      statusCode: (json['statusCode'] as num?)?.toInt(),
      detailsJson: json['detailsJson'] as String?,
      userAgent: json['userAgent'] as String?,
      httpMethod: json['httpMethod'] as String?,
      requestPath: json['requestPath'] as String?,
    );
  }

  final String? detailsJson;
  final String? userAgent;
  final String? httpMethod;
  final String? requestPath;
}

class PagedAuditLogsResult {
  const PagedAuditLogsResult({
    required this.items,
    required this.page,
    required this.pageSize,
    required this.totalCount,
    required this.totalPages,
  });

  factory PagedAuditLogsResult.fromJson(Map<String, dynamic> json) {
    final rawItems = json['items'] as List<dynamic>? ?? const [];
    return PagedAuditLogsResult(
      items: rawItems
          .map((e) => AdminAuditLogItem.fromJson(e as Map<String, dynamic>))
          .toList(growable: false),
      page: (json['page'] as num?)?.toInt() ?? 1,
      pageSize: (json['pageSize'] as num?)?.toInt() ?? 25,
      totalCount: (json['totalCount'] as num?)?.toInt() ?? 0,
      totalPages: (json['totalPages'] as num?)?.toInt() ?? 0,
    );
  }

  final List<AdminAuditLogItem> items;
  final int page;
  final int pageSize;
  final int totalCount;
  final int totalPages;
}

class AdminAuditLogSummary {
  const AdminAuditLogSummary({
    required this.totalCount,
    required this.last24HoursCount,
    required this.last7DaysCount,
    required this.failedLoginsLast24Hours,
    required this.errorsLast24Hours,
    required this.byCategory,
    required this.byLevel,
    required this.recentLogs,
  });

  factory AdminAuditLogSummary.fromJson(Map<String, dynamic> json) {
    final rawCategory = json['byCategory'] as Map<String, dynamic>? ?? const {};
    final rawLevel = json['byLevel'] as Map<String, dynamic>? ?? const {};
    final rawRecent = json['recentLogs'] as List<dynamic>? ?? const [];

    return AdminAuditLogSummary(
      totalCount: (json['totalCount'] as num?)?.toInt() ?? 0,
      last24HoursCount: (json['last24HoursCount'] as num?)?.toInt() ?? 0,
      last7DaysCount: (json['last7DaysCount'] as num?)?.toInt() ?? 0,
      failedLoginsLast24Hours:
          (json['failedLoginsLast24Hours'] as num?)?.toInt() ?? 0,
      errorsLast24Hours: (json['errorsLast24Hours'] as num?)?.toInt() ?? 0,
      byCategory: rawCategory.map(
        (key, value) => MapEntry(key, (value as num?)?.toInt() ?? 0),
      ),
      byLevel: rawLevel.map(
        (key, value) => MapEntry(key, (value as num?)?.toInt() ?? 0),
      ),
      recentLogs: rawRecent
          .map((e) => AdminAuditLogItem.fromJson(e as Map<String, dynamic>))
          .toList(growable: false),
    );
  }

  final int totalCount;
  final int last24HoursCount;
  final int last7DaysCount;
  final int failedLoginsLast24Hours;
  final int errorsLast24Hours;
  final Map<String, int> byCategory;
  final Map<String, int> byLevel;
  final List<AdminAuditLogItem> recentLogs;
}
