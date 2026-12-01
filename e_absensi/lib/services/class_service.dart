// Model, kontrak service, dan implementasi dummy backend-ready
// untuk modul Data Master Kelas (Epic 3 - F3.3).
//
// Disatukan dalam 1 file service agar ringkas, namun tetap memisahkan
// UI dari data & kontrak (ClassApiService) sehingga integrasi backend Go
// nantinya cukup menambahkan implementasi HTTP tanpa mengubah halaman UI.

import 'academic_year_service.dart';

enum ClassUserRole {
  admin,
  wakaKurikulum,
  wakaKesiswaan,
  guruMapel,
  waliKelas,
  siswaInti,
  siswa,
  unauthorized,
}

extension ClassUserRoleX on ClassUserRole {
  /// Hanya Admin & Waka Kurikulum yang memiliki hak kelola (CRUD) di web/desktop.
  bool get canManageClass =>
      this == ClassUserRole.admin || this == ClassUserRole.wakaKurikulum;

  /// Seluruh role resmi sekolah pada Bagian 2.A PRD dapat melihat Kelas.
  bool get canViewClass => this != ClassUserRole.unauthorized;

  /// Siswa & Siswa Inti hanya boleh melihat daftar anggota kelasnya sendiri (Security S2).
  bool get isStudentRole =>
      this == ClassUserRole.siswa || this == ClassUserRole.siswaInti;

  String get badgeLabel {
    switch (this) {
      case ClassUserRole.admin:
        return 'Admin';
      case ClassUserRole.wakaKurikulum:
        return 'Waka Kurikulum';
      case ClassUserRole.wakaKesiswaan:
        return 'Waka Kesiswaan';
      case ClassUserRole.guruMapel:
        return 'Guru Mapel';
      case ClassUserRole.waliKelas:
        return 'Wali Kelas';
      case ClassUserRole.siswaInti:
        return 'Siswa Inti';
      case ClassUserRole.siswa:
        return 'Siswa';
      case ClassUserRole.unauthorized:
        return 'Tanpa Akses';
    }
  }

  String get displaySubtitle {
    switch (this) {
      case ClassUserRole.admin:
        return 'Administrator Sistem';
      case ClassUserRole.wakaKurikulum:
        return 'Wakil Kepala Kurikulum';
      case ClassUserRole.wakaKesiswaan:
        return 'Wakil Kepala Kesiswaan';
      case ClassUserRole.guruMapel:
        return 'Guru Mata Pelajaran';
      case ClassUserRole.waliKelas:
        return 'Wali Kelas';
      case ClassUserRole.siswaInti:
        return 'Siswa Inti';
      case ClassUserRole.siswa:
        return 'Siswa (X IPA 1)';
      case ClassUserRole.unauthorized:
        return 'Tidak Berwenang';
    }
  }
}

class AcademicYearOption {
  final int id;
  final String name;
  final String activeSemester;
  final bool isActive;

  const AcademicYearOption({
    required this.id,
    required this.name,
    this.activeSemester = 'Semester 1',
    this.isActive = false,
  });

  String get dropdownLabel => isActive ? '$name (Aktif)' : name;
}

class ClassStudentMember {
  final int id;
  final String nisn;
  final String name;
  final bool isActive;

  const ClassStudentMember({
    required this.id,
    required this.nisn,
    required this.name,
    this.isActive = true,
  });
}

class ClassItem {
  final int id;
  final String name;
  final int gradeLevel; // 10, 11, atau 12
  final int academicYearId;
  final String academicYearName;
  final String? waliKelasName; // Read-only (dikelola Epic 9)
  final int studentCount;
  final bool hasHistory; // true jika punya siswa/jadwal/riwayat lain
  final bool isActive;
  final String updatedAt;
  final List<ClassStudentMember> members;

  /// Penanda khusus Security S2: true saat Siswa mengakses Detail kelas lain
  /// sehingga daftar anggota disembunyikan.
  final bool isMembersRestricted;

