import 'student_service.dart';

/// Implementasi dummy backend-ready untuk modul Data Master Siswa (Epic 3 - F3.1).
///
/// Menyediakan data realistis (termasuk 6 siswa utama sesuai desain Figma),
/// pencarian parsial case-insensitive, filter kelas & status, pagination nyata,
/// validasi NISN (10 digit & unik), penolakan kelas nonaktif (422),
/// optimistic locking via `updatedAt` (409 STALE_DATA), cakupan Wali Kelas (403),
/// serta pencatatan event `STUDENT_UPDATED`.
class DummyStudentApiService implements StudentApiService {
  DummyStudentApiService({this.simulatedDelay = const Duration(milliseconds: 220)})
      : _classes = _buildInitialClasses(),
        _students = _buildInitialStudents();

  /// Instance singleton untuk prototype & navigasi antar-halaman agar perubahan
  /// data tersimpan selama sesi aplikasi berjalan.
  static final DummyStudentApiService shared = DummyStudentApiService();

  final Duration simulatedDelay;
  final List<ClassOptionItem> _classes;
  final List<StudentItem> _students;
  final List<StudentActivityLog> _activityLogs = [];

  /// Dapat diaktifkan saat pengujian untuk menyimulasikan error jaringan (Error State).
  bool simulateNextFetchError = false;

  List<ClassOptionItem> get allClasses => List.unmodifiable(_classes);
  List<ClassOptionItem> get activeClasses =>
      List.unmodifiable(_classes.where((c) => c.isActive));
  List<StudentActivityLog> get activityLogs => List.unmodifiable(_activityLogs);

  static List<ClassOptionItem> _buildInitialClasses() => const [
        ClassOptionItem(
          id: 1,
          name: 'X IPA 1',
          isActive: true,
          waliKelasName: 'Dra. Ratna Dewi, M.Pd',
        ),
        ClassOptionItem(
          id: 2,
          name: 'X IPA 2',
          isActive: true,
          waliKelasName: 'Drs. Hendra Kusuma',
        ),
        ClassOptionItem(
          id: 3,
          name: 'XI IPS 1',
          isActive: true,
          waliKelasName: 'Rina Kartika, S.Pd',
        ),
        ClassOptionItem(
          id: 4,
          name: 'XII IPA 1',
          isActive: true,
          waliKelasName: 'H. Agus Salim, M.Si',
        ),
        ClassOptionItem(
          id: 5,
          name: 'XI IPA 1',
          isActive: true,
          waliKelasName: 'Dedi Setiawan, M.Pd',
        ),
        // Kelas nonaktif untuk memastikan dropdown hanya menampilkan kelas aktif
        // dan validasi 422 CLASS_NOT_ACTIVE berjalan.
        ClassOptionItem(
          id: 99,
          name: 'XII IPS 2 (Nonaktif)',
          isActive: false,
          waliKelasName: 'Drs. Bambang Suryo',
          academicYear: '2025/2026 · Semester 2',
        ),
      ];

