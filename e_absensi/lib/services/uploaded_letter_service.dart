import 'dart:async';

/// Role pengguna untuk Halaman 9 (Bagian Lihat-Saja): Surat yang Diunggah.
///
/// Sesuai PRD Halaman 9: hanya dapat diakses oleh Admin, Waka Kesiswaan,
/// Guru, dan Wali Kelas (murni lihat/pratinjau/unduh, tanpa aksi approve/reject).
/// Siswa dan Siswa Inti diarahkan ke Halaman "Tidak Punya Akses" (403).
enum UploadedLetterViewerRole {
  admin,
  wakaKesiswaan,
  guruMapel,
  waliKelas,
  wakaKurikulum,
  siswa,
  siswaInti,
}

extension UploadedLetterViewerRoleX on UploadedLetterViewerRole {
  bool get canAccess =>
      this != UploadedLetterViewerRole.siswa &&
      this != UploadedLetterViewerRole.siswaInti;

  String get badgeLabel {
    switch (this) {
      case UploadedLetterViewerRole.admin:
        return 'Admin';
      case UploadedLetterViewerRole.wakaKesiswaan:
        return 'Waka Kesiswaan';
      case UploadedLetterViewerRole.guruMapel:
        return 'Guru Mapel';
      case UploadedLetterViewerRole.waliKelas:
        return 'Wali Kelas';
      case UploadedLetterViewerRole.wakaKurikulum:
        return 'Waka Kurikulum';
      case UploadedLetterViewerRole.siswa:
        return 'Siswa';
      case UploadedLetterViewerRole.siswaInti:
        return 'Siswa Inti';
    }
  }

  String get displaySubtitle {
    switch (this) {
      case UploadedLetterViewerRole.admin:
        return 'Administrator Sistem';
      case UploadedLetterViewerRole.wakaKesiswaan:
        return 'Wakil Kepala Kesiswaan';
      case UploadedLetterViewerRole.guruMapel:
        return 'Guru Mata Pelajaran';
      case UploadedLetterViewerRole.waliKelas:
        return 'Wali Kelas XI IPA 1';
      case UploadedLetterViewerRole.wakaKurikulum:
        return 'Wakil Kepala Kurikulum';
      case UploadedLetterViewerRole.siswa:
        return 'Siswa';
      case UploadedLetterViewerRole.siswaInti:
        return 'Siswa Inti';
    }
  }
}

enum UploadedLetterType { dispensasi, pulangTatib }

extension UploadedLetterTypeX on UploadedLetterType {
  String get label {
    switch (this) {
      case UploadedLetterType.dispensasi:
        return 'Dispensasi';
      case UploadedLetterType.pulangTatib:
        return 'Pulang Tatib';
    }
  }
}

class UploadedLetterException implements Exception {
  final String message;

  const UploadedLetterException(this.message);

  @override
  String toString() => message;
}

class UploadedLetterItem {
  final int id;
  final String studentName;
  final String className;
  final DateTime uploadDate;
  final UploadedLetterType letterType;
  final String uploadedByName;
  final String notes;
  final String fileName;
  final String fileFormat;
  final String fileSizeLabel;
  final String previewSummary;

  const UploadedLetterItem({
    required this.id,
    required this.studentName,
    required this.className,
    required this.uploadDate,
    required this.letterType,
    required this.uploadedByName,
    required this.notes,
    required this.fileName,
    required this.fileFormat,
    required this.fileSizeLabel,
    required this.previewSummary,
  });
}

class UploadedLetterListResult {
  final List<UploadedLetterItem> items;
  final List<String> availableClasses;

  const UploadedLetterListResult({
    required this.items,
    required this.availableClasses,
  });
}

abstract class UploadedLetterApiService {
  Future<UploadedLetterListResult> getUploadedLetters({
    String search = '',
    DateTime? dateFilter,
    String? classFilter,
    UploadedLetterType? typeFilter,
  });

  Future<String> downloadLetter(UploadedLetterItem item);
}