  const ClassItem({
    required this.id,
    required this.name,
    required this.gradeLevel,
    required this.academicYearId,
    required this.academicYearName,
    this.waliKelasName,
    required this.studentCount,
    required this.hasHistory,
    required this.isActive,
    required this.updatedAt,
    this.members = const [],
    this.isMembersRestricted = false,
  });

  String get gradeLabel {
    switch (gradeLevel) {
      case 10:
        return '10';
      case 11:
        return '11';
      case 12:
        return '12';
      default:
        return '$gradeLevel';
    }
  }

  /// PRD F3.3: Kelas hanya dapat dihapus permanen jika belum punya siswa & belum ada riwayat.
  bool get canBeDeletedPermanently => studentCount == 0 && !hasHistory;

  ClassItem copyWith({
    int? id,
    String? name,
    int? gradeLevel,
    int? academicYearId,
    String? academicYearName,
    String? waliKelasName,
    int? studentCount,
    bool? hasHistory,
    bool? isActive,
    String? updatedAt,
    List<ClassStudentMember>? members,
    bool? isMembersRestricted,
  }) {
    return ClassItem(
      id: id ?? this.id,
      name: name ?? this.name,
      gradeLevel: gradeLevel ?? this.gradeLevel,
      academicYearId: academicYearId ?? this.academicYearId,
      academicYearName: academicYearName ?? this.academicYearName,
      waliKelasName: waliKelasName ?? this.waliKelasName,
      studentCount: studentCount ?? this.studentCount,
      hasHistory: hasHistory ?? this.hasHistory,
      isActive: isActive ?? this.isActive,
      updatedAt: updatedAt ?? this.updatedAt,
      members: members ?? this.members,
      isMembersRestricted: isMembersRestricted ?? this.isMembersRestricted,
    );
  }
}

class ClassActivityLog {
  final String eventCode; // CLASS_CREATED, CLASS_UPDATED, CLASS_DELETED
  final String actorName;
  final int classId;
  final Map<String, dynamic> details;
  final DateTime timestamp;

  const ClassActivityLog({
    required this.eventCode,
    required this.actorName,
    required this.classId,
    required this.details,
    required this.timestamp,
  });
}

class ClassApiException implements Exception {
  final int? statusCode;
  final String? code;
  final String? field;
  final String message;

  const ClassApiException({
    required this.message,
    this.statusCode,
    this.code,
    this.field,
  });

  bool get isStaleData => code == 'STALE_DATA';
  bool get isForbidden => code == 'FORBIDDEN' || statusCode == 403;
  bool get isClassInUse => code == 'CLASS_IN_USE';

  @override
  String toString() => message;
}

/// Kontrak service modul Data Master Kelas (F3.3).
abstract class ClassApiService {
  /// `GET /classes`
  Future<({List<ClassItem> items, int total, int totalPages})> getClasses({
    int page = 1,
    int limit = 4,
    String search = '',
    int? gradeLevel,
    int? academicYearId,
    bool? isActive,
    ClassUserRole actorRole = ClassUserRole.admin,
  });

  /// `GET /classes/{id}`
  Future<ClassItem> getClassById(
    int id, {
    ClassUserRole actorRole = ClassUserRole.admin,
    int? assignedClassIdForStudent,
  });

  Future<List<AcademicYearOption>> getAcademicYearOptions();

  /// `POST /classes`
  Future<ClassItem> createClass({
    required String name,
    required int? gradeLevel,
    required int? academicYearId,
    bool isActive = true,
    ClassUserRole actorRole = ClassUserRole.admin,
  });

  /// `PATCH /classes/{id}`
  Future<ClassItem> updateClass({
    required int id,
    required String name,
    required int? gradeLevel,
    required int? academicYearId,
    required bool isActive,
    required String updatedAt,
    ClassUserRole actorRole = ClassUserRole.admin,
  });

