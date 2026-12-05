import 'dart:async';

/// Role pengguna untuk Halaman 3: Daftar Absensi Kelas & Modal Ubah Absensi (Epic 5).
enum ClassAttendanceUserRole {
  admin,
  wakaKurikulum,
  wakaKesiswaan,
  waliKelas,
  guruMapel,
  siswa,
  siswaInti,
}

extension ClassAttendanceUserRoleX on ClassAttendanceUserRole {
  bool get canAccess =>
      this != ClassAttendanceUserRole.siswa &&
      this != ClassAttendanceUserRole.siswaInti;

  bool get isCrossClassRole =>
      this == ClassAttendanceUserRole.admin ||
      this == ClassAttendanceUserRole.wakaKurikulum ||
      this == ClassAttendanceUserRole.wakaKesiswaan;

  bool get isWaliKelas => this == ClassAttendanceUserRole.waliKelas;

  String get badgeLabel {
    switch (this) {
      case ClassAttendanceUserRole.admin:
        return 'Admin';
      case ClassAttendanceUserRole.wakaKurikulum:
        return 'Waka Kurikulum';
      case ClassAttendanceUserRole.wakaKesiswaan:
        return 'Waka Kesiswaan';
      case ClassAttendanceUserRole.waliKelas:
        return 'Wali Kelas';
      case ClassAttendanceUserRole.guruMapel:
        return 'Guru Mapel';
      case ClassAttendanceUserRole.siswa:
        return 'Siswa';
      case ClassAttendanceUserRole.siswaInti:
        return 'Siswa Inti';
    }
  }

  String get displaySubtitle {
    switch (this) {
      case ClassAttendanceUserRole.admin:
        return 'Administrator Sistem';
      case ClassAttendanceUserRole.wakaKurikulum:
        return 'Wakil Kepala Kurikulum';
      case ClassAttendanceUserRole.wakaKesiswaan:
        return 'Wakil Kepala Kesiswaan';
      case ClassAttendanceUserRole.waliKelas:
        return 'Wali Kelas X-1';
      case ClassAttendanceUserRole.guruMapel:
        return 'Guru Mata Pelajaran';
      case ClassAttendanceUserRole.siswa:
        return 'Siswa';
      case ClassAttendanceUserRole.siswaInti:
        return 'Siswa Inti';
    }
  }
}

enum AttendanceStatusOption { hadir, izin, sakit, alpha, dispensasi }

extension AttendanceStatusOptionX on AttendanceStatusOption {
  String get label {
    switch (this) {
      case AttendanceStatusOption.hadir:
        return 'Hadir';
      case AttendanceStatusOption.izin:
        return 'Izin';
      case AttendanceStatusOption.sakit:
        return 'Sakit';
      case AttendanceStatusOption.alpha:
        return 'Alpha';
      case AttendanceStatusOption.dispensasi:
        return 'Dispensasi';
    }
  }
}

enum ClassAttendanceUpdateErrorKind {
  conflict,
  notFound,
  sameDayOnly,
  forbidden,
  generic,
}

class ClassAttendanceException implements Exception {
  final String message;
  final ClassAttendanceUpdateErrorKind kind;

  const ClassAttendanceException(
    this.message, {
    this.kind = ClassAttendanceUpdateErrorKind.generic,
  });

  @override
  String toString() => message;
}

class ClassAttendanceRow {
  final int id;
  final String studentName;
  final String className;
  final int periodNumber;
  final String subjectName;
  final String timeRange;
  final DateTime date;
  final AttendanceStatusOption status;
  final String? notes;
  final bool hasBeenEdited;
  final String ownerTeacherId;
  final bool teacherAbsentEligibleFallback;
  final bool substituteConfirmedPresent;
  final int alphaAccumulationCount;
  final int version;

