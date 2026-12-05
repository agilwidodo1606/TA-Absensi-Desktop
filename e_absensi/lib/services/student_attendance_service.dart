/// Model dan kontrak service untuk Halaman Riwayat Absensi Saya (Epic 5).
enum MyAttendanceUserRole {
  siswa,
  siswaInti,
  admin,
  wakaKurikulum,
  guruMapel,
}

extension MyAttendanceUserRoleX on MyAttendanceUserRole {
  /// PRD: Halaman Riwayat Absensi Saya ditujukan untuk Siswa & Siswa Inti
  /// (serta Admin saat pratinjau terpadu jika diizinkan oleh caller).
  bool get isStudentRole =>
      this == MyAttendanceUserRole.siswa ||
      this == MyAttendanceUserRole.siswaInti;

  String get badgeLabel {
    switch (this) {
      case MyAttendanceUserRole.siswa:
        return 'Siswa';
      case MyAttendanceUserRole.siswaInti:
        return 'Siswa Inti';
      case MyAttendanceUserRole.admin:
        return 'Admin';
      case MyAttendanceUserRole.wakaKurikulum:
        return 'Waka Kurikulum';
      case MyAttendanceUserRole.guruMapel:
        return 'Guru Mapel';
    }
  }

  String get displaySubtitle {
    switch (this) {
      case MyAttendanceUserRole.siswa:
        return 'Siswa Kelas X IPA 1';
      case MyAttendanceUserRole.siswaInti:
        return 'Siswa Inti · X IPA 1';
      case MyAttendanceUserRole.admin:
        return 'Admin';
      case MyAttendanceUserRole.wakaKurikulum:
        return 'Wakil Kepala Kurikulum';
      case MyAttendanceUserRole.guruMapel:
        return 'Guru Mata Pelajaran';
    }
  }
}

/// Status harian untuk kalender ringkas (Prinsip 3: warna per status per hari).
enum DailyAttendanceStatus {
  hadirPenuh,
  izinSakit,
  alpha,
  dispensasi,
  libur,
  mendatang,
}

/// Status kehadiran per jam pelajaran.
enum SessionAttendanceStatus {
  hadir,
  izin,
  sakit,
  alpha,
  dispensasi,
}

extension SessionAttendanceStatusX on SessionAttendanceStatus {
  String get label {
    switch (this) {
      case SessionAttendanceStatus.hadir:
        return 'Hadir';
      case SessionAttendanceStatus.izin:
        return 'Izin';
      case SessionAttendanceStatus.sakit:
        return 'Sakit';
      case SessionAttendanceStatus.alpha:
        return 'Alpha';
      case SessionAttendanceStatus.dispensasi:
        return 'Dispensasi';
    }
  }
}

/// Model teman sekelas yang sedang izin/sakit hari ini (F5.9).
/// Sesuai PRD F5.9: hanya menampilkan nama, inisial, dan jenis/status,
/// TANPA keterangan alasan maupun lampiran bukti.
class ClassmateLeaveToday {
  final String initials;
  final String name;
  final String leaveType; // 'Sakit' atau 'Izin'

  const ClassmateLeaveToday({
    required this.initials,
    required this.name,
    required this.leaveType,
  });
}

/// Detail kehadiran satu jam pelajaran pada tanggal tertentu.
class HourlyAttendanceRecord {
  final int periodNumber;
  final String timeRange;
  final String subjectName;
  final String teacherName;
  final SessionAttendanceStatus status;
  final String? secondaryNote;

  const HourlyAttendanceRecord({
    required this.periodNumber,
    required this.timeRange,
    required this.subjectName,
    required this.teacherName,
    required this.status,
    this.secondaryNote,
  });
}

/// Ringkasan dan detail absensi satu hari kalender.
class DailyAttendanceRecord {
  final DateTime date;
  final DailyAttendanceStatus status;
  final List<HourlyAttendanceRecord> sessions;

  const DailyAttendanceRecord({
    required this.date,
    required this.status,
    this.sessions = const [],
  });

