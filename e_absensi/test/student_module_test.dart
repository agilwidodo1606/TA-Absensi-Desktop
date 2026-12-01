import 'package:e_absensi/pages/access_denied_page.dart';
import 'package:e_absensi/pages/account_list_page.dart';
import 'package:e_absensi/pages/student_data_page.dart';
import 'package:e_absensi/pages/student_detail_page.dart';
import 'package:e_absensi/pages/student_form_page.dart';
import 'package:e_absensi/pages/student_module_main.dart';
import 'package:e_absensi/services/dummy_student_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  group('DummyStudentApiService (Epic 3 F3.1 Rules)', () {
    late DummyStudentApiService service;

    setUp(() {
      service = DummyStudentApiService(simulatedDelay: Duration.zero);
    });

    test('Pagination returns 6 items per page across 3 pages', () async {
      final p1 = await service.getStudents(page: 1, limit: 6);
      expect(p1.items.length, 6);
      expect(p1.total, 18);
      expect(p1.totalPages, 3);
      expect(p1.items.first.name, 'Ahmad Fauzan Ramadhan');
      expect(p1.items.last.name, 'Nadia Safira Ananda');
      expect(p1.items.last.isUnassigned, isTrue);

      final p2 = await service.getStudents(page: 2, limit: 6);
      expect(p2.items.length, 6);
      expect(p2.items.first.id, 7);
    });

    test('Partial case-insensitive search by name and NISN works', () async {
      final byName = await service.getStudents(search: 'fauzan');
      expect(byName.items.length, 1);
      expect(byName.items.first.nisn, '0084519201');

      final byNisn = await service.getStudents(search: '0085102');
      expect(byNisn.items.length, 2);
    });

    test('Filter by class, Tanpa Kelas, and status works', () async {
      final xIpa1 = await service.getStudents(classId: 1, limit: 20);
      expect(xIpa1.items.every((s) => s.classId == 1), isTrue);

      final unassigned = await service.getStudents(
        classId: StudentApiService.unassignedClassFilterId,
        limit: 20,
      );
      expect(unassigned.items.length, 2);
      expect(unassigned.items.every((s) => s.classId == null), isTrue);

      final inactive = await service.getStudents(isActive: false, limit: 20);
      expect(inactive.items.isNotEmpty, isTrue);
      expect(inactive.items.every((s) => !s.isActive), isTrue);
    });

    test('Valid update persists and records STUDENT_UPDATED log', () async {
      final before = await service.getStudentById(1);
      final updated = await service.updateStudent(
        id: 1,
        name: 'Ahmad Fauzan R.',
        nisn: '0084519299',
        classId: 2,
        unassignClass: false,
        updatedAt: before.updatedAt,
      );

      expect(updated.name, 'Ahmad Fauzan R.');
      expect(updated.nisn, '0084519299');
      expect(updated.classId, 2);
      expect(updated.className, 'X IPA 2');
      expect(service.activityLogs.length, 1);
      expect(service.activityLogs.first.eventCode, 'STUDENT_UPDATED');
      expect(service.activityLogs.first.oldValues['nisn'], '0084519201');
      expect(service.activityLogs.first.newValues['nisn'], '0084519299');
    });

    test('Validation & conflict errors match PRD F3.1 contract', () async {
      final s1 = await service.getStudentById(1);

      // Empty name -> 422
      expect(
        () => service.updateStudent(
          id: 1,
          name: '   ',
          nisn: s1.nisn,
          classId: 1,
          unassignClass: false,
          updatedAt: s1.updatedAt,
        ),
        throwsA(isA<StudentApiException>()
            .having((e) => e.statusCode, 'statusCode', 422)
            .having((e) => e.message, 'message', 'Nama lengkap wajib diisi')),
      );

      // Invalid 10-digit NISN -> 422
      expect(
        () => service.updateStudent(
          id: 1,
          name: s1.name,
          nisn: '12345',
          classId: 1,
          unassignClass: false,
          updatedAt: s1.updatedAt,
        ),
        throwsA(isA<StudentApiException>()
            .having((e) => e.statusCode, 'statusCode', 422)
            .having((e) => e.message, 'message', 'NISN harus 10 digit angka')),
      );

      // Duplicate NISN -> 409 NISN_ALREADY_EXISTS
      expect(
        () => service.updateStudent(
          id: 1,
          name: s1.name,
          nisn: '0084519202',
          classId: 1,
          unassignClass: false,
          updatedAt: s1.updatedAt,
        ),
        throwsA(isA<StudentApiException>()
            .having((e) => e.statusCode, 'statusCode', 409)
            .having((e) => e.code, 'code', 'NISN_ALREADY_EXISTS')),
      );

      // Inactive class -> 422 CLASS_NOT_ACTIVE
      expect(
        () => service.updateStudent(
          id: 1,
          name: s1.name,
          nisn: s1.nisn,
          classId: 99,
          unassignClass: false,
          updatedAt: s1.updatedAt,
        ),
        throwsA(isA<StudentApiException>()
            .having((e) => e.statusCode, 'statusCode', 422)
            .having((e) => e.code, 'code', 'CLASS_NOT_ACTIVE')),
      );

      // Optimistic locking stale data -> 409 STALE_DATA
      expect(
        () => service.updateStudent(
          id: 1,
          name: s1.name,
          nisn: s1.nisn,
          classId: 1,
          unassignClass: false,
          updatedAt: '2020-01-01T00:00:00Z',
        ),
        throwsA(isA<StudentApiException>()
            .having((e) => e.statusCode, 'statusCode', 409)
            .having((e) => e.code, 'code', 'STALE_DATA')),
      );

      // Security S2: Wali Kelas accessing student from another class -> 403
      expect(
        () => service.getStudentById(
          3, // Bagas is in X IPA 2 (classId: 2)
          actorRole: StudentUserRole.waliKelas,
          assignedClassId: 1,
        ),
        throwsA(isA<StudentApiException>()
            .having((e) => e.statusCode, 'statusCode', 403)
            .having((e) => e.code, 'code', 'FORBIDDEN')),
      );
    });
  });

  group('Data Master Siswa UI & Navigation Widget Tests', () {
    testWidgets('Desktop list renders Gema sidebar + Figma content + pagination',
        (tester) async {
      tester.view.physicalSize = const Size(1440, 1100);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final service = DummyStudentApiService(simulatedDelay: Duration.zero);
      await tester.pumpWidget(
        MaterialApp(
          home: StudentDataPage(
            apiService: service,
            classOptions: service.allClasses,
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Sidebar Gema + 1 menu Data Siswa (tanpa Tahun Ajaran Aktif)
      expect(find.text('Manajemen akun'), findsOneWidget);
      expect(find.text('Data Siswa'), findsWidgets);
      expect(find.text('Tahun Ajaran Aktif'), findsNothing);

      // Data Page 1 Figma
      expect(find.text('Data Master Siswa'), findsOneWidget);
      expect(find.text('Ahmad Fauzan Ramadhan'), findsOneWidget);
      expect(find.text('Nadia Safira Ananda'), findsOneWidget);
      expect(find.text('Tanpa Kelas'), findsOneWidget);
      expect(find.text('Edit Data Siswa'), findsNWidgets(6));

      // Pagination ke halaman 2
      await tester.ensureVisible(find.text('Berikutnya'));
      await tester.tap(find.text('Berikutnya'));
      await tester.pumpAndSettle();
      expect(find.text('Muhammad Farhan Akbar'), findsOneWidget);
    });

    testWidgets('Role switcher enforces Read-Only, Wali Kelas scope, and 403',
        (tester) async {
      tester.view.physicalSize = const Size(1440, 1100);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final service = DummyStudentApiService(simulatedDelay: Duration.zero);
      await tester.pumpWidget(
        MaterialApp(
          home: StudentDataPage(
            apiService: service,
            classOptions: service.allClasses,
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Switch to Waka Kesiswaan (Read-Only)
      await tester.tap(find.text('Waka Kesiswaan (Read-Only)'));
      await tester.pumpAndSettle();
      expect(find.text('Edit Data Siswa'), findsNothing);
      expect(find.text('Detail Siswa'), findsNWidgets(6));

      // Switch to Wali Kelas (X IPA 1) -> filter kelas hilang & hanya X IPA 1 tampil
      await tester.tap(find.text('Wali Kelas (X IPA 1)'));
      await tester.pumpAndSettle();
      expect(find.text('Semua Kelas'), findsNothing);
      expect(find.text('Ahmad Fauzan Ramadhan'), findsOneWidget);
      expect(find.text('Bagas Pratama Wijaya'), findsNothing);

      // Verifikasi route ke AccessDeniedPage untuk role tanpa kewenangan (403)
      // (Abaikan overflow bawaan Ahem font di AccessDeniedPage existing)
      final origOnError = FlutterError.onError;
      FlutterError.onError = (details) {
        if (details.exceptionAsString().contains('access_denied_page.dart') ||
            details.exceptionAsString().contains('overflowed by')) {
          return;
        }
        origOnError?.call(details);
      };
      addTearDown(() => FlutterError.onError = origOnError);

      await tester.tap(find.text('Guru / Siswa (403)'));
      await tester.pumpAndSettle();
      expect(find.byType(AccessDeniedPage), findsOneWidget);
    });

    testWidgets('Mobile Wali Kelas renders compact read-only cards without class filter',
        (tester) async {
      tester.view.physicalSize = const Size(430, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final service = DummyStudentApiService(simulatedDelay: Duration.zero);
      await tester.pumpWidget(
        MaterialApp(
          home: StudentDataPage(
            apiService: service,
            classOptions: service.allClasses,
            currentRole: StudentUserRole.waliKelas,
            assignedClassIdForWaliKelas: 1,
            enableRoleSwitcher: false,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Semua Kelas'), findsNothing);
      expect(find.text('Edit Data Siswa'), findsNothing);
      expect(find.text('Ahmad Fauzan Ramadhan'), findsOneWidget);
      expect(find.text('NISN: 0084519201'), findsOneWidget);
      expect(find.text('Bagas Pratama Wijaya'), findsNothing);
    });

    testWidgets('Detail Siswa shows KS-44 banner for Tanpa Kelas & Edit validates and saves',
        (tester) async {
      tester.view.physicalSize = const Size(1440, 1200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final service = DummyStudentApiService(simulatedDelay: Duration.zero);
      await tester.pumpWidget(
        MaterialApp(
          home: StudentDataPage(
            apiService: service,
            classOptions: service.allClasses,
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Buka Detail Nadia Safira Ananda (Tanpa Kelas)
      await tester.ensureVisible(find.text('Nadia Safira Ananda'));
      await tester.tap(find.text('Nadia Safira Ananda'));
      await tester.pumpAndSettle();

      expect(find.byType(StudentDetailPage), findsOneWidget);
      expect(find.text('Catatan Siswa Tanpa Kelas (KS-44)'), findsOneWidget);
      expect(find.text('Identitas Akademik Siswa'), findsOneWidget);
      expect(find.text('Aturan Pengelolaan Status'), findsOneWidget);

      // Buka Edit Data Siswa dari Detail
      await tester.tap(find.text('Edit Data Siswa'));
      await tester.pumpAndSettle();
      expect(find.byType(StudentFormPage), findsOneWidget);

      // Uji validasi realtime NISN < 10 digit
      final nisnField = find.byType(TextField).at(1);
      await tester.enterText(nisnField, '12345');
      await tester.pump();
      expect(find.text('NISN harus 10 digit angka'), findsOneWidget);

      // Uji konfirmasi Batal saat form dirty
      await tester.ensureVisible(find.text('Batal'));
      await tester.tap(find.text('Batal'));
      await tester.pumpAndSettle();
      expect(find.text('Batalkan Perubahan?'), findsOneWidget);
      await tester.tap(find.text('Lanjut Mengedit'));
      await tester.pumpAndSettle();

      // Kembalikan NISN valid, ubah nama, dan simpan
      await tester.enterText(nisnField, '0085102933');
      final nameField = find.byType(TextField).first;
      await tester.enterText(nameField, 'Nadia Safira Updated');
      await tester.ensureVisible(find.text('Simpan'));
      await tester.tap(find.text('Simpan'));
      await tester.pumpAndSettle();

      // Kembali ke Detail dengan nama terbaru
      expect(find.byType(StudentDetailPage), findsOneWidget);
      expect(find.text('Nadia Safira Updated'), findsWidgets);
    });

    testWidgets('AccountListPage regression: sidebar navigates to Data Siswa',
        (tester) async {
      tester.view.physicalSize = const Size(1920, 1200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      // Abaikan overflow bawaan Ahem test font pada judul existing AccountListPage
      final origOnError = FlutterError.onError;
      FlutterError.onError = (details) {
        if (details.exceptionAsString().contains('overflowed by')) {
          return;
        }
        origOnError?.call(details);
      };
      addTearDown(() => FlutterError.onError = origOnError);

      await tester.pumpWidget(const MaterialApp(home: AccountListPage()));
      await tester.pump();

      expect(find.text('Daftar Akun'), findsOneWidget);
      expect(find.text('Manajemen akun'), findsOneWidget);
      expect(find.text('Data Siswa'), findsOneWidget);

      await tester.tap(find.text('Data Siswa'));
      await tester.pumpAndSettle();

      expect(find.byType(StudentDataPage), findsOneWidget);
      expect(find.text('Data Master Siswa'), findsOneWidget);
    });

    testWidgets('StandaloneStudentModuleApp boots and navigates List -> Detail -> Edit',
        (tester) async {
      tester.view.physicalSize = const Size(1440, 1100);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final service = DummyStudentApiService(simulatedDelay: Duration.zero);
      await tester.pumpWidget(StandaloneStudentModuleApp(service: service));
      await tester.pumpAndSettle();

      expect(find.byType(StudentDataPage), findsOneWidget);
      expect(find.text('Ahmad Fauzan Ramadhan'), findsOneWidget);

      // Navigate to Detail Siswa
      await tester.tap(find.text('Ahmad Fauzan Ramadhan'));
      await tester.pumpAndSettle();
      expect(find.byType(StudentDetailPage), findsOneWidget);

      // Navigate to Edit Data Siswa
      await tester.tap(find.text('Edit Data Siswa'));
      await tester.pumpAndSettle();
      expect(find.byType(StudentFormPage), findsOneWidget);
    });
  });
}