  const ClassAttendanceRow({
    required this.id,
    required this.studentName,
    required this.className,
    required this.periodNumber,
    required this.subjectName,
    required this.timeRange,
    required this.date,
    required this.status,
    this.notes,
    this.hasBeenEdited = false,
    this.ownerTeacherId = 'teacher_1',
    this.teacherAbsentEligibleFallback = false,
    this.substituteConfirmedPresent = false,
    this.alphaAccumulationCount = 0,
    this.version = 1,
  });

  bool get showFallbackBadge =>
      teacherAbsentEligibleFallback && !substituteConfirmedPresent;

  bool get showAlphaThresholdBadge =>
      alphaAccumulationCount >= 3; // Ambang 3/5/9 sesuai PRD

  ClassAttendanceRow copyWith({
    AttendanceStatusOption? status,
    String? notes,
    bool? hasBeenEdited,
    int? alphaAccumulationCount,
    int? version,
  }) {
    return ClassAttendanceRow(
      id: id,
      studentName: studentName,
      className: className,
      periodNumber: periodNumber,
      subjectName: subjectName,
      timeRange: timeRange,
      date: date,
      status: status ?? this.status,
      notes: notes ?? this.notes,
      hasBeenEdited: hasBeenEdited ?? this.hasBeenEdited,
      ownerTeacherId: ownerTeacherId,
      teacherAbsentEligibleFallback: teacherAbsentEligibleFallback,
      substituteConfirmedPresent: substituteConfirmedPresent,
      alphaAccumulationCount:
          alphaAccumulationCount ?? this.alphaAccumulationCount,
      version: version ?? this.version,
    );
  }
}

class ClassAttendanceQueryResult {
  final List<ClassAttendanceRow> rows;
  final List<String> availableClasses;

  const ClassAttendanceQueryResult({
    required this.rows,
    required this.availableClasses,
  });
}

abstract class ClassAttendanceApiService {
  Future<ClassAttendanceQueryResult> getClassAttendance({
    required DateTime startDate,
    required DateTime endDate,
    String search = '',
    String? classFilter,
    AttendanceStatusOption? statusFilter,
    required ClassAttendanceUserRole role,
  });

  Future<ClassAttendanceRow> updateAttendanceRow({
    required int rowId,
    required AttendanceStatusOption newStatus,
    required String? notes,
    required int expectedVersion,
    required ClassAttendanceUserRole role,
    required String currentTeacherId,
  });
}

String formatShortIndoDayDate(DateTime date) {
  const days = ['', 'Sen', 'Sel', 'Rab', 'Kam', 'Jum', 'Sab', 'Min'];
  const months = [
    '',
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'Mei',
    'Jun',
    'Jul',
    'Agu',
    'Sep',
    'Okt',
    'Nov',
    'Des',
  ];
  return '${days[date.weekday]}, ${date.day} ${months[date.month]} ${date.year}';
}

String formatDmyCompact(DateTime date) {
  final d = date.day.toString().padLeft(2, '0');
  final m = date.month.toString().padLeft(2, '0');
  return '$d/$m/${date.year}';
}

/// Implementasi dummy backend-ready untuk Halaman 3: Daftar Absensi Kelas & Modal Ubah Absensi.
class DummyClassAttendanceApiService implements ClassAttendanceApiService {
  DummyClassAttendanceApiService({
    this.simulatedDelay = const Duration(milliseconds: 220),
    DateTime? todayReference,
    List<ClassAttendanceRow>? initialRows,
  })  : todayReference = todayReference ?? defaultToday,
        _rows = List<ClassAttendanceRow>.from(
          initialRows ?? _buildSeedRows(todayReference ?? defaultToday),
        );

  static final DateTime defaultToday = DateTime(2025, 11, 24);
  static final DummyClassAttendanceApiService shared =
      DummyClassAttendanceApiService();

  final Duration simulatedDelay;
  final DateTime todayReference;
  final List<ClassAttendanceRow> _rows;
  final Set<int> _staleVersionRowIds = {};
  final Set<int> _deletedRowIds = {};

  bool simulateNextFetchError = false;

  static const List<String> _classes = ['X-1', 'X-2'];

