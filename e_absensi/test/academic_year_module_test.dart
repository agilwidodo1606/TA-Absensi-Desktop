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

      // Operational Note Banner + tombol Setup Awal + Hapus kondisional (hanya 1 baris unreferenced)
      expect(find.textContaining('Catatan Operasional:'), findsOneWidget);
      expect(find.text('Tambah Tahun Ajaran (Setup Awal)'), findsOneWidget);
      expect(find.text('2026/2027'), findsOneWidget);
      expect(find.text('2025/2026'), findsOneWidget);
      expect(find.text('2027/2028'), findsOneWidget);
      expect(find.text('Hapus'), findsOneWidget);

      // PRD F3.5: Tidak ada tombol transisi Next Semester / Naik Kelas
      expect(find.text('Next Semester'), findsNothing);
      expect(find.text('Naik Kelas'), findsNothing);
    });

    testWidgets(
        'StandaloneAcademicYearModuleApp: Edge Case E2 warning on Create, Waka Kurikulum hides Create/Delete, and 403 redirect',
        (tester) async {
      await setDesktopSurface(tester);
      final service = DummyAcademicYearApiService(simulatedDelay: Duration.zero);

      await tester.pumpWidget(
        StandaloneAcademicYearModuleApp(service: service),
      );
      await tester.pumpAndSettle();

      // Buka form Tambah -> tampil peringatan Edge Case E2 karena 2026/2027 sudah aktif
      await tester.tap(find.text('Tambah Tahun Ajaran (Setup Awal)'));
      await tester.pumpAndSettle();
      expect(find.byType(AcademicYearFormPage), findsOneWidget);
      expect(find.textContaining('Peringatan Setup/Pemulihan:'), findsOneWidget);
      expect(find.text('Jadikan Tahun Ajaran Aktif'), findsOneWidget);

      // Simpan tahun ajaran baru
      await tester.enterText(find.byType(TextField).first, '2028/2029');
      await tester.tap(find.text('Simpan'));
      await tester.pumpAndSettle();
      expect(find.text('2028/2029'), findsOneWidget);

      // Pindah ke Waka Kurikulum -> Tambah & Hapus hilang, Edit tetap ada
      await tester.tap(find.text('Waka Kurikulum (Edit Metadata)'));
      await tester.pumpAndSettle();
      expect(find.text('Tambah Tahun Ajaran (Setup Awal)'), findsNothing);
      expect(find.text('Hapus'), findsNothing);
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
  });
}