  int get totalSessions => sessions.length;

  int countByStatus(SessionAttendanceStatus target) =>
      sessions.where((s) => s.status == target).length;

  int get hadirCount => countByStatus(SessionAttendanceStatus.hadir);
  int get izinCount => countByStatus(SessionAttendanceStatus.izin);
  int get sakitCount => countByStatus(SessionAttendanceStatus.sakit);
  int get alphaCount => countByStatus(SessionAttendanceStatus.alpha);
  int get dispensasiCount => countByStatus(SessionAttendanceStatus.dispensasi);

  /// Ringkasan per hari sesuai format PRD, mis.:
  /// "3 dari 6 jam pelajaran Hadir, 2 Izin, 1 Alpha"
  String get summaryHeadline {
    if (sessions.isEmpty) {
      switch (status) {
        case DailyAttendanceStatus.libur:
          return 'Hari libur akhir pekan — tidak ada jadwal pelajaran';
        case DailyAttendanceStatus.mendatang:
          return 'Jadwal belum berlangsung pada tanggal ini';
        default:
          return 'Belum ada data absensi pada tanggal ini';
      }
    }

    final parts = <String>['$hadirCount dari $totalSessions jam pelajaran Hadir'];
    if (izinCount > 0) parts.add('$izinCount Izin');
    if (sakitCount > 0) parts.add('$sakitCount Sakit');
    if (alphaCount > 0) parts.add('$alphaCount Alpha');
    if (dispensasiCount > 0) parts.add('$dispensasiCount Dispensasi');
    return parts.join(', ');
  }
}

/// Paket data lengkap yang dimuat untuk halaman Riwayat Absensi Saya.
class StudentAttendanceOverview {
  final DateTime todayReference;
  final List<ClassmateLeaveToday> classmatesOnLeaveToday;
  final Map<DateTime, DailyAttendanceRecord> dailyRecords;

  const StudentAttendanceOverview({
    required this.todayReference,
    required this.classmatesOnLeaveToday,
    required this.dailyRecords,
  });

  bool get hasAnyAttendanceData => dailyRecords.values.any(
        (d) =>
            d.sessions.isNotEmpty ||
            (d.status != DailyAttendanceStatus.libur &&
                d.status != DailyAttendanceStatus.mendatang),
      );
}

class StudentAttendanceException implements Exception {
  final String message;

  const StudentAttendanceException(this.message);

  @override
  String toString() => message;
}

abstract class StudentAttendanceApiService {
  Future<StudentAttendanceOverview> getMyAttendance({
    required DateTime startDate,
    required DateTime endDate,
  });
}

/// Implementasi dummy backend-ready untuk Halaman Riwayat Absensi Saya (F5.9 + Riwayat).
class DummyStudentAttendanceApiService implements StudentAttendanceApiService {
  DummyStudentAttendanceApiService({
    this.simulatedDelay = const Duration(milliseconds: 120),
    this.simulateEmptyLeavesToday = false,
  });

  static final DummyStudentAttendanceApiService shared =
      DummyStudentAttendanceApiService();

  static final DateTime defaultTodayReference = DateTime(2024, 10, 23);

  final Duration simulatedDelay;
  bool simulateNextFetchError = false;
  bool simulateEmptyLeavesToday;

