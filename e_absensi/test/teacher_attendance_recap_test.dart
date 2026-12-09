import 'package:e_absensi/pages/my_teaching_attendance_page.dart';
import 'package:e_absensi/pages/teacher_attendance_page.dart';
import 'package:e_absensi/pages/teacher_attendance_recap_page.dart';
import 'package:e_absensi/services/my_teaching_attendance_service.dart';
import 'package:e_absensi/services/teacher_attendance_service.dart';
import 'package:e_absensi/widgets/app_sidebar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  Future<void> setSurface(WidgetTester tester, Size size) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  }

  group('PRD Section 5: Rekap & Export Kehadiran Guru', () {
    test('exportTeacherAttendanceExcel includes audit fields and validates 0 rows & forbidden access',
        () async {
      final service = DummyTeacherAttendanceApiService(
        simulatedDelay: Duration.zero,
      );

      final result = await service.exportTeacherAttendanceExcel(
        startDate: DateTime(2024, 10, 15),
        endDate: DateTime(2024, 10, 16),
        onlySelfConfirmed: true,
        role: TeacherAttendanceUserRole.admin,
      );

      expect(result.rows, isNotEmpty);
      expect(
        TeacherAttendanceExportRow.xlsxColumns,
        containsAll([
          'Konfirmasi Mandiri',
          'Metode Konfirmasi',
          'Keterangan',
          'Alasan Koreksi',
        ]),
      );
      expect(result.rows.every((r) => r.konfirmasiMandiri == 'Ya'), isTrue);
      expect(
        result.rows.every((r) => r.confirmationMethod == 'kode_cadangan'),
        isTrue,
      );

      // 0 rows -> emptyExport error
      await expectLater(
        () => service.exportTeacherAttendanceExcel(
          startDate: DateTime(2024, 1, 1),
          endDate: DateTime(2024, 1, 5),
          role: TeacherAttendanceUserRole.admin,
        ),
        throwsA(
          isA<TeacherAttendanceException>().having(
            (e) => e.message,
            'message',
            'Tidak ada data pada rentang ini untuk diekspor',
          ),
        ),
      );

      // Forbidden role -> 403 Tidak punya akses
      await expectLater(
        () => service.exportTeacherAttendanceExcel(
          startDate: DateTime(2024, 10, 16),
          endDate: DateTime(2024, 10, 16),
          role: TeacherAttendanceUserRole.guruMapel,
        ),
        throwsA(
          isA<TeacherAttendanceException>().having(
            (e) => e.message,
            'message',
            'Tidak punya akses',
          ),
        ),
      );
    });

    test('Guru exportMyRecap rejects exporting another teacher (403 FORBIDDEN) and empty range',
        () async {
      final service = DummyMyTeachingAttendanceApiService(
        simulatedDelay: Duration.zero,
      );

      await expectLater(
        () => service.exportMyRecap(
          startDate: DateTime(2026, 12, 1),
          endDate: DateTime(2026, 12, 7),
          saveFileName: 'rekap.xlsx',
          requestedTeacherId: 'other_teacher_99',
          role: MyTeachingAttendanceUserRole.guruMapel,
        ),
        throwsA(
          isA<MyTeachingAttendanceException>().having(
            (e) => e.message,
            'message',
            'Tidak punya akses',
          ),
        ),
      );

      await expectLater(
        () => service.exportMyRecap(
          startDate: DateTime(2026, 1, 1),
          endDate: DateTime(2026, 1, 5),
          saveFileName: 'rekap.xlsx',
          role: MyTeachingAttendanceUserRole.guruMapel,
        ),
        throwsA(
          isA<MyTeachingAttendanceException>().having(
            (e) => e.message,
            'message',
            'Tidak ada data pada rentang ini untuk diekspor',
          ),
        ),
      );
    });

    testWidgets(
        'TeacherAttendanceRecapPage renders KPIs, audit table, Export Excel (.xlsx), async export_jobs, 0 rows dialog, and PDF preview',
        (tester) async {
      await setSurface(tester, const Size(1440, 1000));
      final service = DummyTeacherAttendanceApiService(
        simulatedDelay: Duration.zero,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: TeacherAttendanceRecapPage(
            apiService: service,
            currentRole: TeacherAttendanceUserRole.admin,
          ),
        ),
      );
      await tester.pumpAndSettle();

      // AppSidebar terbaru & header F6.5
      expect(find.byType(AppSidebar), findsOneWidget);
      expect(find.text('Hak akses'), findsNothing);
      expect(find.text('Rekap Kehadiran Guru'), findsOneWidget);
      expect(find.text('Akses Penuh: Semua Guru'), findsOneWidget);

      // Kolom audit PRD Section 5
      expect(find.text('Total Jadwal Mengajar'), findsOneWidget);
      expect(find.text('Konfirmasi Mandiri'), findsNWidgets(2));
      expect(find.text('Metode Konfirmasi'), findsOneWidget);
      expect(find.text('Alasan Koreksi'), findsOneWidget);
      expect(find.text('qr_scan'), findsWidgets);
      expect(find.text('kode_cadangan'), findsWidgets);
      expect(find.text('manual_correction'), findsWidgets);
      expect(find.text('Ya • Mandiri'), findsNWidgets(2));

      // Filter Hanya Konfirmasi Mandiri lalu Export Excel (.xlsx)
      await tester.tap(find.byKey(const Key('recap_self_confirm_dropdown')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Hanya Konfirmasi Mandiri').last);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('recap_apply_filter_btn')));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('recap_export_excel_button')));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Export Excel berhasil:'),
        findsOneWidget,
      );

      // Uji rentang besar (async export_jobs + Epic 12 EXPORT_COMPLETED)
      await tester.tap(find.byKey(const Key('recap_date_tanggal_mulai')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('recap_dialog_start_date')),
        '01/01/2024',
      );
      await tester.enterText(
        find.byKey(const Key('recap_dialog_end_date')),
        '16/10/2024',
      );
      await tester.tap(find.byKey(const Key('recap_dialog_apply_date')));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('recap_export_excel_button')));
      await tester.pump();
      expect(
        find.text(
          'Sedang memproses export, Anda akan menerima notifikasi begitu selesai',
        ),
        findsOneWidget,
      );
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('epic12_banner_EXPORT_COMPLETED')),
        findsOneWidget,
      );

      // Uji 0 baris -> dialog "Tidak ada data pada rentang ini untuk diekspor"
      await tester.tap(find.byKey(const Key('recap_date_tanggal_mulai')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('recap_dialog_start_date')),
        '01/01/2024',
      );
      await tester.enterText(
        find.byKey(const Key('recap_dialog_end_date')),
        '05/01/2024',
      );
      await tester.tap(find.byKey(const Key('recap_dialog_apply_date')));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('recap_export_excel_button')));
      await tester.pumpAndSettle();
      expect(
        find.text('Tidak ada data pada rentang ini untuk diekspor'),
        findsOneWidget,
      );
      await tester.tap(find.text('Tutup'));
      await tester.pumpAndSettle();

      // Uji Pratinjau Cetak Laporan PDF
      await tester.tap(find.byKey(const Key('recap_open_pdf_preview_button')));
      await tester.pumpAndSettle();
      expect(find.text('Cetak Laporan PDF (F6.5)'), findsOneWidget);
      expect(find.text('LAPORAN REKAPITULASI KEHADIRAN GURU'), findsOneWidget);

      await tester.tap(find.byKey(const Key('pdf_back_to_recap_btn')));
      await tester.pumpAndSettle();
      expect(find.text('Rekap Kehadiran Guru'), findsOneWidget);
    });

    testWidgets(
        'TeacherAttendancePage top Export Excel follows active filters and shows 0-row dialog',
        (tester) async {
      await setSurface(tester, const Size(1440, 1000));
      final service = DummyTeacherAttendanceApiService(
        simulatedDelay: Duration.zero,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: TeacherAttendancePage(apiService: service),
        ),
      );
      await tester.pumpAndSettle();

      // Export Excel mengikuti filter aktif
      await tester.tap(find.byKey(const Key('self_confirmed_filter_toggle')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('main_export_excel_button')));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('(2 baris)'),
        findsOneWidget,
      );

      // Cari teks yang tidak ada -> 0 baris -> dialog "Tidak ada data pada rentang ini untuk diekspor"
      await tester.enterText(
        find.byKey(const Key('search_teacher_attendance_input')),
        'tidak-ada',
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('main_export_excel_button')));
      await tester.pumpAndSettle();
      expect(
        find.text('Tidak ada data pada rentang ini untuk diekspor'),
        findsOneWidget,
      );
    });

    testWidgets(
        'MyTeachingAttendancePage Unduh Rekap provides Bulan ini / Semester ini / Pilih rentang presets & validates empty range',
        (tester) async {
      await setSurface(tester, const Size(1440, 1000));
      final service = DummyMyTeachingAttendanceApiService(
        simulatedDelay: Duration.zero,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: MyTeachingAttendancePage(
            apiService: service,
            currentRole: MyTeachingAttendanceUserRole.guruMapel,
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('download_my_recap_button')));
      await tester.pumpAndSettle();

      expect(find.text('Bulan ini'), findsOneWidget);
      expect(find.text('Semester ini'), findsOneWidget);
      expect(find.text('Pilih rentang'), findsOneWidget);

      await tester.tap(find.byKey(const Key('export_preset_pilih_rentang')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('export_custom_start_input')),
        '01/01/2026',
      );
      await tester.enterText(
        find.byKey(const Key('export_custom_end_input')),
        '05/01/2026',
      );
      await tester.tap(find.byKey(const Key('confirm_export_recap_button')));
      await tester.pumpAndSettle();

      expect(
        find.text('Tidak ada data pada rentang ini untuk diekspor'),
        findsOneWidget,
      );
    });
  });
}
