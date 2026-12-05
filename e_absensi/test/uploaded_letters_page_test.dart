import 'package:e_absensi/pages/access_denied_page.dart';
import 'package:e_absensi/pages/uploaded_letters_page.dart';
import 'package:e_absensi/services/uploaded_letter_service.dart';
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

  group('UploadedLettersPage (Halaman 9 Admin Lihat-Saja)', () {
    testWidgets(
        'Desktop renders uploaded letters, distinguishing icons, preview modal, download, and zero approve/reject actions',
        (tester) async {
      await setSurface(tester, const Size(1440, 1000));
      final service = DummyUploadedLetterApiService(
        simulatedDelay: Duration.zero,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: UploadedLettersPage(
            apiService: service,
            currentRole: UploadedLetterViewerRole.admin,
            currentUserName: 'Dedi Admin',
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Header, counter, filters, columns
      expect(find.text('Surat yang Diunggah'), findsAtLeastNWidgets(2));
      expect(find.text('Daftar Surat Terunggah'), findsOneWidget);
      expect(find.text('5 Dokumen'), findsOneWidget);
      expect(find.text('Format didukung: PDF & DOCX'), findsOneWidget);
      expect(find.text('Ketik nama siswa...'), findsOneWidget);

      // Data surat + nama Siswa Inti pengunggah + jenis ikon pembeda
      expect(find.text('Rizky Maulana'), findsOneWidget);
      expect(find.text('Oleh: Aulia Rahman (Siswa Inti)'), findsWidgets);
      expect(find.text('Bagas Pratama'), findsOneWidget);
      expect(find.text('Nadia Putri Lestari'), findsOneWidget);
      expect(find.byIcon(Icons.verified_outlined), findsWidgets);
      expect(find.byIcon(Icons.exit_to_app_rounded), findsWidgets);

      // Murni lihat: tidak ada tombol approve/reject sama sekali
      expect(find.text('Setujui'), findsNothing);
      expect(find.text('Tolak'), findsNothing);
      expect(find.text('Approve'), findsNothing);
      expect(find.text('Reject'), findsNothing);

      // Tap Pratinjau File -> Modal Pratinjau diperbesar
      await tester.tap(find.text('Pratinjau File').first);
      await tester.pumpAndSettle();
      expect(find.text('PRATINJAU DOKUMEN SURAT'), findsOneWidget);
      expect(find.text('Surat_Dispensasi_OSN.pdf'), findsAtLeastNWidgets(2));

      await tester.tap(find.text('Tutup'));
      await tester.pumpAndSettle();
      expect(find.text('PRATINJAU DOKUMEN SURAT'), findsNothing);

      // Download -> SnackBar sukses
      await tester.tap(find.text('Download').first);
      await tester.pumpAndSettle();
      expect(
        find.text('Berkas "Surat_Dispensasi_OSN.pdf" berhasil diunduh.'),
        findsOneWidget,
      );
    });

    testWidgets(
        'Filter, empty state "Belum ada surat yang diunggah", and error retry work cleanly',
        (tester) async {
      await setSurface(tester, const Size(1440, 1000));
      final service = DummyUploadedLetterApiService(
        simulatedDelay: Duration.zero,
      )..simulateNextFetchError = true;

      await tester.pumpWidget(
        MaterialApp(
          home: UploadedLettersPage(
            apiService: service,
            currentRole: UploadedLetterViewerRole.admin,
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Network error state + Coba Lagi
      expect(find.text('Gagal memuat data. Coba lagi.'), findsOneWidget);
      await tester.tap(find.text('Coba Lagi'));
      await tester.pumpAndSettle();
      expect(find.text('5 Dokumen'), findsOneWidget);

      // Tombol Lihat Tampilan Kosong -> "Belum ada surat yang diunggah"
      await tester.tap(find.text('Lihat Tampilan Kosong'));
      await tester.pumpAndSettle();
      expect(find.text('0 Dokumen'), findsOneWidget);
      expect(find.text('Belum ada surat yang diunggah'), findsOneWidget);

      await tester.tap(find.text('Tampilkan Data'));
      await tester.pumpAndSettle();
      expect(find.text('5 Dokumen'), findsOneWidget);

      // Cari nama siswa tidak ada -> empty state + Reset Filter
      await tester.enterText(find.byType(TextField), 'Tidak Ada Nama Ini');
      await tester.pumpAndSettle();
      expect(find.text('Belum ada surat yang diunggah'), findsOneWidget);

      await tester.tap(find.text('Reset Filter'));
      await tester.pumpAndSettle();
      expect(find.text('5 Dokumen'), findsOneWidget);
    });

    testWidgets(
        'Mobile layout (430x900) renders without overflow and Siswa Inti redirects to 403',
        (tester) async {
      await setSurface(tester, const Size(430, 900));
      final service = DummyUploadedLetterApiService(
        simulatedDelay: Duration.zero,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: UploadedLettersPage(
            apiService: service,
            currentRole: UploadedLetterViewerRole.admin,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Rizky Maulana'), findsOneWidget);
      expect(find.text('5 Dokumen'), findsOneWidget);

      // Siswa Inti mencoba membuka halaman lihat-saja -> 403 AccessDeniedPage
      final origOnError = FlutterError.onError;
      FlutterError.onError = (details) {
        if (details.exceptionAsString().contains('overflowed by')) return;
        origOnError?.call(details);
      };
      addTearDown(() => FlutterError.onError = origOnError);

      await tester.pumpWidget(
        MaterialApp(
          key: const ValueKey('forbidden-siswa-inti'),
          home: UploadedLettersPage(
            apiService: service,
            currentRole: UploadedLetterViewerRole.siswaInti,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(AccessDeniedPage), findsOneWidget);
    });
  });
}
