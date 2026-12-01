import 'package:e_absensi/pages/academic_year_data_page.dart';
import 'package:e_absensi/pages/class_data_page.dart';
import 'package:e_absensi/pages/student_data_page.dart';
import 'package:e_absensi/pages/student_detail_page.dart';
import 'package:e_absensi/pages/subject_data_page.dart';
import 'package:e_absensi/pages/teacher_data_page.dart';
import 'package:e_absensi/pages/teacher_form_page.dart';
import 'package:e_absensi/services/dummy_student_service.dart';
import 'package:e_absensi/services/dummy_teacher_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  group('Epic 3 Cross-Module User Flows', () {
    test('Flow 2 & 4: New Subject in F3.4 appears in Teacher F3.2 & marks isReferenced on assign',
        () async {
      final subjectService = DummySubjectApiService(simulatedDelay: Duration.zero);
      final teacherService = DummyTeacherApiService(
        simulatedDelay: Duration.zero,
        subjectService: subjectService,
      );

      // 1. Admin tambah mata pelajaran baru di F3.4
      final createdSubject = await subjectService.createSubject(
        code: 'EKO-112',
        name: 'Ekonomi Lanjutan',
        isActive: true,
      );
      expect(createdSubject.canBeDeletedPermanently, isTrue);

      // 2. Di Data Guru (F3.2), mata pelajaran baru langsung muncul di opsi aktif
      final teacherSubjects = await teacherService.getSubjectOptions();
      final matched = teacherSubjects.firstWhere((s) => s.code == 'EKO-112');
      expect(matched.name, 'Ekonomi Lanjutan');
      expect(matched.isActive, isTrue);

      // 3. Hubungkan akun Guru Mata Pelajaran tersedia dengan mata pelajaran tersebut
      final available = await teacherService.getAvailableTeacherAccounts();
      expect(available, isNotEmpty);
      final createdTeacher = await teacherService.createTeacher(
        userId: available.first.userId,
        nip: '',
        subjectIds: [matched.id],
      );
      expect(createdTeacher.subjects.first.code, 'EKO-112');

      // 4. Karena sudah dipakai Data Guru, hapus di F3.4 ditolak dengan 409 SUBJECT_IN_USE
      expect(
        () => subjectService.deleteSubject(id: createdSubject.id),
        throwsA(
          isA<SubjectApiException>()
              .having((e) => e.code, 'code', 'SUBJECT_IN_USE'),
        ),
      );

      // 5. Nonaktifkan mata pelajaran di F3.4 -> di F3.2 langsung ikut nonaktif
      final latestSubject = await subjectService.getSubjectById(createdSubject.id);
      await subjectService.setSubjectActive(
        id: latestSubject.id,
        isActive: false,
        updatedAt: latestSubject.updatedAt,
      );
      final refreshedSubjects = await teacherService.getSubjectOptions();
      expect(
        refreshedSubjects.firstWhere((s) => s.code == 'EKO-112').isActive,
        isFalse,
      );
    });

    test('Flow 3 & 5: Setup AcademicYear F3.5 feeds Class F3.3 and marks year in-use',
        () async {
      final yearService = DummyAcademicYearApiService(
        simulatedDelay: Duration.zero,
        initialItems: const [],
      );
      final classService = DummyClassApiService(
        simulatedDelay: Duration.zero,
        academicYearService: yearService,
      );

      // 1. Setup Tahun Ajaran pertama dari kondisi kosong (F3.5)
      final createdYear = await yearService.createAcademicYear(
        name: '2026/2027',
        activeSemester: AcademicSemester.semester1,
        startDate: DateTime(2026, 7, 13),
        isActive: true,
      );
      expect(createdYear.canBeDeletedPermanently, isTrue);

      // 2. Siap dipakai di F3.3 Kelas
      final yearsForClass = await classService.getAcademicYearOptions();
      expect(yearsForClass.length, 1);
      expect(yearsForClass.first.name, '2026/2027');
      expect(yearsForClass.first.isActive, isTrue);

      // 3. Buat kelas di F3.3 -> tahun ajaran otomatis ditandai terpakai
      final createdClass = await classService.createClass(
        name: 'X RPL 9',
        gradeLevel: 10,
        academicYearId: createdYear.id,
      );
      expect(createdClass.academicYearName, '2026/2027');

      final refreshedYear = await yearService.getAcademicYearById(createdYear.id);
      expect(refreshedYear.canBeDeletedPermanently, isFalse);
    });

    testWidgets('Flow 1 UI: Edit student saves, syncs users.name, and pops back to Daftar Siswa',
        (tester) async {
      tester.view.physicalSize = const Size(1440, 1100);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final classService = DummyClassApiService(simulatedDelay: Duration.zero);
      final studentService = DummyStudentApiService(
        simulatedDelay: Duration.zero,
        classService: classService,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: StudentDataPage(
            apiService: studentService,
            classOptions: studentService.allClasses,
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Ahmad Fauzan Ramadhan'));
      await tester.pumpAndSettle();
      expect(find.byType(StudentDetailPage), findsOneWidget);

      await tester.enterText(
        find.byType(TextField).first,
        'Ahmad Fauzan Sinkron',
      );
      await tester.ensureVisible(find.text('Simpan'));
      await tester.tap(find.text('Simpan'));
      await tester.pumpAndSettle();

      expect(find.byType(StudentDataPage), findsOneWidget);
      expect(find.text('Ahmad Fauzan Sinkron'), findsOneWidget);
      expect(
        studentService.getSyncedUserName(userId: 101),
        'Ahmad Fauzan Sinkron',
      );
    });

    testWidgets('Flow 2 UI: New Subject created in F3.4 appears inside TeacherFormPage',
        (tester) async {
      tester.view.physicalSize = const Size(1440, 1100);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final subjectService = DummySubjectApiService(simulatedDelay: Duration.zero);
      final teacherService = DummyTeacherApiService(
        simulatedDelay: Duration.zero,
        subjectService: subjectService,
      );
      await subjectService.createSubject(
        code: 'SOS-115',
        name: 'Sosiologi Modern',
        isActive: true,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: TeacherDataPage(
            apiService: teacherService,
            subjectOptions: const [],
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Tambah Data Guru'));
      await tester.pumpAndSettle();
      expect(find.byType(TeacherFormPage), findsOneWidget);

      await tester.tap(find.text('Pilih mata pelajaran...'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('SOS-115 · Sosiologi Modern'));
      expect(find.text('SOS-115 · Sosiologi Modern'), findsOneWidget);
    });

    testWidgets('Flow 5 UI: Empty AcademicYear list allows Admin to open + Tambah Tahun Ajaran',
        (tester) async {
      tester.view.physicalSize = const Size(1440, 1000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final emptyYearService = DummyAcademicYearApiService(
        simulatedDelay: Duration.zero,
        initialItems: const [],
      );

      await tester.pumpWidget(
        MaterialApp(home: AcademicYearDataPage(apiService: emptyYearService)),
      );
      await tester.pumpAndSettle();

      expect(find.text('Belum ada data tahun ajaran'), findsOneWidget);
      expect(find.text('Tambah Tahun Ajaran'), findsAtLeastNWidgets(2));
    });
  });
}
