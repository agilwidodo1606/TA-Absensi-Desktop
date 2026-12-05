import 'dart:async';

/// Role pengguna untuk Halaman 5: Rekap & Export Absensi (Epic 5).
enum AttendanceRecapUserRole {
  admin,
  wakaKurikulum,
  wakaKesiswaan,
  guruMapel,
  waliKelas,
  siswa,
  siswaInti,
}

extension AttendanceRecapUserRoleX on AttendanceRecapUserRole {
  /// Hanya Admin, Waka Kurikulum, Waka Kesiswaan, Guru, dan Wali Kelas yang boleh mengakses.
  /// Siswa dan Siswa Inti diarahkan ke Halaman "Tidak Punya Akses" (403).
  bool get canAccess =>
      this != AttendanceRecapUserRole.siswa &&
      this != AttendanceRecapUserRole.siswaInti;

  /// Filter kelas hanya tampil untuk role lintas kelas (PRD Halaman 5).
  bool get isCrossClassRole =>
      this == AttendanceRecapUserRole.admin ||
      this == AttendanceRecapUserRole.wakaKurikulum ||
      this == AttendanceRecapUserRole.wakaKesiswaan;

  String get badgeLabel {
    switch (this) {
      case AttendanceRecapUserRole.admin:
        return 'Admin';
      case AttendanceRecapUserRole.wakaKurikulum:
        return 'Waka Kurikulum';
      case AttendanceRecapUserRole.wakaKesiswaan:
        return 'Waka Kesiswaan';
      case AttendanceRecapUserRole.guruMapel:
        return 'Guru Mapel';
      case AttendanceRecapUserRole.waliKelas:
        return 'Wali Kelas';
      case AttendanceRecapUserRole.siswa:
        return 'Siswa';
      case AttendanceRecapUserRole.siswaInti:
        return 'Siswa Inti';
    }
  }

  String get displaySubtitle {
    switch (this) {
      case AttendanceRecapUserRole.admin:
        return 'Administrator Sistem';
      case AttendanceRecapUserRole.wakaKurikulum:
        return 'Wakil Kepala Kurikulum';
      case AttendanceRecapUserRole.wakaKesiswaan:
        return 'Wakil Kepala Kesiswaan';
      case AttendanceRecapUserRole.guruMapel:
        return 'Guru Mata Pelajaran';
      case AttendanceRecapUserRole.waliKelas:
        return 'Wali Kelas X-1';
      case AttendanceRecapUserRole.siswa:
        return 'Siswa Kelas X-1';
      case AttendanceRecapUserRole.siswaInti:
        return 'Siswa Inti Kelas X-1';
    }
  }
}

enum RecapRangePreset { mingguIni, bulanIni, customRange }

enum ExportFileFormat { excel, pdf }

extension ExportFileFormatX on ExportFileFormat {
  String get label => this == ExportFileFormat.excel ? 'Excel' : 'PDF';
  String get fileExtension =>
      this == ExportFileFormat.excel ? 'xlsx' : 'pdf';
}

/// Exception domain untuk kegagalan pengambilan data / export rekap absensi.
class AttendanceRecapException implements Exception {
  final String message;

  const AttendanceRecapException(this.message);

  @override
  String toString() => message;
}

class RecapSummaryCounts {
  final int hadir;
  final int izin;
  final int sakit;
  final int alpha;
  final int dispensasi;

  const RecapSummaryCounts({
    required this.hadir,
    required this.izin,
    required this.sakit,
    required this.alpha,
    required this.dispensasi,
  });

  int get total => hadir + izin + sakit + alpha + dispensasi;

  double _pct(int value) => total == 0 ? 0 : (value / total) * 100.0;

  double get hadirPct => _pct(hadir);
  double get izinPct => _pct(izin);
  double get sakitPct => _pct(sakit);
  double get alphaPct => _pct(alpha);
  double get dispensasiPct => _pct(dispensasi);
}

