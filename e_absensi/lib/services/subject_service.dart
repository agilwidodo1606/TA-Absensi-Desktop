// Model, kontrak service, dan implementasi dummy backend-ready
// untuk modul Data Master Mata Pelajaran (Epic 3 - F3.4).

enum SubjectUserRole {
  admin,
  wakaKurikulum,
  guruMapel,
  wakaKesiswaan,
  waliKelas,
  siswaInti,
  siswa,
}

extension SubjectUserRoleX on SubjectUserRole {
  /// Hanya Admin & Waka Kurikulum yang memiliki hak kelola (CRUD) di web/desktop.
  bool get canManageSubject =>
      this == SubjectUserRole.admin || this == SubjectUserRole.wakaKurikulum;

  /// PRD Epic 3 Bagian 2.A: Admin, Waka Kurikulum (CRUD), dan Guru (Lihat mapel diampu).
  /// Role lain (Waka Kesiswaan, Wali Kelas, Siswa Inti, Siswa) ditolak 403.
  bool get canViewSubject =>
      canManageSubject || this == SubjectUserRole.guruMapel;

  String get badgeLabel {
    switch (this) {
      case SubjectUserRole.admin:
        return 'Admin';
      case SubjectUserRole.wakaKurikulum:
        return 'Waka Kurikulum';
      case SubjectUserRole.guruMapel:
        return 'Guru Mapel';
      case SubjectUserRole.wakaKesiswaan:
        return 'Waka Kesiswaan';
      case SubjectUserRole.waliKelas:
        return 'Wali Kelas';
      case SubjectUserRole.siswaInti:
        return 'Siswa Inti';
      case SubjectUserRole.siswa:
        return 'Siswa';
    }
  }

  String get displaySubtitle {
    switch (this) {
      case SubjectUserRole.admin:
        return 'Administrator Sistem';
      case SubjectUserRole.wakaKurikulum:
        return 'Wakil Kepala Kurikulum';
      case SubjectUserRole.guruMapel:
        return 'Guru Mata Pelajaran';
      case SubjectUserRole.wakaKesiswaan:
        return 'Wakil Kepala Kesiswaan';
      case SubjectUserRole.waliKelas:
        return 'Wali Kelas';
      case SubjectUserRole.siswaInti:
        return 'Siswa Inti';
      case SubjectUserRole.siswa:
        return 'Siswa';
    }
  }
}

class SubjectItem {
  final int id;
  final String code;
  final String name;
  final bool isActive;

  /// True jika mata pelajaran sudah dirujuk Data Guru (F3.2), Jadwal (Epic 4),
  /// atau Jurnal (Epic 7) sehingga tidak dapat dihapus permanen.
  final bool isReferenced;
  final String updatedAt;

  const SubjectItem({
    required this.id,
    required this.code,
    required this.name,
    required this.isActive,
    this.isReferenced = false,
    required this.updatedAt,
  });

  bool get canBeDeletedPermanently => !isReferenced;

  factory SubjectItem.fromJson(Map<String, dynamic> json) {
    return SubjectItem(
      id: json['id'] as int,
      code: (json['code'] as String?) ?? '',
      name: (json['name'] as String?) ?? '',
      isActive: (json['is_active'] as bool?) ?? true,
      isReferenced: (json['is_referenced'] as bool?) ?? false,
      updatedAt: (json['updated_at'] as String?) ?? '',
    );
  }

