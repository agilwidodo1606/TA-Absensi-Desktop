import 'api_client.dart';

/// Exception standar untuk endpoint Epic 2 (Manajemen Akun & RBAC).
class UserAdminApiException implements Exception {
  final int? statusCode;
  final String? code;
  final String? field;
  final String message;

  const UserAdminApiException({
    required this.message,
    this.statusCode,
    this.code,
    this.field,
  });

  bool get isStaleData => code == 'STALE_DATA';
  bool get isForbidden => code == 'FORBIDDEN' || statusCode == 403;
  bool get isNotFound => code == 'ACCOUNT_NOT_FOUND' || statusCode == 404;
  bool get isEmailAlreadyExists =>
      code == 'EMAIL_ALREADY_EXISTS' || field == 'email';
  bool get isLastAdminProtected => code == 'LAST_ADMIN_PROTECTED';
  bool get isSelfActionForbidden => code == 'SELF_ACTION_FORBIDDEN';
  bool get isAccountHasHistory => code == 'ACCOUNT_HAS_HISTORY';

  @override
  String toString() => message;
}

/// Representasi role dari backend (`dto.RoleResponse` / `dto.UserRoleSummary`).
class BackendRoleItem {
  final int id;
  final String name;
  final String label;
  final String category;
  final bool assignable;
  final String? description;

  const BackendRoleItem({
    required this.id,
    required this.name,
    required this.label,
    required this.category,
    required this.assignable,
    this.description,
  });

  factory BackendRoleItem.fromJson(Map<String, dynamic> json) {
    return BackendRoleItem(
      id: (json['id'] as num?)?.toInt() ?? 0,
      name: (json['name'] as String?) ?? '',
      label: (json['label'] as String?) ?? '',
      category: (json['category'] as String?) ?? '',
      assignable: (json['assignable'] as bool?) ?? false,
      description: json['description'] as String?,
    );
  }
}

/// Representasi permission kamus dari backend (`dto.PermissionResponse`).
class BackendPermissionItem {
  final int id;
  final String code;
  final String module;
  final String? description;

  const BackendPermissionItem({
    required this.id,
    required this.code,
    required this.module,
    this.description,
  });

  factory BackendPermissionItem.fromJson(Map<String, dynamic> json) {
    return BackendPermissionItem(
      id: (json['id'] as num?)?.toInt() ?? 0,
      code: (json['code'] as String?) ?? '',
      module: (json['module'] as String?) ?? '',
      description: json['description'] as String?,
    );
  }
}

/// Representasi matriks permission dari `GET /api/v1/permissions/matrix`.
class PermissionMatrixData {
  final List<BackendRoleItem> roles;
  final List<BackendPermissionItem> permissions;

  /// Map `roleId -> Set<permissionId>` untuk lookup cepat.
  final Map<int, Set<int>> grantsByRole;

  const PermissionMatrixData({
    required this.roles,
    required this.permissions,
    required this.grantsByRole,
  });

  bool hasPermission(int roleId, int permissionId) {
    return grantsByRole[roleId]?.contains(permissionId) ?? false;
  }

  factory PermissionMatrixData.fromJson(Map<String, dynamic> json) {
    final rawRoles = (json['roles'] as List<dynamic>?) ?? const [];
    final rawPerms = (json['permissions'] as List<dynamic>?) ?? const [];
    final rawGrants = (json['grants'] as List<dynamic>?) ?? const [];

    final roles = rawRoles
        .whereType<Map<String, dynamic>>()
        .map(BackendRoleItem.fromJson)
        .toList();
    final permissions = rawPerms
        .whereType<Map<String, dynamic>>()
        .map(BackendPermissionItem.fromJson)
        .toList();

    final grantsByRole = <int, Set<int>>{};
    for (final g in rawGrants.whereType<Map<String, dynamic>>()) {
      final rId = (g['role_id'] as num?)?.toInt();
      final pId = (g['permission_id'] as num?)?.toInt();
      if (rId != null && pId != null) {
        grantsByRole.putIfAbsent(rId, () => <int>{}).add(pId);
      }
    }

    return PermissionMatrixData(
      roles: roles,
      permissions: permissions,
      grantsByRole: grantsByRole,
    );
  }
}