  static String dateKeyText(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  static DateTime normalizeDate(DateTime d) => DateTime(d.year, d.month, d.day);

  @override
  Future<StudentAttendanceOverview> getMyAttendance({
    required DateTime startDate,
    required DateTime endDate,
  }) async {
    if (simulatedDelay > Duration.zero) {
      await Future<void>.delayed(simulatedDelay);
    }

    if (simulateNextFetchError) {
      simulateNextFetchError = false;
      throw const StudentAttendanceException(
        'Gagal memuat data. Coba lagi.',
      );
    }

    final normStart = normalizeDate(startDate);
    final normEnd = normalizeDate(endDate);

    final leavesToday = simulateEmptyLeavesToday
        ? const <ClassmateLeaveToday>[]
        : const <ClassmateLeaveToday>[
            ClassmateLeaveToday(
              initials: 'AF',
              name: 'Ahmad Fauzi',
              leaveType: 'Sakit',
            ),
            ClassmateLeaveToday(
              initials: 'SN',
              name: 'Siti Nurhaliza',
              leaveType: 'Izin',
            ),
            ClassmateLeaveToday(
              initials: 'BS',
              name: 'Budi Santoso',
              leaveType: 'Izin',
            ),
          ];

    final allOctoberRecords = _buildOctober2024Records();
    final filtered = <DateTime, DailyAttendanceRecord>{};

    for (final entry in allOctoberRecords.entries) {
      final d = entry.key;
      if (!d.isBefore(normStart) && !d.isAfter(normEnd)) {
        filtered[d] = entry.value;
      }
    }

    return StudentAttendanceOverview(
      todayReference: defaultTodayReference,
      classmatesOnLeaveToday: leavesToday,
      dailyRecords: filtered,
    );
  }

  static Map<DateTime, DailyAttendanceRecord> _buildOctober2024Records() {
    final map = <DateTime, DailyAttendanceRecord>{};

    // 6 jam standar untuk hari hadir penuh
    List<HourlyAttendanceRecord> fullPresentSessions({
      bool includeThirdIzin = false,
      bool includeSickAll = false,
    }) {
      return [
        HourlyAttendanceRecord(
          periodNumber: 1,
          timeRange: '07.00 - 07.45 WIB',
          subjectName: 'Matematika Wajib',
          teacherName: 'Drs. Joko Purnomo',
          status: includeSickAll
              ? SessionAttendanceStatus.sakit
              : SessionAttendanceStatus.hadir,
        ),
        HourlyAttendanceRecord(
          periodNumber: 2,
          timeRange: '07.45 - 08.30 WIB',
          subjectName: 'Matematika Wajib',
          teacherName: 'Drs. Joko Purnomo',
          status: includeSickAll
              ? SessionAttendanceStatus.sakit
              : SessionAttendanceStatus.hadir,
        ),
        HourlyAttendanceRecord(
          periodNumber: 3,
          timeRange: '08.30 - 09.15 WIB',
          subjectName: 'Bahasa Indonesia',
          teacherName: 'Nurul Hidayati, M.Pd',
          status: includeSickAll
              ? SessionAttendanceStatus.sakit
              : (includeThirdIzin
                  ? SessionAttendanceStatus.izin
                  : SessionAttendanceStatus.hadir),
        ),
        HourlyAttendanceRecord(
          periodNumber: 4,
          timeRange: '09.30 - 10.15 WIB',
          subjectName: 'Sejarah',
          teacherName: 'Hendra Wijaya, S.Pd',
          status: includeSickAll
              ? SessionAttendanceStatus.sakit
              : (includeThirdIzin
                  ? SessionAttendanceStatus.izin
                  : SessionAttendanceStatus.hadir),
        ),
        HourlyAttendanceRecord(
          periodNumber: 5,
          timeRange: '10.15 - 11.00 WIB',
          subjectName: 'Pkdk',
          teacherName: 'Hendra Wijaya, S.Pd',
          status: includeSickAll
              ? SessionAttendanceStatus.sakit
              : SessionAttendanceStatus.hadir,
        ),
        HourlyAttendanceRecord(
          periodNumber: 6,
          timeRange: '11.00 - 11.45 WIB',
          subjectName: 'Seni Budaya',
          teacherName: 'Dra. Sri Wahyuni',
          status: includeSickAll
              ? SessionAttendanceStatus.sakit
              : SessionAttendanceStatus.hadir,
        ),
      ];
    }

    for (int day = 1; day <= 31; day++) {
      final date = DateTime(2024, 10, day);
      final weekday = date.weekday;
      if (weekday == DateTime.saturday || weekday == DateTime.sunday) {
        map[date] = DailyAttendanceRecord(
          date: date,
          status: DailyAttendanceStatus.libur,
        );
        continue;
      }

      if (day >= 24) {
        map[date] = DailyAttendanceRecord(
          date: date,
          status: DailyAttendanceStatus.mendatang,
        );
        continue;
      }

      if (day == 3) {
        map[date] = DailyAttendanceRecord(
          date: date,
          status: DailyAttendanceStatus.izinSakit,
          sessions: fullPresentSessions(includeThirdIzin: true),
        );
        continue;
      }

      if (day == 15) {
        map[date] = DailyAttendanceRecord(
          date: date,
          status: DailyAttendanceStatus.izinSakit,
          sessions: fullPresentSessions(includeSickAll: true),
        );
        continue;
      }

      if (day == 23) {
        // Rabu, 23 Oktober 2024 — sesuai gambar desain & contoh PRD:
        // "3 dari 6 jam pelajaran Hadir, 2 Izin, 1 Alpha"
        map[date] = DailyAttendanceRecord(
          date: date,
          status: DailyAttendanceStatus.alpha,
          sessions: const [
            HourlyAttendanceRecord(
              periodNumber: 1,
              timeRange: '07.00 - 07.45 WIB',
              subjectName: 'Matematika Wajib',
              teacherName: 'Drs. Joko Purnomo',
              status: SessionAttendanceStatus.hadir,
            ),
            HourlyAttendanceRecord(
              periodNumber: 2,
              timeRange: '07.45 - 08.30 WIB',
              subjectName: 'Matematika Wajib',
              teacherName: 'Drs. Joko Purnomo',
              status: SessionAttendanceStatus.hadir,
            ),
            HourlyAttendanceRecord(
              periodNumber: 3,
              timeRange: '08.30 - 09.15 WIB',
              subjectName: 'Bahasa Indonesia',
              teacherName: 'Nurul Hidayati, M.Pd',
              status: SessionAttendanceStatus.hadir,
            ),
            HourlyAttendanceRecord(
              periodNumber: 4,
              timeRange: '09.30 - 10.15 WIB',
              subjectName: 'Sejarah',
              teacherName: 'Hendra Wijaya, S.Pd',
              secondaryNote: '(Ke UKS / Dispensasi)',
              status: SessionAttendanceStatus.izin,
            ),
            HourlyAttendanceRecord(
              periodNumber: 5,
              timeRange: '10.15 - 11.00 WIB',
              subjectName: 'Pkdk',
              teacherName: 'Hendra Wijaya, S.Pd',
              status: SessionAttendanceStatus.izin,
            ),
            HourlyAttendanceRecord(
              periodNumber: 6,
              timeRange: '11.00 - 11.45 WIB',
              subjectName: 'Seni Budaya',
              teacherName: 'Dra. Sri Wahyuni',
              status: SessionAttendanceStatus.alpha,
            ),
          ],
        );
        continue;
      }

      map[date] = DailyAttendanceRecord(
        date: date,
        status: DailyAttendanceStatus.hadirPenuh,
        sessions: fullPresentSessions(),
      );
    }

    return map;
  }
}

String formatIndonesianFullDate(DateTime date) {
  const days = [
    'Senin',
    'Selasa',
    'Rabu',
    'Kamis',
    'Jumat',
    'Sabtu',
    'Minggu',
  ];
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
  return '${days[date.weekday - 1]}, ${date.day} ${months[date.month - 1]} ${date.year}';
}

String formatIndonesianShortDate(DateTime date) {
  const days = [
    'Senin',
    'Selasa',
    'Rabu',
    'Kamis',
    'Jumat',
    'Sabtu',
    'Minggu',
  ];
  const months = [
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
  return '${days[date.weekday - 1]}, ${date.day} ${months[date.month - 1]} ${date.year}';
}

String formatIndonesianMonthYear(DateTime date) {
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
  return '${months[date.month - 1]} ${date.year}';
}

String formatDateDdMmYyyy(DateTime date) {
  final d = date.day.toString().padLeft(2, '0');
  final m = date.month.toString().padLeft(2, '0');
  return '$d/$m/${date.year}';
}
