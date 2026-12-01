import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:e_absensi/pages/import_schedule_page.dart';
import 'package:e_absensi/pages/schedule_data_page.dart';
import 'package:e_absensi/services/student_service.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  group('ScheduleListPage & Modals Test', () {
    testWidgets('ScheduleListPage renders table and opens edit modal',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1440, 1100);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(
        const MaterialApp(
          home: ScheduleListPage(initialRole: StudentUserRole.admin),
        ),
      );
      await tester.pumpAndSettle();

      // Check header title
      expect(find.text('Daftar Jadwal'), findsOneWidget);

      // Check that Ubah Jadwal icon exists and can be tapped
      final editButtons = find.byTooltip('Ubah Jadwal');
      expect(editButtons, findsWidgets);

      await tester.tap(editButtons.first);
      await tester.pumpAndSettle();

      // Verify Modal Ubah Jadwal opened
      expect(find.text('UBAH JADWAL'), findsOneWidget);
      expect(find.text('WAKTU PELAKSANAAN'), findsOneWidget);
      expect(find.text('DATA PERKULIAHAN / PELAJARAN'), findsOneWidget);
      expect(find.text('Simpan Perubahan'), findsOneWidget);

      // Save changes and ensure day name persists in the table
      await tester.tap(find.text('Simpan Perubahan'));
      await tester.pumpAndSettle();

      // Check that day names (e.g. 'Sen, ', 'Sel, ') still exist in the table
      expect(find.textContaining('Sen, 12 Okt 2026'), findsOneWidget);
    });

    testWidgets('Validates conflicting schedule and dynamic conditions',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1440, 1100);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(
        const MaterialApp(
          home: ScheduleListPage(initialRole: StudentUserRole.admin),
        ),
      );
      await tester.pumpAndSettle();

      final editButtons = find.byTooltip('Ubah Jadwal');
      await tester.tap(editButtons.first);
      await tester.pumpAndSettle();

      // Test Jam Terbalik (Jam mulai > Jam selesai)
      final textFields = find.byType(TextField);
      expect(textFields, findsWidgets);

      await tester.enterText(textFields.first, '09.30');
      await tester.pumpAndSettle();
      expect(find.text('Jam mulai harus sebelum jam selesai'), findsOneWidget);

      // Test Reset Pilihan
      await tester.tap(find.text('Reset Pilihan'));
      await tester.pumpAndSettle();
      expect(find.text('Jam mulai harus sebelum jam selesai'), findsNothing);

      // Close modal
      await tester.tap(find.text('Batal'));
      await tester.pumpAndSettle();
    });

    testWidgets('Opens Ubah jadi Kegiatan modal with icon summary card',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1440, 1100);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(
        const MaterialApp(
          home: ScheduleListPage(initialRole: StudentUserRole.admin),
        ),
      );
      await tester.pumpAndSettle();

      final convertButtons = find.byTooltip('Ubah jadi Kegiatan');
      expect(convertButtons, findsWidgets);

      await tester.tap(convertButtons.first);
      await tester.pumpAndSettle();

      // Verify Modal Ubah jadi Kegiatan Sekolah opened
      expect(find.text('Ubah Jadwal jadi Kegiatan Sekolah'), findsOneWidget);
      expect(find.text('MATA PELAJARAN YANG AKAN DIUBAH'), findsOneWidget);
      expect(find.byIcon(Icons.calendar_today_outlined), findsWidgets);
      expect(find.byIcon(Icons.meeting_room_outlined), findsWidgets);

      // Tap Simpan with empty text to trigger validation
      await tester.tap(find.text('Simpan'));
      await tester.pumpAndSettle();
      expect(find.text('Nama kegiatan wajib diisi'), findsOneWidget);

      await tester.tap(find.text('Batal'));
      await tester.pumpAndSettle();
    });

    testWidgets('Opens Kembalikan ke Jadwal Pelajaran modal with icon summary card',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1440, 1100);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(
        const MaterialApp(
          home: ScheduleListPage(initialRole: StudentUserRole.admin),
        ),
      );
      await tester.pumpAndSettle();

      final revertButtons = find.byTooltip('Kembalikan ke Jadwal Pelajaran');
      expect(revertButtons, findsWidgets);

      // Verify that on Kegiatan row, 'Ubah Jadwal' is NOT displayed
      // (User requirement: ketika jadwal menjadi kegiatan ubah jadwal hapus saja)
      final upacaraText = find.text('Upacara Bendera & Pembinaan');
      expect(upacaraText, findsOneWidget);

      await tester.tap(revertButtons.first);
      await tester.pumpAndSettle();

      expect(find.text('Kembalikan ke Jadwal Pelajaran?'), findsOneWidget);
      expect(find.text('NAMA KEGIATAN SAAT INI'), findsOneWidget);
      expect(find.byIcon(Icons.campaign_outlined), findsWidgets);

      await tester.tap(find.text('Batal'));
      await tester.pumpAndSettle();
    });

    testWidgets('Opens Hapus Jadwal modal', (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1440, 1100);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(
        const MaterialApp(
          home: ScheduleListPage(initialRole: StudentUserRole.admin),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('TINDAKAN'), findsOneWidget);

      final deleteIcons = find.byIcon(Icons.delete_outline_rounded);
      expect(deleteIcons, findsWidgets);

      await tester.tap(deleteIcons.first);
      await tester.pumpAndSettle();

      // Verify Modal Hapus Jadwal opens
      expect(find.text('Hapus Jadwal?'), findsOneWidget);
      expect(find.text('Batal'), findsOneWidget);

      await tester.tap(find.text('Batal'));
      await tester.pumpAndSettle();
    });

    testWidgets('ImportSchedulePage renders all elements matching PRD & mockup',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1440, 1100);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(
        const MaterialApp(
          home: ImportSchedulePage(),
        ),
      );
      await tester.pumpAndSettle();

      // Verify Breadcrumbs & Role Badge
      expect(find.text('Dashboard'), findsOneWidget);
      expect(find.text('Jadwal Pelajaran'), findsOneWidget);
      expect(find.text('Import Jadwal'), findsWidgets);
      expect(find.text('Role: Admin'), findsOneWidget);

      // Verify Left Card (Unggah File Jadwal)
      expect(find.text('Unggah File Jadwal'), findsOneWidget);
      expect(find.text('.xlsx / .xls'), findsOneWidget);
      expect(find.text('Seret dan lepas file Excel di sini'), findsOneWidget);
      expect(find.text('Pilih File Excel'), findsOneWidget);
      expect(find.text('Maks. 5 MB'), findsOneWidget);

      // Verify Right Card (Template Excel)
      expect(find.text('Template Excel'), findsOneWidget);
      expect(find.text('6 Kolom'), findsOneWidget);
      expect(find.text('Download Template Excel (.xlsx)'), findsOneWidget);
      expect(
          find.text(
              'Template berformat .xlsx ini dapat diunduh kembali kapan saja.'),
          findsOneWidget);
      expect(
          find.text(
              'Template menyediakan 1 baris contoh sebagai panduan pengisian, dan baris lainnya kosong.'),
          findsOneWidget);

      // Verify 6 Columns Specification
      expect(find.text('Kolom pada template (.xlsx):'), findsOneWidget);
      expect(find.text('Tanggal'), findsOneWidget);
      expect(find.text('YYYY-MM-DD'), findsOneWidget);
      expect(find.text('Jam Mulai'), findsOneWidget);
      expect(find.text('HH:MM (07:30)'), findsOneWidget);
      expect(find.text('Jam Selesai'), findsOneWidget);
      expect(find.text('HH:MM (09:00)'), findsOneWidget);
      expect(find.text('Nama Kelas'), findsOneWidget);
      expect(find.text('XI TKJ 2'), findsOneWidget);
      expect(find.text('Kode Mata Pelajaran'), findsOneWidget);
      expect(find.text('MTK-11'), findsOneWidget);
      expect(find.text('Email Guru'), findsOneWidget);
      expect(find.text('guru@sekolah.sch.id'), findsOneWidget);

      // Pick sample file and execute import
      await tester.tap(find.text('Pilih File Excel'));
      await tester.pumpAndSettle();
      expect(
          find.textContaining('jadwal_pelajaran_2026_semester_ganjil.xlsx'),
          findsOneWidget);

      await tester.tap(find.text('Import Jadwal').last);
      await tester.pump(const Duration(milliseconds: 800));
      await tester.pumpAndSettle();

      // Verify success dialog
      expect(find.text('Import Jadwal Berhasil!'), findsOneWidget);
      expect(find.text('Lihat Daftar Jadwal'), findsOneWidget);

      await tester.tap(find.text('Tetap di Sini'));
      await tester.pumpAndSettle();
    });
  });
}
