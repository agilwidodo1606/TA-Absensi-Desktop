import 'api_client.dart';
import 'my_teaching_attendance_service.dart';
import 'session.dart';
import 'teacher_attendance_service.dart';

String _formatYmd(DateTime date) {
  final y = date.year.toString().padLeft(4, '0');
  final m = date.month.toString().padLeft(2, '0');
  final d = date.day.toString().padLeft(2, '0');
  return '$y-$m-$d';
}

DateTime _parseDateOnly(String? raw, {DateTime? fallback}) {
  if (raw != null && raw.trim().isNotEmpty) {
    final clean = raw.trim().split('T').first;
    final parts = clean.split('-');
    if (parts.length == 3) {
      final y = int.tryParse(parts[0]);
      final m = int.tryParse(parts[1]);
      final d = int.tryParse(parts[2]);
      if (y != null && m != null && d != null) {
        return DateTime(y, m, d);
      }
    }
    final parsed = DateTime.tryParse(raw.trim());
    if (parsed != null) {
      final local = parsed.toLocal();
      return DateTime(local.year, local.month, local.day);
    }
  }
  final f = fallback ?? DateTime.now();
  return DateTime(f.year, f.month, f.day);
}

String _normalizeHm(String? raw) {
  if (raw == null || raw.trim().isEmpty) return '00:00';
  final parts = raw.trim().split(':');
  if (parts.length >= 2) {
    return '${parts[0].padLeft(2, '0')}:${parts[1].padLeft(2, '0')}';
  }
  return raw.trim();
}

String _initialsFromName(String name) {
  final words = name
      .trim()
      .split(RegExp(r'\s+'))
      .where((w) => w.isNotEmpty)
      .toList();
  if (words.isEmpty) return '?';
  if (words.length == 1) return words.first[0].toUpperCase();
  return '${words[0][0]}${words[1][0]}'.toUpperCase();
}

TeacherAttendanceStatus _parseTeacherStatus(String? raw) {
  switch ((raw ?? '').trim().toLowerCase()) {
    case 'hadir':
      return TeacherAttendanceStatus.hadir;
    case 'guru_pengganti':
      return TeacherAttendanceStatus.guruPengganti;
    case 'tidak_hadir':
      return TeacherAttendanceStatus.tidakHadir;
    default:
      return TeacherAttendanceStatus.belumTercatat;
  }
}

TeachingAttendanceStatus _parseTeachingStatus(String? raw) {
  switch ((raw ?? '').trim().toLowerCase()) {
    case 'guru_pengganti':
      return TeachingAttendanceStatus.guruPengganti;
    case 'tidak_hadir':
      return TeachingAttendanceStatus.tidakHadir;
    case 'hadir':
    default:
      return TeachingAttendanceStatus.hadir;
  }
}

// =============================================================================
// F6.4 & F6.5 — Kelola Kehadiran Guru & Rekap/Export (Admin / Waka Kurikulum)
// =============================================================================

class HttpTeacherAttendanceApiService implements TeacherAttendanceApiService {
  HttpTeacherAttendanceApiService();

  static final HttpTeacherAttendanceApiService shared =
      HttpTeacherAttendanceApiService();

  final Map<int, String> _rawUpdatedAtByAttendanceId = {};
  final Map<int, int> _attendanceIdByScheduleId = {};

  Future<
      ({
        List<TeacherOption> teachers,
        List<String> classes,
        Map<String, int> classNameToId,
      })> _fetchFilterOptions() async {
    final responses = await Future.wait([
      ApiClient.get<Map<String, dynamic>>(
        '/api/v1/teachers',
        queryParams: {'page': '1', 'limit': '100'},
      ),
      ApiClient.get<Map<String, dynamic>>(
        '/api/v1/classes',
        queryParams: {'page': '1', 'limit': '100'},
      ),
    ]);

    final teachers = <TeacherOption>[];
    final tRes = responses[0];
    if (tRes.success && tRes.data != null) {
      final rawItems = (tRes.data!['items'] as List<dynamic>?) ?? const [];
      for (final item in rawItems.whereType<Map<String, dynamic>>()) {
        final id = (item['id'] as num?)?.toInt();
        final name = item['name']?.toString().trim() ?? '';
        final isActive = (item['is_active'] as bool?) ?? true;
        if (id != null && name.isNotEmpty) {
          teachers.add(
            TeacherOption(
              id: id.toString(),
              name: name,
              initials: _initialsFromName(name),
              isActive: isActive,
            ),
          );
        }
      }
    }

    final classes = <String>[];
    final classNameToId = <String, int>{};
    final cRes = responses[1];
    if (cRes.success && cRes.data != null) {
      final rawItems = (cRes.data!['items'] as List<dynamic>?) ?? const [];
      for (final item in rawItems.whereType<Map<String, dynamic>>()) {
        final id = (item['id'] as num?)?.toInt();
        final name = item['name']?.toString().trim() ?? '';
        if (id != null && name.isNotEmpty) {
          classes.add(name);
          classNameToId[name] = id;
        }
      }
    }

    classes.sort();
    return (
      teachers: teachers,
      classes: classes,
      classNameToId: classNameToId,
    );
  }