class StudentAttendanceRecapRow {
  final int studentId;
  final String studentName;
  final String nis;
  final String className;
  final int hadir;
  final int izin;
  final int sakit;
  final int alpha;
  final int dispensasi;

  const StudentAttendanceRecapRow({
    required this.studentId,
    required this.studentName,
    required this.nis,
    required this.className,
    required this.hadir,
    required this.izin,
    required this.sakit,
    required this.alpha,
    required this.dispensasi,
  });

  int get total => hadir + izin + sakit + alpha + dispensasi;

  double get attendancePercentage =>
      total == 0 ? 0 : ((hadir + dispensasi) / total) * 100.0;
}

class ClassAttendanceRecapRow {
  final String className;
  final int hadir;
  final int izin;
  final int sakit;
  final int alpha;
  final int dispensasi;

  const ClassAttendanceRecapRow({
    required this.className,
    required this.hadir,
    required this.izin,
    required this.sakit,
    required this.alpha,
    required this.dispensasi,
  });

  int get total => hadir + izin + sakit + alpha + dispensasi;

  double get attendancePercentage =>
      total == 0 ? 0 : ((hadir + dispensasi) / total) * 100.0;
}

class AttendanceRecapData {
  final DateTime startDate;
  final DateTime endDate;
  final String? selectedClass;
  final List<String> availableClasses;
  final RecapSummaryCounts summary;
  final List<StudentAttendanceRecapRow> studentRows;
  final List<ClassAttendanceRecapRow> classRows;

  const AttendanceRecapData({
    required this.startDate,
    required this.endDate,
    required this.selectedClass,
    required this.availableClasses,
    required this.summary,
    required this.studentRows,
    required this.classRows,
  });

  bool get hasData => studentRows.isNotEmpty;
}

class AttendanceExportResult {
  final bool isAsyncJob;
  final String fileName;
  final ExportFileFormat format;
  final String contentPreview;
  final String message;

  const AttendanceExportResult({
    required this.isAsyncJob,
    required this.fileName,
    required this.format,
    required this.contentPreview,
    required this.message,
  });
}

abstract class AttendanceRecapApiService {
  Future<AttendanceRecapData> getAttendanceRecap({
    required DateTime startDate,
    required DateTime endDate,
    String? classFilter,
    required AttendanceRecapUserRole role,
  });

  Future<AttendanceExportResult> exportAttendanceRecap({
    required DateTime startDate,
    required DateTime endDate,
    String? classFilter,
    required ExportFileFormat format,
    required AttendanceRecapUserRole role,
  });
}

/// Format tanggal ke DD/MM/YYYY sesuai desain & filter rekap absensi.
String formatRecapDate(DateTime date) {
  final d = date.day.toString().padLeft(2, '0');
  final m = date.month.toString().padLeft(2, '0');
  final y = date.year.toString().padLeft(4, '0');
  return '$d/$m/$y';
}

String formatRecapDateRange(DateTime start, DateTime end) =>
    '${formatRecapDate(start)} - ${formatRecapDate(end)}';

String formatRecapPercentage(double pct) {
  if (pct == 0) return '0%';
  if ((pct - pct.roundToDouble()).abs() < 0.05) {
    return '${pct.round()}%';
  }
  return '${pct.toStringAsFixed(1)}%';
}

/// Implementasi dummy backend-ready untuk Halaman 5: Rekap & Export Absensi.
class DummyAttendanceRecapApiService implements AttendanceRecapApiService {
  DummyAttendanceRecapApiService({
    this.simulatedDelay = const Duration(milliseconds: 220),
    this.asyncJobDelay = const Duration(milliseconds: 900),
  });

  static final DummyAttendanceRecapApiService shared =
      DummyAttendanceRecapApiService();

  static final DateTime defaultMonthStart = DateTime(2025, 11, 1);
  static final DateTime defaultMonthEnd = DateTime(2025, 11, 30);
  static final DateTime defaultWeekStart = DateTime(2025, 11, 24);
  static final DateTime defaultWeekEnd = DateTime(2025, 11, 30);