  static List<ClassAttendanceRow> _buildSeedRows(DateTime today) {
    final yesterday = today.subtract(const Duration(days: 1));
    return [
      ClassAttendanceRow(
        id: 1,
        studentName: 'Andi Pratama',
        className: 'X-1',
        periodNumber: 1,
        subjectName: 'Matematika Wajib',
        timeRange: '07:00 - 07:45',
        date: today,
        status: AttendanceStatusOption.hadir,
        ownerTeacherId: 'teacher_1',
        teacherAbsentEligibleFallback: true,
        substituteConfirmedPresent: false,
      ),
      ClassAttendanceRow(
        id: 2,
        studentName: 'Siti Nurhaliza',
        className: 'X-1',
        periodNumber: 1,
        subjectName: 'Matematika Wajib',
        timeRange: '07:00 - 07:45',
        date: today,
        status: AttendanceStatusOption.izin,
        notes: 'Surat izin orang tua terlampir.',
        hasBeenEdited: true,
        ownerTeacherId: 'teacher_1',
      ),
      ClassAttendanceRow(
        id: 3,
        studentName: 'Budi Santoso',
        className: 'X-1',
        periodNumber: 2,
        subjectName: 'Bahasa Indonesia',
        timeRange: '07:45 - 08:30',
        date: today,
        status: AttendanceStatusOption.sakit,
        ownerTeacherId: 'teacher_2', // Guru lain -> untuk uji aturan hide Ubah
      ),
      ClassAttendanceRow(
        id: 4,
        studentName: 'Dinda Aullia',
        className: 'X-1',
        periodNumber: 2,
        subjectName: 'Bahasa Indonesia',
        timeRange: '07:45 - 08:30',
        date: today,
        status: AttendanceStatusOption.alpha,
        ownerTeacherId: 'teacher_1',
        alphaAccumulationCount: 3, // Ambang 3 -> badge peringatan Alpha untuk Wali Kelas
      ),
      ClassAttendanceRow(
        id: 5,
        studentName: 'Rizky Maulana',
        className: 'X-1',
        periodNumber: 3,
        subjectName: 'Fisika',
        timeRange: '08:30 - 09:15',
        date: today,
        status: AttendanceStatusOption.dispensasi,
        ownerTeacherId: 'teacher_1',
        teacherAbsentEligibleFallback: true,
        substituteConfirmedPresent: true, // Pengganti hadir -> badge Absen Sekarang tidak digambar
      ),
      ClassAttendanceRow(
        id: 6,
        studentName: 'Clara Wijaya',
        className: 'X-2',
        periodNumber: 1,
        subjectName: 'Matematika Wajib',
        timeRange: '07:00 - 07:45',
        date: today,
        status: AttendanceStatusOption.hadir,
        ownerTeacherId: 'teacher_1',
        alphaAccumulationCount: 5,
      ),
      ClassAttendanceRow(
        id: 7,
        studentName: 'Andi Pratama',
        className: 'X-1',
        periodNumber: 1,
        subjectName: 'Sejarah',
        timeRange: '07:00 - 07:45',
        date: yesterday, // Hari sebelumnya -> untuk uji pesan "Hanya dapat diubah pada hari yang sama"
        status: AttendanceStatusOption.alpha,
        ownerTeacherId: 'teacher_1',
      ),
    ];
  }

  static String? validateDateRange(DateTime start, DateTime end) {
    final s = DateTime(start.year, start.month, start.day);
    final e = DateTime(end.year, end.month, end.day);
    if (e.isBefore(s)) {
      return 'Rentang tanggal tidak valid';
    }
    return null;
  }

  void simulateConflictOnRow(int rowId) {
    _staleVersionRowIds.add(rowId);
  }

  void simulateDeletedRow(int rowId) {
    _deletedRowIds.add(rowId);
    _rows.removeWhere((r) => r.id == rowId);
  }

  bool isSameDayAsToday(DateTime date) =>
      date.year == todayReference.year &&
      date.month == todayReference.month &&
      date.day == todayReference.day;

