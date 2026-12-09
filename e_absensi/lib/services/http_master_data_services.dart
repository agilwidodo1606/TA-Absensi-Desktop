import 'academic_year_service.dart';
import 'api_client.dart';
import 'attendance_recap_service.dart';
import 'class_attendance_service.dart';
import 'class_service.dart';
import 'leave_review_service.dart';
import 'session.dart';
import 'student_attendance_service.dart';
import 'student_service.dart';
import 'subject_service.dart';
import 'my_teaching_attendance_service.dart';
import 'teacher_attendance_service.dart';
import 'teacher_service.dart';
import 'uploaded_letter_service.dart';

/// Helper membaca profil & role user aktif dari [Session.currentUser]
/// (diisi oleh [AuthService.verifyLogin] / [AuthService.completeGoogleProfile]).
class SessionRoleHelper {
  const SessionRoleHelper._();

  static String get currentUserName {
    final name = Session.currentUser?['name']?.toString().trim();
    if (name != null && name.isNotEmpty) return name;
    return 'Admin E-Absensi';
  }

  static List<String> get _roleNames {
    final raw = Session.currentUser?['roles'];
    if (raw is! List) return const [];
    return raw.map((e) {
      if (e is Map) return (e['name'] ?? '').toString().toLowerCase();
      return e.toString().toLowerCase();
    }).toList();
  }

  static bool _has(String role) => _roleNames.contains(role);

  static StudentUserRole get studentRole {
    if (_roleNames.isEmpty || _has('admin')) return StudentUserRole.admin;
    if (_has('waka_kurikulum')) return StudentUserRole.wakaKurikulum;
    if (_has('waka_kesiswaan')) return StudentUserRole.wakaKesiswaan;
    if (_has('wali_kelas')) return StudentUserRole.waliKelas;
    if (_has('guru_mapel')) return StudentUserRole.guruMapel;
    if (_has('siswa_inti')) return StudentUserRole.siswaInti;
    return StudentUserRole.siswa;
  }

  static TeacherUserRole get teacherRole {
    if (_roleNames.isEmpty || _has('admin')) return TeacherUserRole.admin;
    if (_has('waka_kurikulum')) return TeacherUserRole.wakaKurikulum;
    if (_has('waka_kesiswaan')) return TeacherUserRole.wakaKesiswaan;
    if (_has('guru_mapel')) return TeacherUserRole.guruMapel;
    if (_has('wali_kelas')) return TeacherUserRole.waliKelas;
    if (_has('siswa_inti')) return TeacherUserRole.siswaInti;
    return TeacherUserRole.siswa;
  }

  static ClassUserRole get classRole {
    if (_roleNames.isEmpty || _has('admin')) return ClassUserRole.admin;
    if (_has('waka_kurikulum')) return ClassUserRole.wakaKurikulum;
    if (_has('waka_kesiswaan')) return ClassUserRole.wakaKesiswaan;
    if (_has('guru_mapel')) return ClassUserRole.guruMapel;
    if (_has('wali_kelas')) return ClassUserRole.waliKelas;
    if (_has('siswa_inti')) return ClassUserRole.siswaInti;
    if (_has('siswa')) return ClassUserRole.siswa;
    return ClassUserRole.unauthorized;
  }

  static SubjectUserRole get subjectRole {
    if (_roleNames.isEmpty || _has('admin')) return SubjectUserRole.admin;
    if (_has('waka_kurikulum')) return SubjectUserRole.wakaKurikulum;
    if (_has('guru_mapel')) return SubjectUserRole.guruMapel;
    if (_has('waka_kesiswaan')) return SubjectUserRole.wakaKesiswaan;
    if (_has('wali_kelas')) return SubjectUserRole.waliKelas;
    if (_has('siswa_inti')) return SubjectUserRole.siswaInti;
    return SubjectUserRole.siswa;
  }

  static AcademicYearUserRole get academicYearRole {
    if (_roleNames.isEmpty || _has('admin')) return AcademicYearUserRole.admin;
    if (_has('waka_kurikulum')) return AcademicYearUserRole.wakaKurikulum;
    if (_has('waka_kesiswaan')) return AcademicYearUserRole.wakaKesiswaan;
    if (_has('guru_mapel')) return AcademicYearUserRole.guruMapel;
    if (_has('wali_kelas')) return AcademicYearUserRole.waliKelas;
    if (_has('siswa_inti')) return AcademicYearUserRole.siswaInti;
    return AcademicYearUserRole.siswa;
  }

