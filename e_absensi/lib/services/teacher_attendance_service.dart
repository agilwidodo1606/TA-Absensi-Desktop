import 'dart:async';

/// Role pengguna untuk Halaman Kelola Kehadiran Guru (Epic 6).
///
/// Hanya Admin dan Waka Kurikulum yang diizinkan mengakses halaman web ini.
/// Guru Mapel, Wali Kelas, Siswa Inti, Waka Kesiswaan, dan Siswa diarahkan ke
/// Halaman "Tidak Punya Akses" (403).
enum TeacherAttendanceUserRole {
  admin,
  wakaKurikulum,
  wakaKesiswaan,
  waliKelas,
  guruMapel,
  siswaInti,
  siswa,
}

extension TeacherAttendanceUserRoleX on TeacherAttendanceUserRole {
  bool get canAccess =>
      this == TeacherAttendanceUserRole.admin ||
      this == TeacherAttendanceUserRole.wakaKurikulum;

  String get badgeLabel {
    switch (this) {
      case TeacherAttendanceUserRole.admin:
        return 'Admin';
      case TeacherAttendanceUserRole.wakaKurikulum:
        return 'Waka Kurikulum';
      case TeacherAttendanceUserRole.wakaKesiswaan:
        return 'Waka Kesiswaan';
      case TeacherAttendanceUserRole.waliKelas:
        return 'Wali Kelas';
      case TeacherAttendanceUserRole.guruMapel:
        return 'Guru Mapel';
      case TeacherAttendanceUserRole.siswaInti:
        return 'Siswa Inti';
      case TeacherAttendanceUserRole.siswa:
        return 'Siswa';
    }
  }

  String get displaySubtitle {
    switch (this) {
      case TeacherAttendanceUserRole.admin:
        return 'Admin';
      case TeacherAttendanceUserRole.wakaKurikulum:
        return 'Wakil Kepala Kurikulum';
      case TeacherAttendanceUserRole.wakaKesiswaan:
        return 'Wakil Kepala Kesiswaan';
      case TeacherAttendanceUserRole.waliKelas:
        return 'Wali Kelas';
      case TeacherAttendanceUserRole.guruMapel:
        return 'Guru Mata Pelajaran';
      case TeacherAttendanceUserRole.siswaInti:
        return 'Pengurus Kelas';
      case TeacherAttendanceUserRole.siswa:
        return 'Siswa';
    }
  }
}

/// Status kehadiran guru pada jadwal mengajar.
enum TeacherAttendanceStatus {
  hadir,
  guruPengganti,
  tidakHadir,
  belumTercatat,
}

extension TeacherAttendanceStatusX on TeacherAttendanceStatus {
  String get label {
    switch (this) {
      case TeacherAttendanceStatus.hadir:
        return 'Hadir';
      case TeacherAttendanceStatus.guruPengganti:
        return 'Guru Pengganti';
      case TeacherAttendanceStatus.tidakHadir:
        return 'Tidak Hadir';
      case TeacherAttendanceStatus.belumTercatat:
        return 'Belum Tercatat';
    }
  }

  String get apiValue {
    switch (this) {
      case TeacherAttendanceStatus.hadir:
        return 'hadir';
      case TeacherAttendanceStatus.guruPengganti:
        return 'guru_pengganti';
      case TeacherAttendanceStatus.tidakHadir:
        return 'tidak_hadir';
      case TeacherAttendanceStatus.belumTercatat:
        return 'belum_tercatat';
    }
  }
}

/// Kode error terstruktur sesuai PRD Epic 6 Halaman 3.
enum TeacherAttendanceErrorCode {
  invalidDateRange,
  staleData,
  reasonRequired,
  invalidConfirmedTeacher,
  alreadyRecorded,
  emptyExport,
  notFound,
  forbidden,
  generic,
}

class TeacherAttendanceException implements Exception {
  final String message;
  final TeacherAttendanceErrorCode code;

  const TeacherAttendanceException(
    this.message, {
    this.code = TeacherAttendanceErrorCode.generic,
  });

  @override
  String toString() => message;
}

class TeacherOption {
  final String id;
  final String name;
  final String initials;
  final bool isActive;

  const TeacherOption({
    required this.id,
    required this.name,
    required this.initials,
    this.isActive = true,
  });
}

class TeacherAttendanceRow {
  final int scheduleId;
  final int? attendanceId;
  final DateTime date;
  final String timeRange;
  final String periodLabel;
  final String className;
  final String subjectName;
  final TeacherOption scheduledTeacher;
  final TeacherOption? confirmedTeacher;
  final TeacherAttendanceStatus status;
  final bool isSelfConfirmed;
  final String? notes;
  final String? correctionReason;
  final String? confirmationMethod;
  final DateTime updatedAt;