  TeacherAttendanceRow _mapTeacherAttendanceRow(Map<String, dynamic> json) {
    final attendanceId = (json['id'] as num?)?.toInt();
    final scheduleId = (json['schedule_id'] as num?)?.toInt() ?? 0;

    final rawUpdatedAt = json['updated_at']?.toString();
    if (attendanceId != null && rawUpdatedAt != null && rawUpdatedAt.isNotEmpty) {
      _rawUpdatedAtByAttendanceId[attendanceId] = rawUpdatedAt;
      if (scheduleId > 0) {
        _attendanceIdByScheduleId[scheduleId] = attendanceId;
      }
    }

    final sched = json['schedule'] as Map<String, dynamic>?;
    final schedClass = sched?['class'] as Map<String, dynamic>?;
    final schedSubject = sched?['subject'] as Map<String, dynamic>?;
    final scheduledTeacherJson =
        (json['scheduled_teacher'] as Map<String, dynamic>?) ??
            (sched?['teacher'] as Map<String, dynamic>?);
    final confirmedTeacherJson =
        json['confirmed_teacher'] as Map<String, dynamic>?;

    final startHm = _normalizeHm(sched?['start_time']?.toString());
    final endHm = _normalizeHm(sched?['end_time']?.toString());

    final schedTeacherId = (scheduledTeacherJson?['id'] as num?)?.toInt() ?? 0;
    final schedTeacherName =
        scheduledTeacherJson?['name']?.toString().trim() ?? 'Guru Terjadwal';
    final scheduledTeacher = TeacherOption(
      id: schedTeacherId.toString(),
      name: schedTeacherName,
      initials: _initialsFromName(schedTeacherName),
      isActive: (scheduledTeacherJson?['is_active'] as bool?) ?? true,
    );

    TeacherOption? confirmedTeacher;
    if (confirmedTeacherJson != null) {
      final cid = (confirmedTeacherJson['id'] as num?)?.toInt();
      final cname = confirmedTeacherJson['name']?.toString().trim() ?? '';
      if (cid != null && cname.isNotEmpty) {
        confirmedTeacher = TeacherOption(
          id: cid.toString(),
          name: cname,
          initials: _initialsFromName(cname),
          isActive: (confirmedTeacherJson['is_active'] as bool?) ?? true,
        );
      }
    }

    final rawMethod = json['confirmation_method']?.toString().trim();
    final isSelfConfirmed =
        rawMethod == 'qr_scan' || rawMethod == 'kode_cadangan';
    final normalizedMethod =
        rawMethod == 'koreksi_admin' ? 'manual_correction' : rawMethod;
    final notes = json['keterangan']?.toString();
    final parsedUpdatedAt = rawUpdatedAt != null
        ? (DateTime.tryParse(rawUpdatedAt) ?? DateTime.now())
        : DateTime.now();

    return TeacherAttendanceRow(
      scheduleId: scheduleId,
      attendanceId: attendanceId,
      date: _parseDateOnly(sched?['date']?.toString()),
      timeRange: '$startHm - $endHm',
      periodLabel: 'Sesi Mengajar',
      className: schedClass?['name']?.toString() ?? '-',
      subjectName: schedSubject?['name']?.toString() ??
          sched?['activity_name']?.toString() ??
          'Mata Pelajaran',
      scheduledTeacher: scheduledTeacher,
      confirmedTeacher: confirmedTeacher,
      status: _parseTeacherStatus(json['status']?.toString()),
      isSelfConfirmed: isSelfConfirmed,
      notes: notes,
      correctionReason: rawMethod == 'koreksi_admin' ? notes : null,
      confirmationMethod: normalizedMethod,
      updatedAt: parsedUpdatedAt,
    );
  }