  static MyAttendanceUserRole get myAttendanceRole {
    if (_roleNames.isEmpty || _has('admin')) return MyAttendanceUserRole.admin;
    if (_has('siswa_inti')) return MyAttendanceUserRole.siswaInti;
    if (_has('siswa')) return MyAttendanceUserRole.siswa;
    return MyAttendanceUserRole.guruMapel;
  }

  static AttendanceRecapUserRole get attendanceRecapRole {
    if (_roleNames.isEmpty || _has('admin')) {
      return AttendanceRecapUserRole.admin;
    }
    if (_has('waka_kurikulum')) return AttendanceRecapUserRole.wakaKurikulum;
    if (_has('waka_kesiswaan')) return AttendanceRecapUserRole.wakaKesiswaan;
    if (_has('wali_kelas')) return AttendanceRecapUserRole.waliKelas;
    if (_has('guru_mapel')) return AttendanceRecapUserRole.guruMapel;
    if (_has('siswa_inti')) return AttendanceRecapUserRole.siswaInti;
    return AttendanceRecapUserRole.siswa;
  }

  static UploadedLetterViewerRole get uploadedLetterViewerRole {
    if (_roleNames.isEmpty || _has('admin')) {
      return UploadedLetterViewerRole.admin;
    }
    if (_has('waka_kesiswaan')) return UploadedLetterViewerRole.wakaKesiswaan;
    if (_has('waka_kurikulum')) return UploadedLetterViewerRole.wakaKurikulum;
    if (_has('wali_kelas')) return UploadedLetterViewerRole.waliKelas;
    if (_has('guru_mapel')) return UploadedLetterViewerRole.guruMapel;
    if (_has('siswa_inti')) return UploadedLetterViewerRole.siswaInti;
    return UploadedLetterViewerRole.siswa;
  }

  static LeaveReviewUserRole get leaveReviewRole {
    if (_roleNames.isEmpty || _has('wali_kelas')) {
      return LeaveReviewUserRole.waliKelas;
    }
    if (_has('admin')) return LeaveReviewUserRole.admin;
    if (_has('waka_kurikulum')) return LeaveReviewUserRole.wakaKurikulum;
    if (_has('waka_kesiswaan')) return LeaveReviewUserRole.wakaKesiswaan;
    if (_has('guru_mapel')) return LeaveReviewUserRole.guruMapel;
    if (_has('siswa_inti')) return LeaveReviewUserRole.siswaInti;
    return LeaveReviewUserRole.siswa;
  }

  static ClassAttendanceUserRole get classAttendanceRole {
    if (_roleNames.isEmpty || _has('admin')) {
      return ClassAttendanceUserRole.admin;
    }
    if (_has('waka_kurikulum')) return ClassAttendanceUserRole.wakaKurikulum;
    if (_has('waka_kesiswaan')) return ClassAttendanceUserRole.wakaKesiswaan;
    if (_has('wali_kelas')) return ClassAttendanceUserRole.waliKelas;
    if (_has('guru_mapel')) return ClassAttendanceUserRole.guruMapel;
    if (_has('siswa_inti')) return ClassAttendanceUserRole.siswaInti;
    return ClassAttendanceUserRole.siswa;
  }

  static TeacherAttendanceUserRole get teacherAttendanceRole {
    if (_roleNames.isEmpty || _has('admin')) {
      return TeacherAttendanceUserRole.admin;
    }
    if (_has('waka_kurikulum')) return TeacherAttendanceUserRole.wakaKurikulum;
    if (_has('waka_kesiswaan')) return TeacherAttendanceUserRole.wakaKesiswaan;
    if (_has('wali_kelas')) return TeacherAttendanceUserRole.waliKelas;
    if (_has('guru_mapel')) return TeacherAttendanceUserRole.guruMapel;
    if (_has('siswa_inti')) return TeacherAttendanceUserRole.siswaInti;
    return TeacherAttendanceUserRole.siswa;
  }