  const TeacherAttendanceRow({
    required this.scheduleId,
    this.attendanceId,
    required this.date,
    required this.timeRange,
    required this.periodLabel,
    required this.className,
    required this.subjectName,
    required this.scheduledTeacher,
    this.confirmedTeacher,
    required this.status,
    this.isSelfConfirmed = false,
    this.notes,
    this.correctionReason,
    this.confirmationMethod,
    required this.updatedAt,
  });

  bool get hasRecord => attendanceId != null;

  bool get isSubstituteDifferent =>
      confirmedTeacher != null && confirmedTeacher!.id != scheduledTeacher.id;

  bool get hideConfirmedTeacher =>
      status == TeacherAttendanceStatus.belumTercatat ||
      status == TeacherAttendanceStatus.tidakHadir ||
      confirmedTeacher == null;

  TeacherAttendanceRow copyWith({
    int? attendanceId,
    TeacherOption? confirmedTeacher,
    bool clearConfirmedTeacher = false,
    TeacherAttendanceStatus? status,
    bool? isSelfConfirmed,
    String? notes,
    bool clearNotes = false,
    String? correctionReason,
    String? confirmationMethod,
    DateTime? updatedAt,
  }) {
    return TeacherAttendanceRow(
      scheduleId: scheduleId,
      attendanceId: attendanceId ?? this.attendanceId,
      date: date,
      timeRange: timeRange,
      periodLabel: periodLabel,
      className: className,
      subjectName: subjectName,
      scheduledTeacher: scheduledTeacher,
      confirmedTeacher: clearConfirmedTeacher
          ? null
          : (confirmedTeacher ?? this.confirmedTeacher),
      status: status ?? this.status,
      isSelfConfirmed: isSelfConfirmed ?? this.isSelfConfirmed,
      notes: clearNotes ? null : (notes ?? this.notes),
      correctionReason: correctionReason ?? this.correctionReason,
      confirmationMethod: confirmationMethod ?? this.confirmationMethod,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}

class TeacherAttendanceQueryResult {
  final List<TeacherAttendanceRow> rows;
  final int totalFilteredCount;
  final int totalScheduleCount;
  final int page;
  final int perPage;
  final List<TeacherOption> availableTeachers;
  final List<String> availableClasses;

  const TeacherAttendanceQueryResult({
    required this.rows,
    required this.totalFilteredCount,
    required this.totalScheduleCount,
    required this.page,
    required this.perPage,
    required this.availableTeachers,
    required this.availableClasses,
  });

  int get totalPages =>
      totalFilteredCount == 0 ? 1 : ((totalFilteredCount - 1) ~/ perPage) + 1;
}

/// Baris pratinjau / konten berkas `.xlsx` hasil export rekap kehadiran guru (PRD Section 5).
class TeacherAttendanceExportRow {
  final String dateLabel;
  final String timeRange;
  final String className;
  final String subjectName;
  final String scheduledTeacherName;
  final String confirmedTeacherName;
  final String statusLabel;
  final bool isSelfConfirmed;

  /// Kolom wajib `.xlsx` sesuai PRD: `"Ya"` / `"Tidak"`.
  final String konfirmasiMandiri;

  /// Nilai metode konfirmasi (`qr_scan` / `kode_cadangan` / `manual_correction` / `-`).
  final String confirmationMethod;
  final String notes;
  final String correctionReason;

  const TeacherAttendanceExportRow({
    required this.dateLabel,
    required this.timeRange,
    required this.className,
    required this.subjectName,
    required this.scheduledTeacherName,
    required this.confirmedTeacherName,
    required this.statusLabel,
    required this.isSelfConfirmed,
    required this.konfirmasiMandiri,
    required this.confirmationMethod,
    required this.notes,
    required this.correctionReason,
  });

  static List<String> get xlsxColumns => const [
        'Tanggal',
        'Jam',
        'Kelas',
        'Mata Pelajaran',
        'Guru Terjadwal',
        'Guru Terkonfirmasi',
        'Status',
        'Konfirmasi Mandiri',
        'Metode Konfirmasi',
        'Keterangan',
        'Alasan Koreksi',
      ];
}

class TeacherAttendanceExportSummary {
  final int totalSessions;
  final int hadirCount;
  final int substituteCount;
  final int absentCount;
  final int unrecordedCount;
  final int selfConfirmedCount;

  const TeacherAttendanceExportSummary({
    required this.totalSessions,
    required this.hadirCount,
    required this.substituteCount,
    required this.absentCount,
    required this.unrecordedCount,
    required this.selfConfirmedCount,
  });

  double _pct(int count) =>
      totalSessions == 0 ? 0 : (count / totalSessions) * 100;

  double get hadirPct => _pct(hadirCount);
  double get substitutePct => _pct(substituteCount);
  double get absentPct => _pct(absentCount);
}

class TeacherAttendanceExportJobEvent {
  final String jobId;
  final String scope;
  final String notificationCode; // EXPORT_COMPLETED / EXPORT_FAILED
  final String message;
  final String? downloadFileName;

  const TeacherAttendanceExportJobEvent({
    required this.jobId,
    this.scope = 'teacher_attendance',
    required this.notificationCode,
    required this.message,
    this.downloadFileName,
  });

  bool get isCompleted => notificationCode == 'EXPORT_COMPLETED';
  bool get isFailed => notificationCode == 'EXPORT_FAILED';
}

class TeacherAttendanceExportResult {
  final String fileName;
  final List<TeacherAttendanceExportRow> rows;
  final TeacherAttendanceExportSummary summary;
  final bool isAsyncJob;
  final String? jobId;
  final String? asyncToastMessage;
  final Future<TeacherAttendanceExportJobEvent>? jobCompletionFuture;

  const TeacherAttendanceExportResult({
    required this.fileName,
    required this.rows,
    required this.summary,
    this.isAsyncJob = false,
    this.jobId,
    this.asyncToastMessage,
    this.jobCompletionFuture,
  });
}

abstract class TeacherAttendanceApiService {
  Future<TeacherAttendanceQueryResult> getTeacherAttendance({
    required DateTime startDate,
    required DateTime endDate,
    String? teacherIdFilter,
    String? classFilter,
    TeacherAttendanceStatus? statusFilter,
    bool onlySelfConfirmed = false,
    String search = '',
    int page = 1,
    int perPage = 5,
    required TeacherAttendanceUserRole role,
  });

  /// Export Excel `.xlsx` mengikuti filter aktif tabel / halaman Rekap (F6.5 + Epic 11/12).
  Future<TeacherAttendanceExportResult> exportTeacherAttendanceExcel({
    required DateTime startDate,
    required DateTime endDate,
    String? teacherIdFilter,
    String? classFilter,
    TeacherAttendanceStatus? statusFilter,
    bool onlySelfConfirmed = false,
    String search = '',
    bool forceAsyncJob = false,
    required TeacherAttendanceUserRole role,
  });

  /// `teacher_attendance.annotate` (inline edit keterangan tanpa modal).
  Future<TeacherAttendanceRow> annotateNote({
    required int scheduleId,
    int? attendanceId,
    required String notes,
    required DateTime expectedUpdatedAt,
    required TeacherAttendanceUserRole role,
  });

  /// `POST /teacher-attendance/manual` (`confirmation_method = 'manual_correction'`).
  Future<TeacherAttendanceRow> recordManualAttendance({
    required int scheduleId,
    required TeacherAttendanceStatus status,
    String? confirmedTeacherId,
    required String correctionReason,
    required TeacherAttendanceUserRole role,
  });

  /// `PATCH /teacher-attendance/{id}/correct` (koreksi baris yang sudah tercatat).
  Future<TeacherAttendanceRow> correctAttendanceStatus({
    required int attendanceId,
    required TeacherAttendanceStatus status,
    String? confirmedTeacherId,
    required String correctionReason,
    required DateTime expectedUpdatedAt,
    required TeacherAttendanceUserRole role,
  });
}

String formatIndoDateCompact(DateTime date) {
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
  return '${date.day} ${months[date.month]} ${date.year}';
}

String formatDmySlash(DateTime date) {
  final d = date.day.toString().padLeft(2, '0');
  final m = date.month.toString().padLeft(2, '0');
  return '$d/$m/${date.year}';
}

/// Implementasi dummy backend-ready untuk Halaman Kelola Kehadiran Guru (Epic 6).
class DummyTeacherAttendanceApiService implements TeacherAttendanceApiService {
  DummyTeacherAttendanceApiService({
    this.simulatedDelay = const Duration(milliseconds: 220),
    DateTime? todayReference,
    List<TeacherAttendanceRow>? initialRows,
  })  : todayReference = todayReference ?? defaultToday,
        _rows = List<TeacherAttendanceRow>.from(
          initialRows ?? _buildSeedRows(todayReference ?? defaultToday),
        );

  static final DateTime defaultToday = DateTime(2024, 10, 16);
  static final DummyTeacherAttendanceApiService shared =
      DummyTeacherAttendanceApiService();

  final Duration simulatedDelay;
  final DateTime todayReference;
  final List<TeacherAttendanceRow> _rows;

  /// Hook simulasi untuk testing / demo kondisi race-condition & error PRD.
  bool simulateNextFetchError = false;
  bool simulateNextExportJobFailure = false;
  final Set<int> _staleScheduleIds = {};
  final Set<int> _alreadyRecordedScheduleIds = {};
  final Set<int> _deletedAttendanceIds = {};

  void simulateConcurrentEditForSchedule(int scheduleId) {
    _staleScheduleIds.add(scheduleId);
  }

  void simulateConcurrentManualAlreadyRecorded(int scheduleId) {
    _alreadyRecordedScheduleIds.add(scheduleId);
  }

  void simulateDeletedAttendance(int attendanceId) {
    _deletedAttendanceIds.add(attendanceId);
  }

  static const TeacherOption _endang = TeacherOption(
    id: 't_endang',
    name: 'Dra. Endang Sri M.Pd',
    initials: 'ES',
  );
  static const TeacherOption _suryanto = TeacherOption(
    id: 't_suryanto',
    name: 'Drs. H. Suryanto, M.M',
    initials: 'HS',
  );
  static const TeacherOption _budi = TeacherOption(
    id: 't_budi',
    name: 'Budi Santoso, M.Kom',
    initials: 'BS',
  );
  static const TeacherOption _ratna = TeacherOption(
    id: 't_ratna',
    name: 'Ratna Dewi, S.Pd',
    initials: 'RD',
  );
  static const TeacherOption _ridwan = TeacherOption(
    id: 't_ridwan',
    name: 'M. Ridwan, M.Kom',
    initials: 'MR',
  );
  static const TeacherOption _siti = TeacherOption(
    id: 't_siti',
    name: 'Siti Aminah, S.Pd',
    initials: 'SA',
  );
  static const TeacherOption _nuraeni = TeacherOption(
    id: 't_nuraeni',
    name: 'Nuraeni, S.Pd',
    initials: 'NU',
  );
  static const TeacherOption _agus = TeacherOption(
    id: 't_agus',
    name: 'Agus Salim, S.Kom',
    initials: 'AS',
  );
  static const TeacherOption _dewi = TeacherOption(
    id: 't_dewi',
    name: 'Dewi Lestari, S.Pd',
    initials: 'DL',
  );
  static const TeacherOption _hendro = TeacherOption(
    id: 't_hendro',
    name: 'Hendro Wijaya, S.T',
    initials: 'HW',
  );

  static const List<TeacherOption> seedTeachers = [
    _endang,
    _suryanto,
    _budi,
    _ratna,
    _ridwan,
    _siti,
    _nuraeni,
    _agus,
    _dewi,
    _hendro,
  ];

  static const List<String> seedClasses = [
    'X RPL 1',
    'X RPL 2',
    'X MT 2',
    'XI TKJ 2',
    'XI RPL 1',
    'XII RPL 1',
    'XII TKJ 1',
  ];

  static String? validateDateRange(DateTime start, DateTime end) {
    final s = DateTime(start.year, start.month, start.day);
    final e = DateTime(end.year, end.month, end.day);
    if (e.isBefore(s)) {
      return 'Rentang tanggal tidak valid';
    }
    return null;
  }

  static List<TeacherAttendanceRow> _buildSeedRows(DateTime today) {
    final ts = DateTime(today.year, today.month, today.day, 8, 0);
    return [
      TeacherAttendanceRow(
        scheduleId: 101,
        attendanceId: 1,
        date: today,
        timeRange: '07:15 - 08:45',
        periodLabel: 'Jam 1–2',
        className: 'X RPL 1',
        subjectName: 'Bahasa Indonesia',
        scheduledTeacher: _endang,
        confirmedTeacher: _endang,
        status: TeacherAttendanceStatus.hadir,
        notes: 'Hadir tepat waktu',
        confirmationMethod: 'qr_scan',
        updatedAt: ts,
      ),
      TeacherAttendanceRow(
        scheduleId: 102,
        attendanceId: 2,
        date: today,
        timeRange: '07:15 - 08:45',
        periodLabel: 'Jam 1–2',
        className: 'XI TKJ 2',
        subjectName: 'Bahasa Inggris',
        scheduledTeacher: _suryanto,
        confirmedTeacher: _budi,
        status: TeacherAttendanceStatus.guruPengganti,
        notes: 'Menggantikan sakit',
        correctionReason: 'Guru terjadwal sakit, digantikan guru piket',
        confirmationMethod: 'manual_correction',
        updatedAt: ts,
      ),
      TeacherAttendanceRow(
        scheduleId: 103,
        attendanceId: 3,
        date: today,
        timeRange: '08:45 - 10:15',
        periodLabel: 'Jam 3–4',
        className: 'XII RPL 1',
        subjectName: 'Pemrograman Web',
        scheduledTeacher: _ratna,
        confirmedTeacher: _ratna,
        status: TeacherAttendanceStatus.hadir,
        notes: 'Sesuai silabus',
        confirmationMethod: 'qr_scan',
        updatedAt: ts,
      ),
      TeacherAttendanceRow(
        scheduleId: 104,
        attendanceId: 4,
        date: today,
        timeRange: '08:45 - 10:15',
        periodLabel: 'Jam 3–4',
        className: 'X MT 2',
        subjectName: 'Bahasa Indonesia',
        scheduledTeacher: _ridwan,
        confirmedTeacher: null,
        status: TeacherAttendanceStatus.tidakHadir,
        notes: 'Izin dinas luar',
        correctionReason: 'Penyesuaian status izin dinas luar',
        confirmationMethod: 'manual_correction',
        updatedAt: ts,
      ),
      TeacherAttendanceRow(
        scheduleId: 105,
        attendanceId: 5,
        date: today,
        timeRange: '10:30 - 12:00',
        periodLabel: 'Jam 5–6',
        className: 'XII TKJ 1',
        subjectName: 'Bahasa Inggris',
        scheduledTeacher: _siti,
        confirmedTeacher: _nuraeni,
        status: TeacherAttendanceStatus.guruPengganti,
        notes: 'Tugas modul bab 4',
        confirmationMethod: 'kode_cadangan',
        updatedAt: ts,
      ),
      // Baris ke-6: Konfirmasi Mandiri (is_self_confirmed = true) untuk audit PRD
      TeacherAttendanceRow(
        scheduleId: 106,
        attendanceId: 6,
        date: today,
        timeRange: '10:30 - 12:00',
        periodLabel: 'Jam 5–6',
        className: 'XI RPL 1',
        subjectName: 'Basis Data',
        scheduledTeacher: _agus,
        confirmedTeacher: _agus,
        status: TeacherAttendanceStatus.hadir,
        isSelfConfirmed: true,
        notes: 'Konfirmasi mandiri oleh guru mapel',
        confirmationMethod: 'kode_cadangan',
        updatedAt: ts,
      ),
      // Baris ke-7: Belum Tercatat (belum ada baris teacher_attendances -> tombol Catat Manual)
      TeacherAttendanceRow(
        scheduleId: 107,
        attendanceId: null,
        date: today,
        timeRange: '12:30 - 14:00',
        periodLabel: 'Jam 7–8',
        className: 'X RPL 2',
        subjectName: 'Matematika',
        scheduledTeacher: _dewi,
        confirmedTeacher: null,
        status: TeacherAttendanceStatus.belumTercatat,
        notes: null,
        confirmationMethod: null,
        updatedAt: ts,
      ),
      // Baris ke-8..12 untuk pagination
      TeacherAttendanceRow(
        scheduleId: 108,
        attendanceId: 8,
        date: today,
        timeRange: '12:30 - 14:00',
        periodLabel: 'Jam 7–8',
        className: 'XI TKJ 2',
        subjectName: 'Jaringan Dasar',
        scheduledTeacher: _hendro,
        confirmedTeacher: _hendro,
        status: TeacherAttendanceStatus.hadir,
        isSelfConfirmed: true,
        notes: 'Praktikum lab jaringan',
        confirmationMethod: 'kode_cadangan',
        updatedAt: ts,
      ),
      TeacherAttendanceRow(
        scheduleId: 109,
        attendanceId: null,
        date: today,
        timeRange: '14:00 - 15:30',
        periodLabel: 'Jam 9–10',
        className: 'X RPL 1',
        subjectName: 'Desain Grafis',
        scheduledTeacher: _budi,
        confirmedTeacher: null,
        status: TeacherAttendanceStatus.belumTercatat,
        notes: null,
        confirmationMethod: null,
        updatedAt: ts,
      ),
      TeacherAttendanceRow(
        scheduleId: 110,
        attendanceId: 10,
        date: today.subtract(const Duration(days: 1)),
        timeRange: '07:15 - 08:45',
        periodLabel: 'Jam 1–2',
        className: 'XII RPL 1',
        subjectName: 'Pemrograman Web',
        scheduledTeacher: _ratna,
        confirmedTeacher: _ratna,
        status: TeacherAttendanceStatus.hadir,
        notes: 'Review proyek akhir',
        confirmationMethod: 'qr_scan',
        updatedAt: ts,
      ),
    ];
  }

  void _ensureAccess(TeacherAttendanceUserRole role) {
    if (!role.canAccess) {
      throw const TeacherAttendanceException(
        'Tidak Punya Akses',
        code: TeacherAttendanceErrorCode.forbidden,
      );
    }
  }

  TeacherOption? _resolveConfirmedTeacher({
    required TeacherAttendanceRow row,
    required TeacherAttendanceStatus status,
    String? confirmedTeacherId,
  }) {
    if (status == TeacherAttendanceStatus.belumTercatat) {
      throw const TeacherAttendanceException(
        'Kombinasi status dan guru terkonfirmasi tidak valid',
        code: TeacherAttendanceErrorCode.invalidConfirmedTeacher,
      );
    }

    if (status == TeacherAttendanceStatus.hadir) {
      if (confirmedTeacherId != row.scheduledTeacher.id) {
        throw const TeacherAttendanceException(
          'Kombinasi status dan guru terkonfirmasi tidak valid',
          code: TeacherAttendanceErrorCode.invalidConfirmedTeacher,
        );
      }
      return row.scheduledTeacher;
    }

    if (status == TeacherAttendanceStatus.tidakHadir) {
      if (confirmedTeacherId != null && confirmedTeacherId.isNotEmpty) {
        throw const TeacherAttendanceException(
          'Kombinasi status dan guru terkonfirmasi tidak valid',
          code: TeacherAttendanceErrorCode.invalidConfirmedTeacher,
        );
      }
      return null;
    }

    // Status == guruPengganti
    if (confirmedTeacherId == null ||
        confirmedTeacherId.isEmpty ||
        confirmedTeacherId == row.scheduledTeacher.id) {
      throw const TeacherAttendanceException(
        'Pilih guru pengganti yang berbeda dari guru terjadwal',
        code: TeacherAttendanceErrorCode.invalidConfirmedTeacher,
      );
    }

    final match = seedTeachers.where(
      (t) =>
          t.id == confirmedTeacherId &&
          t.isActive &&
          t.id != row.scheduledTeacher.id,
    );
    if (match.isEmpty) {
      throw const TeacherAttendanceException(
        'Kombinasi status dan guru terkonfirmasi tidak valid',
        code: TeacherAttendanceErrorCode.invalidConfirmedTeacher,
      );
    }
    return match.first;
  }

  @override
  Future<TeacherAttendanceQueryResult> getTeacherAttendance({
    required DateTime startDate,
    required DateTime endDate,
    String? teacherIdFilter,
    String? classFilter,
    TeacherAttendanceStatus? statusFilter,
    bool onlySelfConfirmed = false,
    String search = '',
    int page = 1,
    int perPage = 5,
    required TeacherAttendanceUserRole role,
  }) async {
    if (simulatedDelay > Duration.zero) {
      await Future.delayed(simulatedDelay);
    }
    _ensureAccess(role);

    if (simulateNextFetchError) {
      simulateNextFetchError = false;
      throw const TeacherAttendanceException(
        'Terjadi kesalahan saat mengambil data jadwal kehadiran guru. Silakan periksa koneksi Anda dan coba lagi.',
      );
    }

    final rangeError = validateDateRange(startDate, endDate);
    if (rangeError != null) {
      throw TeacherAttendanceException(
        rangeError,
        code: TeacherAttendanceErrorCode.invalidDateRange,
      );
    }

    final filtered = _filterRows(
      startDate: startDate,
      endDate: endDate,
      teacherIdFilter: teacherIdFilter,
      classFilter: classFilter,
      statusFilter: statusFilter,
      onlySelfConfirmed: onlySelfConfirmed,
      search: search,
    );

    final safePerPage = perPage <= 0 ? 5 : perPage;
    final totalFiltered = filtered.length;
    final totalPages =
        totalFiltered == 0 ? 1 : ((totalFiltered - 1) ~/ safePerPage) + 1;
    final safePage = page.clamp(1, totalPages);
    final startIdx = (safePage - 1) * safePerPage;
    final pagedRows = totalFiltered == 0
        ? const <TeacherAttendanceRow>[]
        : filtered.sublist(
            startIdx,
            (startIdx + safePerPage).clamp(0, totalFiltered),
          );

    return TeacherAttendanceQueryResult(
      rows: pagedRows,
      totalFilteredCount: totalFiltered,
      totalScheduleCount: _rows.length,
      page: safePage,
      perPage: safePerPage,
      availableTeachers: seedTeachers,
      availableClasses: seedClasses,
    );
  }

  List<TeacherAttendanceRow> _filterRows({
    required DateTime startDate,
    required DateTime endDate,
    String? teacherIdFilter,
    String? classFilter,
    TeacherAttendanceStatus? statusFilter,
    bool onlySelfConfirmed = false,
    String search = '',
  }) {
    final sDate = DateTime(startDate.year, startDate.month, startDate.day);
    final eDate = DateTime(endDate.year, endDate.month, endDate.day);
    final q = search.trim().toLowerCase();

    return _rows.where((row) {
      final d = DateTime(row.date.year, row.date.month, row.date.day);
      if (d.isBefore(sDate) || d.isAfter(eDate)) return false;

      if (teacherIdFilter != null &&
          teacherIdFilter.isNotEmpty &&
          row.scheduledTeacher.id != teacherIdFilter &&
          row.confirmedTeacher?.id != teacherIdFilter) {
        return false;
      }

      if (classFilter != null &&
          classFilter.isNotEmpty &&
          row.className != classFilter) {
        return false;
      }

      if (statusFilter != null && row.status != statusFilter) {
        return false;
      }

      if (onlySelfConfirmed && !row.isSelfConfirmed) {
        return false;
      }

      if (q.isNotEmpty) {
        final matches = row.scheduledTeacher.name.toLowerCase().contains(q) ||
            (row.confirmedTeacher?.name.toLowerCase().contains(q) ?? false) ||
            row.subjectName.toLowerCase().contains(q) ||
            row.className.toLowerCase().contains(q) ||
            (row.notes?.toLowerCase().contains(q) ?? false);
        if (!matches) return false;
      }

      return true;
    }).toList();
  }

  static TeacherAttendanceExportSummary buildSummary(
    List<TeacherAttendanceRow> rows,
  ) {
    return TeacherAttendanceExportSummary(
      totalSessions: rows.length,
      hadirCount:
          rows.where((r) => r.status == TeacherAttendanceStatus.hadir).length,
      substituteCount: rows
          .where((r) => r.status == TeacherAttendanceStatus.guruPengganti)
          .length,
      absentCount: rows
          .where((r) => r.status == TeacherAttendanceStatus.tidakHadir)
          .length,
      unrecordedCount: rows
          .where((r) => r.status == TeacherAttendanceStatus.belumTercatat)
          .length,
      selfConfirmedCount: rows.where((r) => r.isSelfConfirmed).length,
    );
  }

  @override
  Future<TeacherAttendanceExportResult> exportTeacherAttendanceExcel({
    required DateTime startDate,
    required DateTime endDate,
    String? teacherIdFilter,
    String? classFilter,
    TeacherAttendanceStatus? statusFilter,
    bool onlySelfConfirmed = false,
    String search = '',
    bool forceAsyncJob = false,
    required TeacherAttendanceUserRole role,
  }) async {
    if (simulatedDelay > Duration.zero) {
      await Future.delayed(simulatedDelay);
    }
    if (!role.canAccess) {
      throw const TeacherAttendanceException(
        'Tidak punya akses',
        code: TeacherAttendanceErrorCode.forbidden,
      );
    }

    final rangeError = validateDateRange(startDate, endDate);
    if (rangeError != null) {
      throw TeacherAttendanceException(
        rangeError,
        code: TeacherAttendanceErrorCode.invalidDateRange,
      );
    }

    final filtered = _filterRows(
      startDate: startDate,
      endDate: endDate,
      teacherIdFilter: teacherIdFilter,
      classFilter: classFilter,
      statusFilter: statusFilter,
      onlySelfConfirmed: onlySelfConfirmed,
      search: search,
    );

    if (filtered.isEmpty) {
      throw const TeacherAttendanceException(
        'Tidak ada data pada rentang ini untuk diekspor',
        code: TeacherAttendanceErrorCode.emptyExport,
      );
    }

    final exportedRows = filtered
        .map(
          (r) => TeacherAttendanceExportRow(
            dateLabel: formatIndoDateCompact(r.date),
            timeRange: r.timeRange,
            className: r.className,
            subjectName: r.subjectName,
            scheduledTeacherName: r.scheduledTeacher.name,
            confirmedTeacherName:
                r.hideConfirmedTeacher ? '-' : r.confirmedTeacher!.name,
            statusLabel: r.status.label,
            isSelfConfirmed: r.isSelfConfirmed,
            konfirmasiMandiri: r.isSelfConfirmed ? 'Ya' : 'Tidak',
            confirmationMethod: r.confirmationMethod ?? '-',
            notes: r.notes?.trim().isNotEmpty == true ? r.notes!.trim() : '-',
            correctionReason: r.correctionReason?.trim().isNotEmpty == true
                ? r.correctionReason!.trim()
                : '-',
          ),
        )
        .toList();

    final summary = buildSummary(filtered);
    final fileName =
        'rekap_kehadiran_guru_${startDate.year}${startDate.month.toString().padLeft(2, '0')}${startDate.day.toString().padLeft(2, '0')}.xlsx';
    final isLargeRange =
        forceAsyncJob || endDate.difference(startDate).inDays >= 90;

    if (isLargeRange) {
      final shouldFail = simulateNextExportJobFailure;
      simulateNextExportJobFailure = false;
      const jobId = 'export_job_teacher_attendance_01';
      final completionFuture = Future<TeacherAttendanceExportJobEvent>.delayed(
        simulatedDelay > Duration.zero
            ? simulatedDelay
            : const Duration(milliseconds: 50),
        () => shouldFail
            ? const TeacherAttendanceExportJobEvent(
                jobId: jobId,
                notificationCode: 'EXPORT_FAILED',
                message: 'Proses export gagal. Silakan coba kembali.',
              )
            : TeacherAttendanceExportJobEvent(
                jobId: jobId,
                notificationCode: 'EXPORT_COMPLETED',
                downloadFileName: fileName,
                message: 'File $fileName siap diunduh.',
              ),
      );

      return TeacherAttendanceExportResult(
        fileName: fileName,
        rows: exportedRows,
        summary: summary,
        isAsyncJob: true,
        jobId: jobId,
        asyncToastMessage:
            'Sedang memproses export, Anda akan menerima notifikasi begitu selesai',
        jobCompletionFuture: completionFuture,
      );
    }

    return TeacherAttendanceExportResult(
      fileName: fileName,
      rows: exportedRows,
      summary: summary,
    );
  }

  @override
  Future<TeacherAttendanceRow> annotateNote({
    required int scheduleId,
    int? attendanceId,
    required String notes,
    required DateTime expectedUpdatedAt,
    required TeacherAttendanceUserRole role,
  }) async {
    if (simulatedDelay > Duration.zero) {
      await Future.delayed(simulatedDelay);
    }
    _ensureAccess(role);

    if (attendanceId != null && _deletedAttendanceIds.contains(attendanceId)) {
      throw const TeacherAttendanceException(
        'Data tidak ditemukan',
        code: TeacherAttendanceErrorCode.notFound,
      );
    }

    final idx = _rows.indexWhere((r) => r.scheduleId == scheduleId);
    if (idx == -1) {
      throw const TeacherAttendanceException(
        'Data tidak ditemukan',
        code: TeacherAttendanceErrorCode.notFound,
      );
    }

    final current = _rows[idx];
    if (_staleScheduleIds.remove(scheduleId) ||
        !current.updatedAt.isAtSameMomentAs(expectedUpdatedAt)) {
      throw const TeacherAttendanceException(
        'Data telah diubah pihak lain, muat ulang halaman',
        code: TeacherAttendanceErrorCode.staleData,
      );
    }

    final trimmed = notes.trim();
    final updated = current.copyWith(
      notes: trimmed.isEmpty ? null : trimmed,
      clearNotes: trimmed.isEmpty,
      updatedAt: DateTime.now(),
    );
    _rows[idx] = updated;
    return updated;
  }

  @override
  Future<TeacherAttendanceRow> recordManualAttendance({
    required int scheduleId,
    required TeacherAttendanceStatus status,
    String? confirmedTeacherId,
    required String correctionReason,
    required TeacherAttendanceUserRole role,
  }) async {
    if (simulatedDelay > Duration.zero) {
      await Future.delayed(simulatedDelay);
    }
    _ensureAccess(role);

    if (correctionReason.trim().isEmpty) {
      throw const TeacherAttendanceException(
        'Alasan koreksi wajib diisi',
        code: TeacherAttendanceErrorCode.reasonRequired,
      );
    }

    final idx = _rows.indexWhere((r) => r.scheduleId == scheduleId);
    if (idx == -1) {
      throw const TeacherAttendanceException(
        'Data tidak ditemukan',
        code: TeacherAttendanceErrorCode.notFound,
      );
    }

    final current = _rows[idx];
    if (_alreadyRecordedScheduleIds.remove(scheduleId) || current.hasRecord) {
      throw const TeacherAttendanceException(
        'Kehadiran jadwal ini baru saja tercatat. Muat ulang halaman untuk melakukan koreksi.',
        code: TeacherAttendanceErrorCode.alreadyRecorded,
      );
    }

    final confirmed = _resolveConfirmedTeacher(
      row: current,
      status: status,
      confirmedTeacherId: confirmedTeacherId,
    );

    final nextId = (_rows
                .map((r) => r.attendanceId ?? 0)
                .fold<int>(0, (a, b) => a > b ? a : b)) +
        1;
    final updated = current.copyWith(
      attendanceId: nextId,
      status: status,
      confirmedTeacher: confirmed,
      clearConfirmedTeacher: confirmed == null,
      isSelfConfirmed: false,
      correctionReason: correctionReason.trim(),
      confirmationMethod: 'manual_correction',
      updatedAt: DateTime.now(),
    );
    _rows[idx] = updated;
    return updated;
  }

  @override
  Future<TeacherAttendanceRow> correctAttendanceStatus({
    required int attendanceId,
    required TeacherAttendanceStatus status,
    String? confirmedTeacherId,
    required String correctionReason,
    required DateTime expectedUpdatedAt,
    required TeacherAttendanceUserRole role,
  }) async {
    if (simulatedDelay > Duration.zero) {
      await Future.delayed(simulatedDelay);
    }
    _ensureAccess(role);

    if (correctionReason.trim().isEmpty) {
      throw const TeacherAttendanceException(
        'Alasan koreksi wajib diisi',
        code: TeacherAttendanceErrorCode.reasonRequired,
      );
    }

    if (_deletedAttendanceIds.contains(attendanceId)) {
      throw const TeacherAttendanceException(
        'Data tidak ditemukan',
        code: TeacherAttendanceErrorCode.notFound,
      );
    }

    final idx = _rows.indexWhere((r) => r.attendanceId == attendanceId);
    if (idx == -1) {
      throw const TeacherAttendanceException(
        'Data tidak ditemukan',
        code: TeacherAttendanceErrorCode.notFound,
      );
    }

    final current = _rows[idx];
    if (_staleScheduleIds.remove(current.scheduleId) ||
        !current.updatedAt.isAtSameMomentAs(expectedUpdatedAt)) {
      throw const TeacherAttendanceException(
        'Data telah diubah pihak lain, muat ulang halaman',
        code: TeacherAttendanceErrorCode.staleData,
      );
    }

    final confirmed = _resolveConfirmedTeacher(
      row: current,
      status: status,
      confirmedTeacherId: confirmedTeacherId,
    );

    final updated = current.copyWith(
      status: status,
      confirmedTeacher: confirmed,
      clearConfirmedTeacher: confirmed == null,
      isSelfConfirmed: false,
      correctionReason: correctionReason.trim(),
      confirmationMethod: 'manual_correction',
      updatedAt: DateTime.now(),
    );
    _rows[idx] = updated;
    return updated;
  }
}