  /// Ambang rentang besar sesuai PRD (1 semester penuh / ~1 tahun ajaran -> async job).
  static const int largeRangeThresholdDays = 180;

  final Duration simulatedDelay;
  final Duration asyncJobDelay;

  bool simulateNextFetchError = false;
  bool simulateNextExportError = false;

  static const List<String> _allClasses = ['X-1', 'X-2', 'X-3'];

  static final List<StudentAttendanceRecapRow> _baseMonthlyStudents = [
    // X-1 -> total: 32 Hadir, 1 Izin, 1 Sakit, 0 Alpha, 1 Dispensasi (94.3% -> ~93.8%)
    const StudentAttendanceRecapRow(
      studentId: 101,
      studentName: 'Ahmad Fauzi',
      nis: '22041091',
      className: 'X-1',
      hadir: 6,
      izin: 0,
      sakit: 1,
      alpha: 0,
      dispensasi: 0,
    ),
    const StudentAttendanceRecapRow(
      studentId: 102,
      studentName: 'Siti Nurhaliza',
      nis: '22041098',
      className: 'X-1',
      hadir: 6,
      izin: 1,
      sakit: 0,
      alpha: 0,
      dispensasi: 0,
    ),
    const StudentAttendanceRecapRow(
      studentId: 103,
      studentName: 'Budi Santoso',
      nis: '22041084',
      className: 'X-1',
      hadir: 7,
      izin: 0,
      sakit: 0,
      alpha: 0,
      dispensasi: 0,
    ),
    const StudentAttendanceRecapRow(
      studentId: 104,
      studentName: 'Dewa Pratama',
      nis: '22041099',
      className: 'X-1',
      hadir: 6,
      izin: 0,
      sakit: 0,
      alpha: 0,
      dispensasi: 1,
    ),
    const StudentAttendanceRecapRow(
      studentId: 105,
      studentName: 'Rina Safitri',
      nis: '22041102',
      className: 'X-1',
      hadir: 7,
      izin: 0,
      sakit: 0,
      alpha: 0,
      dispensasi: 0,
    ),

    // X-2 -> total: 30 Hadir, 1 Izin, 2 Sakit, 1 Alpha, 0 Dispensasi
    const StudentAttendanceRecapRow(
      studentId: 201,
      studentName: 'Clara Wijaya',
      nis: '22041110',
      className: 'X-2',
      hadir: 8,
      izin: 0,
      sakit: 1,
      alpha: 0,
      dispensasi: 0,
    ),
    const StudentAttendanceRecapRow(
      studentId: 202,
      studentName: 'Dimas Saputra',
      nis: '22041112',
      className: 'X-2',
      hadir: 7,
      izin: 1,
      sakit: 0,
      alpha: 1,
      dispensasi: 0,
    ),
    const StudentAttendanceRecapRow(
      studentId: 203,
      studentName: 'Nadia Kusuma',
      nis: '22041115',
      className: 'X-2',
      hadir: 8,
      izin: 0,
      sakit: 1,
      alpha: 0,
      dispensasi: 0,
    ),
    const StudentAttendanceRecapRow(
      studentId: 204,
      studentName: 'Fajar Ramadhan',
      nis: '22041118',
      className: 'X-2',
      hadir: 7,
      izin: 0,
      sakit: 0,
      alpha: 0,
      dispensasi: 0,
    ),

    // X-3 -> total: 31 Hadir, 2 Izin, 1 Sakit, 0 Alpha, 1 Dispensasi
    const StudentAttendanceRecapRow(
      studentId: 301,
      studentName: 'Laras Putri',
      nis: '22041201',
      className: 'X-3',
      hadir: 8,
      izin: 1,
      sakit: 0,
      alpha: 0,
      dispensasi: 0,
    ),
    const StudentAttendanceRecapRow(
      studentId: 302,
      studentName: 'Reza Mahendra',
      nis: '22041204',
      className: 'X-3',
      hadir: 8,
      izin: 0,
      sakit: 1,
      alpha: 0,
      dispensasi: 0,
    ),
    const StudentAttendanceRecapRow(
      studentId: 303,
      studentName: 'Putra Pratama',
      nis: '22041207',
      className: 'X-3',
      hadir: 7,
      izin: 1,
      sakit: 0,
      alpha: 0,
      dispensasi: 1,
    ),
    const StudentAttendanceRecapRow(
      studentId: 304,
      studentName: 'Ayu Lestari',
      nis: '22041209',
      className: 'X-3',
      hadir: 8,
      izin: 0,
      sakit: 0,
      alpha: 0,
      dispensasi: 0,
    ),
  ];