  static MyTeachingAttendanceUserRole get myTeachingAttendanceRole {
    if (_has('guru_mapel')) return MyTeachingAttendanceUserRole.guruMapel;
    if (_roleNames.isEmpty || _has('admin')) {
      return MyTeachingAttendanceUserRole.admin;
    }
    if (_has('waka_kurikulum')) {
      return MyTeachingAttendanceUserRole.wakaKurikulum;
    }
    if (_has('waka_kesiswaan')) {
      return MyTeachingAttendanceUserRole.wakaKesiswaan;
    }
    if (_has('wali_kelas')) return MyTeachingAttendanceUserRole.waliKelas;
    if (_has('siswa_inti')) return MyTeachingAttendanceUserRole.siswaInti;
    return MyTeachingAttendanceUserRole.siswa;
  }
}

String _formatApiDate(DateTime date) {
  final y = date.year.toString().padLeft(4, '0');
  final m = date.month.toString().padLeft(2, '0');
  final d = date.day.toString().padLeft(2, '0');
  return '$y-$m-$d';
}

({int total, int totalPages}) _parsePaginationMeta(
  Map<String, dynamic> data,
  int fallbackCount,
) {
  final meta = data['meta'];
  if (meta is Map<String, dynamic>) {
    final total = (meta['total'] as num?)?.toInt() ?? fallbackCount;
    final rawTotalPages = (meta['total_pages'] as num?)?.toInt() ?? 1;
    return (total: total, totalPages: rawTotalPages < 1 ? 1 : rawTotalPages);
  }
  return (total: fallbackCount, totalPages: 1);
}

// =============================================================================
// F3.5 — Tahun Ajaran (HTTP Implementation)
// =============================================================================

class HttpAcademicYearApiService implements AcademicYearApiService {
  HttpAcademicYearApiService();

  static final HttpAcademicYearApiService shared = HttpAcademicYearApiService();

  AcademicYearApiException _toException(ApiResponse<dynamic> res) {
    return AcademicYearApiException(
      statusCode: res.statusCode,
      code: res.code.isNotEmpty ? res.code : null,
      field: res.firstErrorField,
      message: res.bestErrorMessage,
    );
  }

  @override
  Future<({List<AcademicYearItem> items, int total, int totalPages})>
      getAcademicYears({
    int page = 1,
    int limit = 10,
    AcademicYearUserRole actorRole = AcademicYearUserRole.admin,
  }) async {
    final res = await ApiClient.get<Map<String, dynamic>>(
      '/api/v1/academic-years',
      queryParams: {
        'page': page.toString(),
        'limit': limit.toString(),
      },
    );

    if (!res.success || res.data == null) {
      throw _toException(res);
    }

    final rawItems = (res.data!['items'] as List<dynamic>?) ?? const [];
    final items = rawItems
        .whereType<Map<String, dynamic>>()
        .map(AcademicYearItem.fromJson)
        .toList();
    final meta = _parsePaginationMeta(res.data!, items.length);

    return (items: items, total: meta.total, totalPages: meta.totalPages);
  }

  @override
  Future<AcademicYearItem> getAcademicYearById(
    int id, {
    AcademicYearUserRole actorRole = AcademicYearUserRole.admin,
  }) async {
    final res = await ApiClient.get<Map<String, dynamic>>(
      '/api/v1/academic-years/$id',
    );
    if (!res.success || res.data == null) {
      throw _toException(res);
    }
    return AcademicYearItem.fromJson(res.data!);
  }

  @override
  Future<AcademicYearItem> createAcademicYear({
    required String name,
    required AcademicSemester activeSemester,
    required DateTime startDate,
    DateTime? endDate,
    bool isActive = true,
    AcademicYearUserRole actorRole = AcademicYearUserRole.admin,
  }) async {
    final payload = <String, dynamic>{
      'name': name.trim(),
      'active_semester': activeSemester.apiValue,
      'start_date': _formatApiDate(startDate),
      'is_active': isActive,
      if (endDate != null) 'end_date': _formatApiDate(endDate),
    };

    final res = await ApiClient.post<Map<String, dynamic>>(
      '/api/v1/academic-years',
      body: payload,
    );
    if (!res.success || res.data == null) {
      throw _toException(res);
    }
    return AcademicYearItem.fromJson(res.data!);
  }