  /// `PATCH /classes/{id}` (khusus ubah status aktif/nonaktif)
  Future<ClassItem> setClassActive({
    required int id,
    required bool isActive,
    required String updatedAt,
    ClassUserRole actorRole = ClassUserRole.admin,
  });

  /// `DELETE /classes/{id}` — hanya untuk kelas tanpa siswa/riwayat.
  Future<void> deleteClass({
    required int id,
    String? updatedAt,
    ClassUserRole actorRole = ClassUserRole.admin,
  });
}

/// Implementasi dummy backend-ready untuk Data Master Kelas (Epic 3 - F3.3).
class DummyClassApiService implements ClassApiService {
  DummyClassApiService({
    this.simulatedDelay = const Duration(milliseconds: 200),
    this.academicYearService,
  })  : _academicYears = _buildAcademicYears(),
        _classes = List<ClassItem>.from(_buildInitialClasses());

  static final DummyClassApiService shared = DummyClassApiService(
    academicYearService: DummyAcademicYearApiService.shared,
  );

  final Duration simulatedDelay;
  final AcademicYearApiService? academicYearService;
  final List<AcademicYearOption> _academicYears;
  final List<ClassItem> _classes;
  final List<ClassActivityLog> _activityLogs = [];

  int _nextId = 100;
  bool simulateNextFetchError = false;

  List<AcademicYearOption> _currentAcademicYears() {
    if (academicYearService is! DummyAcademicYearApiService) {
      return _academicYears;
    }
    final live =
        (academicYearService as DummyAcademicYearApiService).allAcademicYearsSnapshot;
    return live
        .map(
          (y) => AcademicYearOption(
            id: y.id,
            name: y.name,
            activeSemester: y.activeSemester.displayLabel,
            isActive: y.isActive,
          ),
        )
        .toList();
  }

  List<ClassItem> get allClassesSnapshot => List.unmodifiable(_classes);
  List<AcademicYearOption> get allAcademicYears =>
      List.unmodifiable(_currentAcademicYears());
  List<AcademicYearOption> get activeAcademicYears =>
      List.unmodifiable(_currentAcademicYears().where((y) => y.isActive));
  List<ClassActivityLog> get activityLogs => List.unmodifiable(_activityLogs);

  static List<AcademicYearOption> _buildAcademicYears() => const [
        AcademicYearOption(
          id: 1,
          name: '2026/2027',
          activeSemester: 'Semester 1',
          isActive: true,
        ),
        AcademicYearOption(
          id: 2,
          name: '2025/2026',
          activeSemester: 'Semester 2',
          isActive: false,
        ),
      ];

