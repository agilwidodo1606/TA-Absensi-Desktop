import 'dart:async';

/// Status pengajuan izin/sakit siswa (PRD Halaman 7).
enum MyLeaveSubmissionStatus { draft, approved, rejected }

extension MyLeaveSubmissionStatusX on MyLeaveSubmissionStatus {
  String get filterTabLabel {
    switch (this) {
      case MyLeaveSubmissionStatus.draft:
        return 'Draft / Menunggu';
      case MyLeaveSubmissionStatus.approved:
        return 'Disetujui';
      case MyLeaveSubmissionStatus.rejected:
        return 'Ditolak';
    }
  }

  String get badgeUppercase {
    switch (this) {
      case MyLeaveSubmissionStatus.draft:
        return 'MENUNGGU VALIDASI';
      case MyLeaveSubmissionStatus.approved:
        return 'DISETUJUI';
      case MyLeaveSubmissionStatus.rejected:
        return 'DITOLAK';
    }
  }

  /// Subteks ramah persis sesuai spesifikasi PRD Halaman 7.
  String get friendlyHeadline {
    switch (this) {
      case MyLeaveSubmissionStatus.draft:
        return 'Menunggu ditinjau Wali Kelas';
      case MyLeaveSubmissionStatus.approved:
        return 'Absensi Anda sudah tercatat sesuai pengajuan';
      case MyLeaveSubmissionStatus.rejected:
        return 'Pengajuan ditolak, Anda tercatat Alpha untuk hari ini';
    }
  }

  String get historyChipLabel {
    switch (this) {
      case MyLeaveSubmissionStatus.draft:
        return 'Menunggu';
      case MyLeaveSubmissionStatus.approved:
        return 'Disetujui';
      case MyLeaveSubmissionStatus.rejected:
        return 'Ditolak';
    }
  }
}

enum MyLeaveSubmissionType { sakit, izin }

extension MyLeaveSubmissionTypeX on MyLeaveSubmissionType {
  String get shortLabel => this == MyLeaveSubmissionType.sakit ? 'Sakit' : 'Izin';
  String get detailTitle =>
      this == MyLeaveSubmissionType.sakit ? 'Izin Sakit' : 'Izin Tidak Masuk';
}

class MyLeaveAttachment {
  final String fileName;
  final String format; // "PDF" / "JPG"
  final String sizeLabel;

  const MyLeaveAttachment({
    required this.fileName,
    required this.format,
    required this.sizeLabel,
  });
}

class MyLeaveSubmissionItem {
  final int id;
  final MyLeaveSubmissionType type;
  final String titleOverride;
  final String submittedAtLabel;
  final String submittedDateLine;
  final String submittedTimeLine;
  final String dateRangeFullLabel;
  final String dateRangeCompactLabel;
  final int durationDays;
  final String reason;
  final String shortReason;
  final String reviewerName;
  final MyLeaveSubmissionStatus status;
  final List<MyLeaveAttachment> attachments;

  const MyLeaveSubmissionItem({
    required this.id,
    required this.type,
    required this.titleOverride,
    required this.submittedAtLabel,
    required this.submittedDateLine,
    required this.submittedTimeLine,
    required this.dateRangeFullLabel,
    required this.dateRangeCompactLabel,
    required this.durationDays,
    required this.reason,
    required this.shortReason,
    required this.reviewerName,
    required this.status,
    this.attachments = const [],
  });
}

class MyLeaveStatusException implements Exception {
  final String message;

  const MyLeaveStatusException(this.message);

  @override
  String toString() => message;
}

abstract class MyLeaveStatusApiService {
  Future<List<MyLeaveSubmissionItem>> getMySubmissions();

  Future<String> downloadReceipt(MyLeaveSubmissionItem item);
}

/// Implementasi dummy backend-ready untuk Halaman 7: Status Pengajuan Saya (Siswa).
class DummyMyLeaveStatusApiService implements MyLeaveStatusApiService {
  DummyMyLeaveStatusApiService({
    this.simulatedDelay = const Duration(milliseconds: 180),
    List<MyLeaveSubmissionItem>? initialSubmissions,
  }) : _submissions = List<MyLeaveSubmissionItem>.from(
          initialSubmissions ?? _buildSeedSubmissions(),
        );

  static final DummyMyLeaveStatusApiService shared =
      DummyMyLeaveStatusApiService();

  final Duration simulatedDelay;
  final List<MyLeaveSubmissionItem> _submissions;

  bool simulateNextFetchError = false;

