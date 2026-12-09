import 'dart:async';

/// Role pengguna untuk Halaman 4 Epic 6: Riwayat Kehadiran Saya (Guru, Lihat-Saja).
///
/// Khusus Guru Mata Pelajaran; role lain tidak menggunakan layar ini (403).
enum MyTeachingAttendanceUserRole {
  guruMapel,
  admin,
  wakaKurikulum,
  wakaKesiswaan,
  waliKelas,
  siswaInti,
  siswa,
}

extension MyTeachingAttendanceUserRoleX on MyTeachingAttendanceUserRole {
  bool get canAccess => this == MyTeachingAttendanceUserRole.guruMapel;

  String get badgeLabel {
    switch (this) {
      case MyTeachingAttendanceUserRole.guruMapel:
        return 'Guru Mapel';
      case MyTeachingAttendanceUserRole.admin:
        return 'Admin';
      case MyTeachingAttendanceUserRole.wakaKurikulum:
        return 'Waka Kurikulum';
      case MyTeachingAttendanceUserRole.wakaKesiswaan:
        return 'Waka Kesiswaan';
      case MyTeachingAttendanceUserRole.waliKelas:
        return 'Wali Kelas';
      case MyTeachingAttendanceUserRole.siswaInti:
        return 'Siswa Inti';
      case MyTeachingAttendanceUserRole.siswa:
        return 'Siswa';
    }
  }

  String get displaySubtitle {
    switch (this) {
      case MyTeachingAttendanceUserRole.guruMapel:
        return 'Guru Mata Pelajaran';
      case MyTeachingAttendanceUserRole.admin:
        return 'Administrator Sistem';
      case MyTeachingAttendanceUserRole.wakaKurikulum:
        return 'Wakil Kepala Kurikulum';
      case MyTeachingAttendanceUserRole.wakaKesiswaan:
        return 'Wakil Kepala Kesiswaan';
      case MyTeachingAttendanceUserRole.waliKelas:
        return 'Wali Kelas';
      case MyTeachingAttendanceUserRole.siswaInti:
        return 'Pengurus Kelas';
      case MyTeachingAttendanceUserRole.siswa:
        return 'Siswa';
    }
  }
}

enum TeachingAttendanceStatus {
  hadir,
  guruPengganti,
  tidakHadir,
}

extension TeachingAttendanceStatusX on TeachingAttendanceStatus {
  String get label {
    switch (this) {
      case TeachingAttendanceStatus.hadir:
        return 'Hadir';
      case TeachingAttendanceStatus.guruPengganti:
        return 'Guru Pengganti';
      case TeachingAttendanceStatus.tidakHadir:
        return 'Tidak Hadir';
    }
  }
}

enum TeachingRoleType {
  scheduledTeacher,
  substitutingOther,
  replacedByOther,
}

enum MyTeachingAttendanceErrorCode {
  invalidDateRange,
  emptyExport,
  forbidden,
  network,
}

class MyTeachingAttendanceException implements Exception {
  final String message;
  final MyTeachingAttendanceErrorCode code;

  const MyTeachingAttendanceException(
    this.message, {
    this.code = MyTeachingAttendanceErrorCode.network,
  });

  @override
  String toString() => message;
}

class SelfConfirmTimelineEvent {
  final String title;
  final String timestampLabel;
  final String description;
  final bool isSuccess;

  const SelfConfirmTimelineEvent({
    required this.title,
    required this.timestampLabel,
    required this.description,
    this.isSuccess = false,
  });
}

class SelfConfirmationAuditInfo {
  final String sessionCode;
  final String roomName;
  final String confirmedAt;
  final String punctualityLabel;
  final String methodLabel;
  final String locationLabel;
  final List<SelfConfirmTimelineEvent> timeline;

  const SelfConfirmationAuditInfo({
    required this.sessionCode,
    required this.roomName,
    required this.confirmedAt,
    required this.punctualityLabel,
    required this.methodLabel,
    required this.locationLabel,
    required this.timeline,
  });
}

