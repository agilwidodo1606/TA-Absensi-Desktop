import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:e_absensi/services/api_client.dart';
import 'package:e_absensi/services/attendance_recap_service.dart';
import 'package:e_absensi/services/auth_service.dart';
import 'package:e_absensi/services/class_attendance_service.dart';
import 'package:e_absensi/services/http_epic5_services.dart';
import 'package:e_absensi/services/http_epic6_services.dart';
import 'package:e_absensi/services/leave_review_service.dart';
import 'package:e_absensi/services/my_leave_status_service.dart';
import 'package:e_absensi/services/my_teaching_attendance_service.dart';
import 'package:e_absensi/services/session.dart';
import 'package:e_absensi/services/teacher_attendance_service.dart';
import 'package:e_absensi/services/uploaded_letter_service.dart';

http.Response _jsonEnvelope(
  dynamic data, {
  int statusCode = 200,
  bool success = true,
  String code = 'SUCCESS',
  String message = 'OK',
  List<Map<String, dynamic>>? errors,
}) {
  return http.Response(
    jsonEncode({
      'success': success,
      'code': code,
      'message': message,
      'data': data,
      if (errors != null) 'errors': errors,
    }),
    statusCode,
    headers: {'content-type': 'application/json; charset=utf-8'},
  );
}