  static List<MyLeaveSubmissionItem> _buildSeedSubmissions() => [
        const MyLeaveSubmissionItem(
          id: 4,
          type: MyLeaveSubmissionType.sakit,
          titleOverride: 'Izin Sakit',
          submittedAtLabel: '14 Okt 2026, 06:45 WIB',
          submittedDateLine: '14 Oktober 2026',
          submittedTimeLine: '(06:45 WIB)',
          dateRangeFullLabel: '14 Oktober 2026 - 15 Oktober 2026',
          dateRangeCompactLabel: '14 - 15 Okt 2026',
          durationDays: 2,
          reason:
              'Demam tinggi dan gejala tipes sejak kemarin malam. Disarankan dokter klinik untuk istirahat total selama 2 hari kalender kerja sekolah.',
          shortReason: 'Gejala demam dan tipes',
          reviewerName: 'Pak Tono, S.Kom (Wali Kelas XII TKJ 1)',
          status: MyLeaveSubmissionStatus.draft,
          attachments: [
            MyLeaveAttachment(
              fileName: 'Surat_Dokter_Klinik_Sehat.pdf',
              format: 'PDF',
              sizeLabel: '1.4 MB',
            ),
            MyLeaveAttachment(
              fileName: 'Foto_Resep_Obat.jpg',
              format: 'JPG',
              sizeLabel: '840 KB',
            ),
          ],
        ),
        const MyLeaveSubmissionItem(
          id: 1,
          type: MyLeaveSubmissionType.sakit,
          titleOverride: 'Izin Sakit',
          submittedAtLabel: '28 Sep 2026, 06:45 WIB',
          submittedDateLine: '28 September 2026',
          submittedTimeLine: '(06:45 WIB)',
          dateRangeFullLabel: '28 September 2026',
          dateRangeCompactLabel: '28 Sep 2026',
          durationDays: 1,
          reason:
              'Sakit flu berat dan demam tinggi disertai pusing sejak dini hari.',
          shortReason: 'Sakit flu berat dan demam tinggi',
          reviewerName: 'Pak Tono, S.Kom (Wali Kelas XII TKJ 1)',
          status: MyLeaveSubmissionStatus.approved,
          attachments: [
            MyLeaveAttachment(
              fileName: 'Surat_Keterangan_Dokter.pdf',
              format: 'PDF',
              sizeLabel: '980 KB',
            ),
          ],
        ),
        const MyLeaveSubmissionItem(
          id: 2,
          type: MyLeaveSubmissionType.izin,
          titleOverride: 'Izin Keperluan Keluarga',
          submittedAtLabel: '12 Agu 2026, 07:15 WIB',
          submittedDateLine: '12 Agustus 2026',
          submittedTimeLine: '(07:15 WIB)',
          dateRangeFullLabel: '13 Agustus 2026 - 14 Agustus 2026',
          dateRangeCompactLabel: '13 Agu - 14 Agu 2026',
          durationDays: 2,
          reason: 'Menghadiri acara pernikahan keluarga di luar kota.',
          shortReason: 'Menghadiri acara pernikahan keluarga di luar kota',
          reviewerName: 'Pak Tono, S.Kom (Wali Kelas XII TKJ 1)',
          status: MyLeaveSubmissionStatus.approved,
          attachments: [
            MyLeaveAttachment(
              fileName: 'Surat_Izin_Orang_Tua.pdf',
              format: 'PDF',
              sizeLabel: '620 KB',
            ),
          ],
        ),
        const MyLeaveSubmissionItem(
          id: 3,
          type: MyLeaveSubmissionType.izin,
          titleOverride: 'Izin Urusan Administrasi',
          submittedAtLabel: '21 Jul 2026, 08:30 WIB',
          submittedDateLine: '21 Juli 2026',
          submittedTimeLine: '(08:30 WIB)',
          dateRangeFullLabel: '21 Juli 2026',
          dateRangeCompactLabel: '21 Jul 2026',
          durationDays: 1,
          reason:
              'Keperluan mendadak perpanjangan KTP/KK tanpa melampirkan surat pengantar RT/RW resmi.',
          shortReason: 'Keperluan mendadak perpanjangan KTP/KK',
          reviewerName: 'Pak Tono, S.Kom (Wali Kelas XII TKJ 1)',
          status: MyLeaveSubmissionStatus.rejected,
        ),
      ];

  @override
  Future<List<MyLeaveSubmissionItem>> getMySubmissions() async {
    if (simulatedDelay > Duration.zero) {
      await Future.delayed(simulatedDelay);
    }
    if (simulateNextFetchError) {
      simulateNextFetchError = false;
      throw const MyLeaveStatusException('Gagal memuat data. Coba lagi.');
    }
    return List<MyLeaveSubmissionItem>.unmodifiable(_submissions);
  }

  @override
  Future<String> downloadReceipt(MyLeaveSubmissionItem item) async {
    if (simulatedDelay > Duration.zero) {
      await Future.delayed(const Duration(milliseconds: 100));
    }
    return 'Tanda bukti pengajuan #${item.id} (${item.titleOverride}) berhasil diunduh.';
  }
}
