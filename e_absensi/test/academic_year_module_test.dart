import 'package:e_absensi/pages/academic_year_data_page.dart';
import 'package:e_absensi/pages/academic_year_form_page.dart';
import 'package:e_absensi/pages/academic_year_module_main.dart';
import 'package:e_absensi/pages/access_denied_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  group('DummyAcademicYearApiService (Epic 3 F3.5 Rules)', () {
    late DummyAcademicYearApiService service;

    setUp(() {
      service = DummyAcademicYearApiService(simulatedDelay: Duration.zero);
    });

    test('Single active invariant: activating a new year deactivates previous',
        () async {
      final before = await service.getAcademicYears();
      expect(before.items.where((e) => e.isActive).length, 1);
      expect(before.items.firstWhere((e) => e.isActive).name, '2026/2027');

      final created = await service.createAcademicYear(
        name: '2028/2029',
        activeSemester: AcademicSemester.semester1,
        startDate: DateTime(2028, 7, 10),
        endDate: DateTime(2028, 12, 18),
        isActive: true,
      );
      expect(created.isActive, isTrue);
      expect(service.activityLogs.first.eventCode, 'ACADEMIC_YEAR_CREATED');

      final after = await service.getAcademicYears();
      final activeList = after.items.where((e) => e.isActive).toList();
      expect(activeList.length, 1);
      expect(activeList.first.name, '2028/2029');
    });

    test('Validation, duplicate name (409), delete guard (409), and STALE_DATA',
        () async {
      // Empty name -> 422
      expect(
        () => service.createAcademicYear(
          name: '   ',
          activeSemester: AcademicSemester.semester1,
          startDate: DateTime(2028, 7, 1),
        ),
        throwsA(isA<AcademicYearApiException>()
            .having((e) => e.statusCode, 'statusCode', 422)
            .having((e) => e.field, 'field', 'name')),
      );

      // Duplicate name -> 409 ACADEMIC_YEAR_NAME_ALREADY_EXISTS
      expect(
        () => service.createAcademicYear(
          name: '2026/2027',
          activeSemester: AcademicSemester.semester1,
          startDate: DateTime(2026, 7, 13),
        ),
        throwsA(isA<AcademicYearApiException>()
            .having((e) => e.statusCode, 'statusCode', 409)
            .having((e) => e.code, 'code', 'ACADEMIC_YEAR_NAME_ALREADY_EXISTS')),
      );

      // Delete year with related data (id: 1) -> 409 ACADEMIC_YEAR_IN_USE
      expect(
        () => service.deleteAcademicYear(id: 1),
        throwsA(isA<AcademicYearApiException>()
            .having((e) => e.statusCode, 'statusCode', 409)
            .having((e) => e.code, 'code', 'ACADEMIC_YEAR_IN_USE')),
      );

      // Delete unreferenced year (id: 3, 2027/2028) -> allowed for Admin
      await service.deleteAcademicYear(id: 3);
      expect(service.activityLogs.first.eventCode, 'ACADEMIC_YEAR_DELETED');

      // Optimistic locking -> 409 STALE_DATA
      final year1 = await service.getAcademicYearById(1);
      service.bumpUpdatedAtForTesting(1);
      expect(
        () => service.updateAcademicYear(
          id: 1,
          name: year1.name,
          activeSemester: year1.activeSemester,
          startDate: DateTime(2026, 7, 14),
          endDate: year1.endDate,
          isActive: year1.isActive,
          updatedAt: year1.updatedAt,
        ),
        throwsA(isA<AcademicYearApiException>()
            .having((e) => e.statusCode, 'statusCode', 409)
            .having((e) => e.code, 'code', 'STALE_DATA')),
      );
    });

    test(
        'Security S1 & S2: Waka Kurikulum can view/edit only (403 on create/delete); others 403 on all',
        () async {
      // S2: Waka Kurikulum cannot create or delete
      expect(
        () => service.createAcademicYear(
          name: '2029/2030',
          activeSemester: AcademicSemester.semester1,
          startDate: DateTime(2029, 7, 1),
          actorRole: AcademicYearUserRole.wakaKurikulum,
        ),
        throwsA(isA<AcademicYearApiException>()
            .having((e) => e.statusCode, 'statusCode', 403)),
      );
      expect(
        () => service.deleteAcademicYear(
          id: 3,
          actorRole: AcademicYearUserRole.wakaKurikulum,
        ),
        throwsA(isA<AcademicYearApiException>()
            .having((e) => e.statusCode, 'statusCode', 403)),
      );

      // S2: Waka Kurikulum CAN edit metadata
      final year1 = await service.getAcademicYearById(
        1,
        actorRole: AcademicYearUserRole.wakaKurikulum,
      );
      final updated = await service.updateAcademicYear(
        id: 1,
        name: year1.name,
        activeSemester: year1.activeSemester,
        startDate: DateTime(2026, 7, 15),
        endDate: year1.endDate,
        isActive: year1.isActive,
        updatedAt: year1.updatedAt,
        actorRole: AcademicYearUserRole.wakaKurikulum,
      );
      expect(updated.startDate, DateTime(2026, 7, 15));
      expect(service.activityLogs.first.eventCode, 'ACADEMIC_YEAR_UPDATED');

      // S1: Guru & Waka Kesiswaan get 403 on view
      expect(
        () => service.getAcademicYears(actorRole: AcademicYearUserRole.guruMapel),
        throwsA(isA<AcademicYearApiException>()
            .having((e) => e.statusCode, 'statusCode', 403)),
      );
      expect(
        () => service.getAcademicYears(
          actorRole: AcademicYearUserRole.wakaKesiswaan,
        ),
        throwsA(isA<AcademicYearApiException>()
            .having((e) => e.statusCode, 'statusCode', 403)),
      );
    });
  });

  group('Academic Year Module Widgets (Epic 3 F3.5)', () {
    Future<void> setDesktopSurface(WidgetTester tester) async {
      tester.view.physicalSize = const Size(1440, 960);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
    }

    testWidgets(
        'Production AcademicYearDataPage renders new sidebar, operational note, Admin actions, and no Epic 10 buttons',
        (tester) async {
      await setDesktopSurface(tester);
      final service = DummyAcademicYearApiService(simulatedDelay: Duration.zero);

      await tester.pumpWidget(
        MaterialApp(home: AcademicYearDataPage(apiService: service)),
      );
      await tester.pumpAndSettle();

      // Role switcher tersembunyi di mode produksi
      expect(find.textContaining('Simulasi Role'), findsNothing);

      // Sidebar terbaru + menu Tahun Ajaran
      expect(find.text('Beranda'), findsOneWidget);
      expect(find.text('Data master'), findsOneWidget);
      expect(find.text('Mata Pelajaran'), findsOneWidget);
      expect(find.text('Tahun Ajaran'), findsAtLeastNWidgets(2));

      // Tabel kolom & tombol Setup Awal Admin + caption setup awal + Hapus kondisional
      expect(find.text('Nama'), findsOneWidget);
      expect(find.text('Semester Aktif'), findsOneWidget);
      expect(find.text('Tanggal Mulai–Selesai'), findsOneWidget);
      expect(find.text('Status'), findsOneWidget);
      expect(find.text('Aksi'), findsOneWidget);
      expect(find.text('Tambah Tahun Ajaran'), findsAtLeastNWidgets(1));
      expect(
        find.text('Gunakan hanya untuk setup awal sistem atau pemulihan data'),
        findsOneWidget,
      );
      expect(
        find.text(
          'Pembuatan tahun ajaran baru dan kenaikan kelas dilakukan lewat tombol Next Semester/Naik Kelas',
        ),
        findsNothing,
      );
      expect(find.text('2026/2027'), findsOneWidget);
      expect(find.text('2025/2026'), findsOneWidget);
      expect(find.text('2027/2028'), findsOneWidget);
      expect(find.text('Hapus'), findsOneWidget);

      // Uji race condition Hapus Tahun Ajaran -> banner di dalam modal konfirmasi hapus
      await tester.tap(find.text('Hapus'));
      await tester.pumpAndSettle();
      expect(find.text('Hapus Tahun Ajaran?'), findsOneWidget);
      service.markInUseForTesting(3);
      await tester.tap(find.text('Hapus Permanen'));
      await tester.pumpAndSettle();
      expect(
        find.text(
          'Tahun ajaran memiliki data terkait dan tidak dapat dihapus',
        ),
        findsOneWidget,
      );
      await tester.tap(find.text('Batal'));
      await tester.pumpAndSettle();

      // PRD F3.5: Tidak ada tombol transisi Next Semester / Naik Kelas
      expect(find.text('Next Semester'), findsNothing);
      expect(find.text('Naik Kelas'), findsNothing);
    });

    testWidgets(
        'StandaloneAcademicYearModuleApp: Toggle Status Aktif yellow box, Waka Kurikulum banner/hides Create/Delete, and 403 redirects',
        (tester) async {
      await setDesktopSurface(tester);
      final service = DummyAcademicYearApiService(simulatedDelay: Duration.zero);

      await tester.pumpWidget(
        StandaloneAcademicYearModuleApp(service: service),
      );
      await tester.pumpAndSettle();

      // Buka form Tambah -> cek judul, opsional label, & Toggle Status Aktif
      await tester.tap(find.widgetWithText(OutlinedButton, 'Tambah Tahun Ajaran'));
      await tester.pumpAndSettle();
      expect(find.byType(AcademicYearFormPage), findsOneWidget);
      expect(find.text('Tambah Tahun Ajaran'), findsAtLeastNWidgets(1));
      expect(find.textContaining('Peringatan Setup/Pemulihan:'), findsOneWidget);
      expect(find.textContaining('Tanggal Mulai (opsional)'), findsOneWidget);
      expect(find.textContaining('Tanggal Selesai (opsional)'), findsOneWidget);

      // Default isActive false saat sudah ada 2026/2027 aktif -> nyalakan Toggle Status Aktif -> muncul kotak kuning
      expect(
        find.text(
          'Mengaktifkan tahun ajaran ini akan otomatis menonaktifkan tahun ajaran yang sedang aktif.',
        ),
        findsNothing,
      );
      await tester.tap(find.byType(Switch));
      await tester.pumpAndSettle();
      expect(
        find.text(
          'Mengaktifkan tahun ajaran ini akan otomatis menonaktifkan tahun ajaran yang sedang aktif.',
        ),
        findsOneWidget,
      );

      // Validasi kosong & duplikat nama
      await tester.tap(find.text('Simpan'));
      await tester.pumpAndSettle();
      expect(find.text('Nama tahun ajaran wajib diisi'), findsOneWidget);

      await tester.enterText(find.byType(TextField).first, '2026/2027');
      await tester.tap(find.text('Simpan'));
      await tester.pumpAndSettle();
      expect(find.text('Nama tahun ajaran sudah terdaftar'), findsOneWidget);

      // Simpan tahun ajaran baru
      await tester.enterText(find.byType(TextField).first, '2028/2029');
      await tester.tap(find.text('Simpan'));
      await tester.pumpAndSettle();
      expect(find.text('2028/2029'), findsOneWidget);

      // Pindah ke Waka Kurikulum -> Tambah & Hapus hilang, muncul kotak info biru khusus Waka Kurikulum
      await tester.tap(find.text('Waka Kurikulum (Edit Metadata)'));
      await tester.pumpAndSettle();
      expect(
        find.widgetWithText(OutlinedButton, 'Tambah Tahun Ajaran'),
        findsNothing,
      );
      expect(find.text('Hapus'), findsNothing);
      expect(
        find.text(
          'Pembuatan tahun ajaran baru dan kenaikan kelas dilakukan lewat tombol Next Semester/Naik Kelas',
        ),
        findsOneWidget,
      );
      expect(find.text('Edit Tahun Ajaran'), findsAtLeastNWidgets(1));

      // Klik 403 -> buka AccessDeniedPage
      final originalOnError = FlutterError.onError;
      FlutterError.onError = (details) {
        if (details.exceptionAsString().contains('overflowed by')) return;
        originalOnError?.call(details);
      };
      addTearDown(() => FlutterError.onError = originalOnError);

      await tester.tap(find.text('Waka Kesiswaan / Guru (403)'));
      await tester.pumpAndSettle();
      expect(find.byType(AccessDeniedPage), findsOneWidget);
    });

    testWidgets(
        'Section 8 guards: Waka Kurikulum blocked from Tambah form (403), Guru blocked from Form (403), and Ubah 404 banner',
        (tester) async {
      await setDesktopSurface(tester);
      final service = DummyAcademicYearApiService(simulatedDelay: Duration.zero);

      final originalOnError = FlutterError.onError;
      FlutterError.onError = (details) {
        if (details.exceptionAsString().contains('overflowed by')) return;
        originalOnError?.call(details);
      };
      addTearDown(() => FlutterError.onError = originalOnError);

      // 1. Waka Kurikulum mencoba akses Form Tambah langsung -> 403 AccessDeniedPage
      await tester.pumpWidget(
        MaterialApp(
          key: const ValueKey('waka-add'),
          home: AcademicYearFormPage(
            apiService: service,
            currentRole: AcademicYearUserRole.wakaKurikulum,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(AccessDeniedPage), findsOneWidget);

      // 2. Guru mencoba akses Form Edit langsung -> 403 AccessDeniedPage
      final target = await service.getAcademicYearById(3);
      await tester.pumpWidget(
        MaterialApp(
          key: const ValueKey('guru-edit'),
          home: AcademicYearFormPage(
            academicYear: target,
            apiService: service,
            currentRole: AcademicYearUserRole.guruMapel,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(AccessDeniedPage), findsOneWidget);

      // 3. Admin buka Ubah Tahun Ajaran — 2027/2028 lalu dihapus di belakang layar -> banner "Tahun ajaran tidak ditemukan"
      await tester.pumpWidget(
        MaterialApp(
          key: const ValueKey('admin-edit'),
          home: AcademicYearFormPage(
            academicYear: target,
            apiService: service,
            currentRole: AcademicYearUserRole.admin,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Ubah Tahun Ajaran — 2027/2028'), findsAtLeastNWidgets(1));

      await service.deleteAcademicYear(id: target.id);
      await tester.tap(find.text('Simpan'));
      await tester.pumpAndSettle();
      expect(find.text('Tahun ajaran tidak ditemukan'), findsOneWidget);
    });
  });
}