  static List<StudentItem> _buildInitialStudents() => [
        // 6 siswa pertama persis sesuai desain Figma Data Master Siswa
        const StudentItem(
          id: 1,
          userId: 101,
          name: 'Ahmad Fauzan Ramadhan',
          nisn: '0084519201',
          email: 'ahmad.fauzan@siswa.sch.id',
          classId: 1,
          className: 'X IPA 1',
          isActive: true,
          updatedAt: '2026-07-14T08:00:00Z',
          waliKelasName: 'Dra. Ratna Dewi, M.Pd',
          academicYearLabel: '2026/2027 · Semester 1',
          lastUpdatedDisplay: '14 Juli 2026',
          placementHistory: [
            StudentPlacementHistory(
              periodLabel: '2026/2027 · Sem 1',
              className: 'X IPA 1',
            ),
          ],
        ),
        const StudentItem(
          id: 2,
          userId: 102,
          name: 'Siti Nurhaliza Putri',
          nisn: '0084519202',
          email: 'siti.nurhaliza@siswa.sch.id',
          classId: 1,
          className: 'X IPA 1',
          isActive: true,
          updatedAt: '2026-07-14T08:10:00Z',
          waliKelasName: 'Dra. Ratna Dewi, M.Pd',
          academicYearLabel: '2026/2027 · Semester 1',
          lastUpdatedDisplay: '14 Juli 2026',
          placementHistory: [
            StudentPlacementHistory(
              periodLabel: '2026/2027 · Sem 1',
              className: 'X IPA 1',
            ),
          ],
        ),
        const StudentItem(
          id: 3,
          userId: 103,
          name: 'Bagas Pratama Wijaya',
          nisn: '0083910445',
          email: 'bagas.pratama@siswa.sch.id',
          classId: 2,
          className: 'X IPA 2',
          isActive: true,
          updatedAt: '2026-07-15T09:15:00Z',
          waliKelasName: 'Drs. Hendra Kusuma',
          academicYearLabel: '2026/2027 · Semester 1',
          lastUpdatedDisplay: '15 Juli 2026',
          placementHistory: [
            StudentPlacementHistory(
              periodLabel: '2026/2027 · Sem 1',
              className: 'X IPA 2',
            ),
          ],
        ),
        const StudentItem(
          id: 4,
          userId: 104,
          name: 'Dewi Lestari Kusuma',
          nisn: '0078123904',
          email: 'dewi.lestari@siswa.sch.id',
          classId: 3,
          className: 'XI IPS 1',
          isActive: true,
          updatedAt: '2026-07-16T10:00:00Z',
          waliKelasName: 'Rina Kartika, S.Pd',
          academicYearLabel: '2026/2027 · Semester 1',
          lastUpdatedDisplay: '16 Juli 2026',
          placementHistory: [
            StudentPlacementHistory(
              periodLabel: '2026/2027 · Sem 1',
              className: 'XI IPS 1',
            ),
            StudentPlacementHistory(
              periodLabel: '2025/2026 · Sem 2',
              className: 'X IPS 1',
            ),
          ],
        ),
        const StudentItem(
          id: 5,
          userId: 105,
          name: 'Rizky Maulana Hidayat',
          nisn: '0069041188',
          email: 'rizky.maulana@siswa.sch.id',
          classId: 4,
          className: 'XII IPA 1',
          isActive: false,
          updatedAt: '2026-07-18T11:30:00Z',
          waliKelasName: 'H. Agus Salim, M.Si',
          academicYearLabel: '2026/2027 · Semester 1',
          lastUpdatedDisplay: '18 Juli 2026',
          placementHistory: [
            StudentPlacementHistory(
              periodLabel: '2026/2027 · Sem 1',
              className: 'XII IPA 1',
            ),
            StudentPlacementHistory(
              periodLabel: '2025/2026 · Sem 2',
              className: 'XI IPA 1',
            ),
          ],
        ),
        const StudentItem(
          id: 6,
          userId: 106,
          name: 'Nadia Safira Ananda',
          nisn: '0085102933',
          email: 'nadia.safira@siswa.sch.id',
          classId: null,
          className: null,
          isActive: true,
          updatedAt: '2026-07-20T07:45:00Z',
          waliKelasName: null,
          academicYearLabel: '2026/2027 · Semester 1',
          lastUpdatedDisplay: '20 Juli 2026',
          placementHistory: [],
        ),

        // Halaman 2 (id 7..12) untuk pengujian pagination & filter multi-kelas
        const StudentItem(
          id: 7,
          userId: 107,
          name: 'Muhammad Farhan Akbar',
          nisn: '0084519207',
          email: 'farhan.akbar@siswa.sch.id',
          classId: 1,
          className: 'X IPA 1',
          isActive: true,
          updatedAt: '2026-07-21T08:00:00Z',
          waliKelasName: 'Dra. Ratna Dewi, M.Pd',
          academicYearLabel: '2026/2027 · Semester 1',
          lastUpdatedDisplay: '21 Juli 2026',
          placementHistory: [
            StudentPlacementHistory(
              periodLabel: '2026/2027 · Sem 1',
              className: 'X IPA 1',
            ),
          ],
        ),
        const StudentItem(
          id: 8,
          userId: 108,
          name: 'Aulia Rahmawati',
          nisn: '0084519208',
          email: 'aulia.rahmawati@siswa.sch.id',
          classId: 1,
          className: 'X IPA 1',
          isActive: true,
          updatedAt: '2026-07-21T08:30:00Z',
          waliKelasName: 'Dra. Ratna Dewi, M.Pd',
          academicYearLabel: '2026/2027 · Semester 1',
          lastUpdatedDisplay: '21 Juli 2026',
          placementHistory: [
            StudentPlacementHistory(
              periodLabel: '2026/2027 · Sem 1',
              className: 'X IPA 1',
            ),
          ],
        ),
        const StudentItem(
          id: 9,
          userId: 109,
          name: 'Dimas Aditya Saputra',
          nisn: '0083910499',
          email: 'dimas.aditya@siswa.sch.id',
          classId: 2,
          className: 'X IPA 2',
          isActive: true,
          updatedAt: '2026-07-22T09:00:00Z',
          waliKelasName: 'Drs. Hendra Kusuma',
          academicYearLabel: '2026/2027 · Semester 1',
          lastUpdatedDisplay: '22 Juli 2026',
          placementHistory: [
            StudentPlacementHistory(
              periodLabel: '2026/2027 · Sem 1',
              className: 'X IPA 2',
            ),
          ],
        ),
        const StudentItem(
          id: 10,
          userId: 110,
          name: 'Putri Ayuningtyas',
          nisn: '0078123910',
          email: 'putri.ayuningtyas@siswa.sch.id',
          classId: 3,
          className: 'XI IPS 1',
          isActive: true,
          updatedAt: '2026-07-23T10:15:00Z',
          waliKelasName: 'Rina Kartika, S.Pd',
          academicYearLabel: '2026/2027 · Semester 1',
          lastUpdatedDisplay: '23 Juli 2026',
          placementHistory: [
            StudentPlacementHistory(
              periodLabel: '2026/2027 · Sem 1',
              className: 'XI IPS 1',
            ),
          ],
        ),
        const StudentItem(
          id: 11,
          userId: 111,
          name: 'Fajar Nugroho',
          nisn: '0077201144',
          email: 'fajar.nugroho@siswa.sch.id',
          classId: 5,
          className: 'XI IPA 1',
          isActive: false,
          updatedAt: '2026-07-24T13:00:00Z',
          waliKelasName: 'Dedi Setiawan, M.Pd',
          academicYearLabel: '2026/2027 · Semester 1',
          lastUpdatedDisplay: '24 Juli 2026',
          placementHistory: [
            StudentPlacementHistory(
              periodLabel: '2026/2027 · Sem 1',
              className: 'XI IPA 1',
            ),
          ],
        ),
        const StudentItem(
          id: 12,
          userId: 112,
          name: 'Intan Permatasari',
          nisn: '0069041212',
          email: 'intan.permata@siswa.sch.id',
          classId: 4,
          className: 'XII IPA 1',
          isActive: true,
          updatedAt: '2026-07-25T14:20:00Z',
          waliKelasName: 'H. Agus Salim, M.Si',
          academicYearLabel: '2026/2027 · Semester 1',
          lastUpdatedDisplay: '25 Juli 2026',
          placementHistory: [
            StudentPlacementHistory(
              periodLabel: '2026/2027 · Sem 1',
              className: 'XII IPA 1',
            ),
          ],
        ),

        // Halaman 3 (id 13..18)
        const StudentItem(
          id: 13,
          userId: 113,
          name: 'Reza Pahlevi',
          nisn: '0084519213',
          email: 'reza.pahlevi@siswa.sch.id',
          classId: 1,
          className: 'X IPA 1',
          isActive: false,
          updatedAt: '2026-07-26T08:00:00Z',
          waliKelasName: 'Dra. Ratna Dewi, M.Pd',
          academicYearLabel: '2026/2027 · Semester 1',
          lastUpdatedDisplay: '26 Juli 2026',
          placementHistory: [
            StudentPlacementHistory(
              periodLabel: '2026/2027 · Sem 1',
              className: 'X IPA 1',
            ),
          ],
        ),
        const StudentItem(
          id: 14,
          userId: 114,
          name: 'Tiara Puspita Dewi',
          nisn: '0085102944',
          email: 'tiara.puspita@siswa.sch.id',
          classId: null,
          className: null,
          isActive: true,
          updatedAt: '2026-07-27T09:10:00Z',
          waliKelasName: null,
          academicYearLabel: '2026/2027 · Semester 1',
          lastUpdatedDisplay: '27 Juli 2026',
          placementHistory: [],
        ),
        const StudentItem(
          id: 15,
          userId: 115,
          name: 'Bayu Segara Putra',
          nisn: '0083910515',
          email: 'bayu.segara@siswa.sch.id',
          classId: 2,
          className: 'X IPA 2',
          isActive: true,
          updatedAt: '2026-07-28T11:00:00Z',
          waliKelasName: 'Drs. Hendra Kusuma',
          academicYearLabel: '2026/2027 · Semester 1',
          lastUpdatedDisplay: '28 Juli 2026',
          placementHistory: [
            StudentPlacementHistory(
              periodLabel: '2026/2027 · Sem 1',
              className: 'X IPA 2',
            ),
          ],
        ),
        const StudentItem(
          id: 16,
          userId: 116,
          name: 'Lestari Wulandari',
          nisn: '0077201166',
          email: 'lestari.wulandari@siswa.sch.id',
          classId: 5,
          className: 'XI IPA 1',
          isActive: true,
          updatedAt: '2026-07-29T12:00:00Z',
          waliKelasName: 'Dedi Setiawan, M.Pd',
          academicYearLabel: '2026/2027 · Semester 1',
          lastUpdatedDisplay: '29 Juli 2026',
          placementHistory: [
            StudentPlacementHistory(
              periodLabel: '2026/2027 · Sem 1',
              className: 'XI IPA 1',
            ),
          ],
        ),
        const StudentItem(
          id: 17,
          userId: 117,
          name: 'Rama Wijaya Kusuma',
          nisn: '0069041277',
          email: 'rama.wijaya@siswa.sch.id',
          classId: 4,
          className: 'XII IPA 1',
          isActive: true,
          updatedAt: '2026-07-30T15:00:00Z',
          waliKelasName: 'H. Agus Salim, M.Si',
          academicYearLabel: '2026/2027 · Semester 1',
          lastUpdatedDisplay: '30 Juli 2026',
          placementHistory: [
            StudentPlacementHistory(
              periodLabel: '2026/2027 · Sem 1',
              className: 'XII IPA 1',
            ),
          ],
        ),
        const StudentItem(
          id: 18,
          userId: 118,
          name: 'Nabila Azzahra',
          nisn: '0084519218',
          email: 'nabila.azzahra@siswa.sch.id',
          classId: 1,
          className: 'X IPA 1',
          isActive: true,
          updatedAt: '2026-08-01T08:45:00Z',
          waliKelasName: 'Dra. Ratna Dewi, M.Pd',
          academicYearLabel: '2026/2027 · Semester 1',
          lastUpdatedDisplay: '1 Agustus 2026',
          placementHistory: [
            StudentPlacementHistory(
              periodLabel: '2026/2027 · Sem 1',
              className: 'X IPA 1',
            ),
          ],
        ),
      ];