  SubjectItem copyWith({
    int? id,
    String? code,
    String? name,
    bool? isActive,
    bool? isReferenced,
    String? updatedAt,
  }) {
    return SubjectItem(
      id: id ?? this.id,
      code: code ?? this.code,
      name: name ?? this.name,
      isActive: isActive ?? this.isActive,
      isReferenced: isReferenced ?? this.isReferenced,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}

class SubjectActivityLog {
  final String eventCode; // SUBJECT_CREATED, SUBJECT_UPDATED, SUBJECT_DELETED
  final String actorName;
  final int subjectId;
  final Map<String, dynamic> details;
  final DateTime timestamp;

  const SubjectActivityLog({
    required this.eventCode,
    required this.actorName,
    required this.subjectId,
    required this.details,
    required this.timestamp,
  });
}

class SubjectApiException implements Exception {
  final int? statusCode;
  final String? code;
  final String? field;
  final String message;

  const SubjectApiException({
    required this.message,
    this.statusCode,
    this.code,
    this.field,
  });

  bool get isStaleData => code == 'STALE_DATA';
  bool get isForbidden => code == 'FORBIDDEN' || statusCode == 403;
  bool get isSubjectInUse => code == 'SUBJECT_IN_USE';

  @override
  String toString() => message;
}

/// Kontrak service modul Data Master Mata Pelajaran (F3.4).
abstract class SubjectApiService {
  /// `GET /subjects`
  Future<({List<SubjectItem> items, int total, int totalPages})> getSubjects({
    int page = 1,
    int limit = 4,
    String search = '',
    bool? isActive,
    SubjectUserRole actorRole = SubjectUserRole.admin,
    List<int>? assignedSubjectIdsForTeacher,
  });

  Future<SubjectItem> getSubjectById(
    int id, {
    SubjectUserRole actorRole = SubjectUserRole.admin,
  });

  /// Validasi realtime kode unik (Technical Recommendation PRD F3.4).
  Future<bool> isCodeAvailable(String code, {int? excludeId});

  /// `POST /subjects`
  Future<SubjectItem> createSubject({
    required String code,
    required String name,
    bool isActive = true,
    SubjectUserRole actorRole = SubjectUserRole.admin,
  });

  /// `PATCH /subjects/{id}`
  Future<SubjectItem> updateSubject({
    required int id,
    required String code,
    required String name,
    required bool isActive,
    required String updatedAt,
    SubjectUserRole actorRole = SubjectUserRole.admin,
  });

  Future<SubjectItem> setSubjectActive({
    required int id,
    required bool isActive,
    required String updatedAt,
    SubjectUserRole actorRole = SubjectUserRole.admin,
  });

  /// `DELETE /subjects/{id}` — hanya jika belum dirujuk Guru/Jadwal/Jurnal.
  Future<void> deleteSubject({
    required int id,
    String? updatedAt,
    SubjectUserRole actorRole = SubjectUserRole.admin,
  });
}

/// Implementasi dummy backend-ready untuk Mata Pelajaran (Epic 3 - F3.4).
class DummySubjectApiService implements SubjectApiService {
  DummySubjectApiService({
    this.simulatedDelay = const Duration(milliseconds: 200),
  }) : _subjects = List<SubjectItem>.from(_buildInitialSubjects());

  static final DummySubjectApiService shared = DummySubjectApiService();

  final Duration simulatedDelay;
  final List<SubjectItem> _subjects;
  final List<SubjectActivityLog> _activityLogs = [];

  int _nextId = 100;
  bool simulateNextFetchError = false;

  List<SubjectItem> get allSubjectsSnapshot => List.unmodifiable(_subjects);
  List<SubjectActivityLog> get activityLogs => List.unmodifiable(_activityLogs);

  static List<SubjectItem> _buildInitialSubjects() => const [
        // 3 mata pelajaran utama persis sesuai Figma Mata Pelajaran
        SubjectItem(
          id: 1,
          code: 'MTK-107',
          name: 'Matematika Peminatan',
          isActive: true,
          isReferenced: true,
          updatedAt: '2026-07-14T08:00:00Z',
        ),
        SubjectItem(
          id: 2,
          code: 'FIS-102',
          name: 'Fisika',
          isActive: true,
          isReferenced: true,
          updatedAt: '2026-07-15T08:30:00Z',
        ),
        SubjectItem(
          id: 3,
          code: 'TIK-099',
          name: 'Teknologi Informasi & Komunikasi (Kurikulum Lama)',
          isActive: false,
          isReferenced: true,
          updatedAt: '2026-06-30T10:00:00Z',
        ),
        // Mata pelajaran belum dirujuk di mana pun -> dapat dihapus permanen (PRD F3.4)
        SubjectItem(
          id: 4,
          code: 'SEN-109',
          name: 'Seni Budaya',
          isActive: true,
          isReferenced: false,
          updatedAt: '2026-07-16T09:00:00Z',
        ),

        // Halaman 2 (id 5..8)
        SubjectItem(
          id: 5,
          code: 'MTK-101',
          name: 'Matematika Wajib',
          isActive: true,
          isReferenced: true,
          updatedAt: '2026-07-17T09:30:00Z',
        ),
        SubjectItem(
          id: 6,
          code: 'ING-103',
          name: 'Bahasa Inggris',
          isActive: true,
          isReferenced: true,
          updatedAt: '2026-07-18T10:00:00Z',
        ),
        SubjectItem(
          id: 7,
          code: 'KIM-105',
          name: 'Kimia',
          isActive: true,
          isReferenced: true,
          updatedAt: '2026-07-19T11:00:00Z',
        ),
        SubjectItem(
          id: 8,
          code: 'PKN-110',
          name: 'Pendidikan Pancasila',
          isActive: true,
          isReferenced: false,
          updatedAt: '2026-07-20T11:30:00Z',
        ),
      ];

  void _ensureCanView(SubjectUserRole role) {
    if (!role.canViewSubject) {
      throw SubjectApiException(
        statusCode: 403,
        code: 'FORBIDDEN',
        message:
            'Role "${role.badgeLabel}" tidak memiliki izin untuk mengakses Data Master Mata Pelajaran (403 Forbidden).',
      );
    }
  }

  void _ensureCanManage(SubjectUserRole role) {
    if (!role.canManageSubject) {
      throw SubjectApiException(
        statusCode: 403,
        code: 'FORBIDDEN',
        message:
            'Role "${role.badgeLabel}" tidak memiliki izin untuk mengubah Data Master Mata Pelajaran (403 Forbidden).',
      );
    }
  }

  @override
  Future<({List<SubjectItem> items, int total, int totalPages})> getSubjects({
    int page = 1,
    int limit = 4,
    String search = '',
    bool? isActive,
    SubjectUserRole actorRole = SubjectUserRole.admin,
    List<int>? assignedSubjectIdsForTeacher,
  }) async {
    if (simulatedDelay > Duration.zero) {
      await Future<void>.delayed(simulatedDelay);
    }

    _ensureCanView(actorRole);

    if (simulateNextFetchError) {
      simulateNextFetchError = false;
      throw const SubjectApiException(
        statusCode: 500,
        code: 'INTERNAL_ERROR',
        message: 'Gagal memuat data mata pelajaran. Silakan coba lagi.',
      );
    }

    final query = search.trim().toLowerCase();
    final filtered = _subjects.where((item) {
      // PRD F3.4 & KS-41: Guru hanya melihat mata pelajaran yang diampunya sendiri.
      if (actorRole == SubjectUserRole.guruMapel &&
          assignedSubjectIdsForTeacher != null) {
        if (!assignedSubjectIdsForTeacher.contains(item.id)) return false;
      }

      final matchesQuery = query.isEmpty ||
          item.code.toLowerCase().contains(query) ||
          item.name.toLowerCase().contains(query);
      final matchesStatus = isActive == null || item.isActive == isActive;
      return matchesQuery && matchesStatus;
    }).toList();

    final total = filtered.length;
    final safeLimit = limit <= 0 ? 4 : limit;
    final totalPages = total == 0 ? 1 : (total / safeLimit).ceil();
    final safePage = page.clamp(1, totalPages);
    final start = (safePage - 1) * safeLimit;
    final end = (start + safeLimit).clamp(0, total);
    final pageItems =
        start >= total ? <SubjectItem>[] : filtered.sublist(start, end);

    return (items: pageItems, total: total, totalPages: totalPages);
  }

  @override
  Future<SubjectItem> getSubjectById(
    int id, {
    SubjectUserRole actorRole = SubjectUserRole.admin,
  }) async {
    if (simulatedDelay > Duration.zero) {
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }

    _ensureCanView(actorRole);
    final idx = _subjects.indexWhere((s) => s.id == id);
    if (idx == -1) {
      throw const SubjectApiException(
        statusCode: 404,
        code: 'SUBJECT_NOT_FOUND',
        message: 'Mata pelajaran tidak ditemukan',
      );
    }
    return _subjects[idx];
  }

  @override
  Future<bool> isCodeAvailable(String code, {int? excludeId}) async {
    final trimmed = code.trim().toLowerCase();
    if (trimmed.isEmpty) return true;
    return !_subjects.any(
      (s) => s.id != excludeId && s.code.trim().toLowerCase() == trimmed,
    );
  }

  void _validateFields({
    required String code,
    required String name,
    int? excludeId,
  }) {
    final trimmedCode = code.trim();
    final trimmedName = name.trim();

    if (trimmedCode.isEmpty) {
      throw const SubjectApiException(
        statusCode: 422,
        code: 'VALIDATION_ERROR',
        field: 'code',
        message: 'Kode wajib diisi',
      );
    }

    final duplicate = _subjects.any(
      (s) =>
          s.id != excludeId &&
          s.code.trim().toLowerCase() == trimmedCode.toLowerCase(),
    );
    if (duplicate) {
      throw const SubjectApiException(
        statusCode: 409,
        code: 'SUBJECT_CODE_ALREADY_EXISTS',
        field: 'code',
        message: 'Kode sudah terdaftar',
      );
    }

    if (trimmedName.isEmpty) {
      throw const SubjectApiException(
        statusCode: 422,
        code: 'VALIDATION_ERROR',
        field: 'name',
        message: 'Nama wajib diisi',
      );
    }
  }

  @override
  Future<SubjectItem> createSubject({
    required String code,
    required String name,
    bool isActive = true,
    SubjectUserRole actorRole = SubjectUserRole.admin,
  }) async {
    if (simulatedDelay > Duration.zero) {
      await Future<void>.delayed(simulatedDelay);
    }

    _ensureCanManage(actorRole);
    _validateFields(code: code, name: name);

    final now = DateTime.now().toUtc();
    final created = SubjectItem(
      id: _nextId++,
      code: code.trim().toUpperCase(),
      name: name.trim(),
      isActive: isActive,
      isReferenced: false,
      updatedAt: now.toIso8601String(),
    );

    _subjects.insert(0, created);
    _activityLogs.insert(
      0,
      SubjectActivityLog(
        eventCode: 'SUBJECT_CREATED',
        actorName: actorRole == SubjectUserRole.wakaKurikulum
            ? 'Waka Kurikulum'
            : 'Budi Santoso, S.Kom',
        subjectId: created.id,
        details: {'code': created.code, 'name': created.name},
        timestamp: now,
      ),
    );
    return created;
  }

  @override
  Future<SubjectItem> updateSubject({
    required int id,
    required String code,
    required String name,
    required bool isActive,
    required String updatedAt,
    SubjectUserRole actorRole = SubjectUserRole.admin,
  }) async {
    if (simulatedDelay > Duration.zero) {
      await Future<void>.delayed(simulatedDelay);
    }

    _ensureCanManage(actorRole);

    final idx = _subjects.indexWhere((s) => s.id == id);
    if (idx == -1) {
      throw const SubjectApiException(
        statusCode: 404,
        code: 'SUBJECT_NOT_FOUND',
        message: 'Mata pelajaran tidak ditemukan',
      );
    }

    final existing = _subjects[idx];
    if (updatedAt.isNotEmpty && existing.updatedAt != updatedAt) {
      throw const SubjectApiException(
        statusCode: 409,
        code: 'STALE_DATA',
        message: 'Data telah diubah pihak lain, muat ulang halaman',
      );
    }

    _validateFields(code: code, name: name, excludeId: id);

    final now = DateTime.now().toUtc();
    final updated = existing.copyWith(
      code: code.trim().toUpperCase(),
      name: name.trim(),
      isActive: isActive,
      updatedAt: now.toIso8601String(),
    );

    _subjects[idx] = updated;
    _activityLogs.insert(
      0,
      SubjectActivityLog(
        eventCode: 'SUBJECT_UPDATED',
        actorName: actorRole == SubjectUserRole.wakaKurikulum
            ? 'Waka Kurikulum'
            : 'Budi Santoso, S.Kom',
        subjectId: updated.id,
        details: {
          'old': {
            'code': existing.code,
            'name': existing.name,
            'is_active': existing.isActive,
          },
          'new': {
            'code': updated.code,
            'name': updated.name,
            'is_active': updated.isActive,
          },
        },
        timestamp: now,
      ),
    );
    return updated;
  }

  @override
  Future<SubjectItem> setSubjectActive({
    required int id,
    required bool isActive,
    required String updatedAt,
    SubjectUserRole actorRole = SubjectUserRole.admin,
  }) async {
    final idx = _subjects.indexWhere((s) => s.id == id);
    if (idx == -1) {
      throw const SubjectApiException(
        statusCode: 404,
        code: 'SUBJECT_NOT_FOUND',
        message: 'Mata pelajaran tidak ditemukan',
      );
    }
    final existing = _subjects[idx];
    return updateSubject(
      id: id,
      code: existing.code,
      name: existing.name,
      isActive: isActive,
      updatedAt: updatedAt,
      actorRole: actorRole,
    );
  }

  @override
  Future<void> deleteSubject({
    required int id,
    String? updatedAt,
    SubjectUserRole actorRole = SubjectUserRole.admin,
  }) async {
    if (simulatedDelay > Duration.zero) {
      await Future<void>.delayed(simulatedDelay);
    }

    _ensureCanManage(actorRole);

    final idx = _subjects.indexWhere((s) => s.id == id);
    if (idx == -1) {
      throw const SubjectApiException(
        statusCode: 404,
        code: 'SUBJECT_NOT_FOUND',
        message: 'Mata pelajaran tidak ditemukan',
      );
    }

    final target = _subjects[idx];
    if (updatedAt != null && target.updatedAt != updatedAt) {
      throw const SubjectApiException(
        statusCode: 409,
        code: 'STALE_DATA',
        message: 'Data ini sudah berubah, muat ulang halaman',
      );
    }
    if (target.isReferenced) {
      throw const SubjectApiException(
        statusCode: 409,
        code: 'SUBJECT_IN_USE',
        message:
            'Mata pelajaran sedang dipakai dan tidak dapat dihapus. Nonaktifkan mata pelajaran ini.',
      );
    }

    _subjects.removeAt(idx);
    _activityLogs.insert(
      0,
      SubjectActivityLog(
        eventCode: 'SUBJECT_DELETED',
        actorName: actorRole == SubjectUserRole.wakaKurikulum
            ? 'Waka Kurikulum'
            : 'Budi Santoso, S.Kom',
        subjectId: target.id,
        details: {'code': target.code, 'name': target.name},
        timestamp: DateTime.now().toUtc(),
      ),
    );
  }

  void bumpUpdatedAtForTesting(int subjectId) {
    final idx = _subjects.indexWhere((s) => s.id == subjectId);
    if (idx == -1) return;
    _subjects[idx] = _subjects[idx].copyWith(
      updatedAt: DateTime.now().toUtc().toIso8601String(),
    );
  }

  void markReferencedForTesting(int subjectId) {
    final idx = _subjects.indexWhere((s) => s.id == subjectId);
    if (idx == -1) return;
    _subjects[idx] = _subjects[idx].copyWith(isReferenced: true);
  }

  /// Menandai mata pelajaran sebagai terpakai ketika dirujuk oleh Data Guru (F3.2) / Jadwal.
  void markReferencedByCode(String code) {
    final normalized = code.trim().toUpperCase();
    final idx = _subjects.indexWhere(
      (s) => s.code.trim().toUpperCase() == normalized,
    );
    if (idx == -1) return;
    _subjects[idx] = _subjects[idx].copyWith(isReferenced: true);
  }
}