  @override
  Future<AcademicYearItem> updateAcademicYear({
    required int id,
    required String name,
    required AcademicSemester activeSemester,
    required DateTime startDate,
    DateTime? endDate,
    required bool isActive,
    required String updatedAt,
    AcademicYearUserRole actorRole = AcademicYearUserRole.admin,
  }) async {
    final payload = <String, dynamic>{
      'name': name.trim(),
      'active_semester': activeSemester.apiValue,
      'start_date': _formatApiDate(startDate),
      'end_date': endDate != null ? _formatApiDate(endDate) : null,
      'clear_end_date': endDate == null,
      'is_active': isActive,
      'updated_at': updatedAt,
    };

    final res = await ApiClient.patch<Map<String, dynamic>>(
      '/api/v1/academic-years/$id',
      body: payload,
    );
    if (!res.success || res.data == null) {
      throw _toException(res);
    }
    return AcademicYearItem.fromJson(res.data!);
  }

  @override
  Future<void> deleteAcademicYear({
    required int id,
    String? updatedAt,
    AcademicYearUserRole actorRole = AcademicYearUserRole.admin,
  }) async {
    final res = await ApiClient.delete<dynamic>('/api/v1/academic-years/$id');
    if (!res.success) {
      throw _toException(res);
    }
  }
}

// =============================================================================
// F3.4 — Mata Pelajaran (HTTP Implementation)
// =============================================================================

class HttpSubjectApiService implements SubjectApiService {
  HttpSubjectApiService();

  static final HttpSubjectApiService shared = HttpSubjectApiService();

  SubjectApiException _toException(ApiResponse<dynamic> res) {
    return SubjectApiException(
      statusCode: res.statusCode,
      code: res.code.isNotEmpty ? res.code : null,
      field: res.firstErrorField,
      message: res.bestErrorMessage,
    );
  }

  @override
  Future<({List<SubjectItem> items, int total, int totalPages})> getSubjects({
    int page = 1,
    int limit = 4,
    String search = '',
    bool? isActive,
    SubjectUserRole actorRole = SubjectUserRole.admin,
    List<int>? assignedSubjectIdsForTeacher,
  }) async {
    final params = <String, dynamic>{
      'page': page.toString(),
      'limit': limit.toString(),
    };
    if (search.trim().isNotEmpty) {
      params['q'] = search.trim();
    }
    if (isActive != null) {
      params['is_active'] = isActive.toString();
    }

    final res = await ApiClient.get<Map<String, dynamic>>(
      '/api/v1/subjects',
      queryParams: params,
    );
    if (!res.success || res.data == null) {
      throw _toException(res);
    }

    final rawItems = (res.data!['items'] as List<dynamic>?) ?? const [];
    final items = rawItems
        .whereType<Map<String, dynamic>>()
        .map(SubjectItem.fromJson)
        .toList();
    final meta = _parsePaginationMeta(res.data!, items.length);

    return (items: items, total: meta.total, totalPages: meta.totalPages);
  }

  @override
  Future<SubjectItem> getSubjectById(
    int id, {
    SubjectUserRole actorRole = SubjectUserRole.admin,
  }) async {
    final res = await ApiClient.get<Map<String, dynamic>>(
      '/api/v1/subjects/$id',
    );
    if (!res.success || res.data == null) {
      throw _toException(res);
    }
    return SubjectItem.fromJson(res.data!);
  }

  @override
  Future<bool> isCodeAvailable(String code, {int? excludeId}) async {
    final trimmed = code.trim().toLowerCase();
    if (trimmed.isEmpty) return true;

    try {
      final res = await getSubjects(page: 1, limit: 50, search: trimmed);
      return !res.items.any(
        (s) => s.id != excludeId && s.code.trim().toLowerCase() == trimmed,
      );
    } catch (_) {
      return true;
    }
  }

  @override
  Future<SubjectItem> createSubject({
    required String code,
    required String name,
    bool isActive = true,
    SubjectUserRole actorRole = SubjectUserRole.admin,
  }) async {
    final res = await ApiClient.post<Map<String, dynamic>>(
      '/api/v1/subjects',
      body: {
        'code': code.trim().toUpperCase(),
        'name': name.trim(),
        'is_active': isActive,
      },
    );
    if (!res.success || res.data == null) {
      throw _toException(res);
    }
    return SubjectItem.fromJson(res.data!);
  }