  TeacherAttendanceException _mapError(ApiResponse<dynamic> res) {
    final msg = res.bestErrorMessage;
    if (res.statusCode == 403 || res.code == 'FORBIDDEN') {
      return const TeacherAttendanceException(
        'Tidak punya akses',
        code: TeacherAttendanceErrorCode.forbidden,
      );
    }
    if (res.statusCode == 409) {
      if (res.code == 'TEACHER_ATTENDANCE_ALREADY_RECORDED') {
        return TeacherAttendanceException(
          msg,
          code: TeacherAttendanceErrorCode.alreadyRecorded,
        );
      }
      return TeacherAttendanceException(
        'Data telah diubah oleh pengguna lain, muat ulang halaman untuk melihat pembaruan terbaru.',
        code: TeacherAttendanceErrorCode.staleData,
      );
    }
    if (res.statusCode == 404 || res.code == 'TEACHER_ATTENDANCE_NOT_FOUND') {
      return TeacherAttendanceException(
        msg,
        code: TeacherAttendanceErrorCode.notFound,
      );
    }
    if (res.statusCode == 422) {
      final field = res.firstErrorField;
      if (res.code == 'REASON_REQUIRED' || field == 'reason') {
        return TeacherAttendanceException(
          msg,
          code: TeacherAttendanceErrorCode.reasonRequired,
        );
      }
      if (field == 'confirmed_teacher_id') {
        return TeacherAttendanceException(
          msg,
          code: TeacherAttendanceErrorCode.invalidConfirmedTeacher,
        );
      }
      if (field == 'date_from' || field == 'date_to') {
        return TeacherAttendanceException(
          msg,
          code: TeacherAttendanceErrorCode.invalidDateRange,
        );
      }
    }
    return TeacherAttendanceException(msg);
  }

  @override
  Future<TeacherAttendanceQueryResult> getTeacherAttendance({
    required DateTime startDate,
    required DateTime endDate,
    String? teacherIdFilter,
    String? classFilter,
    TeacherAttendanceStatus? statusFilter,
    bool onlySelfConfirmed = false,
    String search = '',
    int page = 1,
    int perPage = 5,
    required TeacherAttendanceUserRole role,
  }) async {
    if (!role.canAccess) {
      throw const TeacherAttendanceException(
        'Tidak punya akses',
        code: TeacherAttendanceErrorCode.forbidden,
      );
    }

    final rangeErr =
        DummyTeacherAttendanceApiService.validateDateRange(startDate, endDate);
    if (rangeErr != null) {
      throw TeacherAttendanceException(
        rangeErr,
        code: TeacherAttendanceErrorCode.invalidDateRange,
      );
    }

    final options = await _fetchFilterOptions();

    // Backend menyimpan status hadir / guru_pengganti / tidak_hadir.
    // Jadwal aktif yang belum tercatat tidak punya status tersebut di GET /teacher-attendance.
    if (statusFilter == TeacherAttendanceStatus.belumTercatat) {
      return TeacherAttendanceQueryResult(
        rows: const [],
        totalFilteredCount: 0,
        totalScheduleCount: 0,
        page: 1,
        perPage: perPage,
        availableTeachers: options.teachers,
        availableClasses: options.classes,
      );
    }

    final needsClientFilter =
        onlySelfConfirmed || search.trim().isNotEmpty;
    final params = <String, dynamic>{
      'page': needsClientFilter ? '1' : page.toString(),
      'limit': needsClientFilter ? '100' : perPage.toString(),
      'date_from': _formatYmd(startDate),
      'date_to': _formatYmd(endDate),
    };

    if (teacherIdFilter != null &&
        teacherIdFilter.trim().isNotEmpty &&
        int.tryParse(teacherIdFilter.trim()) != null) {
      params['teacher_id'] = teacherIdFilter.trim();
    }
    if (classFilter != null && classFilter.trim().isNotEmpty) {
      final matchedClassId = options.classNameToId[classFilter.trim()];
      if (matchedClassId != null) {
        params['class_id'] = matchedClassId.toString();
      }
    }
    if (statusFilter != null) {
      params['status'] = statusFilter.apiValue;
    }

    final res = await ApiClient.get<Map<String, dynamic>>(
      '/api/v1/teacher-attendance',
      queryParams: params,
    );

    if (!res.success || res.data == null) {
      throw _mapError(res);
    }

    final data = res.data!;
    final rawItems = (data['items'] as List<dynamic>?) ?? const [];
    final mapped = rawItems
        .whereType<Map<String, dynamic>>()
        .map(_mapTeacherAttendanceRow)
        .toList();

    final summary = data['summary'] as Map<String, dynamic>?;
    final meta = data['meta'] as Map<String, dynamic>?;
    final totalSessions =
        (summary?['total_sessions'] as num?)?.toInt() ?? mapped.length;

    // Lengkapi opsi dropdown bila backend /teachers atau /classes tidak bisa diakses penuh.
    final teacherMap = <String, TeacherOption>{
      for (final t in options.teachers) t.id: t,
    };
    final classSet = <String>{...options.classes};
    for (final row in mapped) {
      if (row.scheduledTeacher.id != '0') {
        teacherMap.putIfAbsent(row.scheduledTeacher.id, () => row.scheduledTeacher);
      }
      if (row.confirmedTeacher != null && row.confirmedTeacher!.id != '0') {
        teacherMap.putIfAbsent(row.confirmedTeacher!.id, () => row.confirmedTeacher!);
      }
      if (row.className.isNotEmpty && row.className != '-') {
        classSet.add(row.className);
      }
    }

    final availableTeachers = teacherMap.values.toList()
      ..sort((a, b) => a.name.compareTo(b.name));
    final availableClasses = classSet.toList()..sort();

    if (!needsClientFilter) {
      final metaTotal = (meta?['total'] as num?)?.toInt() ?? mapped.length;
      final metaPage = (meta?['page'] as num?)?.toInt() ?? page;
      return TeacherAttendanceQueryResult(
        rows: mapped,
        totalFilteredCount: metaTotal,
        totalScheduleCount: totalSessions,
        page: metaPage,
        perPage: perPage,
        availableTeachers: availableTeachers,
        availableClasses: availableClasses,
      );
    }

    final q = search.trim().toLowerCase();
    final filtered = mapped.where((r) {
      if (onlySelfConfirmed && !r.isSelfConfirmed) return false;
      if (q.isNotEmpty) {
        final match = r.scheduledTeacher.name.toLowerCase().contains(q) ||
            (r.confirmedTeacher?.name.toLowerCase().contains(q) ?? false) ||
            r.subjectName.toLowerCase().contains(q) ||
            r.className.toLowerCase().contains(q) ||
            (r.notes?.toLowerCase().contains(q) ?? false) ||
            (r.correctionReason?.toLowerCase().contains(q) ?? false);
        if (!match) return false;
      }
      return true;
    }).toList();

    final safeTotalPages =
        filtered.isEmpty ? 1 : ((filtered.length - 1) ~/ perPage) + 1;
    final safePage = page.clamp(1, safeTotalPages);
    final startIdx = (safePage - 1) * perPage;
    final endIdx = (startIdx + perPage).clamp(0, filtered.length);

    return TeacherAttendanceQueryResult(
      rows: filtered.sublist(startIdx, endIdx),
      totalFilteredCount: filtered.length,
      totalScheduleCount: totalSessions,
      page: safePage,
      perPage: perPage,
      availableTeachers: availableTeachers,
      availableClasses: availableClasses,
    );
  }