/// Representasi satu akun dari `GET /api/v1/users` (`dto.UserAdminResponse`).
class BackendUserItem {
  final int id;
  final String name;
  final String email;
  final String? nisn;
  final String? avatarUrl;
  final bool isActive;
  final String? inactiveReason;
  final String? deactivatedAt;
  final String? archivedAt;
  final String createdAt;
  final String updatedAt;
  final List<BackendRoleItem> roles;

  const BackendUserItem({
    required this.id,
    required this.name,
    required this.email,
    this.nisn,
    this.avatarUrl,
    required this.isActive,
    this.inactiveReason,
    this.deactivatedAt,
    this.archivedAt,
    required this.createdAt,
    required this.updatedAt,
    required this.roles,
  });

  bool get isArchived => archivedAt != null && archivedAt!.isNotEmpty;

  factory BackendUserItem.fromJson(Map<String, dynamic> json) {
    final rawRoles = (json['roles'] as List<dynamic>?) ?? const [];
    return BackendUserItem(
      id: (json['id'] as num).toInt(),
      name: (json['name'] as String?) ?? '',
      email: (json['email'] as String?) ?? '',
      nisn: json['nisn'] as String?,
      avatarUrl: json['avatar_url'] as String?,
      isActive: (json['is_active'] as bool?) ?? true,
      inactiveReason: json['inactive_reason'] as String?,
      deactivatedAt: json['deactivated_at'] as String?,
      archivedAt: json['archived_at'] as String?,
      createdAt: (json['created_at'] as String?) ?? '',
      updatedAt: (json['updated_at'] as String?) ?? '',
      roles: rawRoles
          .whereType<Map<String, dynamic>>()
          .map(BackendRoleItem.fromJson)
          .toList(),
    );
  }
}

/// Hasil paginated `GET /api/v1/users`.
class BackendUserListResult {
  final List<BackendUserItem> items;
  final int page;
  final int limit;
  final int total;
  final int totalPages;

  const BackendUserListResult({
    required this.items,
    required this.page,
    required this.limit,
    required this.total,
    required this.totalPages,
  });
}

/// Service HTTP untuk Epic 2 (Manajemen Akun, Role, dan Matriks Hak Akses).
class UserManagementService {
  UserManagementService._();
  static final UserManagementService shared = UserManagementService._();

  // =========================================================================
  // MAPPER ROLE & ALASAN NONAKTIF (UI <-> BACKEND)
  // =========================================================================

  /// Mengubah label role UI menjadi nama role backend (`roles.name`).
  static String? uiRoleToBackendName(String uiRole) {
    final normalized = uiRole.trim().toLowerCase();
    switch (normalized) {
      case 'admin':
      case 'admin/staf kurikulum':
      case 'staf':
        return 'admin';
      case 'waka kurikulum':
      case 'waka_kurikulum':
        return 'waka_kurikulum';
      case 'waka kesiswaan':
      case 'waka_kesiswaan':
        return 'waka_kesiswaan';
      case 'guru mata pelajaran':
      case 'guru mapel':
      case 'guru_mapel':
        return 'guru_mapel';
      case 'wali kelas':
      case 'wali_kelas':
        return 'wali_kelas';
      case 'siswa inti':
      case 'siswa_inti':
        return 'siswa_inti';
      case 'siswa':
        return 'siswa';
      default:
        return null;
    }
  }