class MyTeachingAttendanceRow {
  final int scheduleId;
  final DateTime date;
  final String timeRange;
  final String className;
  final String subjectName;
  final TeachingRoleType teachingRole;
  final String? relatedTeacherName;
  final TeachingAttendanceStatus status;
  final bool isSelfConfirmed;
  final String? notes;
  final SelfConfirmationAuditInfo? selfConfirmDetail;

  const MyTeachingAttendanceRow({
    required this.scheduleId,
    required this.date,
    required this.timeRange,
    required this.className,
    required this.subjectName,
    required this.teachingRole,
    this.relatedTeacherName,
    required this.status,
    this.isSelfConfirmed = false,
    this.notes,
    this.selfConfirmDetail,
  });

  String get peranMengajarLabel {
    switch (teachingRole) {
      case TeachingRoleType.scheduledTeacher:
        return 'Guru Terjadwal';
      case TeachingRoleType.substitutingOther:
        final target = relatedTeacherName ?? 'Guru Terjadwal';
        return 'Menggantikan $target';
      case TeachingRoleType.replacedByOther:
        final sub = relatedTeacherName ?? 'Guru Pengganti';
        return 'Digantikan oleh $sub';
    }
  }
}

class MyTeachingAttendanceQueryResult {
  final List<MyTeachingAttendanceRow> rows;
  final int totalSessionsCount;

  const MyTeachingAttendanceQueryResult({
    required this.rows,
    required this.totalSessionsCount,
  });
}

class MyRecapExportResult {
  final String fileName;
  final int rowCount;
  final int hadirCount;
  final int substituteCount;
  final int absentCount;
  final bool isAsyncJob;
  final String? asyncToastMessage;
  final Future<({bool isCompleted, String code, String message})>?
      jobCompletionFuture;

  const MyRecapExportResult({
    required this.fileName,
    required this.rowCount,
    required this.hadirCount,
    required this.substituteCount,
    required this.absentCount,
    this.isAsyncJob = false,
    this.asyncToastMessage,
    this.jobCompletionFuture,
  });
}

abstract class MyTeachingAttendanceApiService {
  Future<MyTeachingAttendanceQueryResult> getMyTeachingAttendance({
    required DateTime startDate,
    required DateTime endDate,
    TeachingAttendanceStatus? statusFilter,
    required MyTeachingAttendanceUserRole role,
  });

  /// F6.5 Unduh Rekap kehadiran mengajar miliknya sendiri.
  Future<MyRecapExportResult> exportMyRecap({
    required DateTime startDate,
    required DateTime endDate,
    TeachingAttendanceStatus? statusFilter,
    required String saveFileName,
    String? requestedTeacherId,
    bool forceAsyncJob = false,
    required MyTeachingAttendanceUserRole role,
  });
}

String formatFullIndoDayDate(DateTime date) {
  const days = [
    '',
    'Senin',
    'Selasa',
    'Rabu',
    'Kamis',
    'Jumat',
    'Sabtu',
    'Minggu',
  ];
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
  final d = date.day.toString().padLeft(2, '0');
  return '${days[date.weekday]}, $d ${months[date.month]} ${date.year}';
}

String formatDmyShort(DateTime date) {
  final d = date.day.toString().padLeft(2, '0');
  final m = date.month.toString().padLeft(2, '0');
  return '$d/$m/${date.year}';
}

