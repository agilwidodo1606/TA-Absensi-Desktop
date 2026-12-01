// Kontrak model dan interface service untuk modul Data Master Guru (Epic 3 - F3.2).
//
// Memisahkan UI, model, dan service agar integrasi backend Go nantinya cukup
// mengganti implementasi TeacherApiService (mis. HttpTeacherApiService)
// tanpa mengubah struktur UI.

enum TeacherUserRole {
  admin,
  wakaKurikulum,
  wakaKesiswaan,
  guruMapel,
  waliKelas,
  siswaInti,
  siswa,
}

extension TeacherUserRoleX on TeacherUserRole {
  /// Sesuai PRD Epic 3 Bagian 2.A & F3.2: hanya Admin & Waka Kurikulum yang
  /// berwenang melihat, menambah, dan mengubah Data Master Guru (web/desktop only).
  /// Seluruh role lain (termasuk Guru sendiri) ditolak 403.
  bool get canAccessTeacherModule =>
      this == TeacherUserRole.admin || this == TeacherUserRole.wakaKurikulum;

  String get badgeLabel {
    switch (this) {
      case TeacherUserRole.admin:
        return 'Admin';
      case TeacherUserRole.wakaKurikulum:
        return 'Waka Kurikulum';
      case TeacherUserRole.wakaKesiswaan:
        return 'Waka Kesiswaan';
      case TeacherUserRole.guruMapel:
        return 'Guru Mapel';
      case TeacherUserRole.waliKelas:
        return 'Wali Kelas';
      case TeacherUserRole.siswaInti:
        return 'Siswa Inti';
      case TeacherUserRole.siswa:
        return 'Siswa';
    }
  }

  String get displaySubtitle {
    switch (this) {
      case TeacherUserRole.admin:
        return 'Administrator Sistem';
      case TeacherUserRole.wakaKurikulum:
        return 'Wakil Kepala Kurikulum';
      case TeacherUserRole.wakaKesiswaan:
        return 'Wakil Kepala Kesiswaan';
      case TeacherUserRole.guruMapel:
        return 'Guru Mata Pelajaran';
      case TeacherUserRole.waliKelas:
        return 'Wali Kelas';
      case TeacherUserRole.siswaInti:
        return 'Siswa Inti';
      case TeacherUserRole.siswa:
        return 'Siswa';
    }
  }
}

/// Model mata pelajaran (rujukan ke F3.4 `subjects`).
class SubjectOptionItem {
  final int id;
  final String code;
  final String name;
  final bool isActive;

  const SubjectOptionItem({
    required this.id,
    required this.code,
    required this.name,
    this.isActive = true,
  });

  String get codeAndName => '$code · $name';

  factory SubjectOptionItem.fromJson(Map<String, dynamic> json) {
    return SubjectOptionItem(
      id: json['id'] as int,
      code: (json['code'] as String?) ?? '',
      name: (json['name'] as String?) ?? '',
      isActive: (json['is_active'] as bool?) ?? true,
    );
  }
}

/// Model akun pengguna existing dari Epic 2 yang dapat dihubungkan ke profil Data Guru.
class TeacherAccountOption {
  final int userId;
  final String name;
  final String email;
  final List<String> roles;
  final String roleDisplay;
  final bool isActive;

  const TeacherAccountOption({
    required this.userId,
    required this.name,
    required this.email,
    required this.roles,
    required this.roleDisplay,
    this.isActive = true,
  });

  bool get hasGuruMapelRole => roles.contains('guru_mapel');

  String get dropdownLabel => '$name — (Role: Guru · Belum punya profil)';

  factory TeacherAccountOption.fromJson(Map<String, dynamic> json) {
    final rawRoles = (json['roles'] as List<dynamic>?) ?? const [];
    return TeacherAccountOption(
      userId: json['id'] as int? ?? (json['user_id'] as int),
      name: (json['name'] as String?) ?? '',
      email: (json['email'] as String?) ?? '',
      roles: rawRoles.map((e) => e.toString()).toList(),
      roleDisplay: (json['role_display'] as String?) ?? 'Guru Mata Pelajaran',
      isActive: (json['is_active'] as bool?) ?? true,
    );
  }
}

/// Model profil Data Guru (`teachers` + join `users` + `teacher_subjects`).
class TeacherItem {
  final int id;
  final int userId;
  final String name;
  final String email;
  final String roleDisplay;
  final String nip;
  final List<SubjectOptionItem> subjects;
  final bool isActive;
  final String updatedAt;