  @override
  Future<({List<StudentItem> items, int total, int totalPages})> getStudents({
    int page = 1,
    int limit = 8,
    String search = '',
    int? classId,
    bool? isActive,
  }) async {
    if (simulatedDelay > Duration.zero) {
      await Future<void>.delayed(simulatedDelay);
    }

    if (simulateNextFetchError) {
      simulateNextFetchError = false;
      throw const StudentApiException(
        statusCode: 500,
        code: 'INTERNAL_ERROR',
        message: 'Gagal memuat data siswa. Silakan coba lagi.',
      );
    }

    final query = search.trim().toLowerCase();
    final filtered = _students.where((student) {
      final matchesQuery = query.isEmpty ||
          student.name.toLowerCase().contains(query) ||
          student.nisn.toLowerCase().contains(query);

      final matchesClass = classId == null
          ? true
          : (classId == StudentApiService.unassignedClassFilterId
              ? student.classId == null
              : student.classId == classId);

      final matchesStatus =
          isActive == null ? true : student.isActive == isActive;

      return matchesQuery && matchesClass && matchesStatus;
    }).toList();

    final total = filtered.length;
    final safeLimit = limit <= 0 ? 6 : limit;
    final totalPages = total == 0 ? 1 : (total / safeLimit).ceil();
    final safePage = page.clamp(1, totalPages);
    final start = (safePage - 1) * safeLimit;
    final end = (start + safeLimit).clamp(0, total);
    final pageItems = start >= total ? <StudentItem>[] : filtered.sublist(start, end);

    return (items: pageItems, total: total, totalPages: totalPages);
  }