/// Implementasi dummy backend-ready untuk Halaman 4 Epic 6: Riwayat Kehadiran Saya.
class DummyMyTeachingAttendanceApiService
    implements MyTeachingAttendanceApiService {
  DummyMyTeachingAttendanceApiService({
    this.simulatedDelay = const Duration(milliseconds: 220),
    List<MyTeachingAttendanceRow>? initialRows,
  }) : _rows = List<MyTeachingAttendanceRow>.from(
          initialRows ?? _buildSeedRows(),
        );

  static final DateTime defaultStartDate = DateTime(2026, 12, 1);
  static final DateTime defaultEndDate = DateTime(2026, 12, 7);

  static final DummyMyTeachingAttendanceApiService shared =
      DummyMyTeachingAttendanceApiService();

  final Duration simulatedDelay;
  final List<MyTeachingAttendanceRow> _rows;
  bool simulateNextFetchError = false;
  bool simulateNextExportJobFailure = false;

  static String? validateDateRange(DateTime start, DateTime end) {
    final s = DateTime(start.year, start.month, start.day);
    final e = DateTime(end.year, end.month, end.day);
    if (e.isBefore(s)) {
      return 'Rentang tanggal tidak valid';
    }
    return null;
  }

  static List<MyTeachingAttendanceRow> _buildSeedRows() {
    return [
      MyTeachingAttendanceRow(
        scheduleId: 1,
        date: DateTime(2026, 12, 7),
        timeRange: '07:30 - 09:00',
        className: 'XI IPA 2',
        subjectName: 'Matematika Wajib',
        teachingRole: TeachingRoleType.scheduledTeacher,
        status: TeachingAttendanceStatus.hadir,
        isSelfConfirmed: true,
        notes: 'Presensi tercatat tepat waktu di Ruang 204',
        selfConfirmDetail: const SelfConfirmationAuditInfo(
          sessionCode: '#20261207-01',
          roomName: 'Ruang 204 (Gedung B)',
          confirmedAt: '07:26:14 WIB',
          punctualityLabel: 'Tepat Waktu (4 menit sebelum mulai)',
          methodLabel: 'Pindai QR Kelas & Verifikasi Lokasi',
          locationLabel: 'Area SMA Negeri 1 Nusantara',
          timeline: [
            SelfConfirmTimelineEvent(
              title: 'Konfirmasi Mandiri Dikirim',
              timestampLabel: '07:26:14 WIB',
              description:
                  'Guru melakukan pemindaian kode QR di Ruang 204 melalui akun pribadi.',
            ),
            SelfConfirmTimelineEvent(
              title: 'Verifikasi Lokasi Sekolah Berhasil',
              timestampLabel: '07:26:15 WIB',
              description:
                  'Koordinat perangkat terkonfirmasi berada dalam radius lingkungan sekolah.',
            ),
            SelfConfirmTimelineEvent(
              title: 'Status Kehadiran Tercatat Final',
              timestampLabel: '07:30:00 WIB',
              description:
                  'Sistem mengunci catatan kehadiran sesi XI IPA 2 dengan status Hadir (Konfirmasi Mandiri).',
              isSuccess: true,
            ),
          ],
        ),
      ),
      MyTeachingAttendanceRow(
        scheduleId: 2,
        date: DateTime(2026, 12, 7),
        timeRange: '10:15 - 11:45',
        className: 'XII IPA 1',
        subjectName: 'Matematika Peminatan',
        teachingRole: TeachingRoleType.substitutingOther,
        relatedTeacherName: 'Bapak Hendra Wijaya, S.Pd.',
        status: TeachingAttendanceStatus.guruPengganti,
        isSelfConfirmed: true,
        notes: 'Menggantikan Bapak Hendra Wijaya, S.Pd.',
        selfConfirmDetail: const SelfConfirmationAuditInfo(
          sessionCode: '#20261207-02',
          roomName: 'Ruang 301 (Gedung C)',
          confirmedAt: '10:12:08 WIB',
          punctualityLabel: 'Tepat Waktu (3 menit sebelum mulai)',
          methodLabel: 'Konfirmasi Mandiri Guru Pengganti',
          locationLabel: 'Area SMA Negeri 1 Nusantara',
          timeline: [
            SelfConfirmTimelineEvent(
              title: 'Konfirmasi Mandiri Dikirim',
              timestampLabel: '10:12:08 WIB',
              description:
                  'Guru mengonfirmasi kehadiran pengganti untuk sesi XII IPA 1.',
            ),
            SelfConfirmTimelineEvent(
              title: 'Verifikasi Lokasi Sekolah Berhasil',
              timestampLabel: '10:12:09 WIB',
              description:
                  'Koordinat perangkat terkonfirmasi berada dalam radius lingkungan sekolah.',
            ),
            SelfConfirmTimelineEvent(
              title: 'Status Kehadiran Tercatat Final',
              timestampLabel: '10:15:00 WIB',
              description:
                  'Sistem mengunci catatan kehadiran sebagai Guru Pengganti (Konfirmasi Mandiri).',
              isSuccess: true,
            ),
          ],
        ),
      ),
      MyTeachingAttendanceRow(
        scheduleId: 3,
        date: DateTime(2026, 12, 5),
        timeRange: '08:00 - 09:30',
        className: 'X Merdeka 3',
        subjectName: 'Matematika Wajib',
        teachingRole: TeachingRoleType.scheduledTeacher,
        status: TeachingAttendanceStatus.hadir,
        notes: 'Tercatat oleh sistem presensi kelas',
      ),
      MyTeachingAttendanceRow(
        scheduleId: 4,
        date: DateTime(2026, 12, 4),
        timeRange: '07:30 - 09:00',
        className: 'XI IPA 1',
        subjectName: 'Matematika Wajib',
        teachingRole: TeachingRoleType.replacedByOther,
        relatedTeacherName: 'Ibu Sari Rahmawati, S.Pd.',
        status: TeachingAttendanceStatus.tidakHadir,
        notes: 'Izin sakit (surat keterangan dokter terlampir)',
      ),
      MyTeachingAttendanceRow(
        scheduleId: 5,
        date: DateTime(2026, 12, 3),
        timeRange: '09:15 - 10:45',
        className: 'XI IPS 1',
        subjectName: 'Matematika Wajib',
        teachingRole: TeachingRoleType.scheduledTeacher,
        status: TeachingAttendanceStatus.hadir,
        isSelfConfirmed: true,
        notes: 'Presensi tercatat tepat waktu di Ruang 108',
        selfConfirmDetail: const SelfConfirmationAuditInfo(
          sessionCode: '#20261203-01',
          roomName: 'Ruang 108 (Gedung A)',
          confirmedAt: '09:11:40 WIB',
          punctualityLabel: 'Tepat Waktu (4 menit sebelum mulai)',
          methodLabel: 'Pindai QR Kelas & Verifikasi Lokasi',
          locationLabel: 'Area SMA Negeri 1 Nusantara',
          timeline: [
            SelfConfirmTimelineEvent(
              title: 'Konfirmasi Mandiri Dikirim',
              timestampLabel: '09:11:40 WIB',
              description:
                  'Guru melakukan pemindaian kode QR di Ruang 108 melalui akun pribadi.',
            ),
            SelfConfirmTimelineEvent(
              title: 'Status Kehadiran Tercatat Final',
              timestampLabel: '09:15:00 WIB',
              description:
                  'Sistem mengunci catatan kehadiran sesi XI IPS 1 dengan status Hadir (Konfirmasi Mandiri).',
              isSuccess: true,
            ),
          ],
        ),
      ),
      MyTeachingAttendanceRow(
        scheduleId: 6,
        date: DateTime(2026, 12, 2),
        timeRange: '13:00 - 14:30',
        className: 'XII IPA 2',
        subjectName: 'Matematika Peminatan',
        teachingRole: TeachingRoleType.substitutingOther,
        relatedTeacherName: 'Pak Agus Salim, S.Kom.',
        status: TeachingAttendanceStatus.guruPengganti,
        notes: 'Penugasan piket kurikulum menggantikan kelas kosong',
      ),
    ];
  }

  List<MyTeachingAttendanceRow> _filterRows(
    DateTime startDate,
    DateTime endDate,
    TeachingAttendanceStatus? statusFilter,
  ) {
    final sDate = DateTime(startDate.year, startDate.month, startDate.day);
    final eDate = DateTime(endDate.year, endDate.month, endDate.day);
    return _rows.where((row) {
      final d = DateTime(row.date.year, row.date.month, row.date.day);
      if (d.isBefore(sDate) || d.isAfter(eDate)) return false;
      if (statusFilter != null && row.status != statusFilter) return false;
      return true;
    }).toList();
  }

  @override
  Future<MyTeachingAttendanceQueryResult> getMyTeachingAttendance({
    required DateTime startDate,
    required DateTime endDate,
    TeachingAttendanceStatus? statusFilter,
    required MyTeachingAttendanceUserRole role,
  }) async {
    if (simulatedDelay > Duration.zero) {
      await Future.delayed(simulatedDelay);
    }
    if (!role.canAccess) {
      throw const MyTeachingAttendanceException(
        'Tidak Punya Akses',
        code: MyTeachingAttendanceErrorCode.forbidden,
      );
    }
    if (simulateNextFetchError) {
      simulateNextFetchError = false;
      throw const MyTeachingAttendanceException(
        'Gagal memuat riwayat. Coba Lagi.',
        code: MyTeachingAttendanceErrorCode.network,
      );
    }

    final rangeError = validateDateRange(startDate, endDate);
    if (rangeError != null) {
      throw MyTeachingAttendanceException(
        rangeError,
        code: MyTeachingAttendanceErrorCode.invalidDateRange,
      );
    }

    final filtered = _filterRows(startDate, endDate, statusFilter);
    return MyTeachingAttendanceQueryResult(
      rows: filtered,
      totalSessionsCount: _rows.length,
    );
  }

  @override
  Future<MyRecapExportResult> exportMyRecap({
    required DateTime startDate,
    required DateTime endDate,
    TeachingAttendanceStatus? statusFilter,
    required String saveFileName,
    String? requestedTeacherId,
    bool forceAsyncJob = false,
    required MyTeachingAttendanceUserRole role,
  }) async {
    if (simulatedDelay > Duration.zero) {
      await Future.delayed(simulatedDelay);
    }
    if (!role.canAccess ||
        (requestedTeacherId != null &&
            requestedTeacherId.trim().isNotEmpty &&
            requestedTeacherId != 'self')) {
      throw const MyTeachingAttendanceException(
        'Tidak punya akses',
        code: MyTeachingAttendanceErrorCode.forbidden,
      );
    }

    final rangeError = validateDateRange(startDate, endDate);
    if (rangeError != null) {
      throw MyTeachingAttendanceException(
        rangeError,
        code: MyTeachingAttendanceErrorCode.invalidDateRange,
      );
    }

    final filtered = _filterRows(startDate, endDate, statusFilter);
    if (filtered.isEmpty) {
      throw const MyTeachingAttendanceException(
        'Tidak ada data pada rentang ini untuk diekspor',
        code: MyTeachingAttendanceErrorCode.emptyExport,
      );
    }

    final fileName = saveFileName.trim().isEmpty
        ? 'rekap_kehadiran_saya.xlsx'
        : saveFileName.trim();
    final isLargeRange =
        forceAsyncJob || endDate.difference(startDate).inDays >= 90;

    Future<({bool isCompleted, String code, String message})>? completion;
    if (isLargeRange) {
      final shouldFail = simulateNextExportJobFailure;
      simulateNextExportJobFailure = false;
      completion = Future.delayed(
        simulatedDelay > Duration.zero
            ? simulatedDelay
            : const Duration(milliseconds: 50),
        () => shouldFail
            ? (
                isCompleted: false,
                code: 'EXPORT_FAILED',
                message: 'Proses export gagal. Silakan coba lagi.',
              )
            : (
                isCompleted: true,
                code: 'EXPORT_COMPLETED',
                message: 'Unduhan $fileName selesai diproses.',
              ),
      );
    }

    return MyRecapExportResult(
      fileName: fileName,
      rowCount: filtered.length,
      hadirCount: filtered
          .where((r) => r.status == TeachingAttendanceStatus.hadir)
          .length,
      substituteCount: filtered
          .where((r) => r.status == TeachingAttendanceStatus.guruPengganti)
          .length,
      absentCount: filtered
          .where((r) => r.status == TeachingAttendanceStatus.tidakHadir)
          .length,
      isAsyncJob: isLargeRange,
      asyncToastMessage: isLargeRange
          ? 'Sedang memproses export, Anda akan menerima notifikasi begitu selesai'
          : null,
      jobCompletionFuture: completion,
    );
  }
}