  @override
  Future<TeacherAttendanceExportResult> exportTeacherAttendanceExcel({
    required DateTime startDate,
    required DateTime endDate,
    String? teacherIdFilter,
    String? classFilter,
    TeacherAttendanceStatus? statusFilter,
    bool onlySelfConfirmed = false,
    String search = '',
    bool forceAsyncJob = false,
    required TeacherAttendanceUserRole role,
  }) async {
    if (!role.canAccess) {
      throw const TeacherAttendanceException(
        'Tidak punya akses',
        code: TeacherAttendanceErrorCode.forbidden,
      );
    }

    final rangeErr =
        DummyTeacherAttendanceApiService.validateDateRange(startDate, endDate);
    if (rangeErr != null) {
      throw TeacherAttendanceException(
        rangeErr,
        code: TeacherAttendanceErrorCode.invalidDateRange,
      );
    }

    final queryRes = await getTeacherAttendance(
      startDate: startDate,
      endDate: endDate,
      teacherIdFilter: teacherIdFilter,
      classFilter: classFilter,
      statusFilter: statusFilter,
      onlySelfConfirmed: onlySelfConfirmed,
      search: search,
      page: 1,
      perPage: 200,
      role: role,
    );

    if (queryRes.rows.isEmpty) {
      throw const TeacherAttendanceException(
        'Tidak ada data pada rentang ini untuk diekspor',
        code: TeacherAttendanceErrorCode.emptyExport,
      );
    }

    final options = await _fetchFilterOptions();
    final exportParams = <String, dynamic>{
      'date_from': _formatYmd(startDate),
      'date_to': _formatYmd(endDate),
    };
    if (teacherIdFilter != null &&
        teacherIdFilter.trim().isNotEmpty &&
        int.tryParse(teacherIdFilter.trim()) != null) {
      exportParams['teacher_id'] = teacherIdFilter.trim();
    }
    if (classFilter != null && classFilter.trim().isNotEmpty) {
      final matchedClassId = options.classNameToId[classFilter.trim()];
      if (matchedClassId != null) {
        exportParams['class_id'] = matchedClassId.toString();
      }
    }
    if (statusFilter != null &&
        statusFilter != TeacherAttendanceStatus.belumTercatat) {
      exportParams['status'] = statusFilter.apiValue;
    }

    final binRes = await ApiClient.download(
      '/api/v1/teacher-attendance/export',
      queryParams: exportParams,
    );
    if (!binRes.isSuccess) {
      if (binRes.statusCode == 403) {
        throw const TeacherAttendanceException(
          'Tidak punya akses',
          code: TeacherAttendanceErrorCode.forbidden,
        );
      }
      if (binRes.error != null) {
        throw _mapError(binRes.error!);
      }
      throw const TeacherAttendanceException(
        'Gagal mengekspor laporan kehadiran guru.',
      );
    }

    final fileName = binRes.filename ??
        'rekap_kehadiran_guru_${_formatYmd(startDate)}_sd_${_formatYmd(endDate)}.xlsx';

    final exportRows = queryRes.rows.map((r) {
      return TeacherAttendanceExportRow(
        dateLabel: formatIndoDateCompact(r.date),
        timeRange: r.timeRange,
        className: r.className,
        subjectName: r.subjectName,
        scheduledTeacherName: r.scheduledTeacher.name,
        confirmedTeacherName:
            r.hideConfirmedTeacher ? '-' : r.confirmedTeacher!.name,
        statusLabel: r.status.label,
        isSelfConfirmed: r.isSelfConfirmed,
        konfirmasiMandiri: r.isSelfConfirmed ? 'Ya' : 'Tidak',
        confirmationMethod: r.confirmationMethod ?? '-',
        notes: (r.notes == null || r.notes!.trim().isEmpty) ? '-' : r.notes!,
        correctionReason:
            (r.correctionReason == null || r.correctionReason!.trim().isEmpty)
                ? '-'
                : r.correctionReason!,
      );
    }).toList();

    final summary = DummyTeacherAttendanceApiService.buildSummary(queryRes.rows);
    final daySpan = DateTime(endDate.year, endDate.month, endDate.day)
            .difference(DateTime(startDate.year, startDate.month, startDate.day))
            .inDays +
        1;
    final isLarge = forceAsyncJob || daySpan >= 90;

    if (isLarge) {
      final jobId = 'EXP-GURU-${DateTime.now().millisecondsSinceEpoch}';
      return TeacherAttendanceExportResult(
        fileName: fileName,
        rows: exportRows,
        summary: summary,
        isAsyncJob: true,
        jobId: jobId,
        asyncToastMessage:
            'Sedang memproses export, Anda akan menerima notifikasi begitu selesai',
        jobCompletionFuture: Future.value(
          TeacherAttendanceExportJobEvent(
            jobId: jobId,
            scope: 'teacher_attendance',
            notificationCode: 'EXPORT_COMPLETED',
            message: 'Export Excel kehadiran guru selesai diproses ($fileName).',
            downloadFileName: fileName,
          ),
        ),
      );
    }

    return TeacherAttendanceExportResult(
      fileName: fileName,
      rows: exportRows,
      summary: summary,
    );
  }

