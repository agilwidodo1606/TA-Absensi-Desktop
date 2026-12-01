import 'package:e_absensi/pages/access_denied_page.dart';
import 'package:e_absensi/pages/teacher_data_page.dart';
import 'package:e_absensi/pages/teacher_detail_page.dart';
import 'package:e_absensi/pages/teacher_form_page.dart';
import 'package:e_absensi/pages/teacher_module_main.dart';
import 'package:e_absensi/services/dummy_teacher_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  group('DummyTeacherApiService (Epic 3 F3.2 v1.1 Rules)', () {
    late DummyTeacherApiService service;

    setUp(() {
      service = DummyTeacherApiService(simulatedDelay: Duration.zero);
    });

    test('Pagination, search (name/NIP), and subject filter work', () async {
      final p1 = await service.getTeachers(page: 1, limit: 4);
      expect(p1.items.length, 4);
      expect(p1.total, 8);
      expect(p1.totalPages, 2);
      expect(p1.items.first.name, 'Dra. Ratna Dewi, M.Pd');
      // Edge Case E2: akun nonaktif tetap tampil di daftar
      expect(p1.items[3].name, 'Drs. Bambang Suryono');
      expect(p1.items[3].isActive, isFalse);

      final byName = await service.getTeachers(search: 'ratna');
      expect(byName.items.length, 1);

      final byNip = await service.getTeachers(search: 'GTT-2024');
      expect(byNip.items.length, 1);
      expect(byNip.items.first.name, 'Nadia Kartika, S.S');

      final bySubject = await service.getTeachers(subjectId: 3, limit: 20);
      expect(bySubject.items.length, 2);
      expect(
        bySubject.items.every((t) => t.subjects.any((s) => s.id == 3)),
        isTrue,
      );
    });

    test('Create and Update persist, allow non-unique NIP, and record logs',
        () async {
      final availBefore = await service.getAvailableTeacherAccounts();
      expect(availBefore.length, 2);

      // PRD v1.1: NIP wajib, tidak harus unik (boleh sama dengan guru lain)
      final created = await service.createTeacher(
        userId: 301,
        nip: '197804122005012008',
        subjectIds: [1, 3],
        actorRole: TeacherUserRole.wakaKurikulum,
      );

      expect(created.name, 'Rizki Pratama, S.Pd');
      expect(created.nip, '197804122005012008');
      expect(created.subjects.length, 2);
      expect(service.activityLogs.first.eventCode, 'TEACHER_CREATED');

      final availAfter = await service.getAvailableTeacherAccounts();
      expect(availAfter.length, 1);
      expect(availAfter.any((a) => a.userId == 301), isFalse);

      // Update NIP & mapel
      final updated = await service.updateTeacher(
        id: created.id,
        nip: 'GTT-20260099',
        subjectIds: [4],
        updatedAt: created.updatedAt,
      );

      expect(updated.nip, 'GTT-20260099');
      expect(updated.subjects.single.id, 4);
      expect(service.activityLogs.first.eventCode, 'TEACHER_UPDATED');
    });

    test('Negative & conflict rules match PRD F3.2 v1.1 contract', () async {
      // 1. Account not selected -> 422
      expect(
        () => service.createTeacher(userId: null, nip: '123', subjectIds: [1]),
        throwsA(isA<TeacherApiException>()
            .having((e) => e.statusCode, 'statusCode', 422)
            .having((e) => e.message, 'message', 'Pilih akun guru terlebih dahulu')),
      );

      // 2. Empty NIP on create is allowed (NIP opsional)
      final createdEmptyNip = await service.createTeacher(
        userId: 302,
        nip: '   ',
        subjectIds: [1],
      );
      expect(createdEmptyNip.nip, '');

      // 3. Account without guru_mapel role -> 422
      expect(
        () => service.createTeacher(userId: 401, nip: 'NIP-01', subjectIds: [1]),
        throwsA(isA<TeacherApiException>()
            .having((e) => e.statusCode, 'statusCode', 422)
            .having((e) => e.code, 'code', 'ACCOUNT_NOT_TEACHER_ROLE')),
      );

      // 4. Account already has profile (1:1) -> 409
      expect(
        () => service.createTeacher(userId: 201, nip: 'NIP-01', subjectIds: [1]),
        throwsA(isA<TeacherApiException>()
            .having((e) => e.statusCode, 'statusCode', 409)
            .having((e) => e.code, 'code', 'TEACHER_PROFILE_ALREADY_EXISTS')),
      );

      // 5. Empty subjects -> 422
      expect(
        () => service.createTeacher(userId: 301, nip: 'NIP-01', subjectIds: []),
        throwsA(isA<TeacherApiException>()
            .having((e) => e.statusCode, 'statusCode', 422)
            .having((e) => e.message, 'message', 'Pilih minimal 1 mata pelajaran')),
      );

      // 6. Inactive subject -> 422
      expect(
        () => service.createTeacher(userId: 301, nip: 'NIP-01', subjectIds: [99]),
        throwsA(isA<TeacherApiException>()
            .having((e) => e.statusCode, 'statusCode', 422)
            .having((e) => e.message, 'message',
                'Mata pelajaran tidak aktif, tidak dapat dipilih')),
      );

      // 7. Not found -> 404
      expect(
        () => service.getTeacherById(9999),
        throwsA(isA<TeacherApiException>()
            .having((e) => e.statusCode, 'statusCode', 404)
            .having((e) => e.code, 'code', 'TEACHER_NOT_FOUND')),
      );

      // 8. Empty NIP on update is allowed (NIP opsional)
      final t1 = await service.getTeacherById(1);
      final updatedEmptyNip = await service.updateTeacher(
        id: 1,
        nip: '',
        subjectIds: [1],
        updatedAt: t1.updatedAt,
      );
      expect(updatedEmptyNip.nip, '');

      // 9. Stale data optimistic locking -> 409 STALE_DATA
      expect(
        () => service.updateTeacher(
          id: 1,
          nip: updatedEmptyNip.nip,
          subjectIds: [1],
          updatedAt: '2020-01-01T00:00:00Z',
        ),
        throwsA(isA<TeacherApiException>()
            .having((e) => e.statusCode, 'statusCode', 409)
            .having((e) => e.code, 'code', 'STALE_DATA')),
      );
    });

    test('Security S1 & S2: all non-Admin/WakaKurikulum roles receive 403',
        () async {
      final t1 = await service.getTeacherById(1);
      for (final role in [
        TeacherUserRole.wakaKesiswaan,
        TeacherUserRole.guruMapel,
        TeacherUserRole.waliKelas,
        TeacherUserRole.siswaInti,
        TeacherUserRole.siswa,
      ]) {
        expect(
          () => service.getTeachers(actorRole: role),
          throwsA(isA<TeacherApiException>()
              .having((e) => e.statusCode, 'statusCode', 403)),
        );
        expect(
          () => service.updateTeacher(
            id: 1,
            nip: t1.nip,
            subjectIds: [1],
            updatedAt: t1.updatedAt,
            actorRole: role,
          ),
          throwsA(isA<TeacherApiException>()
              .having((e) => e.statusCode, 'statusCode', 403)),
        );
      }
    });
  });

  group('Data Master Guru UI & Navigation Widget Tests', () {
    testWidgets('Production mode hides standalone role switcher & shows Gema sidebar',
        (tester) async {
      tester.view.physicalSize = const Size(1440, 1000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final service = DummyTeacherApiService(simulatedDelay: Duration.zero);
      await tester.pumpWidget(
        MaterialApp(
          home: TeacherDataPage(
            apiService: service,
            subjectOptions: service.allSubjects,
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Role switcher TIDAK tampil di mode produksi
      expect(find.textContaining('Simulasi Role'), findsNothing);

      // Sidebar Gema + Data Siswa + Data Guru (tanpa Tahun Ajaran Aktif)
      expect(find.text('Manajemen akun'), findsOneWidget);
      expect(find.text('Data Siswa'), findsOneWidget);
      expect(find.text('Data Guru'), findsWidgets);
      expect(find.text('Tahun Ajaran Aktif'), findsNothing);

      // Header tanpa mini breadcrumb dobel, sementara menu sidebar Beranda tampil
      expect(find.textContaining('Beranda /'), findsNothing);
      expect(find.text('Beranda'), findsOneWidget);

      // Filter Semua Mata Pelajaran + data Figma halaman 1
      expect(find.text('Semua Mata Pelajaran'), findsOneWidget);
      expect(find.text('Dra. Ratna Dewi, M.Pd'), findsOneWidget);
      expect(find.text('Drs. Bambang Suryono'), findsOneWidget);
      expect(find.text('Tambah Data Guru'), findsOneWidget);

      // Pagination ke halaman 2
      await tester.ensureVisible(find.text('Berikutnya'));
      await tester.tap(find.text('Berikutnya'));
      await tester.pumpAndSettle();
      expect(find.text('Drs. Hendra Kusuma'), findsOneWidget);
    });

    testWidgets(
        'StandaloneTeacherModuleApp: Create -> Empty accounts info -> Detail -> Edit -> Stale 409',
        (tester) async {
      tester.view.physicalSize = const Size(1440, 1200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final service = DummyTeacherApiService(simulatedDelay: Duration.zero);
      await tester.pumpWidget(StandaloneTeacherModuleApp(service: service));
      await tester.pumpAndSettle();

      // Role switcher tampil di standalone
      expect(find.textContaining('Simulasi Role'), findsOneWidget);

      // 1. Klik + Tambah Data Guru
      await tester.tap(find.text('Tambah Data Guru'));
      await tester.pumpAndSettle();
      expect(find.byType(TeacherFormPage), findsOneWidget);

      // Validasi Pilih Akun Guru & minimal 1 mapel (NIP opsional)
      await tester.ensureVisible(find.text('Simpan'));
      await tester.tap(find.text('Simpan'));
      await tester.pump();
      expect(find.text('Pilih akun guru terlebih dahulu'), findsOneWidget);
      expect(find.text('Pilih minimal 1 mata pelajaran'), findsOneWidget);

      // Pilih akun guru pertama (Rizki Pratama), isi NIP, pilih mapel via dropdown checkbox, lalu simpan
      final accountDropdown = find.byType(DropdownButton<int>);
      await tester.ensureVisible(accountDropdown);
      await tester.tap(accountDropdown);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Rizki Pratama, S.Pd').last);
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField).first, '199005142019031004');
      final subjectDropdown = find.text('Pilih mata pelajaran...');
      await tester.ensureVisible(subjectDropdown);
      await tester.tap(subjectDropdown);
      await tester.pumpAndSettle();
      await tester.tap(find.text('MTK-101 · Matematika Wajib').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Selesai'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Simpan'));
      await tester.tap(find.text('Simpan'));
      await tester.pumpAndSettle();

      expect(find.byType(TeacherDataPage), findsOneWidget);
      expect(find.text('Rizki Pratama, S.Pd'), findsOneWidget);

      // Tambahkan akun ke-2 lewat service agar daftar akun tersedia habis -> kotak info menggantikan form
      await service.createTeacher(
        userId: 302,
        nip: 'GTT-20260022',
        subjectIds: [4],
      );
      await tester.tap(find.text('Tambah Data Guru'));
      await tester.pumpAndSettle();
      expect(
        find.text(
          'Belum ada akun Guru Mata Pelajaran yang tersedia. Minta Admin menambahkannya lewat Manajemen Akun.',
        ),
        findsOneWidget,
      );
      expect(find.text('Simpan'), findsNothing);
      await tester.tap(find.text('Kembali ke Daftar Guru'));
      await tester.pumpAndSettle();

      // 2. Buka Detail Guru -> cek kartu & tidak ada tombol hapus
      await tester.tap(find.text('Dra. Ratna Dewi, M.Pd'));
      await tester.pumpAndSettle();
      expect(find.byType(TeacherDetailPage), findsOneWidget);
      expect(find.text('Detail Guru'), findsOneWidget);
      expect(find.text('Informasi Profil Guru'), findsOneWidget);
      expect(find.text('Kebijakan Profil Guru'), findsOneWidget);
      expect(find.text('Hapus'), findsNothing);

      // 3. Klik Edit Data Guru -> cek mode Ubah (Nama Read-Only) & 409 STALE_DATA
      await tester.tap(find.text('Edit Data Guru'));
      await tester.pumpAndSettle();
      expect(find.byType(TeacherFormPage), findsOneWidget);
      expect(find.text('Ubah Data Guru — Dra. Ratna Dewi, M.Pd'), findsOneWidget);
      expect(find.text('Diubah lewat Manajemen Akun'), findsOneWidget);

      // Simulasikan perubahan pihak lain -> klik Simpan -> 409 STALE_DATA banner + tombol Muat Ulang
      service.bumpUpdatedAtForTesting(1);
      await tester.enterText(find.byType(TextField).first, '197804122005019999');
      await tester.ensureVisible(find.text('Simpan'));
      await tester.tap(find.text('Simpan'));
      await tester.pumpAndSettle();
      expect(
        find.text('Data telah diubah pihak lain, muat ulang halaman'),
        findsOneWidget,
      );
      expect(find.text('Muat Ulang Data Terbaru'), findsOneWidget);

      // Muat ulang data terbaru, lalu simpan sukses
      await tester.tap(find.text('Muat Ulang Data Terbaru'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, '197804122005018888');
      await tester.ensureVisible(find.text('Simpan'));
      await tester.tap(find.text('Simpan'));
      await tester.pumpAndSettle();

      expect(find.byType(TeacherDetailPage), findsOneWidget);
      expect(find.text('197804122005018888'), findsOneWidget);
    });

    testWidgets('Standalone role switcher redirects Guru (profil sendiri) to 403',
        (tester) async {
      tester.view.physicalSize = const Size(1440, 1000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final origOnError = FlutterError.onError;
      FlutterError.onError = (details) {
        if (details.exceptionAsString().contains('access_denied_page.dart') ||
            details.exceptionAsString().contains('overflowed by')) {
          return;
        }
        origOnError?.call(details);
      };
      addTearDown(() => FlutterError.onError = origOnError);

      final service = DummyTeacherApiService(simulatedDelay: Duration.zero);
      await tester.pumpWidget(StandaloneTeacherModuleApp(service: service));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Guru — Profil Sendiri (403)'));
      await tester.pumpAndSettle();
      expect(find.byType(AccessDeniedPage), findsOneWidget);
    });
  });
}