// Model, kontrak service, dan implementasi dummy backend-ready
// untuk modul Data Master Tahun Ajaran (Epic 3 - F3.5).

enum AcademicYearUserRole {
  admin,
  wakaKurikulum,
  wakaKesiswaan,
  guruMapel,
  waliKelas,
  siswaInti,
  siswa,
}

extension AcademicYearUserRoleX on AcademicYearUserRole {
  /// PRD F3.5: hanya Admin & Waka Kurikulum yang dapat melihat & mengoreksi metadata.
  bool get canViewAcademicYear =>
      this == AcademicYearUserRole.admin ||
      this == AcademicYearUserRole.wakaKurikulum;

  bool get canEditAcademicYear => canViewAcademicYear;

  /// PRD F3.5 (S2): Membuat (setup awal/pemulihan) & menghapus Tahun Ajaran
  /// dibatasi khusus Admin. Waka Kurikulum ditolak 403 untuk POST/DELETE.
  bool get canCreateOrDeleteAcademicYear =>
      this == AcademicYearUserRole.admin;

  String get badgeLabel {
    switch (this) {
      case AcademicYearUserRole.admin:
        return 'Admin';
      case AcademicYearUserRole.wakaKurikulum:
        return 'Waka Kurikulum';
      case AcademicYearUserRole.wakaKesiswaan:
        return 'Waka Kesiswaan';
      case AcademicYearUserRole.guruMapel:
        return 'Guru Mapel';
      case AcademicYearUserRole.waliKelas:
        return 'Wali Kelas';
      case AcademicYearUserRole.siswaInti:
        return 'Siswa Inti';
      case AcademicYearUserRole.siswa:
        return 'Siswa';
    }
  }

  String get displaySubtitle {
    switch (this) {
      case AcademicYearUserRole.admin:
        return 'Administrator Sistem';
      case AcademicYearUserRole.wakaKurikulum:
        return 'Wakil Kepala Kurikulum';
      case AcademicYearUserRole.wakaKesiswaan:
        return 'Wakil Kepala Kesiswaan';
      case AcademicYearUserRole.guruMapel:
        return 'Guru Mata Pelajaran';
      case AcademicYearUserRole.waliKelas:
        return 'Wali Kelas';
      case AcademicYearUserRole.siswaInti:
        return 'Siswa Inti';
      case AcademicYearUserRole.siswa:
        return 'Siswa';
    }
  }
}

enum AcademicSemester {
  semester1,
  semester2,
}

extension AcademicSemesterX on AcademicSemester {
  String get apiValue =>
      this == AcademicSemester.semester1 ? 'semester_1' : 'semester_2';

  String get displayLabel =>
      this == AcademicSemester.semester1 ? 'Semester 1' : 'Semester 2';

  static AcademicSemester fromApi(String? value) {
    if (value == 'semester_2') return AcademicSemester.semester2;
    return AcademicSemester.semester1;
  }
}

class AcademicYearItem {
  final int id;
  final String name;
  final AcademicSemester activeSemester;
  final DateTime startDate;
  final DateTime? endDate;
  final bool isActive;

  /// True jika tahun ajaran sudah memiliki kelas, jadwal, atau riwayat lain
  /// sehingga tidak boleh dihapus (409 ACADEMIC_YEAR_IN_USE).
  final bool hasRelatedData;
  final String updatedAt;

  const AcademicYearItem({
    required this.id,
    required this.name,
    required this.activeSemester,
    required this.startDate,
    this.endDate,
    required this.isActive,
    this.hasRelatedData = false,
    required this.updatedAt,
  });

  bool get canBeDeletedPermanently => !hasRelatedData;

  factory AcademicYearItem.fromJson(Map<String, dynamic> json) {
    final startStr = (json['start_date'] as String?) ?? '';
    final endStr = json['end_date'] as String?;
    return AcademicYearItem(
      id: json['id'] as int,
      name: (json['name'] as String?) ?? '',
      activeSemester:
          AcademicSemesterX.fromApi(json['active_semester'] as String?),
      startDate: DateTime.tryParse(startStr) ?? DateTime(2026, 7, 13),
      endDate:
          endStr != null && endStr.isNotEmpty ? DateTime.tryParse(endStr) : null,
      isActive: (json['is_active'] as bool?) ?? false,
      hasRelatedData: (json['has_related_data'] as bool?) ?? false,
      updatedAt: (json['updated_at'] as String?) ?? '',
    );
  }

