import 'subject_service.dart';
import 'teacher_service.dart';

/// Implementasi dummy backend-ready untuk modul Data Master Guru (Epic 3 - F3.2).
///
/// Memenuhi seluruh aturan PRD Epic 3 v1.1:
/// - Hak akses ketat: hanya Admin & Waka Kurikulum (role lain termasuk Guru -> 403)
/// - Relasi 1:1 akun ber-role `guru_mapel` (tolak akun non-guru & akun yg sudah punya profil)
/// - NIP opsional dan tidak disyaratkan unik
/// - Multi-select mata pelajaran aktif minimal 1 (tolak mapel nonaktif -> 422), tersinkron ke Mata Pelajaran (F3.4)
/// - Tidak ada penghapusan profil guru terpisah; akun nonaktif tetap tampil di daftar
/// - Optimistic locking via `updatedAt` (409 STALE_DATA)
/// - Mencatat event `TEACHER_CREATED` dan `TEACHER_UPDATED`
class DummyTeacherApiService implements TeacherApiService {
  DummyTeacherApiService({
    this.simulatedDelay = const Duration(milliseconds: 200),
    this.subjectService,
  })  : _subjects = _buildInitialSubjects(),
        _allAccounts = _buildInitialAccounts(),
        _teachers = _buildInitialTeachers();

  static final DummyTeacherApiService shared = DummyTeacherApiService(
    subjectService: DummySubjectApiService.shared,
  );

  final Duration simulatedDelay;
  final SubjectApiService? subjectService;
  final List<SubjectOptionItem> _subjects;
  final List<TeacherAccountOption> _allAccounts;
  final List<TeacherItem> _teachers;
  final List<TeacherActivityLog> _activityLogs = [];

  int _nextTeacherId = 100;

  /// Dapat diaktifkan untuk menyimulasikan Error State pada tabel daftar guru.
  bool simulateNextFetchError = false;

  List<SubjectOptionItem> _currentSubjects() {
    if (subjectService is! DummySubjectApiService) {
      return _subjects;
    }
    final live = (subjectService as DummySubjectApiService).allSubjectsSnapshot;
    final merged = List<SubjectOptionItem>.from(_subjects);
    for (final s in live) {
      final codeNorm = s.code.trim().toUpperCase();
      final matchIdx = merged.indexWhere(
        (m) => m.code.trim().toUpperCase() == codeNorm,
      );
      if (matchIdx != -1) {
        merged[matchIdx] = SubjectOptionItem(
          id: merged[matchIdx].id,
          code: s.code,
          name: s.name,
          isActive: s.isActive,
        );
      } else {
        merged.add(
          SubjectOptionItem(
            id: s.id >= 100 ? s.id : 1000 + s.id,
            code: s.code,
            name: s.name,
            isActive: s.isActive,
          ),
        );
      }
    }
    return merged;
  }

  List<SubjectOptionItem> get allSubjects => List.unmodifiable(_currentSubjects());
  List<SubjectOptionItem> get activeSubjects =>
      List.unmodifiable(_currentSubjects().where((s) => s.isActive));
  List<TeacherActivityLog> get activityLogs => List.unmodifiable(_activityLogs);

  static List<SubjectOptionItem> _buildInitialSubjects() => const [
        SubjectOptionItem(
          id: 1,
          code: 'MTK-101',
          name: 'Matematika Wajib',
          isActive: true,
        ),
        SubjectOptionItem(
          id: 2,
          code: 'MTK-107',
          name: 'Matematika Peminatan',
          isActive: true,
        ),
        SubjectOptionItem(
          id: 3,
          code: 'FIS-102',
          name: 'Fisika',
          isActive: true,
        ),
        SubjectOptionItem(
          id: 4,
          code: 'ING-103',
          name: 'Bahasa Inggris',
          isActive: true,
        ),
        SubjectOptionItem(
          id: 5,
          code: 'SEJ-104',
          name: 'Sejarah Indonesia',
          isActive: true,
        ),
        SubjectOptionItem(
          id: 6,
          code: 'KIM-105',
          name: 'Kimia',
          isActive: true,
        ),
        SubjectOptionItem(
          id: 7,
          code: 'BIO-106',
          name: 'Biologi',
          isActive: true,
        ),
        SubjectOptionItem(
          id: 8,
          code: 'IND-108',
          name: 'Bahasa Indonesia',
          isActive: true,
        ),
        // Mata pelajaran nonaktif untuk menguji penolakan 422
        SubjectOptionItem(
          id: 99,
          code: 'KWR-099',
          name: 'Kewirausahaan (Nonaktif)',
          isActive: false,
        ),
      ];