  static List<ClassItem> _buildInitialClasses() => const [
        // 3 kelas utama persis sesuai desain Figma Data Master Kelas
        ClassItem(
          id: 1,
          name: 'X IPA 1',
          gradeLevel: 10,
          academicYearId: 1,
          academicYearName: '2026/2027',
          waliKelasName: 'Dra. Ratna Dewi, M.Pd',
          studentCount: 32,
          hasHistory: true,
          isActive: true,
          updatedAt: '2026-07-14T08:00:00Z',
          members: [
            ClassStudentMember(
              id: 1,
              nisn: '0084519201',
              name: 'Ahmad Fauzan Ramadhan',
              isActive: true,
            ),
            ClassStudentMember(
              id: 2,
              nisn: '0084519202',
              name: 'Siti Nurhaliza Putri',
              isActive: true,
            ),
            ClassStudentMember(
              id: 3,
              nisn: '0084519209',
              name: 'Dimas Anggara Putra',
              isActive: true,
            ),
          ],
        ),
        ClassItem(
          id: 2,
          name: 'X IPA 2',
          gradeLevel: 10,
          academicYearId: 1,
          academicYearName: '2026/2027',
          waliKelasName: 'Hendra Wijaya, S.Pd',
          studentCount: 30,
          hasHistory: true,
          isActive: true,
          updatedAt: '2026-07-15T08:30:00Z',
          members: [
            ClassStudentMember(
              id: 4,
              nisn: '0083910445',
              name: 'Bagas Pratama Wijaya',
              isActive: true,
            ),
            ClassStudentMember(
              id: 5,
              nisn: '0083910499',
              name: 'Dimas Aditya Saputra',
              isActive: true,
            ),
          ],
        ),
        ClassItem(
          id: 3,
          name: 'XII IPS 3 (Arsip)',
          gradeLevel: 12,
          academicYearId: 2,
          academicYearName: '2025/2026',
          waliKelasName: 'Drs. Bambang Suryono',
          studentCount: 28,
          hasHistory: true,
          isActive: false,
          updatedAt: '2026-06-30T10:00:00Z',
          members: [
            ClassStudentMember(
              id: 6,
              nisn: '0069041188',
              name: 'Rizky Maulana Hidayat',
              isActive: false,
            ),
          ],
        ),
        // Kelas kosong tanpa riwayat (0 siswa) agar fitur Hapus Permanen PRD F3.3 dapat diuji!
        ClassItem(
          id: 4,
          name: 'X RPL 2',
          gradeLevel: 10,
          academicYearId: 1,
          academicYearName: '2026/2027',
          waliKelasName: null,
          studentCount: 0,
          hasHistory: false,
          isActive: true,
          updatedAt: '2026-07-16T09:00:00Z',
          members: [],
        ),

        // Halaman 2 (id 5..8)
        ClassItem(
          id: 5,
          name: 'XI IPA 1',
          gradeLevel: 11,
          academicYearId: 1,
          academicYearName: '2026/2027',
          waliKelasName: 'Dedi Setiawan, M.Pd',
          studentCount: 31,
          hasHistory: true,
          isActive: true,
          updatedAt: '2026-07-17T09:30:00Z',
          members: [
            ClassStudentMember(
              id: 7,
              nisn: '0077201166',
              name: 'Lestari Wulandari',
              isActive: true,
            ),
          ],
        ),
        ClassItem(
          id: 6,
          name: 'XI IPS 1',
          gradeLevel: 11,
          academicYearId: 1,
          academicYearName: '2026/2027',
          waliKelasName: 'Rina Kartika, S.Pd',
          studentCount: 29,
          hasHistory: true,
          isActive: true,
          updatedAt: '2026-07-18T10:00:00Z',
          members: [
            ClassStudentMember(
              id: 8,
              nisn: '0078123904',
              name: 'Dewi Lestari Kusuma',
              isActive: true,
            ),
          ],
        ),
        ClassItem(
          id: 7,
          name: 'XII IPA 1',
          gradeLevel: 12,
          academicYearId: 1,
          academicYearName: '2026/2027',
          waliKelasName: 'H. Agus Salim, M.Si',
          studentCount: 27,
          hasHistory: true,
          isActive: true,
          updatedAt: '2026-07-19T11:00:00Z',
          members: [
            ClassStudentMember(
              id: 9,
              nisn: '0069041212',
              name: 'Intan Permatasari',
              isActive: true,
            ),
          ],
        ),
        // Edge Case E1: Nama "X IPA 1" sah ada di tahun ajaran 2025/2026 yang berbeda
        ClassItem(
          id: 8,
          name: 'X IPA 1',
          gradeLevel: 10,
          academicYearId: 2,
          academicYearName: '2025/2026',
          waliKelasName: 'Dra. Ratna Dewi, M.Pd',
          studentCount: 30,
          hasHistory: true,
          isActive: false,
          updatedAt: '2026-06-25T08:00:00Z',
          members: [],
        ),
      ];

  void _ensureCanView(ClassUserRole role) {
    if (!role.canViewClass) {
      throw const ClassApiException(
        statusCode: 403,
        code: 'FORBIDDEN',
        message: 'Anda tidak memiliki izin untuk mengakses Data Master Kelas.',
      );
    }
  }