  /// Mengubah nama role backend (`roles.name`) menjadi label UI standar.
  static String backendRoleToUiLabel(String backendName, [String? fallback]) {
    switch (backendName.trim().toLowerCase()) {
      case 'admin':
        return 'Admin';
      case 'waka_kurikulum':
        return 'Waka Kurikulum';
      case 'waka_kesiswaan':
        return 'Waka Kesiswaan';
      case 'guru_mapel':
        return 'Guru Mata Pelajaran';
      case 'wali_kelas':
        return 'Wali Kelas';
      case 'siswa_inti':
        return 'Siswa Inti';
      case 'siswa':
        return 'Siswa';
      default:
        return (fallback != null && fallback.trim().isNotEmpty)
            ? fallback
            : backendName;
    }
  }

  /// Mengubah alasan nonaktif di UI menjadi enum backend (`graduated` | `transferred` | `other`).
  static String uiReasonToBackendReason(String? uiReason) {
    final r = (uiReason ?? '').trim().toLowerCase();
    if (r == 'graduated' || r.contains('lulus')) return 'graduated';
    if (r == 'transferred' || r.contains('pindah')) return 'transferred';
    return 'other';
  }

  /// Mengubah enum backend `inactive_reason` menjadi label ramah pengguna.
  static String? backendReasonToUiReason(String? backendReason) {
    switch ((backendReason ?? '').trim().toLowerCase()) {
      case 'graduated':
        return 'Lulus';
      case 'transferred':
        return 'Pindah Sekolah';
      case 'other':
        return 'Lainnya';
      case '':
        return null;
      default:
        return backendReason;
    }
  }

  /// Memformat timestamp ISO-8601 dari backend ke tanggal Indonesia ringkas.
  static String? formatIsoDate(String? iso) {
    if (iso == null || iso.trim().isEmpty) return null;
    final dt = DateTime.tryParse(iso)?.toLocal();
    if (dt == null) return iso;
    const months = [
      'Januari',
      'Februari',
      'Maret',
      'April',
      'Mei',
      'Juni',
      'Juli',
      'Agustus',
      'September',
      'Oktober',
      'November',
      'Desember',
    ];
    return '${dt.day} ${months[dt.month - 1]} ${dt.year}';
  }

  UserAdminApiException _toException(ApiResponse<dynamic> res) {
    return UserAdminApiException(
      statusCode: res.statusCode,
      code: res.code.isNotEmpty ? res.code : null,
      field: res.firstErrorField,
      message: res.bestErrorMessage,
    );
  }

  // =========================================================================
  // ENDPOINT EPIC 2 — USER CRUD & RBAC
  // =========================================================================

  /// `GET /api/v1/users`
  Future<BackendUserListResult> getUsers({
    int page = 1,
    int limit = 20,
    String search = '',
    List<String> roles = const [],
    String? status, // 'active' | 'inactive' | null
    bool includeArchived = false,
  }) async {
    final params = <String, dynamic>{
      'page': page.toString(),
      'limit': limit.toString(),
      if (includeArchived) 'include_archived': 'true',
    };
    if (search.trim().isNotEmpty) {
      params['q'] = search.trim();
    }
    if (status != null && status.trim().isNotEmpty) {
      params['status'] = status.trim().toLowerCase();
    }
    final mappedRoles = roles
        .map(uiRoleToBackendName)
        .whereType<String>()
        .toSet()
        .toList();
    if (mappedRoles.isNotEmpty) {
      params['role[]'] = mappedRoles;
    }

    final res = await ApiClient.get<Map<String, dynamic>>(
      '/api/v1/users',
      queryParams: params,
    );
    if (!res.success || res.data == null) {
      throw _toException(res);
    }

    final rawItems = (res.data!['items'] as List<dynamic>?) ?? const [];
    final items = rawItems
        .whereType<Map<String, dynamic>>()
        .map(BackendUserItem.fromJson)
        .toList();

    final meta = res.data!['meta'] as Map<String, dynamic>?;
    final total = (meta?['total'] as num?)?.toInt() ?? items.length;
    final rawPages = (meta?['total_pages'] as num?)?.toInt() ?? 1;

    return BackendUserListResult(
      items: items,
      page: (meta?['page'] as num?)?.toInt() ?? page,
      limit: (meta?['limit'] as num?)?.toInt() ?? limit,
      total: total,
      totalPages: rawPages < 1 ? 1 : rawPages,
    );
  }

