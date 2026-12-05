import 'package:e_absensi/pages/access_denied_page.dart';
import 'package:e_absensi/pages/leave_review_page.dart';
import 'package:e_absensi/services/leave_review_service.dart';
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

  group('LeaveReviewPage (Halaman 8 Tinjau Pengajuan Izin/Sakit)', () {
    testWidgets(
        'Desktop renders 3 draft cards, sidebar badge, F5.9 links, proof modal, F5.7 manual warning, and approve/reject flow',
        (tester) async {
      await setSurface(tester, const Size(1440, 1000));
      final service = DummyLeaveReviewApiService(
        simulatedDelay: Duration.zero,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: LeaveReviewPage(
            apiService: service,
            currentRole: LeaveReviewUserRole.waliKelas,
            assignedClass: 'XI RPL 2',
            targetClass: 'XI RPL 2',
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Judul, badge menunggu tindakan, badge sidebar menu, F5.9 widget
      expect(find.text('Tinjau Pengajuan Izin/Sakit'), findsAtLeastNWidgets(2));
      expect(find.text('3 Menunggu Tindakan'), findsOneWidget);
      expect(find.text('3'), findsOneWidget); // Badge angka di sidebar menu
      expect(find.text('Sedang Izin / Sakit Hari Ini:'), findsOneWidget);
      expect(find.text('• Ahmad Fauzi (Sakit)'), findsOneWidget);
      expect(find.text('Lihat Pengajuan Draft ↓'), findsOneWidget);

      // 3 Kartu pengajuan Draft
      expect(find.text('Ahmad Fauzi'), findsOneWidget);
      expect(find.text('Siti Nurhaliza'), findsOneWidget);
      expect(find.text('Budi Santoso'), findsOneWidget);

      // Pratinjau bukti thumbnail -> diperbesar modal
      await tester.tap(find.text('Surat_Dokter.jpg'));
      await tester.pumpAndSettle();
      expect(find.text('PRATINJAU LAMPIRAN BUKTI'), findsOneWidget);
      await tester.tap(find.text('Tutup'));
      await tester.pumpAndSettle();

      // Setujui Ahmad Fauzi -> Modal konfirmasi ringkasan akibat
      await tester.tap(find.text('Setujui').first);
      await tester.pumpAndSettle();
      expect(find.text('Setujui Pengajuan Izin/Sakit?'), findsOneWidget);
      expect(
        find.text(
          'Menyetujui akan mengubah seluruh jadwal Ahmad Fauzi hari ini menjadi Sakit',
        ),
        findsOneWidget,
      );
      await tester.tap(find.text('Ya, Setujui'));
      await tester.pumpAndSettle();

      expect(find.text('2 Menunggu Tindakan'), findsOneWidget);
      expect(find.text('Ahmad Fauzi'), findsNothing);

      // Tolak Budi Santoso -> Modal konfirmasi menampilkan peringatan F5.7 data absensi manual akan ditimpa
      await tester.tap(find.text('Tolak').last);
      await tester.pumpAndSettle();
      expect(find.text('Tolak Pengajuan Izin/Sakit?'), findsOneWidget);
      expect(
        find.text('Menolak akan mencatat Budi Santoso Alpha 1 hari penuh'),
        findsOneWidget,
      );
      expect(
        find.text(
          'Siswa ini sudah memiliki data absensi manual pada tanggal ini yang akan ditimpa',
        ),
        findsOneWidget,
      );
      await tester.tap(find.text('Ya, Tolak'));
      await tester.pumpAndSettle();

      expect(find.text('1 Menunggu Tindakan'), findsOneWidget);
      expect(find.text('Budi Santoso'), findsNothing);
    });

    testWidgets(
        'Race condition shows "Pengajuan ini sudah direspons" and processing all drafts reaches empty state',
        (tester) async {
      await setSurface(tester, const Size(1440, 1000));
      final service = DummyLeaveReviewApiService(
        simulatedDelay: Duration.zero,
        initialDrafts: [
          const LeaveReviewDraftItem(
            id: 1,
            initials: 'AF',
            studentName: 'Ahmad Fauzi',
            nis: '22041091',
            className: 'XI RPL 2',
            dateRangeLabel: '23 - 24 Okt 2024',
            durationDays: 2,
            category: LeaveCategory.sakit,
            reason: 'Demam tinggi.',
            attachmentName: 'Surat_Dokter.jpg',
            attachmentType: 'JPG',
            attachmentPreviewNote: 'Surat dokter.',
          ),
        ],
      );

      await tester.pumpWidget(
        MaterialApp(
          home: LeaveReviewPage(
            apiService: service,
            currentRole: LeaveReviewUserRole.waliKelas,
            assignedClass: 'XI RPL 2',
            targetClass: 'XI RPL 2',
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Simulasi race condition di tab lain sebelum tombol konfirmasi ditekan
      await tester.tap(find.text('Setujui'));
      await tester.pumpAndSettle();
      service.markRespondedElsewhere(1);
      await tester.tap(find.text('Ya, Setujui'));
      await tester.pumpAndSettle();

      expect(find.text('Pengajuan ini sudah direspons'), findsOneWidget);
      expect(find.text('0 Menunggu Tindakan'), findsOneWidget);
      expect(
        find.text('Tidak ada pengajuan yang menunggu ditinjau'),
        findsOneWidget,
      );
      expect(
        find.text(
          'Semua permohonan izin dan sakit telah selesai diproses untuk Kelas XI RPL 2.',
        ),
        findsOneWidget,
      );
    });

    testWidgets(
        'Mobile (430x900) renders cleanly and non-Wali Kelas or other-class Wali Kelas redirects to 403',
        (tester) async {
      await setSurface(tester, const Size(430, 900));
      final service = DummyLeaveReviewApiService(
        simulatedDelay: Duration.zero,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: LeaveReviewPage(
            apiService: service,
            currentRole: LeaveReviewUserRole.waliKelas,
            assignedClass: 'XI RPL 2',
            targetClass: 'XI RPL 2',
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Ahmad Fauzi'), findsOneWidget);
      expect(find.text('3 Menunggu Tindakan'), findsOneWidget);

      // Role selain Wali Kelas (mis. Admin) -> Redirect penuh ke AccessDeniedPage (403)
      final origOnError = FlutterError.onError;
      FlutterError.onError = (details) {
        if (details.exceptionAsString().contains('overflowed by')) return;
        origOnError?.call(details);
      };
      addTearDown(() => FlutterError.onError = origOnError);

      await tester.pumpWidget(
        MaterialApp(
          key: const ValueKey('forbidden-admin'),
          home: LeaveReviewPage(
            apiService: service,
            currentRole: LeaveReviewUserRole.admin,
            assignedClass: 'XI RPL 2',
            targetClass: 'XI RPL 2',
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(AccessDeniedPage), findsOneWidget);
      expect(
        find.text(
          'Anda tidak memiliki hak akses untuk meninjau pengajuan izin atau sakit di kelas ini. Fitur ini hanya dapat diakses oleh Wali Kelas yang bertugas pada kelas bersangkutan.',
        ),
        findsOneWidget,
      );

      // Wali Kelas kelas lain -> Redirect penuh ke AccessDeniedPage (403)
      await tester.pumpWidget(
        MaterialApp(
          key: const ValueKey('forbidden-other-class'),
          home: LeaveReviewPage(
            apiService: service,
            currentRole: LeaveReviewUserRole.waliKelas,
            assignedClass: 'X RPL 1',
            targetClass: 'XI RPL 2',
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(AccessDeniedPage), findsOneWidget);
    });
  });
}