  @override
  Future<TeacherAttendanceRow> annotateNote({
    required int scheduleId,
    int? attendanceId,
    required String notes,
    required DateTime expectedUpdatedAt,
    required TeacherAttendanceUserRole role,
  }) async {
    if (!role.canAccess) {
      throw const TeacherAttendanceException(
        'Tidak punya akses',
        code: TeacherAttendanceErrorCode.forbidden,
      );
    }

    final targetId = attendanceId ?? _attendanceIdByScheduleId[scheduleId];
    if (targetId == null) {
      throw const TeacherAttendanceException(
        'Baris kehadiran guru belum tersedia di server untuk jadwal ini.',
        code: TeacherAttendanceErrorCode.notFound,
      );
    }

    final updatedAtIso = _rawUpdatedAtByAttendanceId[targetId] ??
        expectedUpdatedAt.toUtc().toIso8601String();

    final res = await ApiClient.patch<Map<String, dynamic>>(
      '/api/v1/teacher-attendance/$targetId/keterangan',
      body: {
        'keterangan': notes.trim(),
        'updated_at': updatedAtIso,
      },
    );

    if (!res.success || res.data == null) {
      throw _mapError(res);
    }
    return _mapTeacherAttendanceRow(res.data!);
  }

  @override
  Future<TeacherAttendanceRow> recordManualAttendance({
    required int scheduleId,
    required TeacherAttendanceStatus status,
    String? confirmedTeacherId,
    required String correctionReason,
    required TeacherAttendanceUserRole role,
  }) async {
    final targetId = _attendanceIdByScheduleId[scheduleId];
    if (targetId == null) {
      throw const TeacherAttendanceException(
        'Jadwal ini belum memiliki catatan kehadiran di backend (menunggu konfirmasi QR atau akhir sesi).',
        code: TeacherAttendanceErrorCode.notFound,
      );
    }
    final expected = DateTime.tryParse(_rawUpdatedAtByAttendanceId[targetId] ?? '') ??
        DateTime.now();
    return correctAttendanceStatus(
      attendanceId: targetId,
      status: status,
      confirmedTeacherId: confirmedTeacherId,
      correctionReason: correctionReason,
      expectedUpdatedAt: expected,
      role: role,
    );
  }

