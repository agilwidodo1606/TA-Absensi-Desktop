// Kontrak model dan interface service untuk modul Data Master Siswa (Epic 3 - F3.1).
//
// File ini memisahkan struktur data dan kontrak backend dari widget UI
// agar integrasi API di masa depan cukup menambahkan implementasi
// StudentApiService (mis. `HttpStudentApiService`) tanpa mengubah halaman UI.

enum StudentUserRole {
  admin,
  wakaKurikulum,
  wakaKesiswaan,
  waliKelas,
  guruMapel,
  siswaInti,
  siswa,
}

extension StudentUserRoleX on StudentUserRole {
  /// Hanya Admin dan Waka Kurikulum yang memiliki hak kelola (ubah) pada F3.1.
  bool get canEditStudent =>
      this == StudentUserRole.admin || this == StudentUserRole.wakaKurikulum;

  /// Role yang berwenang melihat Data Master Siswa sesuai PRD Epic 3 Bagian 2.A.
  bool get canViewStudent =>
      canEditStudent ||
      this == StudentUserRole.wakaKesiswaan ||
      this == StudentUserRole.waliKelas;

  String get badgeLabel {
    switch (this) {
      case StudentUserRole.admin:
        return 'Admin';
      case StudentUserRole.wakaKurikulum:
        return 'Waka Kurikulum';
      case StudentUserRole.wakaKesiswaan:
        return 'Waka Kesiswaan';
      case StudentUserRole.waliKelas:
        return 'Wali Kelas';
      case StudentUserRole.guruMapel:
        return 'Guru Mapel';
      case StudentUserRole.siswaInti:
        return 'Siswa Inti';
      case StudentUserRole.siswa:
        return 'Siswa';
    }
  }

  String get displaySubtitle {
    switch (this) {
      case StudentUserRole.admin:
        return 'Administrator Sistem';
      case StudentUserRole.wakaKurikulum:
        return 'Wakil Kepala Kurikulum';
      case StudentUserRole.wakaKesiswaan:
        return 'Wakil Kepala Kesiswaan';
      case StudentUserRole.waliKelas:
        return 'Wali Kelas X IPA 1';
      case StudentUserRole.guruMapel:
        return 'Guru Mata Pelajaran';
      case StudentUserRole.siswaInti:
        return 'Siswa Inti';
      case StudentUserRole.siswa:
        return 'Siswa';
    }
  }

  String accessDescription({String? assignedClassName}) {
    switch (this) {
      case StudentUserRole.admin:
      case StudentUserRole.wakaKurikulum:
        return 'Admin & Waka Kurikulum — Dapat melihat dan mengubah seluruh data siswa.';
      case StudentUserRole.wakaKesiswaan:
        return 'Waka Kesiswaan — Dapat melihat seluruh data siswa dalam mode read-only.';
      case StudentUserRole.waliKelas:
        final kelas = assignedClassName ?? 'X IPA 1';
        return 'Wali Kelas ($kelas) — Hanya dapat melihat data siswa pada kelas tanggung jawabnya (read-only).';
      case StudentUserRole.guruMapel:
      case StudentUserRole.siswaInti:
      case StudentUserRole.siswa:
        return 'Tidak memiliki hak akses ke modul Data Master Siswa (403 Forbidden).';
    }
  }
}

class ClassOptionItem {
  final int id;
  final String name;
  final bool isActive;
  final String? waliKelasName;
  final String academicYear;

  const ClassOptionItem({
    required this.id,
    required this.name,
    this.isActive = true,
    this.waliKelasName,
    this.academicYear = '2026/2027 · Semester 1',
  });
}

class StudentPlacementHistory {
  final String periodLabel;
  final String className;

  const StudentPlacementHistory({
    required this.periodLabel,
    required this.className,
  });

  factory StudentPlacementHistory.fromJson(Map<String, dynamic> json) {
    return StudentPlacementHistory(
      periodLabel: (json['period_label'] as String?) ?? '',
      className: (json['class_name'] as String?) ?? '',
    );
  }
}

class StudentActivityLog {
  final String eventCode;
  final String actorName;
  final int studentId;
  final Map<String, dynamic> oldValues;
  final Map<String, dynamic> newValues;
  final DateTime timestamp;

  const StudentActivityLog({
    required this.eventCode,
    required this.actorName,
    required this.studentId,
    required this.oldValues,
    required this.newValues,
    required this.timestamp,
  });
}

class StudentItem {
  final int id;
  final int userId;
  final String name;
  final String nisn;
  final String email;
  final int? classId;
  final String? className;
  final bool isActive;
  final String updatedAt;
  final String? waliKelasName;
  final String academicYearLabel;
  final String? lastUpdatedDisplay;
  final List<StudentPlacementHistory> placementHistory;