  @override
  Future<SubjectItem> updateSubject({
    required int id,
    required String code,
    required String name,
    required bool isActive,
    required String updatedAt,
    SubjectUserRole actorRole = SubjectUserRole.admin,
  }) async {
    final res = await ApiClient.patch<Map<String, dynamic>>(
      '/api/v1/subjects/$id',
      body: {
        'code': code.trim().toUpperCase(),
        'name': name.trim(),
        'is_active': isActive,
        'updated_at': updatedAt,
      },
    );
    if (!res.success || res.data == null) {
      throw _toException(res);
    }
    return SubjectItem.fromJson(res.data!);
  }

  @override
  Future<SubjectItem> setSubjectActive({
    required int id,
    required bool isActive,
    required String updatedAt,
    SubjectUserRole actorRole = SubjectUserRole.admin,
  }) async {
    final res = await ApiClient.patch<Map<String, dynamic>>(
      '/api/v1/subjects/$id',
      body: {
        'is_active': isActive,
        'updated_at': updatedAt,
      },
    );
    if (!res.success || res.data == null) {
      throw _toException(res);
    }
    return SubjectItem.fromJson(res.data!);
  }

  @override
  Future<void> deleteSubject({
    required int id,
    String? updatedAt,
    SubjectUserRole actorRole = SubjectUserRole.admin,
  }) async {
    final res = await ApiClient.delete<dynamic>('/api/v1/subjects/$id');
    if (!res.success) {
      throw _toException(res);
    }
  }
}

// =============================================================================
// F3.3 — Kelas (HTTP Implementation)
// =============================================================================

class HttpClassApiService implements ClassApiService {
  HttpClassApiService();

  static final HttpClassApiService shared = HttpClassApiService();

  ClassApiException _toException(ApiResponse<dynamic> res) {
    return ClassApiException(
      statusCode: res.statusCode,
      code: res.code.isNotEmpty ? res.code : null,
      field: res.firstErrorField,
      message: res.bestErrorMessage,
    );
  }

  static ClassItem _parseClassItem(Map<String, dynamic> json) {
    final academicYear = json['academic_year'] as Map<String, dynamic>?;
    final waliKelas = json['wali_kelas'] as Map<String, dynamic>?;
    final rawStudents = (json['students'] as List<dynamic>?) ?? const [];
    final studentCount = (json['student_count'] as num?)?.toInt() ?? 0;

    final members = rawStudents.whereType<Map<String, dynamic>>().map((s) {
      return ClassStudentMember(
        id: (s['id'] as num?)?.toInt() ?? 0,
        nisn: (s['nisn'] as String?) ?? '',
        name: (s['name'] as String?) ?? '',
        isActive: (s['is_active'] as bool?) ?? true,
      );
    }).toList();

    return ClassItem(
      id: (json['id'] as num).toInt(),
      name: (json['name'] as String?) ?? '',
      gradeLevel: (json['grade_level'] as num?)?.toInt() ?? 10,
      academicYearId: (json['academic_year_id'] as num?)?.toInt() ??
          (academicYear?['id'] as num?)?.toInt() ??
          0,
      academicYearName: (academicYear?['name'] as String?) ?? '',
      waliKelasName: waliKelas?['name'] as String?,
      studentCount: studentCount,
      hasHistory: studentCount > 0,
      isActive: (json['is_active'] as bool?) ?? true,
      updatedAt: (json['updated_at'] as String?) ?? '',
      members: members,
    );
  }