  @override
  Future<ClassAttendanceQueryResult> getClassAttendance({
    required DateTime startDate,
    required DateTime endDate,
    String search = '',
    String? classFilter,
    AttendanceStatusOption? statusFilter,
    required ClassAttendanceUserRole role,
  }) async {
    if (simulatedDelay > Duration.zero) {
      await Future.delayed(simulatedDelay);
    }

    if (simulateNextFetchError) {
      simulateNextFetchError = false;
      throw const ClassAttendanceException('Gagal memuat data. Coba lagi.');
    }

    final validationError = validateDateRange(startDate, endDate);
    if (validationError != null) {
      throw ClassAttendanceException(validationError);
    }

    final s = DateTime(startDate.year, startDate.month, startDate.day);
    final e = DateTime(endDate.year, endDate.month, endDate.day);
    final query = search.trim().toLowerCase();

    final effectiveClass =
        role.isCrossClassRole ? classFilter : 'X-1';

    final filtered = _rows.where((row) {
      final rowDate = DateTime(row.date.year, row.date.month, row.date.day);
      if (rowDate.isBefore(s) || rowDate.isAfter(e)) {
        return false;
      }
      if (effectiveClass != null &&
          effectiveClass.isNotEmpty &&
          effectiveClass != 'Semua Kelas' &&
          row.className != effectiveClass) {
        return false;
      }
      if (statusFilter != null && row.status != statusFilter) {
        return false;
      }
      if (query.isNotEmpty && !row.studentName.toLowerCase().contains(query)) {
        return false;
      }
      return true;
    }).toList();

    return ClassAttendanceQueryResult(
      rows: filtered,
      availableClasses: role.isCrossClassRole ? _classes : const ['X-1'],
    );
  }

  @override
  Future<ClassAttendanceRow> updateAttendanceRow({
    required int rowId,
    required AttendanceStatusOption newStatus,
    required String? notes,
    required int expectedVersion,
    required ClassAttendanceUserRole role,
    required String currentTeacherId,
  }) async {
    if (simulatedDelay > Duration.zero) {
      await Future.delayed(simulatedDelay);
    }

    if (_deletedRowIds.contains(rowId)) {
      _deletedRowIds.remove(rowId);
      throw const ClassAttendanceException(
        'Data absensi tidak ditemukan',
        kind: ClassAttendanceUpdateErrorKind.notFound,
      );
    }

    final index = _rows.indexWhere((r) => r.id == rowId);
    if (index == -1) {
      throw const ClassAttendanceException(
        'Data absensi tidak ditemukan',
        kind: ClassAttendanceUpdateErrorKind.notFound,
      );
    }

    final existing = _rows[index];
    if (_staleVersionRowIds.remove(rowId) ||
        existing.version != expectedVersion) {
      throw const ClassAttendanceException(
        'Data telah diubah pihak lain, muat ulang halaman',
        kind: ClassAttendanceUpdateErrorKind.conflict,
      );
    }

    if (role == ClassAttendanceUserRole.guruMapel &&
        !isSameDayAsToday(existing.date)) {
      throw const ClassAttendanceException(
        'Hanya dapat diubah pada hari yang sama',
        kind: ClassAttendanceUpdateErrorKind.sameDayOnly,
      );
    }

    if (role == ClassAttendanceUserRole.guruMapel &&
        existing.ownerTeacherId != currentTeacherId) {
      throw const ClassAttendanceException(
        'Anda tidak berwenang mengubah absensi milik guru lain.',
        kind: ClassAttendanceUpdateErrorKind.forbidden,
      );
    }

    final trimmedNotes = notes?.trim();
    final updated = existing.copyWith(
      status: newStatus,
      notes: (trimmedNotes == null || trimmedNotes.isEmpty)
          ? existing.notes
          : trimmedNotes,
      hasBeenEdited: true,
      version: existing.version + 1,
    );
    _rows[index] = updated;
    return updated;
  }
}
