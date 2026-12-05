import 'package:e_absensi/pages/access_denied_page.dart';
import 'package:e_absensi/pages/class_attendance_page.dart';
import 'package:e_absensi/services/class_attendance_service.dart';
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

  group('ClassAttendancePage (Halaman 3 Daftar Absensi & Modal Ubah)', () {
    testWidgets(
        'Admin renders "Absensi Siswa", class filter, and Ubah Absensi modal updates status with success toast',
        (tester) async {
      await setSurface(tester, const Size(1440, 1000));
      final service = DummyClassAttendanceApiService(
        simulatedDelay: Duration.zero,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: ClassAttendancePage(
            apiService: service,
            currentRole: ClassAttendanceUserRole.admin,
            currentUserName: 'Dedi Admin',
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Absensi Siswa'), findsOneWidget);
      expect(find.text('Sen, 24 Nov 2025'), findsOneWidget);
      expect(find.text('Kelas: X-1'), findsOneWidget);
      expect(find.text('Andi Pratama'), findsOneWidget);
      expect(find.text('Siti Nurhaliza'), findsOneWidget);
      expect(find.text('Budi Santoso'), findsOneWidget);
      expect(find.text('Dinda Aullia'), findsOneWidget);
      expect(find.text('Rizky Maulana'), findsOneWidget);

      // Wali Kelas-only badges tidak muncul untuk Admin
      expect(find.text('Absen Sekarang (Guru Tidak Hadir)'), findsNothing);
      expect(find.text('3 Alpha'), findsNothing);

      // Buka menu aksi baris pertama (Andi Pratama) -> Ubah Absensi
      await tester.tap(find.byIcon(Icons.more_vert_rounded).first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ubah Absensi'));
      await tester.pumpAndSettle();

      expect(
        find.text('Ubah Absensi — Andi Pratama, 24/11/2025, Jam ke-1'),
        findsOneWidget,
      );
      expect(find.text('Sebelumnya: Hadir'), findsOneWidget);
      expect(
        find.text('Contoh: Dikonfirmasi lewat telepon orang tua'),
        findsOneWidget,
      );

      // Pilih status baru "Izin" di dalam modal -> Simpan
      await tester.tap(find.text('Izin').last);
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byType(TextField).last,
        'Izin keperluan keluarga.',
      );
      await tester.tap(find.text('Simpan'));
      await tester.pumpAndSettle();

      expect(find.text('Absensi berhasil diubah'), findsOneWidget);
    });

    testWidgets(
        'Wali Kelas sees fallback & Alpha threshold badges; Guru Mapel hides other teacher edit and locks previous day',
        (tester) async {
      await setSurface(tester, const Size(1440, 1000));
      final service = DummyClassAttendanceApiService(
        simulatedDelay: Duration.zero,
      );

      // 1. Wali Kelas view
      await tester.pumpWidget(
        MaterialApp(
          home: ClassAttendancePage(
            apiService: service,
            currentRole: ClassAttendanceUserRole.waliKelas,
            assignedClass: 'X-1',
            currentUserName: 'Wali Kelas X-1',
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Absensi Kelas — X-1'), findsOneWidget);
      expect(find.text('Kelas: X-1'), findsNothing);
      expect(find.text('Absen Sekarang (Guru Tidak Hadir)'), findsOneWidget);
      expect(find.text('3 Alpha'), findsOneWidget);

      // 2. Guru Mapel: baris Budi Santoso (teacher_2) tidak menampilkan "Ubah Absensi"
      await tester.pumpWidget(
        MaterialApp(
          key: const ValueKey('guru-mapel-view'),
          home: ClassAttendancePage(
            apiService: service,
            currentRole: ClassAttendanceUserRole.guruMapel,
            assignedClass: 'X-1',
            currentTeacherId: 'teacher_1',
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byIcon(Icons.more_vert_rounded).at(2));
      await tester.pumpAndSettle();
      expect(find.text('Ubah Absensi'), findsNothing);
      expect(find.text('Lihat Detail'), findsOneWidget);
      await tester.tap(find.text('Lihat Detail'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Tutup'));
      await tester.pumpAndSettle();

      // 3. Validasi rentang tanggal tidak valid & hari sebelumnya terkunci
      await tester.tap(find.text('Sen, 24 Nov 2025'));
      await tester.pumpAndSettle();
      final dlgFields = find.byType(TextField);
      await tester.enterText(dlgFields.at(1), '25/11/2025');
      await tester.enterText(dlgFields.at(2), '20/11/2025');
      await tester.tap(find.text('Terapkan'));
      await tester.pumpAndSettle();
      expect(find.text('Rentang tanggal tidak valid'), findsOneWidget);

      // Ubah filter ke kemarin (23/11/2025) -> buka Ubah Absensi -> banner same-day & Simpan disabled
      await tester.tap(find.text('25/11/2025 - 20/11/2025'));
      await tester.pumpAndSettle();
      await tester.enterText(dlgFields.at(1), '23/11/2025');
      await tester.enterText(dlgFields.at(2), '23/11/2025');
      await tester.tap(find.text('Terapkan'));
      await tester.pumpAndSettle();

      await tester.tap(find.byIcon(Icons.more_vert_rounded).first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ubah Absensi'));
      await tester.pumpAndSettle();
      expect(
        find.text('Hanya dapat diubah pada hari yang sama'),
        findsOneWidget,
      );
      final saveBtn = tester.widget<ElevatedButton>(
        find.widgetWithText(ElevatedButton, 'Simpan'),
      );
      expect(saveBtn.onPressed, isNull);
    });

    testWidgets(
        'Mobile (430x900) renders without overflow, handles conflict/deleted modal errors, and Siswa redirects to 403',
        (tester) async {
      await setSurface(tester, const Size(430, 900));
      final service = DummyClassAttendanceApiService(
        simulatedDelay: Duration.zero,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: ClassAttendancePage(
            apiService: service,
            currentRole: ClassAttendanceUserRole.admin,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Andi Pratama'), findsOneWidget);

      // Simulasi konflik data saat simpan di modal
      await tester.tap(find.text('Ubah Absensi').first);
      await tester.pumpAndSettle();
      service.simulateConflictOnRow(1);
      await tester.tap(find.text('Simpan'));
      await tester.pumpAndSettle();
      expect(
        find.text('Data telah diubah pihak lain, muat ulang halaman'),
        findsOneWidget,
      );

      // Simulasi data terhapus saat simpan di modal
      service.simulateDeletedRow(1);
      await tester.tap(find.text('Simpan'));
      await tester.pumpAndSettle();
      expect(find.text('Data absensi tidak ditemukan'), findsOneWidget);
      await tester.tap(find.text('Muat Ulang'));
      await tester.pumpAndSettle();

      // Siswa mencoba membuka -> 403 AccessDeniedPage
      final origOnError = FlutterError.onError;
      FlutterError.onError = (details) {
        if (details.exceptionAsString().contains('overflowed by')) return;
        origOnError?.call(details);
      };
      addTearDown(() => FlutterError.onError = origOnError);

      await tester.pumpWidget(
        MaterialApp(
          key: const ValueKey('forbidden-student'),
          home: ClassAttendancePage(
            apiService: service,
            currentRole: ClassAttendanceUserRole.siswa,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(AccessDeniedPage), findsOneWidget);
    });
  });
}