  @override
  Future<({List<ClassItem> items, int total, int totalPages})> getClasses({
    int page = 1,
    int limit = 4,
    String search = '',
    int? gradeLevel,
    int? academicYearId,
    bool? isActive,
    ClassUserRole actorRole = ClassUserRole.admin,
  }) async {
    final params = <String, dynamic>{
      'page': page.toString(),
      'limit': limit.toString(),
    };
    if (search.trim().isNotEmpty) params['q'] = search.trim();
    if (gradeLevel != null) params['grade_level'] = gradeLevel.toString();
    if (academicYearId != null) {
      params['academic_year_id'] = academicYearId.toString();
    }
    if (isActive != null) params['is_active'] = isActive.toString();

    final res = await ApiClient.get<Map<String, dynamic>>(
      '/api/v1/classes',
      queryParams: params,
    );
    if (!res.success || res.data == null) {
      throw _toException(res);
    }

    final rawItems = (res.data!['items'] as List<dynamic>?) ?? const [];
    final items = rawItems
        .whereType<Map<String, dynamic>>()
        .map(_parseClassItem)
        .toList();
    final meta = _parsePaginationMeta(res.data!, items.length);

    return (items: items, total: meta.total, totalPages: meta.totalPages);
  }

  @override
  Future<ClassItem> getClassById(
    int id, {
    ClassUserRole actorRole = ClassUserRole.admin,
    int? assignedClassIdForStudent,
  }) async {
    final res = await ApiClient.get<Map<String, dynamic>>(
      '/api/v1/classes/$id',
    );
    if (!res.success || res.data == null) {
      throw _toException(res);
    }
    final item = _parseClassItem(res.data!);
    final studentsPresent = res.data!.containsKey('students');
    if (actorRole.isStudentRole && !studentsPresent) {
      return item.copyWith(isMembersRestricted: true);
    }
    return item;
  }

  @override
  Future<List<AcademicYearOption>> getAcademicYearOptions() async {
    final res = await ApiClient.get<Map<String, dynamic>>(
      '/api/v1/academic-years',
      queryParams: {'page': '1', 'limit': '100'},
    );
    if (!res.success || res.data == null) {
      return const [];
    }
    final rawItems = (res.data!['items'] as List<dynamic>?) ?? const [];
    return rawItems.whereType<Map<String, dynamic>>().map((y) {
      final sem = AcademicSemesterX.fromApi(y['active_semester'] as String?);
      return AcademicYearOption(
        id: (y['id'] as num).toInt(),
        name: (y['name'] as String?) ?? '',
        activeSemester: sem.displayLabel,
        isActive: (y['is_active'] as bool?) ?? false,
      );
    }).toList();
  }

  @override
  Future<ClassItem> createClass({
    required String name,
    required int? gradeLevel,
    required int? academicYearId,
    bool isActive = true,
    ClassUserRole actorRole = ClassUserRole.admin,
  }) async {
    final res = await ApiClient.post<Map<String, dynamic>>(
      '/api/v1/classes',
      body: {
        'name': name.trim(),
        'grade_level': gradeLevel,
        'academic_year_id': academicYearId,
        'is_active': isActive,
      },
    );
    if (!res.success || res.data == null) {
      throw _toException(res);
    }
    return _parseClassItem(res.data!);
  }

  @override
  Future<ClassItem> updateClass({
    required int id,
    required String name,
    required int? gradeLevel,
    required int? academicYearId,
    required bool isActive,
    required String updatedAt,
    ClassUserRole actorRole = ClassUserRole.admin,
  }) async {
    final res = await ApiClient.patch<Map<String, dynamic>>(
      '/api/v1/classes/$id',
      body: {
        'name': name.trim(),
        'grade_level': gradeLevel,
        'academic_year_id': academicYearId,
        'is_active': isActive,
        'updated_at': updatedAt,
      },
    );
    if (!res.success || res.data == null) {
      throw _toException(res);
    }
    return _parseClassItem(res.data!);
  }

  @override
  Future<ClassItem> setClassActive({
    required int id,
    required bool isActive,
    required String updatedAt,
    ClassUserRole actorRole = ClassUserRole.admin,
  }) async {
    final res = await ApiClient.patch<Map<String, dynamic>>(
      '/api/v1/classes/$id',
      body: {
        'is_active': isActive,
        'updated_at': updatedAt,
      },
    );
    if (!res.success || res.data == null) {
      throw _toException(res);
    }
    return _parseClassItem(res.data!);
  }

  @override
  Future<void> deleteClass({
    required int id,
    String? updatedAt,
    ClassUserRole actorRole = ClassUserRole.admin,
  }) async {
    final res = await ApiClient.delete<dynamic>('/api/v1/classes/$id');
    if (!res.success) {
      throw _toException(res);
    }
  }
}

