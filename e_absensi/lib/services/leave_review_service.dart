import 'dart:async';
import 'package:flutter/foundation.dart';

/// Role pengguna untuk Halaman 8: Tinjau Pengajuan Izin/Sakit (Wali Kelas).
enum LeaveReviewUserRole {
  waliKelas,
  admin,
  wakaKurikulum,
  wakaKesiswaan,
  guruMapel,
  siswa,
  siswaInti,
}

extension LeaveReviewUserRoleX on LeaveReviewUserRole {
  String get badgeLabel {
    switch (this) {
      case LeaveReviewUserRole.waliKelas:
        return 'Wali Kelas';
      case LeaveReviewUserRole.admin:
        return 'Admin';
      case LeaveReviewUserRole.wakaKurikulum:
        return 'Waka Kurikulum';
      case LeaveReviewUserRole.wakaKesiswaan:
        return 'Waka Kesiswaan';
      case LeaveReviewUserRole.guruMapel:
        return 'Guru Mapel';
      case LeaveReviewUserRole.siswa:
        return 'Siswa';
      case LeaveReviewUserRole.siswaInti:
        return 'Siswa Inti';
    }
  }

  String get displaySubtitle {
    switch (this) {
      case LeaveReviewUserRole.waliKelas:
        return 'Wali Kelas XI RPL 2';
      case LeaveReviewUserRole.admin:
        return 'Administrator Sistem';
      case LeaveReviewUserRole.wakaKurikulum:
        return 'Wakil Kepala Kurikulum';
      case LeaveReviewUserRole.wakaKesiswaan:
        return 'Wakil Kepala Kesiswaan';
      case LeaveReviewUserRole.guruMapel:
        return 'Guru Mata Pelajaran';
      case LeaveReviewUserRole.siswa:
        return 'Siswa';
      case LeaveReviewUserRole.siswaInti:
        return 'Siswa Inti';
    }
  }
}

enum LeaveCategory { sakit, izinDispensasi, izinKeluarga }

extension LeaveCategoryX on LeaveCategory {
  String get badgeLabel {
    switch (this) {
      case LeaveCategory.sakit:
        return 'Sakit';
      case LeaveCategory.izinDispensasi:
        return 'Izin (Dispensasi)';
      case LeaveCategory.izinKeluarga:
        return 'Izin Keperluan Keluarga';
    }
  }

  /// Label status ringkas pada dampak persetujuan jadwal (PRD Halaman 8): "Sakit" / "Izin".
  String get approvedDayStatusLabel =>
      this == LeaveCategory.sakit ? 'Sakit' : 'Izin';
}

enum LeaveDecision { approve, reject }

class LeaveReviewException implements Exception {
  final String message;
  final bool isAlreadyResponded;

  const LeaveReviewException(
    this.message, {
    this.isAlreadyResponded = false,
  });

  @override
  String toString() => message;
}

class TodayLeaveChipItem {
  final int? draftRequestId;
  final String studentName;
  final String shortStatus; // "Sakit" / "Izin"

  const TodayLeaveChipItem({
    required this.draftRequestId,
    required this.studentName,
    required this.shortStatus,
  });

  bool get isSick => shortStatus.toLowerCase() == 'sakit';
}

class LeaveReviewDraftItem {
  final int id;
  final String initials;
  final String studentName;
  final String nis;
  final String className;
  final String dateRangeLabel;
  final int durationDays;
  final LeaveCategory category;
  final String reason;
  final String attachmentName;
  final String attachmentType; // "JPG" / "PDF"
  final String attachmentPreviewNote;
  final bool hasExistingManualAttendance;

  const LeaveReviewDraftItem({
    required this.id,
    required this.initials,
    required this.studentName,
    required this.nis,
    required this.className,
    required this.dateRangeLabel,
    required this.durationDays,
    required this.category,
    required this.reason,
    required this.attachmentName,
    required this.attachmentType,
    required this.attachmentPreviewNote,
    this.hasExistingManualAttendance = false,
  });
}

class LeaveReviewOverview {
  final String className;
  final String referenceDateLabel;
  final List<TodayLeaveChipItem> todayLeaves;
  final List<LeaveReviewDraftItem> draftRequests;

  const LeaveReviewOverview({
    required this.className,
    required this.referenceDateLabel,
    required this.todayLeaves,
    required this.draftRequests,
  });
}

abstract class LeaveReviewApiService {
  ValueListenable<int> get pendingCountListenable;

  Future<LeaveReviewOverview> getDraftLeaveRequests({
    required String className,
  });

  Future<String> submitDecision({
    required int requestId,
    required LeaveDecision decision,
  });
}

/// Implementasi dummy backend-ready untuk Halaman 8: Tinjau Pengajuan Izin/Sakit (Wali Kelas).
///
/// Mendukung:
/// - Daftar pengajuan "Draft" kelas binaan + widget F5.9 versi lengkap dengan tautan langsung
/// - Konfirmasi Setujui/Tolak + kondisi Edge F5.7 (peringatan data absensi manual existing)
/// - Simulasi race condition (2 tab): melempar "Pengajuan ini sudah direspons" dan menghapus kartu
/// - Live counter notifier untuk badge angka di sidebar menu & header halaman
class DummyLeaveReviewApiService implements LeaveReviewApiService {
  DummyLeaveReviewApiService({
    this.simulatedDelay = const Duration(milliseconds: 180),
    List<LeaveReviewDraftItem>? initialDrafts,
  }) : _drafts = List<LeaveReviewDraftItem>.from(
          initialDrafts ?? _buildInitialDrafts(),
        ) {
    pendingCountNotifier.value = _drafts.length;
  }