String formatUploadedLetterDate(DateTime date) {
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

String formatLetterInputDate(DateTime date) {
  final m = date.month.toString().padLeft(2, '0');
  final d = date.day.toString().padLeft(2, '0');
  return '$m/$d/${date.year}';
}

/// Implementasi dummy backend-ready untuk Halaman Surat yang Diunggah (Admin/Guru/Wali/Waka).
class DummyUploadedLetterApiService implements UploadedLetterApiService {
  DummyUploadedLetterApiService({
    this.simulatedDelay = const Duration(milliseconds: 180),
  });

  static final DummyUploadedLetterApiService shared =
      DummyUploadedLetterApiService();

  final Duration simulatedDelay;
  bool simulateNextFetchError = false;

  static const List<String> _classes = ['XI IPA 1', 'X IPA 1', 'X IPA 2'];

  static final List<UploadedLetterItem> _seedLetters = [
    UploadedLetterItem(
      id: 1,
      studentName: 'Rizky Maulana',
      className: 'XI IPA 1',
      uploadDate: DateTime(2026, 11, 27),
      letterType: UploadedLetterType.dispensasi,
      uploadedByName: 'Aulia Rahman (Siswa Inti)',
      notes: 'Seleksi Olimpiade Sains Nasional tingkat kota.',
      fileName: 'Surat_Dispensasi_OSN.pdf',
      fileFormat: 'PDF',
      fileSizeLabel: '420 KB',
      previewSummary:
          'Surat Dispensasi resmi keikutsertaan Seleksi Olimpiade Sains Nasional (OSN) tingkat kota atas nama Rizky Maulana (XI IPA 1) pada 27 November 2026.',
    ),
    UploadedLetterItem(
      id: 2,
      studentName: 'Bagas Pratama',
      className: 'X IPA 1',
      uploadDate: DateTime(2026, 11, 27),
      letterType: UploadedLetterType.pulangTatib,
      uploadedByName: 'Siti Aminah (Siswa Inti)',
      notes: 'Izin pulang awal karena keperluan keluarga.',
      fileName: 'Pulang_Tatib_Bagas.pdf',
      fileFormat: 'PDF',
      fileSizeLabel: '315 KB',
      previewSummary:
          'Surat Izin Pulang Awal (Tatib) untuk Bagas Pratama (X IPA 1) dengan persetujuan piket/tatib tertanggal 27 November 2026.',
    ),
    UploadedLetterItem(
      id: 3,
      studentName: 'Nadia Putri Lestari',
      className: 'X IPA 2',
      uploadDate: DateTime(2026, 11, 26),
      letterType: UploadedLetterType.dispensasi,
      uploadedByName: 'Dewi Kartika (Siswa Inti)',
      notes: 'Delegasi lomba debat Bahasa Inggris SMA.',
      fileName: 'Dispensasi_Debat_Nadia.docx',
      fileFormat: 'DOCX',
      fileSizeLabel: '185 KB',
      previewSummary:
          'Surat Dispensasi delegasi lomba debat Bahasa Inggris tingkat SMA untuk Nadia Putri Lestari (X IPA 2) pada 26 November 2026.',
    ),
    UploadedLetterItem(
      id: 4,
      studentName: 'Fajar Ramadhan',
      className: 'XI IPA 1',
      uploadDate: DateTime(2026, 11, 25),
      letterType: UploadedLetterType.pulangTatib,
      uploadedByName: 'Aulia Rahman (Siswa Inti)',
      notes: 'Izin pulang lebih awal untuk pemeriksaan medis.',
      fileName: 'Pulang_Tatib_Fajar.pdf',
      fileFormat: 'PDF',
      fileSizeLabel: '290 KB',
      previewSummary:
          'Surat Keterangan Pulang Tatib untuk Fajar Ramadhan (XI IPA 1) terkait jadwal pemeriksaan medis tertanggal 25 November 2026.',
    ),
    UploadedLetterItem(
      id: 5,
      studentName: 'Clara Wijaya',
      className: 'X IPA 1',
      uploadDate: DateTime(2026, 11, 24),
      letterType: UploadedLetterType.dispensasi,
      uploadedByName: 'Siti Aminah (Siswa Inti)',
      notes: 'Pelatihan tim Paskibra tingkat kecamatan.',
      fileName: 'Surat_Dispensasi_Clara.pdf',
      fileFormat: 'PDF',
      fileSizeLabel: '360 KB',
      previewSummary:
          'Surat Dispensasi kegiatan pelatihan Paskibra tingkat kecamatan atas nama Clara Wijaya (X IPA 1) tertanggal 24 November 2026.',
    ),
  ];

  @override
  Future<UploadedLetterListResult> getUploadedLetters({
    String search = '',
    DateTime? dateFilter,
    String? classFilter,
    UploadedLetterType? typeFilter,
  }) async {
    if (simulatedDelay > Duration.zero) {
      await Future.delayed(simulatedDelay);
    }

    if (simulateNextFetchError) {
      simulateNextFetchError = false;
      throw const UploadedLetterException('Gagal memuat data. Coba lagi.');
    }

    final query = search.trim().toLowerCase();
    final filtered = _seedLetters.where((item) {
      if (query.isNotEmpty &&
          !item.studentName.toLowerCase().contains(query) &&
          !item.uploadedByName.toLowerCase().contains(query)) {
        return false;
      }
      if (dateFilter != null) {
        final sameDay = item.uploadDate.year == dateFilter.year &&
            item.uploadDate.month == dateFilter.month &&
            item.uploadDate.day == dateFilter.day;
        if (!sameDay) return false;
      }
      if (classFilter != null &&
          classFilter.isNotEmpty &&
          classFilter != 'Semua Kelas' &&
          item.className != classFilter) {
        return false;
      }
      if (typeFilter != null && item.letterType != typeFilter) {
        return false;
      }
      return true;
    }).toList();

    return UploadedLetterListResult(
      items: filtered,
      availableClasses: _classes,
    );
  }

  @override
  Future<String> downloadLetter(UploadedLetterItem item) async {
    if (simulatedDelay > Duration.zero) {
      await Future.delayed(const Duration(milliseconds: 120));
    }
    return 'Berkas "${item.fileName}" berhasil diunduh.';
  }
}