  AcademicYearItem copyWith({
    int? id,
    String? name,
    AcademicSemester? activeSemester,
    DateTime? startDate,
    DateTime? endDate,
    bool clearEndDate = false,
    bool? isActive,
    bool? hasRelatedData,
    String? updatedAt,
  }) {
    return AcademicYearItem(
      id: id ?? this.id,
      name: name ?? this.name,
      activeSemester: activeSemester ?? this.activeSemester,
      startDate: startDate ?? this.startDate,
      endDate: clearEndDate ? null : (endDate ?? this.endDate),
      isActive: isActive ?? this.isActive,
      hasRelatedData: hasRelatedData ?? this.hasRelatedData,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}

class AcademicYearActivityLog {
  final String eventCode; // ACADEMIC_YEAR_CREATED, ACADEMIC_YEAR_UPDATED, ACADEMIC_YEAR_DELETED
  final String actorName;
  final int academicYearId;
  final Map<String, dynamic> details;
  final DateTime timestamp;

  const AcademicYearActivityLog({
    required this.eventCode,
    required this.actorName,
    required this.academicYearId,
    required this.details,
    required this.timestamp,
  });
}

class AcademicYearApiException implements Exception {
  final int? statusCode;
  final String? code;
  final String? field;
  final String message;

  const AcademicYearApiException({
    required this.message,
    this.statusCode,
    this.code,
    this.field,
  });

  bool get isStaleData => code == 'STALE_DATA';
  bool get isForbidden => code == 'FORBIDDEN' || statusCode == 403;
  bool get isInUse => code == 'ACADEMIC_YEAR_IN_USE';

  @override
  String toString() => message;
}

/// Format tanggal Indonesia ringkas untuk tabel Tahun Ajaran (mis. "13 Juli 2026").
String formatIndonesianDate(DateTime date) {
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
  return '${date.day} ${months[date.month - 1]} ${date.year}';
}

/// Format input tanggal `dd/MM/yyyy` (mis. "13/07/2026").
String formatDateSlash(DateTime date) {
  final d = date.day.toString().padLeft(2, '0');
  final m = date.month.toString().padLeft(2, '0');
  return '$d/$m/${date.year}';
}

/// Kontrak service modul Data Master Tahun Ajaran (F3.5).
abstract class AcademicYearApiService {
  /// `GET /academic-years`
  Future<({List<AcademicYearItem> items, int total, int totalPages})>
      getAcademicYears({
    int page = 1,
    int limit = 10,
    AcademicYearUserRole actorRole = AcademicYearUserRole.admin,
  });

  Future<AcademicYearItem> getAcademicYearById(
    int id, {
    AcademicYearUserRole actorRole = AcademicYearUserRole.admin,
  });

  /// `POST /academic-years` — khusus Admin (setup awal & pemulihan).
  Future<AcademicYearItem> createAcademicYear({
    required String name,
    required AcademicSemester activeSemester,
    required DateTime startDate,
    DateTime? endDate,
    bool isActive = true,
    AcademicYearUserRole actorRole = AcademicYearUserRole.admin,
  });

  /// `PATCH /academic-years/{id}` — Admin & Waka Kurikulum.
  Future<AcademicYearItem> updateAcademicYear({
    required int id,
    required String name,
    required AcademicSemester activeSemester,
    required DateTime startDate,
    DateTime? endDate,
    required bool isActive,
    required String updatedAt,
    AcademicYearUserRole actorRole = AcademicYearUserRole.admin,
  });

  /// `DELETE /academic-years/{id}` — khusus Admin dan hanya jika belum ada data terkait.
  Future<void> deleteAcademicYear({
    required int id,
    String? updatedAt,
    AcademicYearUserRole actorRole = AcademicYearUserRole.admin,
  });
}

/// Implementasi dummy backend-ready untuk Data Master Tahun Ajaran (Epic 3 - F3.5).
class DummyAcademicYearApiService implements AcademicYearApiService {
  DummyAcademicYearApiService({
    this.simulatedDelay = const Duration(milliseconds: 200),
    List<AcademicYearItem>? initialItems,
  }) : _items = List<AcademicYearItem>.from(
          initialItems ?? _buildInitialAcademicYears(),
        );

  static final DummyAcademicYearApiService shared =
      DummyAcademicYearApiService();

  final Duration simulatedDelay;
  final List<AcademicYearItem> _items;
  final List<AcademicYearActivityLog> _activityLogs = [];

  int _nextId = 100;
  bool simulateNextFetchError = false;

  List<AcademicYearItem> get allAcademicYearsSnapshot => List.unmodifiable(_items);
  List<AcademicYearActivityLog> get activityLogs =>
      List.unmodifiable(_activityLogs);

  static List<AcademicYearItem> _buildInitialAcademicYears() => [
        // 2 tahun ajaran persis sesuai desain Figma F3.5
        AcademicYearItem(
          id: 1,
          name: '2026/2027',
          activeSemester: AcademicSemester.semester1,
          startDate: DateTime(2026, 7, 13),
          endDate: DateTime(2026, 12, 18),
          isActive: true,
          hasRelatedData: true,
          updatedAt: '2026-07-13T07:00:00Z',
        ),
        AcademicYearItem(
          id: 2,
          name: '2025/2026',
          activeSemester: AcademicSemester.semester2,
          startDate: DateTime(2026, 1, 5),
          endDate: DateTime(2026, 6, 19),
          isActive: false,
          hasRelatedData: true,
          updatedAt: '2026-06-20T08:00:00Z',
        ),
        // Tahun ajaran rancangan tanpa data terkait -> dapat dihapus khusus Admin (PRD F3.5)
        AcademicYearItem(
          id: 3,
          name: '2027/2028',
          activeSemester: AcademicSemester.semester1,
          startDate: DateTime(2027, 7, 12),
          endDate: DateTime(2027, 12, 17),
          isActive: false,
          hasRelatedData: false,
          updatedAt: '2026-07-14T09:00:00Z',
        ),
      ];

  void _ensureCanView(AcademicYearUserRole role) {
    if (!role.canViewAcademicYear) {
      throw AcademicYearApiException(
        statusCode: 403,
        code: 'FORBIDDEN',
        message:
            'Role "${role.badgeLabel}" tidak memiliki izin untuk mengakses Data Master Tahun Ajaran (403 Forbidden).',
      );
    }
  }

  void _ensureAdminOnly(AcademicYearUserRole role, String actionLabel) {
    if (!role.canCreateOrDeleteAcademicYear) {
      throw AcademicYearApiException(
        statusCode: 403,
        code: 'FORBIDDEN',
        message:
            'Aksi $actionLabel Tahun Ajaran dibatasi khusus untuk role Admin (403 Forbidden).',
      );
    }
  }

  void _validateFields({
    required String name,
    required DateTime startDate,
    DateTime? endDate,
    int? excludeId,
  }) {
    final trimmedName = name.trim();
    if (trimmedName.isEmpty) {
      throw const AcademicYearApiException(
        statusCode: 422,
        code: 'VALIDATION_ERROR',
        field: 'name',
        message: 'Nama tahun ajaran wajib diisi',
      );
    }

    final duplicate = _items.any(
      (item) =>
          item.id != excludeId &&
          item.name.trim().toLowerCase() == trimmedName.toLowerCase(),
    );
    if (duplicate) {
      throw const AcademicYearApiException(
        statusCode: 409,
        code: 'ACADEMIC_YEAR_NAME_ALREADY_EXISTS',
        field: 'name',
        message: 'Nama tahun ajaran sudah terdaftar',
      );
    }

    if (endDate != null && endDate.isBefore(startDate)) {
      throw const AcademicYearApiException(
        statusCode: 422,
        code: 'VALIDATION_ERROR',
        field: 'end_date',
        message: 'Tanggal selesai tidak boleh sebelum tanggal mulai',
      );
    }
  }

  void _deactivateAllOthers({int? exceptId, required String timestampIso}) {
    for (int i = 0; i < _items.length; i++) {
      if (_items[i].id != exceptId && _items[i].isActive) {
        _items[i] = _items[i].copyWith(
          isActive: false,
          updatedAt: timestampIso,
        );
      }
    }
  }

  @override
  Future<({List<AcademicYearItem> items, int total, int totalPages})>
      getAcademicYears({
    int page = 1,
    int limit = 10,
    AcademicYearUserRole actorRole = AcademicYearUserRole.admin,
  }) async {
    if (simulatedDelay > Duration.zero) {
      await Future<void>.delayed(simulatedDelay);
    }

    _ensureCanView(actorRole);

    if (simulateNextFetchError) {
      simulateNextFetchError = false;
      throw const AcademicYearApiException(
        statusCode: 500,
        code: 'INTERNAL_ERROR',
        message: 'Gagal memuat data tahun ajaran. Silakan coba lagi.',
      );
    }

    final total = _items.length;
    final safeLimit = limit <= 0 ? 10 : limit;
    final totalPages = total == 0 ? 1 : (total / safeLimit).ceil();
    final safePage = page.clamp(1, totalPages);
    final start = (safePage - 1) * safeLimit;
    final end = (start + safeLimit).clamp(0, total);
    final pageItems =
        start >= total ? <AcademicYearItem>[] : _items.sublist(start, end);

    return (items: pageItems, total: total, totalPages: totalPages);
  }

  @override
  Future<AcademicYearItem> getAcademicYearById(
    int id, {
    AcademicYearUserRole actorRole = AcademicYearUserRole.admin,
  }) async {
    if (simulatedDelay > Duration.zero) {
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }

    _ensureCanView(actorRole);
    final idx = _items.indexWhere((e) => e.id == id);
    if (idx == -1) {
      throw const AcademicYearApiException(
        statusCode: 404,
        code: 'ACADEMIC_YEAR_NOT_FOUND',
        message: 'Tahun ajaran tidak ditemukan',
      );
    }
    return _items[idx];
  }

  @override
  Future<AcademicYearItem> createAcademicYear({
    required String name,
    required AcademicSemester activeSemester,
    required DateTime startDate,
    DateTime? endDate,
    bool isActive = true,
    AcademicYearUserRole actorRole = AcademicYearUserRole.admin,
  }) async {
    if (simulatedDelay > Duration.zero) {
      await Future<void>.delayed(simulatedDelay);
    }

    _ensureAdminOnly(actorRole, 'membuat');
    _validateFields(name: name, startDate: startDate, endDate: endDate);

    final now = DateTime.now().toUtc();
    final nowIso = now.toIso8601String();

    // PRD F3.5: hanya 1 tahun ajaran boleh aktif pada satu waktu.
    if (isActive) {
      _deactivateAllOthers(timestampIso: nowIso);
    }

    final created = AcademicYearItem(
      id: _nextId++,
      name: name.trim(),
      activeSemester: activeSemester,
      startDate: startDate,
      endDate: endDate,
      isActive: isActive,
      hasRelatedData: false,
      updatedAt: nowIso,
    );

    _items.insert(0, created);
    _activityLogs.insert(
      0,
      AcademicYearActivityLog(
        eventCode: 'ACADEMIC_YEAR_CREATED',
        actorName: 'Budi Santoso, S.Kom',
        academicYearId: created.id,
        details: {
          'name': created.name,
          'active_semester': created.activeSemester.apiValue,
          'is_active': created.isActive,
        },
        timestamp: now,
      ),
    );
    return created;
  }

  @override
  Future<AcademicYearItem> updateAcademicYear({
    required int id,
    required String name,
    required AcademicSemester activeSemester,
    required DateTime startDate,
    DateTime? endDate,
    required bool isActive,
    required String updatedAt,
    AcademicYearUserRole actorRole = AcademicYearUserRole.admin,
  }) async {
    if (simulatedDelay > Duration.zero) {
      await Future<void>.delayed(simulatedDelay);
    }

    _ensureCanView(actorRole);

    final idx = _items.indexWhere((e) => e.id == id);
    if (idx == -1) {
      throw const AcademicYearApiException(
        statusCode: 404,
        code: 'ACADEMIC_YEAR_NOT_FOUND',
        message: 'Tahun ajaran tidak ditemukan',
      );
    }

    final existing = _items[idx];
    if (updatedAt.isNotEmpty && existing.updatedAt != updatedAt) {
      throw const AcademicYearApiException(
        statusCode: 409,
        code: 'STALE_DATA',
        message: 'Data telah diubah pihak lain, muat ulang halaman',
      );
    }

    _validateFields(
      name: name,
      startDate: startDate,
      endDate: endDate,
      excludeId: id,
    );

    final now = DateTime.now().toUtc();
    final nowIso = now.toIso8601String();

    if (isActive) {
      _deactivateAllOthers(exceptId: id, timestampIso: nowIso);
    }

    final updated = existing.copyWith(
      name: name.trim(),
      activeSemester: activeSemester,
      startDate: startDate,
      endDate: endDate,
      clearEndDate: endDate == null,
      isActive: isActive,
      updatedAt: nowIso,
    );

    _items[idx] = updated;
    _activityLogs.insert(
      0,
      AcademicYearActivityLog(
        eventCode: 'ACADEMIC_YEAR_UPDATED',
        actorName: actorRole == AcademicYearUserRole.wakaKurikulum
            ? 'Waka Kurikulum'
            : 'Budi Santoso, S.Kom',
        academicYearId: updated.id,
        details: {
          'old': {
            'name': existing.name,
            'active_semester': existing.activeSemester.apiValue,
            'is_active': existing.isActive,
          },
          'new': {
            'name': updated.name,
            'active_semester': updated.activeSemester.apiValue,
            'is_active': updated.isActive,
          },
        },
        timestamp: now,
      ),
    );
    return updated;
  }

  @override
  Future<void> deleteAcademicYear({
    required int id,
    String? updatedAt,
    AcademicYearUserRole actorRole = AcademicYearUserRole.admin,
  }) async {
    if (simulatedDelay > Duration.zero) {
      await Future<void>.delayed(simulatedDelay);
    }

    _ensureAdminOnly(actorRole, 'menghapus');

    final idx = _items.indexWhere((e) => e.id == id);
    if (idx == -1) {
      throw const AcademicYearApiException(
        statusCode: 404,
        code: 'ACADEMIC_YEAR_NOT_FOUND',
        message: 'Tahun ajaran tidak ditemukan',
      );
    }

    final target = _items[idx];
    if (updatedAt != null && target.updatedAt != updatedAt) {
      throw const AcademicYearApiException(
        statusCode: 409,
        code: 'STALE_DATA',
        message: 'Data ini sudah berubah, muat ulang halaman',
      );
    }
    if (target.hasRelatedData) {
      throw const AcademicYearApiException(
        statusCode: 409,
        code: 'ACADEMIC_YEAR_IN_USE',
        message: 'Tahun ajaran memiliki data terkait dan tidak dapat dihapus',
      );
    }

    _items.removeAt(idx);
    _activityLogs.insert(
      0,
      AcademicYearActivityLog(
        eventCode: 'ACADEMIC_YEAR_DELETED',
        actorName: 'Budi Santoso, S.Kom',
        academicYearId: target.id,
        details: {'name': target.name},
        timestamp: DateTime.now().toUtc(),
      ),
    );
  }

  void bumpUpdatedAtForTesting(int academicYearId) {
    final idx = _items.indexWhere((e) => e.id == academicYearId);
    if (idx == -1) return;
    _items[idx] = _items[idx].copyWith(
      updatedAt: DateTime.now().toUtc().toIso8601String(),
    );
  }

  void markInUseForTesting(int academicYearId) {
    final idx = _items.indexWhere((e) => e.id == academicYearId);
    if (idx == -1) return;
    _items[idx] = _items[idx].copyWith(hasRelatedData: true);
  }
}