  static final DummyLeaveReviewApiService shared =
      DummyLeaveReviewApiService();

  static const String defaultClassName = 'XI RPL 2';
  static const String defaultReferenceDate = 'Rabu, 23 Oktober 2024';

  final Duration simulatedDelay;
  final List<LeaveReviewDraftItem> _drafts;
  final Set<int> _respondedElsewhereIds = {};

  final ValueNotifier<int> pendingCountNotifier = ValueNotifier<int>(3);

  bool simulateNextFetchError = false;

  @override
  ValueListenable<int> get pendingCountListenable => pendingCountNotifier;

  static List<LeaveReviewDraftItem> _buildInitialDrafts() => [
        const LeaveReviewDraftItem(
          id: 1,
          initials: 'AF',
          studentName: 'Ahmad Fauzi',
          nis: '22041091',
          className: 'XI RPL 2',
          dateRangeLabel: '23 - 24 Okt 2024',
          durationDays: 2,
          category: LeaveCategory.sakit,
          reason:
              'Demam tinggi dan flu sejak kemarin malam, surat dokter terlampir dari klinik terdekat.',
          attachmentName: 'Surat_Dokter.jpg',
          attachmentType: 'JPG',
          attachmentPreviewNote:
              'Surat keterangan istirahat dokter tanggal 23–24 Oktober 2024 dari Klinik Pratama atas nama Ahmad Fauzi (XI RPL 2).',
          hasExistingManualAttendance: false,
        ),
        const LeaveReviewDraftItem(
          id: 2,
          initials: 'SN',
          studentName: 'Siti Nurhaliza',
          nis: '22041098',
          className: 'XI RPL 2',
          dateRangeLabel: '23 Okt 2024',
          durationDays: 1,
          category: LeaveCategory.izinDispensasi,
          reason:
              'Mengikuti Olimpiade Sains Nasional (OSN) Bidang Kimia tingkat kota.',
          attachmentName: 'Dispen_OSN.pdf',
          attachmentType: 'PDF',
          attachmentPreviewNote:
              'Surat tugas resmi pembinaan & lomba Olimpiade Sains Nasional (OSN) Kimia pada 23 Oktober 2024 atas nama Siti Nurhaliza.',
          hasExistingManualAttendance: false,
        ),
        const LeaveReviewDraftItem(
          id: 3,
          initials: 'BS',
          studentName: 'Budi Santoso',
          nis: '22041084',
          className: 'XI RPL 2',
          dateRangeLabel: '23 - 25 Okt 2024',
          durationDays: 3,
          category: LeaveCategory.izinKeluarga,
          reason: 'Menghadiri acara pernikahan saudara kandung di luar kota.',
          attachmentName: 'Surat_Ortu.jpg',
          attachmentType: 'JPG',
          attachmentPreviewNote:
              'Surat izin orang tua/wali murid tertanggal 22 Oktober 2024 untuk keperluan keluarga atas nama Budi Santoso.',
          hasExistingManualAttendance: true,
        ),
      ];

  /// Simulasikan kondisi race condition (pengajuan sudah direspons di tab lain).
  void markRespondedElsewhere(int requestId) {
    _respondedElsewhereIds.add(requestId);
  }

  /// Kembalikan 3 contoh Draft (bermanfaat untuk preview interaktif).
  void resetSampleData() {
    _respondedElsewhereIds.clear();
    _drafts
      ..clear()
      ..addAll(_buildInitialDrafts());
    pendingCountNotifier.value = _drafts.length;
  }

  @override
  Future<LeaveReviewOverview> getDraftLeaveRequests({
    required String className,
  }) async {
    if (simulatedDelay > Duration.zero) {
      await Future.delayed(simulatedDelay);
    }

    if (simulateNextFetchError) {
      simulateNextFetchError = false;
      throw const LeaveReviewException('Gagal memuat data. Coba lagi.');
    }

    final classDrafts =
        _drafts.where((d) => d.className == className).toList();
    pendingCountNotifier.value = classDrafts.length;

    final todayChips = classDrafts
        .map(
          (d) => TodayLeaveChipItem(
            draftRequestId: d.id,
            studentName: d.studentName,
            shortStatus: d.category.approvedDayStatusLabel,
          ),
        )
        .toList();

    return LeaveReviewOverview(
      className: className,
      referenceDateLabel: defaultReferenceDate,
      todayLeaves: todayChips,
      draftRequests: classDrafts,
    );
  }

  @override
  Future<String> submitDecision({
    required int requestId,
    required LeaveDecision decision,
  }) async {
    if (simulatedDelay > Duration.zero) {
      await Future.delayed(simulatedDelay);
    }

    final index = _drafts.indexWhere((d) => d.id == requestId);
    if (index == -1 || _respondedElsewhereIds.contains(requestId)) {
      _respondedElsewhereIds.remove(requestId);
      if (index != -1) {
        _drafts.removeAt(index);
      }
      pendingCountNotifier.value = _drafts.length;
      throw const LeaveReviewException(
        'Pengajuan ini sudah direspons',
        isAlreadyResponded: true,
      );
    }

    final item = _drafts.removeAt(index);
    pendingCountNotifier.value = _drafts.length;

    if (decision == LeaveDecision.approve) {
      return 'Pengajuan ${item.studentName} disetujui menjadi ${item.category.approvedDayStatusLabel}.';
    }
    return 'Pengajuan ${item.studentName} ditolak dan dicatat Alpha.';
  }
}