  static String? validateDateRange(DateTime startDate, DateTime endDate) {
    final s = DateTime(startDate.year, startDate.month, startDate.day);
    final e = DateTime(endDate.year, endDate.month, endDate.day);
    if (e.isBefore(s)) {
      return 'Rentang tanggal tidak valid';
    }
    return null;
  }

  static bool isLargeDateRange(DateTime startDate, DateTime endDate) {
    final s = DateTime(startDate.year, startDate.month, startDate.day);
    final e = DateTime(endDate.year, endDate.month, endDate.day);
    return e.difference(s).inDays + 1 >= largeRangeThresholdDays;
  }

  @override
  Future<AttendanceRecapData> getAttendanceRecap({
    required DateTime startDate,
    required DateTime endDate,
    String? classFilter,
    required AttendanceRecapUserRole role,
  }) async {
    if (simulatedDelay > Duration.zero) {
      await Future.delayed(simulatedDelay);
    }

    if (simulateNextFetchError) {
      simulateNextFetchError = false;
      throw const AttendanceRecapException('Gagal memuat data. Coba lagi.');
    }

    final validationError = validateDateRange(startDate, endDate);
    if (validationError != null) {
      throw AttendanceRecapException(validationError);
    }

    final s = DateTime(startDate.year, startDate.month, startDate.day);
    final e = DateTime(endDate.year, endDate.month, endDate.day);

    // Simulasi periode tanpa jadwal berjalan (mis. tahun >= 2027 atau <= 2023)
    if (s.year >= 2027 || e.year <= 2023) {
      return AttendanceRecapData(
        startDate: s,
        endDate: e,
        selectedClass: classFilter,
        availableClasses: role.isCrossClassRole ? _allClasses : const ['X-1'],
        summary: const RecapSummaryCounts(
          hadir: 0,
          izin: 0,
          sakit: 0,
          alpha: 0,
          dispensasi: 0,
        ),
        studentRows: const [],
        classRows: const [],
      );
    }

    // Role non-lintas kelas (Guru / Wali Kelas) hanya melihat kelas binaannya (`X-1`)
    final effectiveClass = role.isCrossClassRole ? classFilter : 'X-1';
    final daySpan = e.difference(s).inDays + 1;
    final bool isWeekly = daySpan <= 8;
    final bool isMultiMonth = daySpan >= 60;

    final filteredStudents = _baseMonthlyStudents.where((row) {
      if (effectiveClass == null ||
          effectiveClass.isEmpty ||
          effectiveClass == 'Semua Kelas') {
        return true;
      }
      return row.className == effectiveClass;
    }).map((row) {
      if (isWeekly) {
        return StudentAttendanceRecapRow(
          studentId: row.studentId,
          studentName: row.studentName,
          nis: row.nis,
          className: row.className,
          hadir: (row.hadir / 3).ceil(),
          izin: row.izin > 0 ? 1 : 0,
          sakit: row.sakit > 0 ? 1 : 0,
          alpha: row.alpha,
          dispensasi: 0,
        );
      }
      if (isMultiMonth) {
        final factor = (daySpan / 30).round().clamp(2, 12);
        return StudentAttendanceRecapRow(
          studentId: row.studentId,
          studentName: row.studentName,
          nis: row.nis,
          className: row.className,
          hadir: row.hadir * factor,
          izin: row.izin * factor,
          sakit: row.sakit * factor,
          alpha: row.alpha * factor,
          dispensasi: row.dispensasi * factor,
        );
      }
      return row;
    }).toList();

    int totalHadir = 0;
    int totalIzin = 0;
    int totalSakit = 0;
    int totalAlpha = 0;
    int totalDispensasi = 0;

    final Map<String, List<StudentAttendanceRecapRow>> grouped = {};
    for (final row in filteredStudents) {
      totalHadir += row.hadir;
      totalIzin += row.izin;
      totalSakit += row.sakit;
      totalAlpha += row.alpha;
      totalDispensasi += row.dispensasi;
      grouped.putIfAbsent(row.className, () => []).add(row);
    }

    final classRows = grouped.entries.map((entry) {
      int h = 0, i = 0, sk = 0, a = 0, d = 0;
      for (final item in entry.value) {
        h += item.hadir;
        i += item.izin;
        sk += item.sakit;
        a += item.alpha;
        d += item.dispensasi;
      }
      return ClassAttendanceRecapRow(
        className: entry.key,
        hadir: h,
        izin: i,
        sakit: sk,
        alpha: a,
        dispensasi: d,
      );
    }).toList();

    return AttendanceRecapData(
      startDate: s,
      endDate: e,
      selectedClass: effectiveClass,
      availableClasses: role.isCrossClassRole ? _allClasses : const ['X-1'],
      summary: RecapSummaryCounts(
        hadir: totalHadir,
        izin: totalIzin,
        sakit: totalSakit,
        alpha: totalAlpha,
        dispensasi: totalDispensasi,
      ),
      studentRows: filteredStudents,
      classRows: classRows,
    );
  }