  @override
  Future<StudentItem> getStudentById(
    int id, {
    StudentUserRole? actorRole,
    int? assignedClassId,
  }) async {
    if (simulatedDelay > Duration.zero) {
      await Future<void>.delayed(const Duration(milliseconds: 120));
    }

    if (actorRole != null && !actorRole.canViewStudent) {
      throw const StudentApiException(
        statusCode: 403,
        code: 'FORBIDDEN',
        message: 'Anda tidak memiliki akses untuk melihat Data Master Siswa.',
      );
    }

    final index = _students.indexWhere((s) => s.id == id);
    if (index == -1) {
      throw const StudentApiException(
        statusCode: 404,
        code: 'STUDENT_NOT_FOUND',
        message: 'Data siswa tidak ditemukan',
      );
    }

    final student = _students[index];
    // PRD Security S2: Wali Kelas hanya boleh mengakses siswa di kelasnya sendiri.
    if (actorRole == StudentUserRole.waliKelas &&
        assignedClassId != null &&
        student.classId != assignedClassId) {
      throw const StudentApiException(
        statusCode: 403,
        code: 'FORBIDDEN',
        message:
            'Akses ditolak. Wali Kelas hanya dapat melihat data siswa di kelas tanggung jawabnya.',
      );
    }

    return student;
  }