void main() {
  setUp(() {
    AuthService.baseUrl = 'http://localhost:8080';
    AuthService.accessToken = 'test-jwt-token';
    Session.currentUser = {
      'id': 42,
      'name': 'Budi Santoso, S.Pd',
      'roles': ['admin'],
    };
  });

  tearDown(() {
    ApiClient.testClient = null;
    AuthService.accessToken = null;
    Session.currentUser = null;
  });

  group('PRD 5 (Epic 5) Backend HTTP Services', () {
    test('HttpClassAttendanceApiService fetches attendances, alpha warnings, and handles PATCH & 409 STALE_DATA', () async {
      Map<String, dynamic>? capturedPatchBody;
      bool failConflictNext = false;

      ApiClient.testClient = MockClient((request) async {
        final path = request.url.path;
        if (request.method == 'GET' && path == '/api/v1/classes') {
          return _jsonEnvelope({
            'items': [
              {'id': 1, 'name': 'X-1'},
              {'id': 2, 'name': 'X-2'},
            ],
          });
        }
        if (request.method == 'GET' && path == '/api/v1/attendances') {
          expect(request.headers['Authorization'], 'Bearer test-jwt-token');
          expect(request.url.queryParameters['class_id'], '1');
          return _jsonEnvelope({
            'items': [
              {
                'id': 11,
                'schedule_id': 101,
                'student_id': 201,
                'class_id': 1,
                'status': 'hadir',
                'source': 'ceklis_guru',
                'recorded_by': 42,
                'note': 'Hadir tepat waktu',
                'version': 1,
                'updated_at': '2026-12-09T07:15:00Z',
                'student': {'id': 201, 'name': 'Andi Pratama', 'nisn': '1234567890'},
                'class': {'id': 1, 'name': 'X-1'},
                'schedule': {
                  'id': 101,
                  'date': '2026-12-09',
                  'start_time': '07:00',
                  'end_time': '07:45',
                  'subject': {'id': 5, 'name': 'Matematika Wajib'},
                  'teacher': {'id': 7, 'user_id': 42, 'name': 'Budi Santoso, S.Pd'},
                },
              },
            ],
          });
        }
        if (request.method == 'GET' &&
            path == '/api/v1/attendances/alpha-warnings') {
          return _jsonEnvelope({
            'items': [
              {'id': 1, 'student_id': 201, 'threshold': 5, 'alpha_days': 5},
            ],
          });
        }
        if (request.method == 'PATCH' && path == '/api/v1/attendances/11') {
          if (failConflictNext) {
            return _jsonEnvelope(
              null,
              statusCode: 409,
              success: false,
              code: 'STALE_DATA',
              message: 'Data telah berubah, muat ulang lalu coba lagi',
            );
          }
          capturedPatchBody = jsonDecode(request.body) as Map<String, dynamic>;
          return _jsonEnvelope({
            'id': 11,
            'schedule_id': 101,
            'student_id': 201,
            'class_id': 1,
            'status': 'izin',
            'source': 'manual_edit',
            'recorded_by': 42,
            'note': 'Izin surat ortu',
            'version': 2,
            'updated_at': '2026-12-09T08:00:00Z',
            'student': {'id': 201, 'name': 'Andi Pratama'},
            'class': {'id': 1, 'name': 'X-1'},
            'schedule': {
              'id': 101,
              'date': '2026-12-09',
              'start_time': '07:00',
              'end_time': '07:45',
              'subject': {'id': 5, 'name': 'Matematika Wajib'},
            },
          });
        }
        return http.Response('Not Found', 404);
      });

      final svc = HttpClassAttendanceApiService();
      final res = await svc.getClassAttendance(
        startDate: DateTime(2026, 12, 9),
        endDate: DateTime(2026, 12, 9),
        classFilter: 'X-1',
        role: ClassAttendanceUserRole.admin,
      );

      expect(res.rows.length, 1);
      expect(res.rows.first.studentName, 'Andi Pratama');
      expect(res.rows.first.alphaAccumulationCount, 5);
      expect(res.rows.first.showAlphaThresholdBadge, isTrue);

      final updated = await svc.updateAttendanceRow(
        rowId: 11,
        newStatus: AttendanceStatusOption.izin,
        notes: 'Izin surat ortu',
        expectedVersion: 1,
        role: ClassAttendanceUserRole.admin,
        currentTeacherId: '42',
      );
      expect(capturedPatchBody?['status'], 'izin');
      expect(capturedPatchBody?['updated_at'], '2026-12-09T07:15:00Z');
      expect(updated.status, AttendanceStatusOption.izin);
      expect(updated.hasBeenEdited, isTrue);

      failConflictNext = true;
      expect(
        () => svc.updateAttendanceRow(
          rowId: 11,
          newStatus: AttendanceStatusOption.sakit,
          notes: 'Sakit',
          expectedVersion: 2,
          role: ClassAttendanceUserRole.admin,
          currentTeacherId: '42',
        ),
        throwsA(
          isA<ClassAttendanceException>().having(
            (e) => e.kind,
            'kind',
            ClassAttendanceUpdateErrorKind.conflict,
          ),
        ),
      );
    });

    test('HttpStudentAttendanceApiService, HttpAttendanceRecapApiService, HttpUploadedLetterApiService, HttpLeaveReviewApiService, HttpMyLeaveStatusApiService connect cleanly', () async {
      ApiClient.testClient = MockClient((request) async {
        final path = request.url.path;
        if (path == '/api/v1/classes') {
          return _jsonEnvelope({
            'items': [
              {'id': 10, 'name': 'XI RPL 2'},
            ],
          });
        }
        if (path == '/api/v1/attendances') {
          return _jsonEnvelope({
            'items': [
              {
                'id': 1,
                'status': 'hadir',
                'schedule': {
                  'date': '2026-12-09',
                  'start_time': '07:00',
                  'end_time': '08:30',
                  'subject': {'name': 'Pemrograman Web'},
                  'teacher': {'name': 'Bu Ratna'},
                },
              },
            ],
          });
        }
        if (path == '/api/v1/leave-requests/class-today') {
          return _jsonEnvelope({
            'date': '2026-12-09',
            'items': [
              {
                'id': 5,
                'type': 'sakit',
                'student': {'name': 'Ahmad Fauzi'},
              },
            ],
          });
        }
        if (path == '/api/v1/attendances/recap') {
          return _jsonEnvelope({
            'items': [
              {
                'student_id': 1,
                'student_name': 'Ahmad Fauzi',
                'nisn': '1234567890',
                'class_id': 10,
                'class_name': 'XI RPL 2',
                'hadir_sessions': 8,
                'izin_sessions': 1,
                'sakit_sessions': 1,
                'alpha_sessions': 0,
                'dispensasi_sessions': 0,
              },
            ],
            'summary': {
              'hadir': 8,
              'izin': 1,
              'sakit': 1,
              'alpha': 0,
              'dispensasi': 0,
            },
          });
        }
        if (path == '/api/v1/attendances/export') {
          return http.Response.bytes(
            Uint8List.fromList([0x50, 0x4B, 0x03, 0x04]),
            200,
            headers: {
              'content-disposition': 'attachment; filename="rekap_siswa.xlsx"',
            },
          );
        }
        if (path == '/api/v1/permission-letters') {
          return _jsonEnvelope({
            'items': [
              {
                'id': 9,
                'student_id': 1,
                'type': 'dispensasi',
                'uploader_name': 'Siti Aminah',
                'evidence_file_url': '/uploads/permission_letters/osn.pdf',
                'note': 'Lomba OSN',
                'created_at': '2026-12-09T07:30:00Z',
                'student': {'id': 1, 'name': 'Rizky Maulana', 'class_id': 10},
              },
            ],
          });
        }
        if (path == '/uploads/permission_letters/osn.pdf') {
          return http.Response.bytes([1, 2, 3], 200);
        }
        if (path == '/api/v1/leave-requests') {
          return _jsonEnvelope({
            'items': [
              {
                'id': 5,
                'student_id': 1,
                'class_id': 10,
                'type': 'sakit',
                'date': '2026-12-09',
                'reason': 'Demam tinggi',
                'evidence_file_url': '/uploads/leave_requests/surat.pdf',
                'status': 'draft',
                'created_at': '2026-12-09T06:45:00Z',
                'student': {'id': 1, 'name': 'Ahmad Fauzi', 'nisn': '1234567890'},
                'class': {'id': 10, 'name': 'XI RPL 2'},
              },
            ],
          });
        }
        if (path == '/api/v1/leave-requests/5/approve') {
          return _jsonEnvelope(null, message: 'Pengajuan disetujui');
        }
        return http.Response('Not Found', 404);
      });

      final myHist = await HttpStudentAttendanceApiService().getMyAttendance(
        startDate: DateTime(2026, 12, 9),
        endDate: DateTime(2026, 12, 9),
      );
      expect(myHist.classmatesOnLeaveToday.first.name, 'Ahmad Fauzi');
      expect(myHist.dailyRecords[DateTime(2026, 12, 9)]?.sessions.length, 1);

      final recapSvc = HttpAttendanceRecapApiService();
      final exportRes = await recapSvc.exportAttendanceRecap(
        startDate: DateTime(2026, 12, 1),
        endDate: DateTime(2026, 12, 9),
        format: ExportFileFormat.excel,
        role: AttendanceRecapUserRole.admin,
      );
      expect(exportRes.fileName, 'rekap_siswa.xlsx');

      final letterSvc = HttpUploadedLetterApiService();
      final letters = await letterSvc.getUploadedLetters();
      expect(letters.items.single.fileName, 'osn.pdf');
      expect(
        await letterSvc.downloadLetter(letters.items.single),
        contains('osn.pdf'),
      );

      final reviewSvc = HttpLeaveReviewApiService();
      final reviewOverview = await reviewSvc.getDraftLeaveRequests(
        className: 'XI RPL 2',
      );
      expect(reviewOverview.draftRequests.length, 1);
      expect(reviewSvc.pendingCountListenable.value, 1);
      await reviewSvc.submitDecision(
        requestId: 5,
        decision: LeaveDecision.approve,
      );
      expect(reviewSvc.pendingCountListenable.value, 0);

      final myLeaveSvc = HttpMyLeaveStatusApiService();
      final myLeaves = await myLeaveSvc.getMySubmissions();
      expect(myLeaves.single.status, MyLeaveSubmissionStatus.draft);
      expect(myLeaves.single.attachments.single.fileName, 'surat.pdf');
    });
  });

  group('PRD 6 (Epic 6) Backend HTTP Services', () {
    test('HttpTeacherAttendanceApiService maps rows, annotate/correct, error codes, and binary export', () async {
      Map<String, dynamic>? lastCorrectPayload;
      bool rejectReason = false;

      ApiClient.testClient = MockClient((request) async {
        final path = request.url.path;
        if (path == '/api/v1/teachers') {
          return _jsonEnvelope({
            'items': [
              {'id': 7, 'name': 'Dra. Endang Sri M.Pd', 'is_active': true},
              {'id': 8, 'name': 'Budi Santoso, M.Kom', 'is_active': true},
            ],
          });
        }
        if (path == '/api/v1/classes') {
          return _jsonEnvelope({
            'items': [
              {'id': 1, 'name': 'X RPL 1'},
            ],
          });
        }
        if (request.method == 'GET' && path == '/api/v1/teacher-attendance') {
          return _jsonEnvelope({
            'items': [
              {
                'id': 21,
                'schedule_id': 301,
                'status': 'hadir',
                'confirmation_method': 'qr_scan',
                'confirmed_at': '2026-12-09T07:20:00Z',
                'keterangan': 'Hadir tepat waktu',
                'updated_at': '2026-12-09T07:20:00Z',
                'scheduled_teacher': {
                  'id': 7,
                  'user_id': 17,
                  'name': 'Dra. Endang Sri M.Pd',
                  'is_active': true,
                },
                'confirmed_teacher': {
                  'id': 7,
                  'user_id': 17,
                  'name': 'Dra. Endang Sri M.Pd',
                  'is_active': true,
                },
                'generated_by': {'id': 99, 'name': 'Siswa Inti'},
                'schedule': {
                  'id': 301,
                  'date': '2026-12-09',
                  'start_time': '07:15',
                  'end_time': '08:45',
                  'class': {'id': 1, 'name': 'X RPL 1'},
                  'subject': {'id': 3, 'name': 'Bahasa Indonesia'},
                },
              },
            ],
            'summary': {'total_sessions': 1},
            'meta': {'page': 1, 'limit': 5, 'total': 1},
          });
        }
        if (request.method == 'PATCH' &&
            path == '/api/v1/teacher-attendance/21/keterangan') {
          return _jsonEnvelope({
            'id': 21,
            'schedule_id': 301,
            'status': 'hadir',
            'confirmation_method': 'qr_scan',
            'keterangan': 'Catatan diperbarui',
            'updated_at': '2026-12-09T07:25:00Z',
            'scheduled_teacher': {'id': 7, 'name': 'Dra. Endang Sri M.Pd'},
            'confirmed_teacher': {'id': 7, 'name': 'Dra. Endang Sri M.Pd'},
            'schedule': {
              'id': 301,
              'date': '2026-12-09',
              'start_time': '07:15',
              'end_time': '08:45',
              'class': {'id': 1, 'name': 'X RPL 1'},
              'subject': {'id': 3, 'name': 'Bahasa Indonesia'},
            },
          });
        }
        if (request.method == 'PATCH' &&
            path == '/api/v1/teacher-attendance/21/correct') {
          if (rejectReason) {
            return _jsonEnvelope(
              null,
              statusCode: 422,
              success: false,
              code: 'REASON_REQUIRED',
              message: 'Alasan koreksi wajib diisi',
              errors: [
                {'field': 'reason', 'message': 'Alasan koreksi wajib diisi'},
              ],
            );
          }
          lastCorrectPayload = jsonDecode(request.body) as Map<String, dynamic>;
          return _jsonEnvelope({
            'id': 21,
            'schedule_id': 301,
            'status': 'guru_pengganti',
            'confirmation_method': 'koreksi_admin',
            'keterangan': 'Menggantikan rapat dinas',
            'updated_at': '2026-12-09T07:30:00Z',
            'scheduled_teacher': {'id': 7, 'name': 'Dra. Endang Sri M.Pd'},
            'confirmed_teacher': {'id': 8, 'name': 'Budi Santoso, M.Kom'},
            'schedule': {
              'id': 301,
              'date': '2026-12-09',
              'start_time': '07:15',
              'end_time': '08:45',
              'class': {'id': 1, 'name': 'X RPL 1'},
              'subject': {'id': 3, 'name': 'Bahasa Indonesia'},
            },
          });
        }
        if (request.method == 'GET' &&
            path == '/api/v1/teacher-attendance/export') {
          return http.Response.bytes(
            Uint8List.fromList([0x50, 0x4B, 0x03, 0x04]),
            200,
            headers: {
              'content-disposition':
                  'attachment; filename="rekap_kehadiran_guru.xlsx"',
            },
          );
        }
        return http.Response('Not Found', 404);
      });

      final svc = HttpTeacherAttendanceApiService();
      final listRes = await svc.getTeacherAttendance(
        startDate: DateTime(2026, 12, 9),
        endDate: DateTime(2026, 12, 9),
        role: TeacherAttendanceUserRole.admin,
      );
      expect(listRes.rows.single.isSelfConfirmed, isTrue);
      expect(listRes.availableTeachers.length, 2);

      final annotated = await svc.annotateNote(
        scheduleId: 301,
        attendanceId: 21,
        notes: 'Catatan diperbarui',
        expectedUpdatedAt: listRes.rows.single.updatedAt,
        role: TeacherAttendanceUserRole.admin,
      );
      expect(annotated.notes, 'Catatan diperbarui');

      final corrected = await svc.correctAttendanceStatus(
        attendanceId: 21,
        status: TeacherAttendanceStatus.guruPengganti,
        confirmedTeacherId: '8',
        correctionReason: 'Menggantikan rapat dinas',
        expectedUpdatedAt: annotated.updatedAt,
        role: TeacherAttendanceUserRole.wakaKurikulum,
      );
      expect(lastCorrectPayload?['confirmed_teacher_id'], 8);
      expect(lastCorrectPayload?['updated_at'], '2026-12-09T07:25:00Z');
      expect(corrected.status, TeacherAttendanceStatus.guruPengganti);
      expect(corrected.confirmationMethod, 'manual_correction');

      final exportRes = await svc.exportTeacherAttendanceExcel(
        startDate: DateTime(2026, 12, 9),
        endDate: DateTime(2026, 12, 9),
        role: TeacherAttendanceUserRole.admin,
      );
      expect(exportRes.fileName, 'rekap_kehadiran_guru.xlsx');
      expect(exportRes.rows.single.konfirmasiMandiri, 'Ya');

      rejectReason = true;
      expect(
        () => svc.correctAttendanceStatus(
          attendanceId: 21,
          status: TeacherAttendanceStatus.hadir,
          correctionReason: 'x',
          expectedUpdatedAt: corrected.updatedAt,
          role: TeacherAttendanceUserRole.admin,
        ),
        throwsA(
          isA<TeacherAttendanceException>().having(
            (e) => e.code,
            'code',
            TeacherAttendanceErrorCode.reasonRequired,
          ),
        ),
      );
    });

    test('HttpMyTeachingAttendanceApiService derives Peran Mengajar & calls export endpoint', () async {
      Session.currentUser = {'id': 42, 'name': 'Guru Saya'};

      ApiClient.testClient = MockClient((request) async {
        final path = request.url.path;
        if (path == '/api/v1/teacher-attendance') {
          return _jsonEnvelope({
            'items': [
              {
                'id': 1,
                'schedule_id': 10,
                'status': 'guru_pengganti',
                'confirmation_method': 'kode_cadangan',
                'confirmed_at': '2026-12-09T08:05:00Z',
                'scheduled_teacher': {'id': 9, 'user_id': 90, 'name': 'Pak Hendra'},
                'confirmed_teacher': {'id': 2, 'user_id': 42, 'name': 'Guru Saya'},
                'generated_by': {'id': 100, 'name': 'Wali Kelas'},
                'schedule': {
                  'id': 10,
                  'date': '2026-12-09',
                  'start_time': '08:00',
                  'end_time': '09:30',
                  'class': {'name': 'XII IPA 1'},
                  'subject': {'name': 'Matematika Peminatan'},
                },
              },
            ],
          });
        }
        if (path == '/api/v1/teacher-attendance/export') {
          return http.Response.bytes(
            Uint8List.fromList([0x50, 0x4B, 0x03, 0x04]),
            200,
          );
        }
        return http.Response('Not Found', 404);
      });

      final svc = HttpMyTeachingAttendanceApiService();
      final res = await svc.getMyTeachingAttendance(
        startDate: DateTime(2026, 12, 1),
        endDate: DateTime(2026, 12, 9),
        role: MyTeachingAttendanceUserRole.guruMapel,
      );
      expect(res.rows.single.teachingRole, TeachingRoleType.substitutingOther);
      expect(res.rows.single.peranMengajarLabel, 'Menggantikan Pak Hendra');
      expect(res.rows.single.isSelfConfirmed, isTrue);

      final exported = await svc.exportMyRecap(
        startDate: DateTime(2026, 12, 1),
        endDate: DateTime(2026, 12, 9),
        saveFileName: 'rekap_saya.xlsx',
        role: MyTeachingAttendanceUserRole.guruMapel,
      );
      expect(exported.fileName, 'rekap_saya.xlsx');
      expect(exported.substituteCount, 1);

      expect(
        () => svc.exportMyRecap(
          startDate: DateTime(2026, 12, 1),
          endDate: DateTime(2026, 12, 9),
          saveFileName: 'orang_lain.xlsx',
          requestedTeacherId: '999',
          role: MyTeachingAttendanceUserRole.guruMapel,
        ),
        throwsA(
          isA<MyTeachingAttendanceException>().having(
            (e) => e.code,
            'code',
            MyTeachingAttendanceErrorCode.forbidden,
          ),
        ),
      );
    });
  });
}