  const TeacherItem({
    required this.id,
    required this.userId,
    required this.name,
    required this.email,
    required this.roleDisplay,
    required this.nip,
    required this.subjects,
    required this.isActive,
    required this.updatedAt,
  });

  List<int> get subjectIds => subjects.map((s) => s.id).toList();

  factory TeacherItem.fromJson(Map<String, dynamic> json) {
    final rawSubjects = (json['subjects'] as List<dynamic>?) ?? const [];
    return TeacherItem(
      id: json['id'] as int,
      userId: (json['user_id'] as int?) ?? 0,
      name: (json['name'] as String?) ?? '',
      email: (json['email'] as String?) ?? '',
      roleDisplay: (json['role_display'] as String?) ?? 'Guru Mata Pelajaran',
      nip: (json['nip'] as String?) ?? '',
      subjects: rawSubjects
          .whereType<Map<String, dynamic>>()
          .map(SubjectOptionItem.fromJson)
          .toList(),
      isActive: (json['is_active'] as bool?) ?? true,
      updatedAt: (json['updated_at'] as String?) ?? '',
    );
  }

  TeacherItem copyWith({
    int? id,
    int? userId,
    String? name,
    String? email,
    String? roleDisplay,
    String? nip,
    List<SubjectOptionItem>? subjects,
    bool? isActive,
    String? updatedAt,
  }) {
    return TeacherItem(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      name: name ?? this.name,
      email: email ?? this.email,
      roleDisplay: roleDisplay ?? this.roleDisplay,
      nip: nip ?? this.nip,
      subjects: subjects ?? this.subjects,
      isActive: isActive ?? this.isActive,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}

/// Event log Epic 3 F3.2 (`TEACHER_CREATED` & `TEACHER_UPDATED`) untuk Epic 13.
class TeacherActivityLog {
  final String eventCode;
  final String actorName;
  final int teacherId;
  final int userId;
  final Map<String, dynamic> details;
  final DateTime timestamp;

  const TeacherActivityLog({
    required this.eventCode,
    required this.actorName,
    required this.teacherId,
    required this.userId,
    required this.details,
    required this.timestamp,
  });
}

class TeacherApiException implements Exception {
  final int? statusCode;
  final String? code;
  final String? field;
  final String message;

  const TeacherApiException({
    required this.message,
    this.statusCode,
    this.code,
    this.field,
  });

  bool get isStaleData => code == 'STALE_DATA';
  bool get isForbidden => code == 'FORBIDDEN' || statusCode == 403;
  bool get isNotFound => code == 'TEACHER_NOT_FOUND' || statusCode == 404;
  bool get isDuplicateProfile => code == 'TEACHER_PROFILE_ALREADY_EXISTS';

  @override
  String toString() => message;
}

/// Kontrak service modul Data Master Guru (Epic 3 - F3.2).
///
/// Tidak menyediakan endpoint `deleteTeacher` karena sesuai PRD Epic 3 F3.2
/// profil Data Guru tidak dapat dihapus secara terpisah (hanya cascade dari Epic 2 F2.6).
abstract class TeacherApiService {
  /// `GET /teachers`
  Future<({List<TeacherItem> items, int total, int totalPages})> getTeachers({
    int page = 1,
    int limit = 4,
    String search = '',
    int? subjectId,
    TeacherUserRole actorRole = TeacherUserRole.admin,
  });

  /// `GET /teachers/{id}`
  Future<TeacherItem> getTeacherById(
    int id, {
    TeacherUserRole actorRole = TeacherUserRole.admin,
  });

  /// Mengambil daftar akun ber-role `guru_mapel` yang belum memiliki profil Data Guru.
  Future<List<TeacherAccountOption>> getAvailableTeacherAccounts({
    TeacherUserRole actorRole = TeacherUserRole.admin,
  });

  /// Mengambil daftar mata pelajaran (untuk filter daftar & multi-select form).
  Future<List<SubjectOptionItem>> getSubjectOptions();

  /// `POST /teachers`
  Future<TeacherItem> createTeacher({
    required int? userId,
    required String nip,
    required List<int> subjectIds,
    TeacherUserRole actorRole = TeacherUserRole.admin,
  });

  /// `PATCH /teachers/{id}`
  Future<TeacherItem> updateTeacher({
    required int id,
    required String nip,
    required List<int> subjectIds,
    required String updatedAt,
    TeacherUserRole actorRole = TeacherUserRole.admin,
  });
}