  @override
  Future<TeacherAttendanceRow> correctAttendanceStatus({
    required int attendanceId,
    required TeacherAttendanceStatus status,
    String? confirmedTeacherId,
    required String correctionReason,
    required DateTime expectedUpdatedAt,
    required TeacherAttendanceUserRole role,
  }) async {
    if (!role.canAccess) {
      throw const TeacherAttendanceException(
        'Tidak punya akses',
        code: TeacherAttendanceErrorCode.forbidden,
      );
    }

    final trimmedReason = correctionReason.trim();
    if (trimmedReason.isEmpty) {
      throw const TeacherAttendanceException(
        'Alasan koreksi wajib diisi.',
        code: TeacherAttendanceErrorCode.reasonRequired,
      );
    }

    if (status == TeacherAttendanceStatus.guruPengganti &&
        (confirmedTeacherId == null || confirmedTeacherId.trim().isEmpty)) {
      throw const TeacherAttendanceException(
        'Pilih guru pengganti untuk status Guru Pengganti.',
        code: TeacherAttendanceErrorCode.invalidConfirmedTeacher,
      );
    }

    final updatedAtIso = _rawUpdatedAtByAttendanceId[attendanceId] ??
        expectedUpdatedAt.toUtc().toIso8601String();

    final parsedConfirmedId = confirmedTeacherId != null
        ? int.tryParse(confirmedTeacherId.trim())
        : null;

    final body = <String, dynamic>{
      'status': status.apiValue,
      if (parsedConfirmedId != null &&
          status != TeacherAttendanceStatus.tidakHadir)
        'confirmed_teacher_id': parsedConfirmedId,
      'reason': trimmedReason,
      'updated_at': updatedAtIso,
    };

    final res = await ApiClient.patch<Map<String, dynamic>>(
      '/api/v1/teacher-attendance/$attendanceId/correct',
      body: body,
    );

    if (!res.success || res.data == null) {
      throw _mapError(res);
    }
    return _mapTeacherAttendanceRow(res.data!);
  }
}

// =============================================================================
// F6.4 & F6.5 — Riwayat Kehadiran Saya (Guru Mapel) (HTTP)
// =============================================================================

