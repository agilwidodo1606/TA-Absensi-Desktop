import 'package:e_absensi/pages/access_denied_page.dart';
import 'package:e_absensi/pages/subject_data_page.dart';
import 'package:e_absensi/pages/subject_form_page.dart';
import 'package:e_absensi/pages/subject_module_main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  group('DummySubjectApiService (Epic 3 F3.4 Rules)', () {
    late DummySubjectApiService service;

    setUp(() {
      service = DummySubjectApiService(simulatedDelay: Duration.zero);
    });

    test('Pagination, search (code/name), status filter, and Guru scope work',
        () async {
      final p1 = await service.getSubjects(page: 1, limit: 4);
      expect(p1.items.length, 4);
      expect(p1.total, 8);
      expect(p1.totalPages, 2);
      expect(p1.items.first.code, 'MTK-107');

      final byCode = await service.getSubjects(search: 'fis-102');
      expect(byCode.items.length, 1);
      expect(byCode.items.first.name, 'Fisika');

      final byName = await service.getSubjects(search: 'seni budaya');
      expect(byName.items.length, 1);
      expect(byName.items.first.canBeDeletedPermanently, isTrue);

      final inactive = await service.getSubjects(isActive: false, limit: 20);
      expect(inactive.items.length, 1);
      expect(inactive.items.first.code, 'TIK-099');

      // PRD F3.4: Guru hanya melihat mata pelajaran yang diampunya
      final guruScoped = await service.getSubjects(
        actorRole: SubjectUserRole.guruMapel,
        assignedSubjectIdsForTeacher: const [1, 2],
        limit: 20,
      );
      expect(guruScoped.total, 2);
      expect(
        guruScoped.items.map((e) => e.code).toList(),
        ['MTK-107', 'FIS-102'],
      );
    });

    test('Create, unique code check, uppercase normalization, and activity log',
        () async {
      expect(await service.isCodeAvailable('mtk-107'), isFalse);
      expect(await service.isCodeAvailable('mtk-107', excludeId: 1), isTrue);
      expect(await service.isCodeAvailable('BIO-104'), isTrue);

      // Duplicate code (case-insensitive) -> 409 SUBJECT_CODE_ALREADY_EXISTS
      expect(
        () => service.createSubject(code: 'mtk-107', name: 'Duplikat'),
        throwsA(isA<SubjectApiException>()
            .having((e) => e.statusCode, 'statusCode', 409)
            .having((e) => e.code, 'code', 'SUBJECT_CODE_ALREADY_EXISTS')),
      );

      // Empty code / name -> 422 VALIDATION_ERROR
      expect(
        () => service.createSubject(code: '   ', name: 'Biologi'),
        throwsA(isA<SubjectApiException>()
            .having((e) => e.statusCode, 'statusCode', 422)
            .having((e) => e.field, 'field', 'code')),
      );
      expect(
        () => service.createSubject(code: 'BIO-104', name: '  '),
        throwsA(isA<SubjectApiException>()
            .having((e) => e.statusCode, 'statusCode', 422)
            .having((e) => e.field, 'field', 'name')),
      );

      // Valid creation -> uppercase code + SUBJECT_CREATED log
      final created = await service.createSubject(
        code: 'bio-104',
        name: 'Biologi',
        isActive: true,
      );
      expect(created.code, 'BIO-104');
      expect(created.canBeDeletedPermanently, isTrue);
      expect(service.activityLogs.first.eventCode, 'SUBJECT_CREATED');
    });

    test(
        'Delete guard (409 SUBJECT_IN_USE), permanent delete, and 409 STALE_DATA',
        () async {
      // Referenced subject (id: 1, MTK-107) -> 409 SUBJECT_IN_USE
      expect(
        () => service.deleteSubject(id: 1),
        throwsA(isA<SubjectApiException>()
            .having((e) => e.statusCode, 'statusCode', 409)
            .having((e) => e.code, 'code', 'SUBJECT_IN_USE')),
      );

      // Unreferenced subject (id: 4, SEN-109) -> permanently deleted
      await service.deleteSubject(id: 4);
      expect(service.activityLogs.first.eventCode, 'SUBJECT_DELETED');
      expect(
        () => service.getSubjectById(4),
        throwsA(isA<SubjectApiException>()
            .having((e) => e.statusCode, 'statusCode', 404)),
      );

      // Optimistic locking (409 STALE_DATA)
      final current = await service.getSubjectById(1);
      service.bumpUpdatedAtForTesting(1);
      expect(
        () => service.updateSubject(
          id: 1,
          code: current.code,
          name: 'Matematika Peminatan Baru',
          isActive: true,
          updatedAt: current.updatedAt,
        ),
        throwsA(isA<SubjectApiException>()
            .having((e) => e.statusCode, 'statusCode', 409)
            .having((e) => e.code, 'code', 'STALE_DATA')),
      );
    });

    test('Security: Guru cannot write (403), Waka Kesiswaan/Siswa cannot view (403)',
        () async {
      expect(
        () => service.createSubject(
          code: 'EKO-108',
          name: 'Ekonomi',
          actorRole: SubjectUserRole.guruMapel,
        ),
        throwsA(isA<SubjectApiException>()
            .having((e) => e.statusCode, 'statusCode', 403)),
      );

      expect(
        () => service.getSubjects(actorRole: SubjectUserRole.wakaKesiswaan),
        throwsA(isA<SubjectApiException>()
            .having((e) => e.statusCode, 'statusCode', 403)),
      );

      expect(
        () => service.getSubjects(actorRole: SubjectUserRole.siswa),
        throwsA(isA<SubjectApiException>()
            .having((e) => e.statusCode, 'statusCode', 403)),
      );
    });
  });

  group('Subject Module Widgets (Epic 3 F3.4)', () {
    Future<void> setDesktopSurface(WidgetTester tester) async {
      tester.view.physicalSize = const Size(1440, 960);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
    }

    testWidgets(
        'Production SubjectDataPage hides role switcher, renders new sidebar, status filter, and conditional Hapus',
        (tester) async {
      await setDesktopSurface(tester);
      final service = DummySubjectApiService(simulatedDelay: Duration.zero);

      await tester.pumpWidget(
        MaterialApp(
          home: SubjectDataPage(apiService: service),
        ),
      );
      await tester.pumpAndSettle();

      // Role switcher tersembunyi di mode produksi
      expect(find.textContaining('Simulasi Role'), findsNothing);

      // Sidebar terbaru + menu Mata Pelajaran aktif
      expect(find.text('Beranda'), findsOneWidget);
      expect(find.text('Data master'), findsOneWidget);
      expect(find.text('Manajemen akun'), findsOneWidget);
      expect(find.text('Data Siswa'), findsOneWidget);
      expect(find.text('Data Guru'), findsOneWidget);
      expect(find.text('Data Kelas'), findsOneWidget);
      expect(find.text('Mata Pelajaran'), findsAtLeastNWidgets(2));

      // Tanpa mini breadcrumb dobel
      expect(find.textContaining('Beranda /'), findsNothing);

      // Filter status PRD F3.4 tampil
      expect(find.text('Semua Status'), findsOneWidget);
      expect(find.text('Total: 8 mata pelajaran'), findsOneWidget);

      // 4 baris awal: 3 dari Figma + 1 Seni Budaya (tidak dirujuk -> ada tombol Hapus)
      expect(find.text('MTK-107'), findsOneWidget);
      expect(find.text('FIS-102'), findsOneWidget);
      expect(find.text('TIK-099'), findsOneWidget);
      expect(find.text('SEN-109'), findsOneWidget);
      // Hanya 1 tombol Hapus di halaman 1 (untuk SEN-109 yang isReferenced == false)
      expect(find.text('Hapus'), findsOneWidget);
    });

    testWidgets(
        'StandaloneSubjectModuleApp supports Create with realtime duplicate check & Edit 409 STALE_DATA reload',
        (tester) async {
      await setDesktopSurface(tester);
      final service = DummySubjectApiService(simulatedDelay: Duration.zero);

      await tester.pumpWidget(StandaloneSubjectModuleApp(service: service));
      await tester.pumpAndSettle();

      // Buka form Tambah Mata Pelajaran
      await tester.tap(find.text('Tambah Mata Pelajaran'));
      await tester.pumpAndSettle();
      expect(find.byType(SubjectFormPage), findsOneWidget);

      // Ketik kode duplikat -> muncul validasi realtime setelah debounce 250ms
      final textFields = find.byType(TextField);
      await tester.enterText(textFields.at(0), 'MTK-107');
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Kode sudah terdaftar'), findsOneWidget);

      // Ganti ke kode baru & simpan
      await tester.enterText(textFields.at(0), 'bio-104');
      await tester.enterText(textFields.at(1), 'Biologi');
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Kode sudah terdaftar'), findsNothing);

      await tester.tap(find.text('Simpan'));
      await tester.pumpAndSettle();

      // Kembali ke list dan data baru tampil di urutan atas
      expect(find.text('BIO-104'), findsOneWidget);
      expect(find.text('Biologi'), findsOneWidget);
      expect(find.text('Total: 9 mata pelajaran'), findsOneWidget);

      // Uji Edit + simulasi 409 STALE_DATA
      await tester.tap(find.text('Edit').first);
      await tester.pumpAndSettle();
      expect(find.byType(SubjectFormPage), findsOneWidget);

      final createdId = (await service.getSubjects(search: 'BIO-104')).items.first.id;
      service.bumpUpdatedAtForTesting(createdId);

      await tester.enterText(find.byType(TextField).at(1), 'Biologi Terapan');
      await tester.tap(find.text('Simpan'));
      await tester.pumpAndSettle();

      expect(
        find.text('Data telah diubah pihak lain, muat ulang halaman'),
        findsOneWidget,
      );
      expect(find.text('Muat Ulang Data Terbaru'), findsOneWidget);

      // Klik Muat Ulang -> error hilang
      await tester.tap(find.text('Muat Ulang Data Terbaru'));
      await tester.pumpAndSettle();
      expect(find.text('Muat Ulang Data Terbaru'), findsNothing);
    });

    testWidgets(
        'Guru Mapel sees scoped read-only mobile cards and unauthorized role redirects to 403',
        (tester) async {
      // Simulasi layar mobile untuk Guru Mapel (PRD F3.4 mobile read-only)
      tester.view.physicalSize = const Size(430, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final service = DummySubjectApiService(simulatedDelay: Duration.zero);

      await tester.pumpWidget(
        MaterialApp(
          home: SubjectDataPage(
            apiService: service,
            currentRole: SubjectUserRole.guruMapel,
            assignedSubjectIdsForTeacher: const [1, 2],
            enableRoleSwitcher: true,
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Hanya melihat 2 mapel diampu tanpa tombol kelola/aksi
      expect(find.text('Total: 2 mata pelajaran'), findsOneWidget);
      expect(find.text('MTK-107'), findsOneWidget);
      expect(find.text('FIS-102'), findsOneWidget);
      expect(find.text('TIK-099'), findsNothing);
      expect(find.text('Tambah Mata Pelajaran'), findsNothing);
      expect(find.text('Edit'), findsNothing);
      expect(find.text('Nonaktifkan'), findsNothing);
      expect(find.text('Hapus'), findsNothing);

      // Klik simulasi 403 -> buka AccessDeniedPage (tahan overflow bawaan Ahem di AccessDeniedPage)
      final originalOnError = FlutterError.onError;
      FlutterError.onError = (details) {
        if (details.exceptionAsString().contains('overflowed by')) return;
        originalOnError?.call(details);
      };
      addTearDown(() => FlutterError.onError = originalOnError);

      await tester.tap(find.text('Waka Kesiswaan / Siswa (403)'));
      await tester.pumpAndSettle();
      expect(find.byType(AccessDeniedPage), findsOneWidget);
    });

    testWidgets(
        'Subject confirmation modal renders warning box, SUBJECT_IN_USE shortcut and stale banner',
        (tester) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final service = DummySubjectApiService(simulatedDelay: Duration.zero);
      await tester.pumpWidget(
        MaterialApp(
          home: SubjectDataPage(
            apiService: service,
            currentRole: SubjectUserRole.admin,
            enableRoleSwitcher: false,
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Uji modal Nonaktifkan pada mapel pertama (MTK-107, aktif)
      await tester.tap(find.text('Nonaktifkan').first);
      await tester.pumpAndSettle();
      expect(find.text('Nonaktifkan Mata Pelajaran?'), findsOneWidget);
      expect(
        find.text(
          'Data ini akan disembunyikan dari pilihan di fitur lain (Jadwal, Data Siswa), tapi riwayat tetap tersimpan.',
        ),
        findsOneWidget,
      );

      // Simulasikan stale data saat modal Nonaktifkan terbuka
      final firstSubject = (await service.getSubjects()).items.first;
      service.bumpUpdatedAtForTesting(firstSubject.id);
      await tester.tap(find.widgetWithText(ElevatedButton, 'Nonaktifkan'));
      await tester.pumpAndSettle();
      expect(
        find.text('Data ini sudah berubah, muat ulang halaman'),
        findsOneWidget,
      );
      await tester.tap(find.text('Muat Ulang'));
      await tester.pumpAndSettle();

      // Buat mapel baru yang awalnya bisa dihapus, lalu ubah jadi terpakai saat modal Hapus terbuka
      final tempSubject = await service.createSubject(
        code: 'TMP-999',
        name: 'Mapel Sementara',
      );
      await tester.enterText(find.byType(TextField).first, 'TMP-999');
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Hapus').first);
      await tester.pumpAndSettle();
      expect(find.text('Hapus Mata Pelajaran?'), findsOneWidget);
      expect(
        find.text('Penghapusan ini permanen dan tidak bisa dibatalkan.'),
        findsOneWidget,
      );

      service.markReferencedForTesting(tempSubject.id);
      await tester.tap(find.text('Hapus Permanen'));
      await tester.pumpAndSettle();

      expect(
        find.text(
          'Mata pelajaran sedang dipakai dan tidak dapat dihapus. Nonaktifkan mata pelajaran ini.',
        ),
        findsOneWidget,
      );
      expect(find.text('Nonaktifkan Mata Pelajaran Ini'), findsOneWidget);

      await tester.tap(find.text('Nonaktifkan Mata Pelajaran Ini'));
      await tester.pumpAndSettle();
      expect(find.text('Hapus Mata Pelajaran?'), findsNothing);
    });

    testWidgets(
        'Section 7: List headers/placeholders, Form titles/toggle/errors, and 403 guard for non-manager',
        (tester) async {
      await setDesktopSurface(tester);
      final service = DummySubjectApiService(simulatedDelay: Duration.zero);

      await tester.pumpWidget(
        MaterialApp(
          home: SubjectDataPage(
            apiService: service,
            currentRole: SubjectUserRole.admin,
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Verifikasi placeholder pencarian & header tabel sederhana
      expect(
        find.text('Cari kode atau nama mata pelajaran...'),
        findsOneWidget,
      );
      expect(find.text('Kode'), findsOneWidget);
      expect(find.text('Nama'), findsOneWidget);
      expect(find.text('Status'), findsOneWidget);
      expect(find.text('Aksi'), findsOneWidget);

      // Buka Form Tambah -> placeholder, Switch default ON, dan validasi kosong
      await tester.tap(find.text('Tambah Mata Pelajaran'));
      await tester.pumpAndSettle();

      expect(find.text('Contoh: MTK-10'), findsOneWidget);
      expect(find.text('Contoh: Matematika'), findsOneWidget);
      final switchWidget = tester.widget<Switch>(find.byType(Switch));
      expect(switchWidget.value, isTrue);

      await tester.tap(find.text('Simpan'));
      await tester.pumpAndSettle();
      expect(find.text('Kode wajib diisi'), findsOneWidget);
      expect(find.text('Nama wajib diisi'), findsOneWidget);

      await tester.tap(find.text('Batal'));
      await tester.pumpAndSettle();

      // Buka Form Ubah untuk item ke-4 (SEN-109 — Seni Budaya) -> cek judul Ubah & banner 404
      final seni = (await service.getSubjects(search: 'SEN-109')).items.first;
      await tester.pumpWidget(
        MaterialApp(
          home: SubjectFormPage(
            subject: seni,
            apiService: service,
            currentRole: SubjectUserRole.admin,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.text('Ubah Mata Pelajaran — Seni Budaya'),
        findsAtLeastNWidgets(1),
      );

      // Hapus di belakang layar agar muncul banner "Mata pelajaran tidak ditemukan"
      await service.deleteSubject(id: seni.id);
      await tester.tap(find.text('Simpan'));
      await tester.pumpAndSettle();
      expect(find.text('Mata pelajaran tidak ditemukan'), findsOneWidget);

      // Role tanpa kewenangan kelola (mis. Guru Mapel) membuka Form -> 403 AccessDeniedPage
      final originalOnError = FlutterError.onError;
      FlutterError.onError = (details) {
        if (details.exceptionAsString().contains('overflowed by')) return;
        originalOnError?.call(details);
      };
      addTearDown(() => FlutterError.onError = originalOnError);

      await tester.pumpWidget(
        MaterialApp(
          home: SubjectFormPage(
            apiService: service,
            currentRole: SubjectUserRole.guruMapel,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(AccessDeniedPage), findsOneWidget);
    });
  });
}