// =============================================================================
// F3.2 — Data Guru (HTTP Implementation)
// =============================================================================

class HttpTeacherApiService implements TeacherApiService {
  HttpTeacherApiService();

  static final HttpTeacherApiService shared = HttpTeacherApiService();

  TeacherApiException _toException(ApiResponse<dynamic> res) {
    return TeacherApiException(
      statusCode: res.statusCode,
      code: res.code.isNotEmpty ? res.code : null,
      field: res.firstErrorField,
      message: res.bestErrorMessage,
    );
  }

  @override
  Future<({List<TeacherItem> items, int total, int totalPages})> getTeachers({
    int page = 1,
    int limit = 4,
    String search = '',
    int? subjectId,
    TeacherUserRole actorRole = TeacherUserRole.admin,
  }) async {
    final params = <String, dynamic>{
      'page': page.toString(),
      'limit': limit.toString(),
    };
    if (search.trim().isNotEmpty) params['q'] = search.trim();
    if (subjectId != null) params['subject_id'] = subjectId.toString();

    final res = await ApiClient.get<Map<String, dynamic>>(
      '/api/v1/teachers',
      queryParams: params,
    );
    if (!res.success || res.data == null) {
      throw _toException(res);
    }

    final rawItems = (res.data!['items'] as List<dynamic>?) ?? const [];
    final items = rawItems
        .whereType<Map<String, dynamic>>()
        .map(TeacherItem.fromJson)
        .toList();
    final meta = _parsePaginationMeta(res.data!, items.length);

    return (items: items, total: meta.total, totalPages: meta.totalPages);
  }

  @override
  Future<TeacherItem> getTeacherById(
    int id, {
    TeacherUserRole actorRole = TeacherUserRole.admin,
  }) async {
    final res = await ApiClient.get<Map<String, dynamic>>(
      '/api/v1/teachers/$id',
    );
    if (!res.success || res.data == null) {
      throw _toException(res);
    }
    return TeacherItem.fromJson(res.data!);
  }

  @override
  Future<List<TeacherAccountOption>> getAvailableTeacherAccounts({
    TeacherUserRole actorRole = TeacherUserRole.admin,
  }) async {
    final res = await ApiClient.get<Map<String, dynamic>>(
      '/api/v1/teachers/candidates',
    );
    if (!res.success || res.data == null) {
      throw _toException(res);
    }

    final rawItems = (res.data!['items'] as List<dynamic>?) ?? const [];
    return rawItems.whereType<Map<String, dynamic>>().map((raw) {
      final enriched = Map<String, dynamic>.from(raw);
      enriched['roles'] ??= const ['guru_mapel'];
      return TeacherAccountOption.fromJson(enriched);
    }).toList();
  }

  @override
  Future<List<SubjectOptionItem>> getSubjectOptions() async {
    final res = await ApiClient.get<Map<String, dynamic>>(
      '/api/v1/subjects',
      queryParams: {'page': '1', 'limit': '100'},
    );
    if (!res.success || res.data == null) {
      return const [];
    }
    final rawItems = (res.data!['items'] as List<dynamic>?) ?? const [];
    return rawItems
        .whereType<Map<String, dynamic>>()
        .map(SubjectOptionItem.fromJson)
        .toList();
  }

  @override
  Future<TeacherItem> createTeacher({
    required int? userId,
    required String nip,
    required List<int> subjectIds,
    TeacherUserRole actorRole = TeacherUserRole.admin,
  }) async {
    final res = await ApiClient.post<Map<String, dynamic>>(
      '/api/v1/teachers',
      body: {
        'user_id': userId,
        'nip': nip.trim(),
        'subject_ids': subjectIds,
      },
    );
    if (!res.success || res.data == null) {
      throw _toException(res);
    }
    return TeacherItem.fromJson(res.data!);
  }

  @override
  Future<TeacherItem> updateTeacher({
    required int id,
    required String nip,
    required List<int> subjectIds,
    required String updatedAt,
    TeacherUserRole actorRole = TeacherUserRole.admin,
  }) async {
    final res = await ApiClient.patch<Map<String, dynamic>>(
      '/api/v1/teachers/$id',
      body: {
        'nip': nip.trim(),
        'subject_ids': subjectIds,
        'updated_at': updatedAt,
      },
    );
    if (!res.success || res.data == null) {
      throw _toException(res);
    }
    return TeacherItem.fromJson(res.data!);
  }
}