  @override
  Future<AttendanceExportResult> exportAttendanceRecap({
    required DateTime startDate,
    required DateTime endDate,
    String? classFilter,
    required ExportFileFormat format,
    required AttendanceRecapUserRole role,
  }) async {
    if (simulatedDelay > Duration.zero) {
      await Future.delayed(simulatedDelay);
    }

    if (simulateNextExportError) {
      simulateNextExportError = false;
      throw const AttendanceRecapException(
        'Gagal mengekspor laporan absensi. Silakan coba lagi.',
      );
    }

    final recap = await getAttendanceRecap(
      startDate: startDate,
      endDate: endDate,
      classFilter: classFilter,
      role: role,
    );

    if (!recap.hasData) {
      throw const AttendanceRecapException(
        'Tidak ada data untuk diekspor pada rentang ini',
      );
    }

    final buffer = StringBuffer();
    buffer.writeln('NIS,Nama Siswa,Kelas,Hadir,Izin,Sakit,Alpha,Dispensasi,Persentase');
    for (final row in recap.studentRows) {
      buffer.writeln(
        '${row.nis},"${row.studentName}",${row.className},${row.hadir},${row.izin},${row.sakit},${row.alpha},${row.dispensasi},${formatRecapPercentage(row.attendancePercentage)}',
      );
    }

    final ext = format.fileExtension;
    final classSlug = (recap.selectedClass ?? 'semua_kelas')
        .toLowerCase()
        .replaceAll(' ', '_');
    final fileName =
        'rekap_absensi_${classSlug}_${startDate.year}${startDate.month.toString().padLeft(2, '0')}.$ext';

    final isLarge = isLargeDateRange(startDate, endDate);
    if (isLarge) {
      return AttendanceExportResult(
        isAsyncJob: true,
        fileName: fileName,
        format: format,
        contentPreview: buffer.toString(),
        message: 'Sedang memproses, kami akan memberi tahu saat file siap',
      );
    }

    return AttendanceExportResult(
      isAsyncJob: false,
      fileName: fileName,
      format: format,
      contentPreview: buffer.toString(),
      message: 'Laporan absensi telah berhasil diunduh.',
    );
  }
}