  /// `GET /api/v1/users/{id}`
  Future<BackendUserItem> getUserById(int id) async {
    final res = await ApiClient.get<Map<String, dynamic>>('/api/v1/users/$id');
    if (!res.success || res.data == null) {
      throw _toException(res);
    }
    return BackendUserItem.fromJson(res.data!);
  }

  /// `POST /api/v1/users`
  Future<BackendUserItem> createUser({
    required String name,
    required String email,
    required List<String> roles,
  }) async {
    final mappedRoles = roles
        .map(uiRoleToBackendName)
        .whereType<String>()
        .toSet()
        .toList();

    final res = await ApiClient.post<Map<String, dynamic>>(
      '/api/v1/users',
      body: {
        'name': name.trim(),
        'email': email.trim(),
        'roles': mappedRoles,
      },
    );
    if (!res.success || res.data == null) {
      throw _toException(res);
    }
    return BackendUserItem.fromJson(res.data!);
  }

  /// `PATCH /api/v1/users/{id}`
  Future<BackendUserItem> updateUser({
    required int id,
    required String name,
    required String email,
    required String updatedAt,
  }) async {
    final res = await ApiClient.patch<Map<String, dynamic>>(
      '/api/v1/users/$id',
      body: {
        'name': name.trim(),
        'email': email.trim(),
        'updated_at': updatedAt,
      },
    );
    if (!res.success || res.data == null) {
      throw _toException(res);
    }
    return BackendUserItem.fromJson(res.data!);
  }

  /// `PATCH /api/v1/users/{id}/status`
  Future<BackendUserItem> setUserStatus({
    required int id,
    required bool isActive,
    String? inactiveReason,
  }) async {
    final body = <String, dynamic>{
      'is_active': isActive,
      if (!isActive)
        'inactive_reason': uiReasonToBackendReason(inactiveReason),
    };

    final res = await ApiClient.patch<Map<String, dynamic>>(
      '/api/v1/users/$id/status',
      body: body,
    );
    if (!res.success || res.data == null) {
      throw _toException(res);
    }
    return BackendUserItem.fromJson(res.data!);
  }

  /// `PUT /api/v1/users/{id}/roles`
  Future<BackendUserItem> replaceUserRoles({
    required int id,
    required List<String> roles,
  }) async {
    final mappedRoles = roles
        .map(uiRoleToBackendName)
        .whereType<String>()
        .toSet()
        .toList();

    final res = await ApiClient.put<Map<String, dynamic>>(
      '/api/v1/users/$id/roles',
      body: {'roles': mappedRoles},
    );
    if (!res.success || res.data == null) {
      throw _toException(res);
    }
    return BackendUserItem.fromJson(res.data!);
  }

  /// `DELETE /api/v1/users/{id}`
  Future<void> deleteUser(int id) async {
    final res = await ApiClient.delete<dynamic>('/api/v1/users/$id');
    if (!res.success) {
      throw _toException(res);
    }
  }

  /// `GET /api/v1/roles`
  Future<List<BackendRoleItem>> getRoles() async {
    final res = await ApiClient.get<Map<String, dynamic>>('/api/v1/roles');
    if (!res.success || res.data == null) {
      throw _toException(res);
    }
    final raw = (res.data!['roles'] as List<dynamic>?) ?? const [];
    return raw
        .whereType<Map<String, dynamic>>()
        .map(BackendRoleItem.fromJson)
        .toList();
  }

  /// `GET /api/v1/permissions/matrix`
  Future<PermissionMatrixData> getPermissionMatrix() async {
    final res = await ApiClient.get<Map<String, dynamic>>(
      '/api/v1/permissions/matrix',
    );
    if (!res.success || res.data == null) {
      throw _toException(res);
    }
    return PermissionMatrixData.fromJson(res.data!);
  }
}