  void _ensureCanManage(ClassUserRole role) {
    if (!role.canManageClass) {
      throw ClassApiException(
        statusCode: 403,
        code: 'FORBIDDEN',
        message:
            'Role "${role.badgeLabel}" hanya memiliki akses lihat-saja pada modul Data Master Kelas (403 Forbidden).',
      );
    }
  }

  @override
  Future<({List<ClassItem> items, int total, int totalPages})> getClasses({
    int page = 1,
    int limit = 4,
    String search = '',
    int? gradeLevel,
    int? academicYearId,
    bool? isActive,
    ClassUserRole actorRole = ClassUserRole.admin,
  }) async {
    if (simulatedDelay > Duration.zero) {
      await Future<void>.delayed(simulatedDelay);
    }

    _ensureCanView(actorRole);

    if (simulateNextFetchError) {
      simulateNextFetchError = false;
      throw const ClassApiException(
        statusCode: 500,
        code: 'INTERNAL_ERROR',
        message: 'Gagal memuat data kelas. Coba lagi.',
      );
    }

    final query = search.trim().toLowerCase();
    final filtered = _classes.where((item) {
      final matchesQuery = query.isEmpty ||
          item.name.toLowerCase().contains(query) ||
          (item.waliKelasName?.toLowerCase().contains(query) ?? false);
      final matchesGrade =
          gradeLevel == null || item.gradeLevel == gradeLevel;
      final matchesYear =
          academicYearId == null || item.academicYearId == academicYearId;
      final matchesStatus = isActive == null || item.isActive == isActive;
      return matchesQuery && matchesGrade && matchesYear && matchesStatus;
    }).toList();

    final total = filtered.length;
    final safeLimit = limit <= 0 ? 4 : limit;
    final totalPages = total == 0 ? 1 : (total / safeLimit).ceil();
    final safePage = page.clamp(1, totalPages);
    final start = (safePage - 1) * safeLimit;
    final end = (start + safeLimit).clamp(0, total);
    final pageItems =
        start >= total ? <ClassItem>[] : filtered.sublist(start, end);

    return (items: pageItems, total: total, totalPages: totalPages);
  }

  @override
  Future<ClassItem> getClassById(
    int id, {
    ClassUserRole actorRole = ClassUserRole.admin,
    int? assignedClassIdForStudent,
  }) async {
    if (simulatedDelay > Duration.zero) {
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }

    _ensureCanView(actorRole);

    final idx = _classes.indexWhere((c) => c.id == id);
    if (idx == -1) {
      throw const ClassApiException(
        statusCode: 404,
        code: 'CLASS_NOT_FOUND',
        message: 'Kelas tidak ditemukan',
      );
    }

    final item = _classes[idx];
    // PRD F3.3 Security S2: Siswa hanya boleh melihat daftar anggota kelasnya sendiri.
    if (actorRole.isStudentRole &&
        assignedClassIdForStudent != null &&
        item.id != assignedClassIdForStudent) {
      return item.copyWith(
        members: const [],
        isMembersRestricted: true,
      );
    }
    return item;
  }

  @override
  Future<List<AcademicYearOption>> getAcademicYearOptions() async {
    return List<AcademicYearOption>.unmodifiable(_currentAcademicYears());
  }