  static List<TeacherAccountOption> _buildInitialAccounts() => const [
        // Akun guru_mapel yang SUDAH punya profil (id 201..208)
        TeacherAccountOption(
          userId: 201,
          name: 'Dra. Ratna Dewi, M.Pd',
          email: 'ratna.dewi@sman1nusantara.sch.id',
          roles: ['guru_mapel', 'wali_kelas'],
          roleDisplay: 'Guru (Wali Kelas X IPA 1)',
          isActive: true,
        ),
        TeacherAccountOption(
          userId: 202,
          name: 'Hendra Wijaya, S.Pd',
          email: 'hendra.wijaya@sman1nusantara.sch.id',
          roles: ['guru_mapel'],
          roleDisplay: 'Guru Mata Pelajaran',
          isActive: true,
        ),
        TeacherAccountOption(
          userId: 203,
          name: 'Nadia Kartika, S.S',
          email: 'nadia.kartika@sman1nusantara.sch.id',
          roles: ['guru_mapel'],
          roleDisplay: 'Guru Mata Pelajaran',
          isActive: true,
        ),
        TeacherAccountOption(
          userId: 204,
          name: 'Drs. Bambang Suryono',
          email: 'bambang.suryono@sman1nusantara.sch.id',
          roles: ['guru_mapel'],
          roleDisplay: 'Guru Mata Pelajaran',
          isActive: false,
        ),
        TeacherAccountOption(
          userId: 205,
          name: 'Drs. Hendra Kusuma',
          email: 'hendra.kusuma@sman1nusantara.sch.id',
          roles: ['guru_mapel', 'wali_kelas'],
          roleDisplay: 'Guru (Wali Kelas X IPA 2)',
          isActive: true,
        ),
        TeacherAccountOption(
          userId: 206,
          name: 'Rina Kartika, S.Pd',
          email: 'rina.kartika@sman1nusantara.sch.id',
          roles: ['guru_mapel', 'wali_kelas'],
          roleDisplay: 'Guru (Wali Kelas XI IPS 1)',
          isActive: true,
        ),
        TeacherAccountOption(
          userId: 207,
          name: 'H. Agus Salim, M.Si',
          email: 'agus.salim@sman1nusantara.sch.id',
          roles: ['guru_mapel', 'wali_kelas'],
          roleDisplay: 'Guru (Wali Kelas XII IPA 1)',
          isActive: true,
        ),
        TeacherAccountOption(
          userId: 208,
          name: 'Dedi Setiawan, M.Pd',
          email: 'dedi.setiawan@sman1nusantara.sch.id',
          roles: ['guru_mapel', 'waka_kurikulum'],
          roleDisplay: 'Guru · Waka Kurikulum',
          isActive: true,
        ),

        // Akun guru_mapel yang BELUM punya profil Data Guru (tersedia di dropdown Tambah)
        TeacherAccountOption(
          userId: 301,
          name: 'Rizki Pratama, S.Pd',
          email: 'rizki.pratama@sman1nusantara.sch.id',
          roles: ['guru_mapel'],
          roleDisplay: 'Guru Mata Pelajaran',
          isActive: true,
        ),
        TeacherAccountOption(
          userId: 302,
          name: 'Siti Rahmawati, M.Pd',
          email: 'siti.rahmawati@sman1nusantara.sch.id',
          roles: ['guru_mapel'],
          roleDisplay: 'Guru Mata Pelajaran',
          isActive: true,
        ),

        // Akun non-guru_mapel (mis. Staf TU) untuk menguji validasi 422 ACCOUNT_NOT_TEACHER_ROLE
        TeacherAccountOption(
          userId: 401,
          name: 'Budi Staf TU',
          email: 'budi.tu@sman1nusantara.sch.id',
          roles: ['staf'],
          roleDisplay: 'Staf Tata Usaha',
          isActive: true,
        ),
      ];