// =============================================================================
// F3.1 — Data Siswa (HTTP Implementation)
// =============================================================================

class HttpStudentApiService implements StudentApiService {
  HttpStudentApiService();

  static final HttpStudentApiService shared = HttpStudentApiService();

  StudentApiException _toException(ApiResponse<dynamic> res) {
    return StudentApiException(
      statusCode: res.statusCode,
      code: res.code.isNotEmpty ? res.code : null,
      field: res.firstErrorField,
      message: res.bestErrorMessage,
    );
  }

  @override
  Future<({List<StudentItem> items, int total, int totalPages})> getStudents({
    int page = 1,
    int limit = 20,
    String search = '',
    int? classId,
    bool? isActive,
  }) async {
    final params = <String, dynamic>{
      'page': page.toString(),
      'limit': limit.toString(),
    };
    if (search.trim().isNotEmpty) params['q'] = search.trim();
    if (classId == StudentApiService.unassignedClassFilterId) {
      params['unassigned'] = 'true';
    } else if (classId != null) {
      params['class_id'] = classId.toString();
    }
    if (isActive != null) params['is_active'] = isActive.toString();

    final res = await ApiClient.get<Map<String, dynamic>>(
      '/api/v1/students',
      queryParams: params,
    );
    if (!res.success || res.data == null) {
      throw _toException(res);
    }

    final rawItems = (res.data!['items'] as List<dynamic>?) ?? const [];
    final items = rawItems
        .whereType<Map<String, dynamic>>()
        .map(StudentItem.fromJson)
        .toList();
    final meta = _parsePaginationMeta(res.data!, items.length);

    return (items: items, total: meta.total, totalPages: meta.totalPages);
  }

  @override
  Future<StudentItem> getStudentById(
    int id, {
    StudentUserRole? actorRole,
    int? assignedClassId,
  }) async {
    final res = await ApiClient.get<Map<String, dynamic>>(
      '/api/v1/students/$id',
    );
    if (!res.success || res.data == null) {
      throw _toException(res);
    }
    return StudentItem.fromJson(res.data!);
  }

  @override
  Future<StudentItem> updateStudent({
    required int id,
    required String name,
    required String nisn,
    required int? classId,
    required bool unassignClass,
    required String updatedAt,
  }) async {
    final payload = <String, dynamic>{
      'name': name.trim(),
      'nisn': nisn.trim(),
      'unassign_class': unassignClass,
      'updated_at': updatedAt,
    };
    if (!unassignClass && classId != null) {
      payload['class_id'] = classId;
    }

    final res = await ApiClient.patch<Map<String, dynamic>>(
      '/api/v1/students/$id',
      body: payload,
    );
    if (!res.success || res.data == null) {
      throw _toException(res);
    }
    return StudentItem.fromJson(res.data!);
  }

  @override
  Future<List<ClassOptionItem>> getClassOptions() async {
    final res = await ApiClient.get<Map<String, dynamic>>(
      '/api/v1/classes',
      queryParams: {'page': '1', 'limit': '100'},
    );
    if (!res.success || res.data == null) {
      return const [];
    }
    final rawItems = (res.data!['items'] as List<dynamic>?) ?? const [];
    return rawItems.whereType<Map<String, dynamic>>().map((c) {
      final ay = c['academic_year'] as Map<String, dynamic>?;
      final wk = c['wali_kelas'] as Map<String, dynamic>?;
      final ayName = (ay?['name'] as String?) ?? '';
      final aySem = ay != null
          ? AcademicSemesterX.fromApi(ay['active_semester'] as String?)
              .displayLabel
          : '';
      return ClassOptionItem(
        id: (c['id'] as num).toInt(),
        name: (c['name'] as String?) ?? '',
        isActive: (c['is_active'] as bool?) ?? true,
        waliKelasName: wk?['name'] as String?,
        academicYear: ayName.isNotEmpty
            ? (aySem.isNotEmpty ? '$ayName · $aySem' : ayName)
            : '-',
      );
    }).toList();
  }
}