  void _validateFields({
    required String name,
    required int? gradeLevel,
    required int? academicYearId,
    int? excludeId,
  }) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) {
      throw const ClassApiException(
        statusCode: 422,
        code: 'VALIDATION_ERROR',
        field: 'name',
        message: 'Nama kelas wajib diisi',
      );
    }

    if (gradeLevel == null || ![10, 11, 12].contains(gradeLevel)) {
      throw const ClassApiException(
        statusCode: 422,
        code: 'VALIDATION_ERROR',
        field: 'grade_level',
        message: 'Tingkat wajib dipilih',
      );
    }

    final years = _currentAcademicYears();
    if (academicYearId == null || !years.any((y) => y.id == academicYearId)) {
      throw const ClassApiException(
        statusCode: 422,
        code: 'VALIDATION_ERROR',
        field: 'academic_year_id',
        message: 'Tahun ajaran wajib dipilih',
      );
    }

    // PRD F3.3: Nama kelas unik per tahun ajaran (bukan unik global).
    final duplicate = _classes.any(
      (c) =>
          c.id != excludeId &&
          c.academicYearId == academicYearId &&
          c.name.trim().toLowerCase() == trimmed.toLowerCase(),
    );
    if (duplicate) {
      throw const ClassApiException(
        statusCode: 409,
        code: 'CLASS_NAME_ALREADY_EXISTS',
        field: 'name',
        message: 'Nama kelas sudah dipakai pada tahun ajaran ini',
      );
    }
  }

  @override
  Future<ClassItem> createClass({
    required String name,
    required int? gradeLevel,
    required int? academicYearId,
    bool isActive = true,
    ClassUserRole actorRole = ClassUserRole.admin,
  }) async {
    if (simulatedDelay > Duration.zero) {
      await Future<void>.delayed(simulatedDelay);
    }

    _ensureCanManage(actorRole);
    _validateFields(
      name: name,
      gradeLevel: gradeLevel,
      academicYearId: academicYearId,
    );

    final year = _currentAcademicYears().firstWhere(
      (y) => y.id == academicYearId,
    );
    final now = DateTime.now().toUtc();
    final created = ClassItem(
      id: _nextId++,
      name: name.trim(),
      gradeLevel: gradeLevel!,
      academicYearId: year.id,
      academicYearName: year.name,
      waliKelasName: null,
      studentCount: 0,
      hasHistory: false,
      isActive: isActive,
      updatedAt: now.toIso8601String(),
      members: const [],
    );

    _classes.insert(0, created);
    if (academicYearService is DummyAcademicYearApiService) {
      (academicYearService as DummyAcademicYearApiService).markInUseForTesting(
        year.id,
      );
    }
    _activityLogs.insert(
      0,
      ClassActivityLog(
        eventCode: 'CLASS_CREATED',
        actorName: actorRole == ClassUserRole.wakaKurikulum
            ? 'Waka Kurikulum'
            : 'Budi Santoso, S.Kom',
        classId: created.id,
        details: {'name': created.name, 'academic_year': created.academicYearName},
        timestamp: now,
      ),
    );
    return created;
  }

  @override
  Future<ClassItem> updateClass({
    required int id,
    required String name,
    required int? gradeLevel,
    required int? academicYearId,
    required bool isActive,
    required String updatedAt,
    ClassUserRole actorRole = ClassUserRole.admin,
  }) async {
    if (simulatedDelay > Duration.zero) {
      await Future<void>.delayed(simulatedDelay);
    }

    _ensureCanManage(actorRole);

    final idx = _classes.indexWhere((c) => c.id == id);
    if (idx == -1) {
      throw const ClassApiException(
        statusCode: 404,
        code: 'CLASS_NOT_FOUND',
        message: 'Kelas tidak ditemukan',
      );
    }

    final existing = _classes[idx];
    if (updatedAt.isNotEmpty && existing.updatedAt != updatedAt) {
      throw const ClassApiException(
        statusCode: 409,
        code: 'STALE_DATA',
        message: 'Data telah diubah pihak lain, muat ulang halaman',
      );
    }

    _validateFields(
      name: name,
      gradeLevel: gradeLevel,
      academicYearId: academicYearId,
      excludeId: id,
    );

    final year = _currentAcademicYears().firstWhere(
      (y) => y.id == academicYearId,
    );
    final now = DateTime.now().toUtc();
    final updated = existing.copyWith(
      name: name.trim(),
      gradeLevel: gradeLevel!,
      academicYearId: year.id,
      academicYearName: year.name,
      isActive: isActive,
      updatedAt: now.toIso8601String(),
    );

    _classes[idx] = updated;
    _activityLogs.insert(
      0,
      ClassActivityLog(
        eventCode: 'CLASS_UPDATED',
        actorName: actorRole == ClassUserRole.wakaKurikulum
            ? 'Waka Kurikulum'
            : 'Budi Santoso, S.Kom',
        classId: updated.id,
        details: {
          'old': {'name': existing.name, 'is_active': existing.isActive},
          'new': {'name': updated.name, 'is_active': updated.isActive},
        },
        timestamp: now,
      ),
    );
    return updated;
  }

  @override
  Future<ClassItem> setClassActive({
    required int id,
    required bool isActive,
    required String updatedAt,
    ClassUserRole actorRole = ClassUserRole.admin,
  }) async {
    final idx = _classes.indexWhere((c) => c.id == id);
    if (idx == -1) {
      throw const ClassApiException(
        statusCode: 404,
        code: 'CLASS_NOT_FOUND',
        message: 'Kelas tidak ditemukan',
      );
    }
    final existing = _classes[idx];
    return updateClass(
      id: id,
      name: existing.name,
      gradeLevel: existing.gradeLevel,
      academicYearId: existing.academicYearId,
      isActive: isActive,
      updatedAt: updatedAt,
      actorRole: actorRole,
    );
  }

  @override
  Future<void> deleteClass({
    required int id,
    String? updatedAt,
    ClassUserRole actorRole = ClassUserRole.admin,
  }) async {
    if (simulatedDelay > Duration.zero) {
      await Future<void>.delayed(simulatedDelay);
    }

    _ensureCanManage(actorRole);

    final idx = _classes.indexWhere((c) => c.id == id);
    if (idx == -1) {
      throw const ClassApiException(
        statusCode: 404,
        code: 'CLASS_NOT_FOUND',
        message: 'Kelas tidak ditemukan',
      );
    }

    final target = _classes[idx];
    if (updatedAt != null && target.updatedAt != updatedAt) {
      throw const ClassApiException(
        statusCode: 409,
        code: 'STALE_DATA',
        message: 'Data ini sudah berubah, muat ulang halaman',
      );
    }
    if (!target.canBeDeletedPermanently) {
      throw const ClassApiException(
        statusCode: 409,
        code: 'CLASS_IN_USE',
        message:
            'Kelas memiliki siswa dan tidak dapat dihapus. Nonaktifkan kelas ini.',
      );
    }

    _classes.removeAt(idx);
    _activityLogs.insert(
      0,
      ClassActivityLog(
        eventCode: 'CLASS_DELETED',
        actorName: actorRole == ClassUserRole.wakaKurikulum
            ? 'Waka Kurikulum'
            : 'Budi Santoso, S.Kom',
        classId: target.id,
        details: {
          'name': target.name,
          'academic_year': target.academicYearName,
        },
        timestamp: DateTime.now().toUtc(),
      ),
    );
  }

  /// Helper pengujian untuk menyimulasikan konflik data usang (409 STALE_DATA).
  void bumpUpdatedAtForTesting(int classId) {
    final idx = _classes.indexWhere((c) => c.id == classId);
    if (idx == -1) return;
    _classes[idx] = _classes[idx].copyWith(
      updatedAt: DateTime.now().toUtc().toIso8601String(),
    );
  }

  /// Helper pengujian untuk menyimulasikan race condition saat kelas mulai terisi siswa.
  void markInUseForTesting(int classId, {int studentCount = 1}) {
    final idx = _classes.indexWhere((c) => c.id == classId);
    if (idx == -1) return;
    _classes[idx] = _classes[idx].copyWith(
      studentCount: studentCount,
      hasHistory: true,
    );
  }
}