  static List<TeacherItem> _buildInitialTeachers() {
    final subjects = _buildInitialSubjects();
    SubjectOptionItem sub(int id) => subjects.firstWhere((s) => s.id == id);

    return [
      // 4 guru halaman pertama sesuai urutan desain Figma (dengan NIP terisi per PRD v1.1)
      TeacherItem(
        id: 1,
        userId: 201,
        name: 'Dra. Ratna Dewi, M.Pd',
        email: 'ratna.dewi@sman1nusantara.sch.id',
        roleDisplay: 'Guru (Wali Kelas X IPA 1)',
        nip: '197804122005012008',
        subjects: [sub(1), sub(2)],
        isActive: true,
        updatedAt: '2026-07-14T08:00:00Z',
      ),
      TeacherItem(
        id: 2,
        userId: 202,
        name: 'Hendra Wijaya, S.Pd',
        email: 'hendra.wijaya@sman1nusantara.sch.id',
        roleDisplay: 'Guru Mata Pelajaran',
        nip: '',
        subjects: [sub(3)],
        isActive: true,
        updatedAt: '2026-07-15T08:30:00Z',
      ),
      TeacherItem(
        id: 3,
        userId: 203,
        name: 'Nadia Kartika, S.S',
        email: 'nadia.kartika@sman1nusantara.sch.id',
        roleDisplay: 'Guru Mata Pelajaran',
        nip: 'GTT-20240018', // Contoh nomor induk internal guru non-PNS (wajib per PRD v1.1)
        subjects: [sub(4)],
        isActive: true,
        updatedAt: '2026-07-16T09:00:00Z',
      ),
      TeacherItem(
        id: 4,
        userId: 204,
        name: 'Drs. Bambang Suryono',
        email: 'bambang.suryono@sman1nusantara.sch.id',
        roleDisplay: 'Guru Mata Pelajaran',
        nip: '196703151994031005',
        subjects: [sub(5)],
        isActive: false, // Edge Case E2: akun nonaktif tetap tampil di daftar
        updatedAt: '2026-07-17T10:15:00Z',
      ),

      // Halaman 2 (id 5..8) agar pagination & filter mapel berfungsi nyata
      TeacherItem(
        id: 5,
        userId: 205,
        name: 'Drs. Hendra Kusuma',
        email: 'hendra.kusuma@sman1nusantara.sch.id',
        roleDisplay: 'Guru (Wali Kelas X IPA 2)',
        nip: '198002112006041009',
        subjects: [sub(6), sub(7)],
        isActive: true,
        updatedAt: '2026-07-18T11:00:00Z',
      ),
      TeacherItem(
        id: 6,
        userId: 206,
        name: 'Rina Kartika, S.Pd',
        email: 'rina.kartika@sman1nusantara.sch.id',
        roleDisplay: 'Guru (Wali Kelas XI IPS 1)',
        nip: '198906242014022003',
        subjects: [sub(8)],
        isActive: true,
        updatedAt: '2026-07-19T12:00:00Z',
      ),
      TeacherItem(
        id: 7,
        userId: 207,
        name: 'H. Agus Salim, M.Si',
        email: 'agus.salim@sman1nusantara.sch.id',
        roleDisplay: 'Guru (Wali Kelas XII IPA 1)',
        nip: '197511082002121002',
        subjects: [sub(1), sub(3)],
        isActive: true,
        updatedAt: '2026-07-20T13:30:00Z',
      ),
      TeacherItem(
        id: 8,
        userId: 208,
        name: 'Dedi Setiawan, M.Pd',
        email: 'dedi.setiawan@sman1nusantara.sch.id',
        roleDisplay: 'Guru · Waka Kurikulum',
        nip: '198301192009031007',
        subjects: [sub(7)],
        isActive: true,
        updatedAt: '2026-07-21T14:00:00Z',
      ),
    ];
  }

  void _ensureAuthorized(TeacherUserRole actorRole) {
    if (!actorRole.canAccessTeacherModule) {
      throw TeacherApiException(
        statusCode: 403,
        code: 'FORBIDDEN',
        message:
            'Role "${actorRole.badgeLabel}" tidak memiliki izin untuk mengakses atau mengubah Data Master Guru (403 Forbidden).',
      );
    }
  }