class HttpMyTeachingAttendanceApiService
    implements MyTeachingAttendanceApiService {
  HttpMyTeachingAttendanceApiService();

  static final HttpMyTeachingAttendanceApiService shared =
      HttpMyTeachingAttendanceApiService();

  int? get _currentUserId {
    final raw = Session.currentUser?['id'];
    if (raw is int) return raw;
    if (raw is num) return raw.toInt();
    return int.tryParse(raw?.toString() ?? '');
  }

  @override
  Future<MyTeachingAttendanceQueryResult> getMyTeachingAttendance({
    required DateTime startDate,
    required DateTime endDate,
    TeachingAttendanceStatus? statusFilter,
    required MyTeachingAttendanceUserRole role,
  }) async {
    if (!role.canAccess) {
      throw const MyTeachingAttendanceException(
        'Tidak punya akses',
        code: MyTeachingAttendanceErrorCode.forbidden,
      );
    }

    final rangeErr = DummyMyTeachingAttendanceApiService.validateDateRange(
      startDate,
      endDate,
    );
    if (rangeErr != null) {
      throw MyTeachingAttendanceException(
        rangeErr,
        code: MyTeachingAttendanceErrorCode.invalidDateRange,
      );
    }

    final params = <String, dynamic>{
      'page': '1',
      'limit': '200',
      'date_from': _formatYmd(startDate),
      'date_to': _formatYmd(endDate),
    };
    if (statusFilter != null) {
      params['status'] = statusFilter == TeachingAttendanceStatus.hadir
          ? 'hadir'
          : (statusFilter == TeachingAttendanceStatus.guruPengganti
              ? 'guru_pengganti'
              : 'tidak_hadir');
    }

    final res = await ApiClient.get<Map<String, dynamic>>(
      '/api/v1/teacher-attendance',
      queryParams: params,
    );

    if (!res.success || res.data == null) {
      throw MyTeachingAttendanceException(
        res.bestErrorMessage,
        code: res.statusCode == 403
            ? MyTeachingAttendanceErrorCode.forbidden
            : MyTeachingAttendanceErrorCode.network,
      );
    }

    final currentUid = _currentUserId;
    final rawItems = (res.data!['items'] as List<dynamic>?) ?? const [];
    final rows = <MyTeachingAttendanceRow>[];

    for (final json in rawItems.whereType<Map<String, dynamic>>()) {
      final sched = json['schedule'] as Map<String, dynamic>?;
      final schedClass = sched?['class'] as Map<String, dynamic>?;
      final schedSubject = sched?['subject'] as Map<String, dynamic>?;
      final scheduledTeacher =
          (json['scheduled_teacher'] as Map<String, dynamic>?) ??
              (sched?['teacher'] as Map<String, dynamic>?);
      final confirmedTeacher =
          json['confirmed_teacher'] as Map<String, dynamic>?;

      final status = _parseTeachingStatus(json['status']?.toString());
      final scheduledUserId = (scheduledTeacher?['user_id'] as num?)?.toInt();
      final confirmedUserId = (confirmedTeacher?['user_id'] as num?)?.toInt();

      TeachingRoleType teachingRole = TeachingRoleType.scheduledTeacher;
      String? relatedTeacherName;

      if (currentUid != null &&
          confirmedUserId == currentUid &&
          scheduledUserId != null &&
          scheduledUserId != currentUid) {
        teachingRole = TeachingRoleType.substitutingOther;
        relatedTeacherName = scheduledTeacher?['name']?.toString();
      } else if (status == TeachingAttendanceStatus.guruPengganti &&
          confirmedTeacher != null &&
          (currentUid == null || scheduledUserId == currentUid) &&
          confirmedUserId != scheduledUserId) {
        teachingRole = TeachingRoleType.replacedByOther;
        relatedTeacherName = confirmedTeacher['name']?.toString();
      }

      final rawMethod = json['confirmation_method']?.toString().trim() ?? '';
      final isSelfConfirmed =
          rawMethod == 'qr_scan' || rawMethod == 'kode_cadangan';
      final confirmedAtRaw = json['confirmed_at']?.toString();
      final generatedBy = json['generated_by'] as Map<String, dynamic>?;

      SelfConfirmationAuditInfo? selfDetail;
      if (isSelfConfirmed) {
        final confirmedDt = confirmedAtRaw != null
            ? DateTime.tryParse(confirmedAtRaw)?.toLocal()
            : null;
        final confirmedAtLabel = confirmedDt != null
            ? '${confirmedDt.hour.toString().padLeft(2, '0')}:${confirmedDt.minute.toString().padLeft(2, '0')} WIB'
            : '-';
        final genName = generatedBy?['name']?.toString() ?? 'Pengurus Kelas';
        final className = schedClass?['name']?.toString() ?? '-';

        selfDetail = SelfConfirmationAuditInfo(
          sessionCode: '#SCH-${json['schedule_id'] ?? '-'}',
          roomName: className,
          confirmedAt: confirmedAtLabel,
          punctualityLabel: 'Terkonfirmasi',
          methodLabel: rawMethod == 'kode_cadangan'
              ? 'Kode Cadangan (6 Karakter)'
              : 'QR Code Scan',
          locationLabel: 'Kelas $className',
          timeline: [
            SelfConfirmTimelineEvent(
              title: 'QR Dibuat oleh $genName',
              timestampLabel: confirmedAtLabel,
              description: 'Sesi mengajar di kelas $className dibuka.',
            ),
            SelfConfirmTimelineEvent(
              title: 'Konfirmasi Mandiri Berhasil',
              timestampLabel: confirmedAtLabel,
              description:
                  'Status tercatat ${status.label} via ${rawMethod == 'kode_cadangan' ? 'kode cadangan' : 'scan QR'}.',
              isSuccess: true,
            ),
          ],
        );
      }

      rows.add(
        MyTeachingAttendanceRow(
          scheduleId: (json['schedule_id'] as num?)?.toInt() ?? 0,
          date: _parseDateOnly(sched?['date']?.toString()),
          timeRange:
              '${_normalizeHm(sched?['start_time']?.toString())} - ${_normalizeHm(sched?['end_time']?.toString())}',
          className: schedClass?['name']?.toString() ?? '-',
          subjectName: schedSubject?['name']?.toString() ??
              sched?['activity_name']?.toString() ??
              'Mata Pelajaran',
          teachingRole: teachingRole,
          relatedTeacherName: relatedTeacherName,
          status: status,
          isSelfConfirmed: isSelfConfirmed,
          notes: json['keterangan']?.toString(),
          selfConfirmDetail: selfDetail,
        ),
      );
    }

    return MyTeachingAttendanceQueryResult(
      rows: rows,
      totalSessionsCount: rows.length,
    );
  }

  @override
  Future<MyRecapExportResult> exportMyRecap({
    required DateTime startDate,
    required DateTime endDate,
    TeachingAttendanceStatus? statusFilter,
    required String saveFileName,
    String? requestedTeacherId,
    bool forceAsyncJob = false,
    required MyTeachingAttendanceUserRole role,
  }) async {
    if (!role.canAccess) {
      throw const MyTeachingAttendanceException(
        'Tidak punya akses',
        code: MyTeachingAttendanceErrorCode.forbidden,
      );
    }

    final currentUidStr = _currentUserId?.toString();
    if (requestedTeacherId != null &&
        currentUidStr != null &&
        requestedTeacherId.trim() != currentUidStr) {
      throw const MyTeachingAttendanceException(
        'Tidak punya akses',
        code: MyTeachingAttendanceErrorCode.forbidden,
      );
    }

    final rangeErr = DummyMyTeachingAttendanceApiService.validateDateRange(
      startDate,
      endDate,
    );
    if (rangeErr != null) {
      throw MyTeachingAttendanceException(
        rangeErr,
        code: MyTeachingAttendanceErrorCode.invalidDateRange,
      );
    }

    final queryRes = await getMyTeachingAttendance(
      startDate: startDate,
      endDate: endDate,
      statusFilter: statusFilter,
      role: role,
    );

    if (queryRes.rows.isEmpty) {
      throw const MyTeachingAttendanceException(
        'Tidak ada data pada rentang ini untuk diekspor',
        code: MyTeachingAttendanceErrorCode.emptyExport,
      );
    }

    final exportParams = <String, dynamic>{
      'date_from': _formatYmd(startDate),
      'date_to': _formatYmd(endDate),
    };
    if (statusFilter != null) {
      exportParams['status'] = statusFilter == TeachingAttendanceStatus.hadir
          ? 'hadir'
          : (statusFilter == TeachingAttendanceStatus.guruPengganti
              ? 'guru_pengganti'
              : 'tidak_hadir');
    }

    final binRes = await ApiClient.download(
      '/api/v1/teacher-attendance/export',
      queryParams: exportParams,
    );
    if (!binRes.isSuccess) {
      if (binRes.statusCode == 403) {
        throw const MyTeachingAttendanceException(
          'Tidak punya akses',
          code: MyTeachingAttendanceErrorCode.forbidden,
        );
      }
      throw MyTeachingAttendanceException(
        binRes.error?.bestErrorMessage ?? 'Gagal mengunduh rekap mengajar.',
      );
    }

    final finalFileName = binRes.filename ??
        (saveFileName.trim().isNotEmpty
            ? saveFileName.trim()
            : 'Rekap_Kehadiran_Mengajar.xlsx');

    final hadirCount = queryRes.rows
        .where((r) => r.status == TeachingAttendanceStatus.hadir)
        .length;
    final subCount = queryRes.rows
        .where((r) => r.status == TeachingAttendanceStatus.guruPengganti)
        .length;
    final absentCount = queryRes.rows
        .where((r) => r.status == TeachingAttendanceStatus.tidakHadir)
        .length;

    final daySpan = DateTime(endDate.year, endDate.month, endDate.day)
            .difference(DateTime(startDate.year, startDate.month, startDate.day))
            .inDays +
        1;
    final isLarge = forceAsyncJob || daySpan >= 90;

    return MyRecapExportResult(
      fileName: finalFileName,
      rowCount: queryRes.rows.length,
      hadirCount: hadirCount,
      substituteCount: subCount,
      absentCount: absentCount,
      isAsyncJob: isLarge,
      asyncToastMessage: isLarge
          ? 'Sedang memproses export, Anda akan menerima notifikasi begitu selesai'
          : null,
      jobCompletionFuture: isLarge
          ? Future.value((
              isCompleted: true,
              code: 'EXPORT_COMPLETED',
              message:
                  'Export Excel rekap mengajar selesai diproses ($finalFileName).',
            ))
          : null,
    );
  }
}