  @override
  Future<StudentItem> updateStudent({
    required int id,
    required String name,
    required String nisn,
    required int? classId,
    required bool unassignClass,
    required String updatedAt,
  }) async {
    if (simulatedDelay > Duration.zero) {
      await Future<void>.delayed(simulatedDelay);
    }

    final index = _students.indexWhere((s) => s.id == id);
    if (index == -1) {
      throw const StudentApiException(
        statusCode: 404,
        code: 'STUDENT_NOT_FOUND',
        message: 'Data siswa tidak ditemukan',
      );
    }

    final trimmedName = name.trim();
    final trimmedNisn = nisn.trim();

    if (trimmedName.isEmpty) {
      throw const StudentApiException(
        statusCode: 422,
        code: 'VALIDATION_ERROR',
        field: 'name',
        message: 'Nama lengkap wajib diisi',
      );
    }

    if (trimmedNisn.isEmpty) {
      throw const StudentApiException(
        statusCode: 422,
        code: 'VALIDATION_ERROR',
        field: 'nisn',
        message: 'NISN wajib diisi',
      );
    }

    if (!RegExp(r'^\d{10}$').hasMatch(trimmedNisn)) {
      throw const StudentApiException(
        statusCode: 422,
        code: 'VALIDATION_ERROR',
        field: 'nisn',
        message: 'NISN harus 10 digit angka',
      );
    }

    final duplicate = _students.any(
      (s) => s.id != id && s.nisn == trimmedNisn,
    );
    if (duplicate) {
      throw const StudentApiException(
        statusCode: 409,
        code: 'NISN_ALREADY_EXISTS',
        field: 'nisn',
        message: 'NISN sudah terdaftar',
      );
    }

    final existing = _students[index];

    // Optimistic locking (PRD Edge Case E2): tolak jika data sudah diubah pihak lain.
    if (updatedAt.isNotEmpty && existing.updatedAt != updatedAt) {
      throw const StudentApiException(
        statusCode: 409,
        code: 'STALE_DATA',
        message: 'Data telah diubah pihak lain, muat ulang halaman',
      );
    }

    ClassOptionItem? targetClass;
    if (!unassignClass && classId != null) {
      final clsIdx = _classes.indexWhere((c) => c.id == classId);
      if (clsIdx == -1 || !_classes[clsIdx].isActive) {
        throw const StudentApiException(
          statusCode: 422,
          code: 'CLASS_NOT_ACTIVE',
          field: 'class_id',
          message: 'Kelas tidak aktif, tidak dapat dipilih',
        );
      }
      targetClass = _classes[clsIdx];
    }

    final now = DateTime.now().toUtc();
    final newUpdatedAt = now.toIso8601String();
    final formattedDate = _formatIndonesianDate(now.toLocal());

    final nextHistory = List<StudentPlacementHistory>.from(existing.placementHistory);
    if (targetClass != null && targetClass.id != existing.classId) {
      nextHistory.insert(
        0,
        StudentPlacementHistory(
          periodLabel: '2026/2027 · Sem 1',
          className: targetClass.name,
        ),
      );
    }

    final updated = existing.copyWith(
      name: trimmedName,
      nisn: trimmedNisn,
      classId: targetClass?.id,
      className: targetClass?.name,
      clearClass: unassignClass || targetClass == null,
      waliKelasName: targetClass?.waliKelasName,
      clearWaliKelas: unassignClass || targetClass == null,
      updatedAt: newUpdatedAt,
      lastUpdatedDisplay: formattedDate,
      placementHistory: nextHistory,
    );

    _students[index] = updated;

    // PRD F3.1: Catat event STUDENT_UPDATED beserta nilai lama dan baru.
    _activityLogs.insert(
      0,
      StudentActivityLog(
        eventCode: 'STUDENT_UPDATED',
        actorName: 'Budi Santoso, S.Kom',
        studentId: id,
        oldValues: {
          'name': existing.name,
          'nisn': existing.nisn,
          'class_id': existing.classId,
          'class_name': existing.className ?? 'Tanpa Kelas',
        },
        newValues: {
          'name': updated.name,
          'nisn': updated.nisn,
          'class_id': updated.classId,
          'class_name': updated.className ?? 'Tanpa Kelas',
        },
        timestamp: now,
      ),
    );

    return updated;
  }

  @override
  Future<List<ClassOptionItem>> getClassOptions() async {
    return List<ClassOptionItem>.unmodifiable(_classes);
  }

  /// Helper pengujian untuk menyimulasikan perubahan oleh Admin lain (Edge Case E2).
  void bumpUpdatedAtForTesting(int studentId) {
    final index = _students.indexWhere((s) => s.id == studentId);
    if (index == -1) return;
    _students[index] = _students[index].copyWith(
      updatedAt: DateTime.now().toUtc().toIso8601String(),
    );
  }

  static String _formatIndonesianDate(DateTime dt) {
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
}