  @override
  Future<({List<TeacherItem> items, int total, int totalPages})> getTeachers({
    int page = 1,
    int limit = 4,
    String search = '',
    int? subjectId,
    TeacherUserRole actorRole = TeacherUserRole.admin,
  }) async {
    if (simulatedDelay > Duration.zero) {
      await Future<void>.delayed(simulatedDelay);
    }

    _ensureAuthorized(actorRole);

    if (simulateNextFetchError) {
      simulateNextFetchError = false;
      throw const TeacherApiException(
        statusCode: 500,
        code: 'INTERNAL_ERROR',
        message: 'Gagal memuat data guru. Coba lagi.',
      );
    }

    final query = search.trim().toLowerCase();
    final filtered = _teachers.where((teacher) {
      final matchesQuery = query.isEmpty ||
          teacher.name.toLowerCase().contains(query) ||
          teacher.nip.toLowerCase().contains(query);

      final matchesSubject = subjectId == null ||
          teacher.subjects.any((s) => s.id == subjectId);

      return matchesQuery && matchesSubject;
    }).toList();

    final total = filtered.length;
    final safeLimit = limit <= 0 ? 4 : limit;
    final totalPages = total == 0 ? 1 : (total / safeLimit).ceil();
    final safePage = page.clamp(1, totalPages);
    final start = (safePage - 1) * safeLimit;
    final end = (start + safeLimit).clamp(0, total);
    final pageItems =
        start >= total ? <TeacherItem>[] : filtered.sublist(start, end);

    return (items: pageItems, total: total, totalPages: totalPages);
  }

  @override
  Future<TeacherItem> getTeacherById(
    int id, {
    TeacherUserRole actorRole = TeacherUserRole.admin,
  }) async {
    if (simulatedDelay > Duration.zero) {
      await Future<void>.delayed(const Duration(milliseconds: 120));
    }

    _ensureAuthorized(actorRole);

    final index = _teachers.indexWhere((t) => t.id == id);
    if (index == -1) {
      throw const TeacherApiException(
        statusCode: 404,
        code: 'TEACHER_NOT_FOUND',
        message: 'Data guru tidak ditemukan',
      );
    }
    return _teachers[index];
  }

  @override
  Future<List<TeacherAccountOption>> getAvailableTeacherAccounts({
    TeacherUserRole actorRole = TeacherUserRole.admin,
  }) async {
    if (simulatedDelay > Duration.zero) {
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }

    _ensureAuthorized(actorRole);

    final assignedUserIds = _teachers.map((t) => t.userId).toSet();
    return _allAccounts
        .where((acc) =>
            acc.hasGuruMapelRole && !assignedUserIds.contains(acc.userId))
        .toList();
  }

  @override
  Future<List<SubjectOptionItem>> getSubjectOptions() async {
    return List<SubjectOptionItem>.unmodifiable(_currentSubjects());
  }

  List<SubjectOptionItem> _validateAndResolveSubjects(List<int> subjectIds) {
    final currentSubjects = _currentSubjects();
    final uniqueIds = subjectIds.toSet().toList();
    if (uniqueIds.isEmpty) {
      throw const TeacherApiException(
        statusCode: 422,
        code: 'VALIDATION_ERROR',
        field: 'subject_ids',
        message: 'Pilih minimal 1 mata pelajaran',
      );
    }

    final resolved = <SubjectOptionItem>[];
    for (final sid in uniqueIds) {
      final idx = currentSubjects.indexWhere((s) => s.id == sid);
      if (idx == -1 || !currentSubjects[idx].isActive) {
        throw const TeacherApiException(
          statusCode: 422,
          code: 'VALIDATION_ERROR',
          field: 'subject_ids',
          message: 'Mata pelajaran tidak aktif, tidak dapat dipilih',
        );
      }
      resolved.add(currentSubjects[idx]);
    }
    return resolved;
  }

  void _markSubjectsReferenced(List<SubjectOptionItem> resolved) {
    if (subjectService is! DummySubjectApiService) return;
    final dummySubject = subjectService as DummySubjectApiService;
    for (final sub in resolved) {
      dummySubject.markReferencedByCode(sub.code);
    }
  }