  const StudentItem({
    required this.id,
    required this.userId,
    required this.name,
    required this.nisn,
    required this.email,
    this.classId,
    this.className,
    required this.isActive,
    required this.updatedAt,
    this.waliKelasName,
    this.academicYearLabel = '2026/2027 · Semester 1',
    this.lastUpdatedDisplay,
    this.placementHistory = const [],
  });

  bool get isUnassigned =>
      classId == null || className == null || className!.trim().isEmpty;

  factory StudentItem.fromJson(Map<String, dynamic> json) {
    final cls = json['class'] as Map<String, dynamic>?;
    final rawHistory = json['placement_history'] as List<dynamic>?;
    return StudentItem(
      id: json['id'] as int,
      userId: (json['user_id'] as int?) ?? 0,
      name: (json['name'] as String?) ?? '',
      nisn: (json['nisn'] as String?) ?? '',
      email: (json['email'] as String?) ?? '',
      classId: cls?['id'] as int? ?? json['class_id'] as int?,
      className: cls?['name'] as String? ?? json['class_name'] as String?,
      isActive: (json['is_active'] as bool?) ?? true,
      updatedAt: (json['updated_at'] as String?) ?? '',
      waliKelasName:
          cls?['wali_kelas_name'] as String? ?? json['wali_kelas_name'] as String?,
      academicYearLabel:
          (json['academic_year'] as String?) ?? '2026/2027 · Semester 1',
      lastUpdatedDisplay: json['last_updated_display'] as String?,
      placementHistory: rawHistory == null
          ? const []
          : rawHistory
              .whereType<Map<String, dynamic>>()
              .map(StudentPlacementHistory.fromJson)
              .toList(),
    );
  }

  StudentItem copyWith({
    int? id,
    int? userId,
    String? name,
    String? nisn,
    String? email,
    int? classId,
    bool clearClass = false,
    String? className,
    bool? isActive,
    String? updatedAt,
    String? waliKelasName,
    bool clearWaliKelas = false,
    String? academicYearLabel,
    String? lastUpdatedDisplay,
    List<StudentPlacementHistory>? placementHistory,
  }) {
    return StudentItem(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      name: name ?? this.name,
      nisn: nisn ?? this.nisn,
      email: email ?? this.email,
      classId: clearClass ? null : (classId ?? this.classId),
      className: clearClass ? null : (className ?? this.className),
      isActive: isActive ?? this.isActive,
      updatedAt: updatedAt ?? this.updatedAt,
      waliKelasName:
          clearWaliKelas ? null : (waliKelasName ?? this.waliKelasName),
      academicYearLabel: academicYearLabel ?? this.academicYearLabel,
      lastUpdatedDisplay: lastUpdatedDisplay ?? this.lastUpdatedDisplay,
      placementHistory: placementHistory ?? this.placementHistory,
    );
  }
}

class StudentApiException implements Exception {
  final int? statusCode;
  final String? code;
  final String? field;
  final String message;

  const StudentApiException({
    required this.message,
    this.statusCode,
    this.code,
    this.field,
  });

  bool get isStaleData => code == 'STALE_DATA' || statusCode == 409 && field == null;
  bool get isForbidden => code == 'FORBIDDEN' || statusCode == 403;
  bool get isNotFound => code == 'STUDENT_NOT_FOUND' || statusCode == 404;

  @override
  String toString() => message;
}

/// Kontrak service modul Data Master Siswa (F3.1).
///
/// Mempertahankan tanda tangan metode existing [getStudents] dan [updateStudent]
/// agar kompatibel dengan implementasi atau pemanggilan yang sudah ada.
abstract class StudentApiService {
  /// Sentinel khusus pada [classId] untuk memfilter siswa "Tanpa Kelas".
  static const int unassignedClassFilterId = -1;

  /// `GET /students`
  Future<({List<StudentItem> items, int total, int totalPages})> getStudents({
    int page = 1,
    int limit = 20,
    String search = '',
    int? classId,
    bool? isActive,
  });

  /// `GET /students/{id}`
  Future<StudentItem> getStudentById(
    int id, {
    StudentUserRole? actorRole,
    int? assignedClassId,
  });

  /// `PATCH /students/{id}`
  Future<StudentItem> updateStudent({
    required int id,
    required String name,
    required String nisn,
    required int? classId,
    required bool unassignClass,
    required String updatedAt,
  });

  /// Daftar kelas untuk filter dan dropdown penempatan kelas.
  Future<List<ClassOptionItem>> getClassOptions();
}
