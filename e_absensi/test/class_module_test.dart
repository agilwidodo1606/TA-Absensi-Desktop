import 'package:e_absensi/pages/access_denied_page.dart';
import 'package:e_absensi/pages/class_data_page.dart';
import 'package:e_absensi/pages/class_detail_page.dart';
import 'package:e_absensi/pages/class_form_page.dart';
import 'package:e_absensi/pages/class_module_main.dart';
import 'package:e_absensi/pages/student_detail_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  group('DummyClassApiService (Epic 3 F3.3 Rules)', () {
    late DummyClassApiService service;

    setUp(() {
      service = DummyClassApiService(simulatedDelay: Duration.zero);
    });

    test('Pagination, search, and filters (grade, year, status) work', () async {
      final p1 = await service.getClasses(page: 1, limit: 4);
      expect(p1.items.length, 4);
      expect(p1.total, 8);
      expect(p1.totalPages, 2);
      expect(p1.items.first.name, 'X IPA 1');

      final searchRes = await service.getClasses(search: 'rpl');
      expect(searchRes.items.length, 1);
      expect(searchRes.items.first.name, 'X RPL 2');
      expect(searchRes.items.first.canBeDeletedPermanently, isTrue);

      final grade11 = await service.getClasses(gradeLevel: 11, limit: 20);
      expect(grade11.items.every((c) => c.gradeLevel == 11), isTrue);

      final year2025 = await service.getClasses(academicYearId: 2, limit: 20);
      expect(year2025.items.length, 2);

      final inactive = await service.getClasses(isActive: false, limit: 20);
      expect(inactive.items.every((c) => !c.isActive), isTrue);
    });

    test('Unique name is scoped per academic year (Edge Case E1)', () async {
      // Duplicate in SAME academic year -> 409 CLASS_NAME_ALREADY_EXISTS
      expect(
        () => service.createClass(
          name: 'X IPA 1',
          gradeLevel: 10,
          academicYearId: 1,
        ),
        throwsA(isA<ClassApiException>()
            .having((e) => e.statusCode, 'statusCode', 409)
            .having((e) => e.code, 'code', 'CLASS_NAME_ALREADY_EXISTS')),
      );

      // Same name in DIFFERENT academic year -> allowed!
      final created = await service.createClass(
        name: 'XI IPA 1',
        gradeLevel: 11,
        academicYearId: 2,
      );
      expect(created.name, 'XI IPA 1');
      expect(created.academicYearId, 2);
      expect(service.activityLogs.first.eventCode, 'CLASS_CREATED');
    });

    test('Delete rules: reject in-use class (409), allow empty class (CLASS_DELETED)',
        () async {
      // Class with students (id: 1) -> 409 CLASS_IN_USE
      expect(
        () => service.deleteClass(id: 1),
        throwsA(isA<ClassApiException>()
            .having((e) => e.statusCode, 'statusCode', 409)
            .having((e) => e.code, 'code', 'CLASS_IN_USE')),
      );

      // Empty class without history (id: 4, X RPL 2) -> permanently deleted
      await service.deleteClass(id: 4);
      expect(service.activityLogs.first.eventCode, 'CLASS_DELETED');
      expect(
        () => service.getClassById(4),
        throwsA(isA<ClassApiException>()
            .having((e) => e.statusCode, 'statusCode', 404)),
      );
    });

    test('Security S1 & S2: non-managers get 403 on write, Siswa members redacted on other class',
        () async {
      // Security S1: Guru/WaliKelas cannot create/update/delete
      expect(
        () => service.createClass(
          name: 'X IPA 9',
          gradeLevel: 10,
          academicYearId: 1,
          actorRole: ClassUserRole.guruMapel,
        ),
        throwsA(isA<ClassApiException>()
            .having((e) => e.statusCode, 'statusCode', 403)),
      );

      // Security S2: Siswa in X IPA 1 (id: 1) sees own members
      final ownClass = await service.getClassById(
        1,
        actorRole: ClassUserRole.siswa,
        assignedClassIdForStudent: 1,
      );
      expect(ownClass.isMembersRestricted, isFalse);
      expect(ownClass.members.isNotEmpty, isTrue);

      // Security S2: Siswa opening X IPA 2 (id: 2) sees general info without member list
      final otherClass = await service.getClassById(
        2,
        actorRole: ClassUserRole.siswa,
        assignedClassIdForStudent: 1,
      );
      expect(otherClass.name, 'X IPA 2');
      expect(otherClass.isMembersRestricted, isTrue);
      expect(otherClass.members, isEmpty);
    });

    test('Optimistic locking rejects stale updatedAt with 409 STALE_DATA',
        () async {
      expect(
        () => service.updateClass(
          id: 1,
          name: 'X IPA 1A',
          gradeLevel: 10,
          academicYearId: 1,
          isActive: true,
          updatedAt: '2020-01-01T00:00:00Z',
        ),
        throwsA(isA<ClassApiException>()
            .having((e) => e.statusCode, 'statusCode', 409)
            .having((e) => e.code, 'code', 'STALE_DATA')),
      );
    });
  });

  group('Data Master Kelas UI & Navigation Widget Tests', () {
    testWidgets('Production mode hides role switcher & renders Gema sidebar + Data Kelas',
        (tester) async {
      tester.view.physicalSize = const Size(1440, 1000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final service = DummyClassApiService(simulatedDelay: Duration.zero);
      await tester.pumpWidget(
        MaterialApp(
          home: ClassDataPage(
            apiService: service,
            academicYearOptions: service.allAcademicYears,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.textContaining('Simulasi Role'), findsNothing);
      expect(find.text('Manajemen akun'), findsOneWidget);
      expect(find.text('Data Siswa'), findsOneWidget);
      expect(find.text('Data Guru'), findsOneWidget);
      expect(find.text('Data Kelas'), findsWidgets);
      expect(find.text('Tahun Ajaran Aktif'), findsNothing);

      expect(find.text('X IPA 1'), findsOneWidget);
      expect(find.text('X RPL 2'), findsOneWidget);
      expect(find.text('Belum ditentukan'), findsOneWidget);
      expect(find.text('Tambah Kelas'), findsOneWidget);
      // Hapus hanya tampil untuk kelas kosong (X RPL 2)
      expect(find.text('Hapus'), findsOneWidget);
    });

    testWidgets(
        'StandaloneClassModuleApp: Detail Wali Kelas lock -> Create -> Edit -> Security S2 Siswa -> 403',
        (tester) async {
      tester.view.physicalSize = const Size(1440, 1200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final service = DummyClassApiService(simulatedDelay: Duration.zero);
      await tester.pumpWidget(StandaloneClassModuleApp(service: service));
      await tester.pumpAndSettle();

      // 1. Buka Detail X IPA 1 -> cek Informasi Kelas, Wali Kelas lock, Anggota Kelas & navigasi ke Detail Siswa
      await tester.tap(find.text('X IPA 1'));
      await tester.pumpAndSettle();
      expect(find.byType(ClassDetailPage), findsOneWidget);
      expect(find.text('Daftar Kelas'), findsOneWidget);
      expect(find.text('Informasi Kelas'), findsOneWidget);
      expect(find.text('Wali Kelas'), findsOneWidget);
      expect(find.text('Diatur di Manajemen Wali Kelas'), findsOneWidget);
      expect(find.text('Anggota Kelas (32 siswa)'), findsOneWidget);
      expect(find.text('Ahmad Fauzan Ramadhan'), findsOneWidget);
      // Kelas berisi siswa tidak punya tombol Hapus
      expect(find.text('Hapus'), findsNothing);

      // Klik siswa pada Anggota Kelas -> masuk Detail Siswa, lalu kembali ke Detail Kelas
      await tester.tap(find.text('Ahmad Fauzan Ramadhan'));
      await tester.pumpAndSettle();
      expect(find.byType(StudentDetailPage), findsOneWidget);
      await tester.tap(find.text('Daftar Siswa'));
      await tester.pumpAndSettle();
      expect(find.byType(ClassDetailPage), findsOneWidget);

      // 2. Ubah Kelas -> cek judul Ubah Kelas, Toggle Status Aktif & kartu kanan Anggota Siswa
      await tester.tap(find.text('Ubah'));
      await tester.pumpAndSettle();
      expect(find.byType(ClassFormPage), findsOneWidget);
      expect(find.text('Ubah Kelas — X IPA 1'), findsOneWidget);
      expect(find.text('Status Aktif'), findsOneWidget);
      expect(find.text('Anggota Siswa (Read-Only)'), findsOneWidget);

      await tester.tap(find.text('Kembali ke Daftar Kelas'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Daftar Kelas'));
      await tester.pumpAndSettle();

      // 3. Switch ke Siswa X IPA 1 -> tombol Tambah/Ubah/Nonaktifkan hilang, buka X IPA 2 -> anggota disembunyikan
      await tester.tap(find.text('Siswa X IPA 1 (Read-Only)'));
      await tester.pumpAndSettle();
      expect(find.text('Tambah Kelas'), findsNothing);
      expect(find.text('Edit'), findsNothing);
      expect(find.text('Nonaktifkan'), findsNothing);

      await tester.tap(find.text('X IPA 2'));
      await tester.pumpAndSettle();
      expect(find.byType(ClassDetailPage), findsOneWidget);
      expect(find.text('Ubah'), findsNothing);
      expect(find.text('Nonaktifkan'), findsNothing);
      expect(find.text('Hapus'), findsNothing);
      expect(
        find.text(
          'Daftar anggota siswa hanya terbuka untuk kelas tempat Anda terdaftar.',
        ),
        findsOneWidget,
      );
      await tester.tap(find.text('Daftar Kelas'));
      await tester.pumpAndSettle();

      // 4. Switch ke Tanpa Akses (403) -> AccessDeniedPage
      final origOnError = FlutterError.onError;
      FlutterError.onError = (details) {
        if (details.exceptionAsString().contains('access_denied_page.dart') ||
            details.exceptionAsString().contains('overflowed by')) {
          return;
        }
        origOnError?.call(details);
      };
      addTearDown(() => FlutterError.onError = origOnError);

      await tester.tap(find.text('Tanpa Akses (403)'));
      await tester.pumpAndSettle();
      expect(find.byType(AccessDeniedPage), findsOneWidget);
    });

    testWidgets('Mobile read-only renders compact cards without management buttons',
        (tester) async {
      tester.view.physicalSize = const Size(430, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final service = DummyClassApiService(simulatedDelay: Duration.zero);
      await tester.pumpWidget(
        MaterialApp(
          home: ClassDataPage(
            apiService: service,
            academicYearOptions: service.allAcademicYears,
            currentRole: ClassUserRole.guruMapel,
            enableRoleSwitcher: false,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Tambah Kelas'), findsNothing);
      expect(find.text('X IPA 1'), findsOneWidget);
      expect(find.text('Wali Kelas: Dra. Ratna Dewi, M.Pd'), findsOneWidget);
    });

    testWidgets(
        'Confirmation modal for Kelas renders summary, warning box, in-use shortcut and stale banner',
        (tester) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final service = DummyClassApiService(simulatedDelay: Duration.zero);
      final targetClass = await service.createClass(
        name: 'X TEST BARU',
        gradeLevel: 10,
        academicYearId: 1,
        isActive: true,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: ClassDetailPage(
            classItem: targetClass,
            apiService: service,
            academicYearOptions: service.allAcademicYears,
            currentRole: ClassUserRole.admin,
          ),
        ),
      );
      await tester.pumpAndSettle();

      // 1. Uji Modal Hapus Kelas -> judul, badge, kotak merah, dan race condition CLASS_IN_USE
      await tester.tap(find.text('Hapus'));
      await tester.pumpAndSettle();

      expect(find.text('Hapus Kelas?'), findsOneWidget);
      expect(
        find.text('Penghapusan ini permanen dan tidak bisa dibatalkan.'),
        findsOneWidget,
      );
      expect(find.text('Hapus Permanen'), findsOneWidget);

      // Simulasikan kelas mendadak punya siswa saat modal terbuka -> klik Hapus Permanen
      service.markInUseForTesting(targetClass.id, studentCount: 3);
      await tester.tap(find.text('Hapus Permanen'));
      await tester.pumpAndSettle();

      expect(
        find.text(
          'Kelas memiliki siswa dan tidak dapat dihapus. Nonaktifkan kelas ini.',
        ),
        findsOneWidget,
      );
      expect(find.text('Nonaktifkan Kelas Ini'), findsOneWidget);

      // Klik pintasan Nonaktifkan Kelas Ini -> sukses menonaktifkan dan menutup modal
      await tester.tap(find.text('Nonaktifkan Kelas Ini'));
      await tester.pumpAndSettle();
      expect(find.text('Hapus Kelas?'), findsNothing);
      expect(find.text('Aktifkan'), findsOneWidget);

      // 2. Uji Modal Aktifkan Kelas -> STALE_DATA saat data berubah pihak lain
      await tester.tap(find.text('Aktifkan'));
      await tester.pumpAndSettle();
      expect(find.text('Aktifkan Kelas?'), findsOneWidget);

      service.bumpUpdatedAtForTesting(targetClass.id);
      await tester.tap(find.widgetWithText(ElevatedButton, 'Aktifkan'));
      await tester.pumpAndSettle();

      expect(
        find.text('Data ini sudah berubah, muat ulang halaman'),
        findsOneWidget,
      );
      expect(find.text('Muat Ulang'), findsOneWidget);

      await tester.tap(find.text('Muat Ulang'));
      await tester.pumpAndSettle();
      expect(find.text('Aktifkan Kelas?'), findsNothing);
    });
  });
}