  @override
  Future<TeacherItem> createTeacher({
    required int? userId,
    required String nip,
    required List<int> subjectIds,
    TeacherUserRole actorRole = TeacherUserRole.admin,
  }) async {
    if (simulatedDelay > Duration.zero) {
      await Future<void>.delayed(simulatedDelay);
    }

    _ensureAuthorized(actorRole);

    if (userId == null) {
      throw const TeacherApiException(
        statusCode: 422,
        code: 'VALIDATION_ERROR',
        field: 'user_id',
        message: 'Pilih akun guru terlebih dahulu',
      );
    }

    final trimmedNip = nip.trim();

    final accIndex = _allAccounts.indexWhere((a) => a.userId == userId);
    if (accIndex == -1 || !_allAccounts[accIndex].hasGuruMapelRole) {
      throw const TeacherApiException(
        statusCode: 422,
        code: 'ACCOUNT_NOT_TEACHER_ROLE',
        field: 'user_id',
        message: 'Akun ini bukan akun Guru Mata Pelajaran',
      );
    }

    final alreadyHasProfile = _teachers.any((t) => t.userId == userId);
    if (alreadyHasProfile) {
      throw const TeacherApiException(
        statusCode: 409,
        code: 'TEACHER_PROFILE_ALREADY_EXISTS',
        field: 'user_id',
        message: 'Akun ini sudah memiliki data guru',
      );
    }

    final resolvedSubjects = _validateAndResolveSubjects(subjectIds);
    final account = _allAccounts[accIndex];
    final now = DateTime.now().toUtc();

    final created = TeacherItem(
      id: _nextTeacherId++,
      userId: account.userId,
      name: account.name,
      email: account.email,
      roleDisplay: account.roleDisplay,
      nip: trimmedNip,
      subjects: resolvedSubjects,
      isActive: account.isActive,
      updatedAt: now.toIso8601String(),
    );

    _teachers.insert(0, created);
    _markSubjectsReferenced(resolvedSubjects);

    _activityLogs.insert(
      0,
      TeacherActivityLog(
        eventCode: 'TEACHER_CREATED',
        actorName: actorRole == TeacherUserRole.wakaKurikulum
            ? 'Waka Kurikulum'
            : 'Budi Santoso, S.Kom',
        teacherId: created.id,
        userId: created.userId,
        details: {
          'nip': created.nip,
          'subject_ids': created.subjectIds,
        },
        timestamp: now,
      ),
    );

    return created;
  }

  @override
  Future<TeacherItem> updateTeacher({
    required int id,
    required String nip,
    required List<int> subjectIds,
    required String updatedAt,
    TeacherUserRole actorRole = TeacherUserRole.admin,
  }) async {
    if (simulatedDelay > Duration.zero) {
      await Future<void>.delayed(simulatedDelay);
    }

    _ensureAuthorized(actorRole);

    final index = _teachers.indexWhere((t) => t.id == id);
    if (index == -1) {
      throw const TeacherApiException(
        statusCode: 404,
        code: 'TEACHER_NOT_FOUND',
        message: 'Data guru tidak ditemukan',
      );
    }

    final trimmedNip = nip.trim();

    final existing = _teachers[index];
    if (updatedAt.isNotEmpty && existing.updatedAt != updatedAt) {
      throw const TeacherApiException(
        statusCode: 409,
        code: 'STALE_DATA',
        message: 'Data telah diubah pihak lain, muat ulang halaman',
      );
    }

    final resolvedSubjects = _validateAndResolveSubjects(subjectIds);
    final now = DateTime.now().toUtc();

    final updated = existing.copyWith(
      nip: trimmedNip,
      subjects: resolvedSubjects,
      updatedAt: now.toIso8601String(),
    );

    _teachers[index] = updated;
    _markSubjectsReferenced(resolvedSubjects);

    _activityLogs.insert(
      0,
      TeacherActivityLog(
        eventCode: 'TEACHER_UPDATED',
        actorName: actorRole == TeacherUserRole.wakaKurikulum
            ? 'Waka Kurikulum'
            : 'Budi Santoso, S.Kom',
        teacherId: updated.id,
        userId: updated.userId,
        details: {
          'old': {
            'nip': existing.nip,
            'subject_ids': existing.subjectIds,
          },
          'new': {
            'nip': updated.nip,
            'subject_ids': updated.subjectIds,
          },
        },
        timestamp: now,
      ),
    );

    return updated;
  }

  /// Helper pengujian untuk menyimulasikan konflik data usang (409 STALE_DATA).
  void bumpUpdatedAtForTesting(int teacherId) {
    final index = _teachers.indexWhere((t) => t.id == teacherId);
    if (index == -1) return;
    _teachers[index] = _teachers[index].copyWith(
      updatedAt: DateTime.now().toUtc().toIso8601String(),
    );
  }
}
