import 'package:flutter/foundation.dart';

import 'api_client.dart';
import 'attendance_recap_service.dart';
import 'class_attendance_service.dart';
import 'leave_review_service.dart';
import 'my_leave_status_service.dart';
import 'student_attendance_service.dart';
import 'uploaded_letter_service.dart';

// =============================================================================
// Shared Parsing & Formatting Helpers (Epic 5 HTTP Services)
// =============================================================================

String _formatApiYmd(DateTime date) {
  final y = date.year.toString().padLeft(4, '0');
  final m = date.month.toString().padLeft(2, '0');
  final d = date.day.toString().padLeft(2, '0');
  return '$y-$m-$d';
}

DateTime _parseApiDateOnly(String? raw, {DateTime? fallback}) {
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

String _normalizeTimeShort(String? raw) {
  if (raw == null || raw.trim().isEmpty) return '00:00';
  final parts = raw.trim().split(':');
  if (parts.length >= 2) {
    return '${parts[0].padLeft(2, '0')}:${parts[1].padLeft(2, '0')}';
  }
  return raw.trim();
}

String _formatTimeRange(Map<String, dynamic>? schedule) {
  if (schedule == null) return '-';
  final start = _normalizeTimeShort(schedule['start_time']?.toString());
  final end = _normalizeTimeShort(schedule['end_time']?.toString());
  return '$start - $end';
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

String _formatIndoLongDate(DateTime d) {
  const months = [
    '',
    'Januari',
    'Februari',
    'Maret',
    'April',
    'Mei',
    'Juni',
    'Juli',
    'Agustus',
    'September',
    'Oktober',
    'November',
    'Desember',
  ];
  return '${d.day} ${months[d.month]} ${d.year}';
}

String _formatIndoShortDate(DateTime d) {
  const months = [
    '',
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'Mei',
    'Jun',
    'Jul',
    'Agu',
    'Sep',
    'Okt',
    'Nov',
    'Des',
  ];
  return '${d.day} ${months[d.month]} ${d.year}';
}

String _formatIndoDayFullDate(DateTime d) {
  const days = [
    '',
    'Senin',
    'Selasa',
    'Rabu',
    'Kamis',
    'Jumat',
    'Sabtu',
    'Minggu',
  ];
  return '${days[d.weekday]}, ${_formatIndoLongDate(d)}';
}

String _fileNameFromUrl(String url) {
  final clean = url.trim().split('?').first;
  if (clean.isEmpty) return 'Lampiran_Dokumen.pdf';
  final segments = clean.split('/');
  final last = segments.isNotEmpty ? segments.last.trim() : '';
  return last.isNotEmpty ? last : 'Lampiran_Dokumen.pdf';
}

String _fileFormatFromName(String fileName) {
  final lower = fileName.toLowerCase();
  if (lower.endsWith('.pdf')) return 'PDF';
  if (lower.endsWith('.png')) return 'PNG';
  if (lower.endsWith('.webp')) return 'WEBP';
  return 'JPG';
}

class _ClassDirectory {
  final List<String> names;
  final Map<String, int> nameToId;
  final Map<int, String> idToName;

  const _ClassDirectory({
    required this.names,
    required this.nameToId,
    required this.idToName,
  });

  static Future<_ClassDirectory> fetch() async {
    final res = await ApiClient.get<Map<String, dynamic>>(
      '/api/v1/classes',
      queryParams: {'page': '1', 'limit': '100'},
    );
    if (!res.success || res.data == null) {
      return const _ClassDirectory(names: [], nameToId: {}, idToName: {});
    }
    final rawItems = (res.data!['items'] as List<dynamic>?) ?? const [];
    final names = <String>[];
    final nameToId = <String, int>{};
    final idToName = <int, String>{};
    for (final item in rawItems.whereType<Map<String, dynamic>>()) {
      final id = (item['id'] as num?)?.toInt();
      final name = item['name']?.toString().trim() ?? '';
      if (id != null && name.isNotEmpty) {
        names.add(name);
        nameToId[name] = id;
        idToName[id] = name;
      }
    }
    return _ClassDirectory(
      names: names,
      nameToId: nameToId,
      idToName: idToName,
    );
  }
}

AttendanceStatusOption _parseStudentAttendanceStatus(String? raw) {
  switch ((raw ?? '').trim().toLowerCase()) {
    case 'izin':
      return AttendanceStatusOption.izin;
    case 'sakit':
      return AttendanceStatusOption.sakit;
    case 'alpha':
      return AttendanceStatusOption.alpha;
    case 'dispensasi':
      return AttendanceStatusOption.dispensasi;
    case 'hadir':
    default:
      return AttendanceStatusOption.hadir;
  }
}

SessionAttendanceStatus _parseSessionStatus(String? raw) {
  switch ((raw ?? '').trim().toLowerCase()) {
    case 'izin':
      return SessionAttendanceStatus.izin;
    case 'sakit':
      return SessionAttendanceStatus.sakit;
    case 'alpha':
      return SessionAttendanceStatus.alpha;
    case 'dispensasi':
      return SessionAttendanceStatus.dispensasi;
    case 'hadir':
    default:
      return SessionAttendanceStatus.hadir;
  }
}

// =============================================================================
// F5.3 & F5.4 — Daftar Absensi Kelas & Modal Ubah Absensi (HTTP)
// =============================================================================

class HttpClassAttendanceApiService implements ClassAttendanceApiService {
  HttpClassAttendanceApiService();

  static final HttpClassAttendanceApiService shared =
      HttpClassAttendanceApiService();

  final Map<int, String> _updatedAtIsoByRowId = {};

  @override
  Future<ClassAttendanceQueryResult> getClassAttendance({
    required DateTime startDate,
    required DateTime endDate,
    String search = '',
    String? classFilter,
    AttendanceStatusOption? statusFilter,
    required ClassAttendanceUserRole role,
  }) async {
    final rangeErr =
        DummyClassAttendanceApiService.validateDateRange(startDate, endDate);
    if (rangeErr != null) {
      throw ClassAttendanceException(rangeErr);
    }

    final directory = await _ClassDirectory.fetch();
    final params = <String, dynamic>{
      'page': '1',
      'limit': '100',
      'date_from': _formatApiYmd(startDate),
      'date_to': _formatApiYmd(endDate),
    };

    if (classFilter != null &&
        classFilter.trim().isNotEmpty &&
        classFilter != 'Semua Kelas') {
      final matchedId = directory.nameToId[classFilter.trim()];
      if (matchedId != null) {
        params['class_id'] = matchedId.toString();
      }
    }
    if (statusFilter != null) {
      params['status'] = statusFilter.name;
    }

    final responses = await Future.wait([
      ApiClient.get<Map<String, dynamic>>(
        '/api/v1/attendances',
        queryParams: params,
      ),
      ApiClient.get<Map<String, dynamic>>(
        '/api/v1/attendances/alpha-warnings',
        queryParams: {'page': '1', 'limit': '100'},
      ),
    ]);

    final listRes = responses[0];
    if (!listRes.success || listRes.data == null) {
      throw ClassAttendanceException(
        listRes.bestErrorMessage,
        kind: listRes.statusCode == 403
            ? ClassAttendanceUpdateErrorKind.forbidden
            : ClassAttendanceUpdateErrorKind.generic,
      );
    }

    // Pemetaan ambang peringatan dini Alpha per student_id (F5.10).
    final alphaThresholdByStudent = <int, int>{};
    final warnRes = responses[1];
    if (warnRes.success && warnRes.data != null) {
      final warnItems =
          (warnRes.data!['items'] as List<dynamic>?) ?? const [];
      for (final w in warnItems.whereType<Map<String, dynamic>>()) {
        final sid = (w['student_id'] as num?)?.toInt();
        final threshold = (w['threshold'] as num?)?.toInt() ?? 0;
        if (sid != null) {
          final current = alphaThresholdByStudent[sid] ?? 0;
          if (threshold > current) {
            alphaThresholdByStudent[sid] = threshold;
          }
        }
      }
    }

    final rawItems = (listRes.data!['items'] as List<dynamic>?) ?? const [];
    final parsedMaps = rawItems.whereType<Map<String, dynamic>>().toList();

    // Hitung urutan jam pelajaran (periodNumber) berdasarkan jam mulai per tanggal+kelas.
    final startTimesByGroup = <String, Set<String>>{};
    for (final m in parsedMaps) {
      final sched = m['schedule'] as Map<String, dynamic>?;
      final classObj = m['class'] as Map<String, dynamic>?;
      final dateStr = sched?['date']?.toString() ?? '';
      final clsName = classObj?['name']?.toString() ??
          (sched?['class'] as Map?)?['name']?.toString() ??
          '';
      final startTime = _normalizeTimeShort(sched?['start_time']?.toString());
      startTimesByGroup.putIfAbsent('$dateStr|$clsName', () => <String>{}).add(
            startTime,
          );
    }
    final periodLookup = <String, Map<String, int>>{};
    for (final entry in startTimesByGroup.entries) {
      final sorted = entry.value.toList()..sort();
      periodLookup[entry.key] = {
        for (int i = 0; i < sorted.length; i++) sorted[i]: i + 1,
      };
    }

    final discoveredClasses = <String>{...directory.names};
    final query = search.trim().toLowerCase();
    final rows = <ClassAttendanceRow>[];

    for (final json in parsedMaps) {
      final row = _mapAttendanceJson(
        json,
        directory: directory,
        periodLookup: periodLookup,
        alphaThresholdByStudent: alphaThresholdByStudent,
      );
      if (row.className.isNotEmpty) {
        discoveredClasses.add(row.className);
      }
      if (query.isNotEmpty &&
          !row.studentName.toLowerCase().contains(query) &&
          !row.subjectName.toLowerCase().contains(query)) {
        continue;
      }
      rows.add(row);
    }

    final availableClasses = discoveredClasses.toList()..sort();
    return ClassAttendanceQueryResult(
      rows: rows,
      availableClasses: availableClasses,
    );
  }

  ClassAttendanceRow _mapAttendanceJson(
    Map<String, dynamic> json, {
    required _ClassDirectory directory,
    required Map<String, Map<String, int>> periodLookup,
    required Map<int, int> alphaThresholdByStudent,
  }) {
    final id = (json['id'] as num?)?.toInt() ?? 0;
    final rawUpdatedAt = json['updated_at']?.toString();
    if (id > 0 && rawUpdatedAt != null && rawUpdatedAt.isNotEmpty) {
      _updatedAtIsoByRowId[id] = rawUpdatedAt;
    }

    final sched = json['schedule'] as Map<String, dynamic>?;
    final student = json['student'] as Map<String, dynamic>?;
    final classObj = json['class'] as Map<String, dynamic>?;
    final subjectObj = sched?['subject'] as Map<String, dynamic>?;
    final teacherObj = sched?['teacher'] as Map<String, dynamic>?;

    final studentId = (json['student_id'] as num?)?.toInt() ?? 0;
    final classId = (json['class_id'] as num?)?.toInt() ?? 0;
    final className = classObj?['name']?.toString() ??
        (sched?['class'] as Map?)?['name']?.toString() ??
        directory.idToName[classId] ??
        '-';
    final dateStr = sched?['date']?.toString();
    final date = _parseApiDateOnly(dateStr);
    final startShort = _normalizeTimeShort(sched?['start_time']?.toString());
    final periodNumber =
        periodLookup['${dateStr ?? ''}|$className']?[startShort] ?? 1;

    final subjectName = subjectObj?['name']?.toString() ??
        sched?['activity_name']?.toString() ??
        'Mata Pelajaran';
    final source = json['source']?.toString() ?? '';
    final teacherUserId = (teacherObj?['user_id'] as num?)?.toInt();
    final recordedBy = (json['recorded_by'] as num?)?.toInt();
    final ownerId = (teacherUserId ?? recordedBy ?? 0).toString();

    return ClassAttendanceRow(
      id: id,
      studentName: student?['name']?.toString() ?? 'Siswa #$studentId',
      className: className,
      periodNumber: periodNumber,
      subjectName: subjectName,
      timeRange: _formatTimeRange(sched),
      date: date,
      status: _parseStudentAttendanceStatus(json['status']?.toString()),
      notes: json['note']?.toString(),
      hasBeenEdited: source == 'manual_edit',
      ownerTeacherId: ownerId,
      teacherAbsentEligibleFallback: source == 'fallback_wali_kelas',
      substituteConfirmedPresent: source == 'ceklis_guru',
      alphaAccumulationCount: alphaThresholdByStudent[studentId] ?? 0,
      version: (json['version'] as num?)?.toInt() ?? 1,
    );
  }

  @override
  Future<ClassAttendanceRow> updateAttendanceRow({
    required int rowId,
    required AttendanceStatusOption newStatus,
    required String? notes,
    required int expectedVersion,
    required ClassAttendanceUserRole role,
    required String currentTeacherId,
  }) async {
    var updatedAtIso = _updatedAtIsoByRowId[rowId];
    if (updatedAtIso == null || updatedAtIso.isEmpty) {
      final refreshRes = await ApiClient.get<Map<String, dynamic>>(
        '/api/v1/attendances',
        queryParams: {'page': '1', 'limit': '100'},
      );
      if (refreshRes.success && refreshRes.data != null) {
        final rawItems =
            (refreshRes.data!['items'] as List<dynamic>?) ?? const [];
        for (final m in rawItems.whereType<Map<String, dynamic>>()) {
          final mid = (m['id'] as num?)?.toInt();
          final u = m['updated_at']?.toString();
          if (mid != null && u != null && u.isNotEmpty) {
            _updatedAtIsoByRowId[mid] = u;
          }
        }
      }
      updatedAtIso = _updatedAtIsoByRowId[rowId];
    }

    if (updatedAtIso == null || updatedAtIso.isEmpty) {
      throw const ClassAttendanceException(
        'Data absensi tidak ditemukan',
        kind: ClassAttendanceUpdateErrorKind.notFound,
      );
    }

    final body = <String, dynamic>{
      'status': newStatus.name,
      'updated_at': updatedAtIso,
      if (notes != null) 'note': notes.trim(),
    };

    final res = await ApiClient.patch<Map<String, dynamic>>(
      '/api/v1/attendances/$rowId',
      body: body,
    );

    if (!res.success || res.data == null) {
      final msg = res.bestErrorMessage;
      if (res.statusCode == 409 || res.code == 'STALE_DATA') {
        throw const ClassAttendanceException(
          'Data telah diubah pihak lain, muat ulang halaman',
          kind: ClassAttendanceUpdateErrorKind.conflict,
        );
      }
      if (res.statusCode == 404 || res.code == 'ATTENDANCE_NOT_FOUND') {
        throw ClassAttendanceException(
          msg,
          kind: ClassAttendanceUpdateErrorKind.notFound,
        );
      }
      if (res.statusCode == 403) {
        final lower = msg.toLowerCase();
        throw ClassAttendanceException(
          msg,
          kind: lower.contains('hari yang sama')
              ? ClassAttendanceUpdateErrorKind.sameDayOnly
              : ClassAttendanceUpdateErrorKind.forbidden,
        );
      }
      throw ClassAttendanceException(msg);
    }

    return _mapAttendanceJson(
      res.data!,
      directory: const _ClassDirectory(names: [], nameToId: {}, idToName: {}),
      periodLookup: const {},
      alphaThresholdByStudent: const {},
    );
  }
}

// =============================================================================
// F5.4 & F5.9 — Riwayat Absensi Saya (Siswa / Siswa Inti) (HTTP)
// =============================================================================

class HttpStudentAttendanceApiService implements StudentAttendanceApiService {
  HttpStudentAttendanceApiService();

  static final HttpStudentAttendanceApiService shared =
      HttpStudentAttendanceApiService();

  @override
  Future<StudentAttendanceOverview> getMyAttendance({
    required DateTime startDate,
    required DateTime endDate,
  }) async {
    final normStart = DummyStudentAttendanceApiService.normalizeDate(startDate);
    final normEnd = DummyStudentAttendanceApiService.normalizeDate(endDate);
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    final responses = await Future.wait([
      ApiClient.get<Map<String, dynamic>>(
        '/api/v1/attendances',
        queryParams: {
          'page': '1',
          'limit': '200',
          'date_from': _formatApiYmd(normStart),
          'date_to': _formatApiYmd(normEnd),
        },
      ),
      ApiClient.get<Map<String, dynamic>>(
        '/api/v1/leave-requests/class-today',
      ),
    ]);

    final attRes = responses[0];
    if (!attRes.success || attRes.data == null) {
      throw StudentAttendanceException(attRes.bestErrorMessage);
    }

    final leaveRes = responses[1];
    final leavesToday = <ClassmateLeaveToday>[];
    if (leaveRes.success && leaveRes.data != null) {
      final rawLeaves =
          (leaveRes.data!['items'] as List<dynamic>?) ?? const [];
      for (final item in rawLeaves.whereType<Map<String, dynamic>>()) {
        final student = item['student'] as Map<String, dynamic>?;
        final name = student?['name']?.toString().trim() ?? 'Teman Sekelas';
        final rawType = item['type']?.toString().toLowerCase() ?? 'izin';
        leavesToday.add(
          ClassmateLeaveToday(
            initials: _initialsFromName(name),
            name: name,
            leaveType: rawType == 'sakit' ? 'Sakit' : 'Izin',
          ),
        );
      }
    }

    final rawItems = (attRes.data!['items'] as List<dynamic>?) ?? const [];
    final byDate = <DateTime, List<Map<String, dynamic>>>{};
    for (final raw in rawItems.whereType<Map<String, dynamic>>()) {
      final sched = raw['schedule'] as Map<String, dynamic>?;
      final date = _parseApiDateOnly(sched?['date']?.toString());
      byDate.putIfAbsent(date, () => []).add(raw);
    }

    final dailyRecords = <DateTime, DailyAttendanceRecord>{};
    var cursor = normStart;
    while (!cursor.isAfter(normEnd)) {
      final items = byDate[cursor];
      if (items != null && items.isNotEmpty) {
        items.sort((a, b) {
          final sa = _normalizeTimeShort(
            (a['schedule'] as Map?)?['start_time']?.toString(),
          );
          final sb = _normalizeTimeShort(
            (b['schedule'] as Map?)?['start_time']?.toString(),
          );
          return sa.compareTo(sb);
        });

        final sessions = <HourlyAttendanceRecord>[];
        for (int i = 0; i < items.length; i++) {
          final item = items[i];
          final sched = item['schedule'] as Map<String, dynamic>?;
          final subj = sched?['subject'] as Map<String, dynamic>?;
          final teacher = sched?['teacher'] as Map<String, dynamic>?;
          final status = _parseSessionStatus(item['status']?.toString());
          sessions.add(
            HourlyAttendanceRecord(
              periodNumber: i + 1,
              timeRange: _formatTimeRange(sched),
              subjectName: subj?['name']?.toString() ??
                  sched?['activity_name']?.toString() ??
                  'Mata Pelajaran',
              teacherName: teacher?['name']?.toString() ?? '-',
              status: status,
              secondaryNote: item['note']?.toString(),
            ),
          );
        }

        DailyAttendanceStatus dayStatus;
        if (sessions.any((s) => s.status == SessionAttendanceStatus.alpha)) {
          dayStatus = DailyAttendanceStatus.alpha;
        } else if (sessions.any(
          (s) => s.status == SessionAttendanceStatus.dispensasi,
        )) {
          dayStatus = DailyAttendanceStatus.dispensasi;
        } else if (sessions.any(
          (s) =>
              s.status == SessionAttendanceStatus.izin ||
              s.status == SessionAttendanceStatus.sakit,
        )) {
          dayStatus = DailyAttendanceStatus.izinSakit;
        } else {
          dayStatus = DailyAttendanceStatus.hadirPenuh;
        }

        dailyRecords[cursor] = DailyAttendanceRecord(
          date: cursor,
          status: dayStatus,
          sessions: sessions,
        );
      } else {
        DailyAttendanceStatus status;
        if (cursor.weekday == DateTime.saturday ||
            cursor.weekday == DateTime.sunday) {
          status = DailyAttendanceStatus.libur;
        } else if (cursor.isAfter(today)) {
          status = DailyAttendanceStatus.mendatang;
        } else {
          status = DailyAttendanceStatus.hadirPenuh;
        }
        dailyRecords[cursor] = DailyAttendanceRecord(
          date: cursor,
          status: status,
          sessions: const [],
        );
      }
      cursor = cursor.add(const Duration(days: 1));
    }

    return StudentAttendanceOverview(
      todayReference: today,
      classmatesOnLeaveToday: leavesToday,
      dailyRecords: dailyRecords,
    );
  }
}

// =============================================================================
// F5.5 & F5.10 — Rekap & Export Absensi Siswa (HTTP)
// =============================================================================

class HttpAttendanceRecapApiService implements AttendanceRecapApiService {
  HttpAttendanceRecapApiService();

  static final HttpAttendanceRecapApiService shared =
      HttpAttendanceRecapApiService();

  @override
  Future<AttendanceRecapData> getAttendanceRecap({
    required DateTime startDate,
    required DateTime endDate,
    String? classFilter,
    required AttendanceRecapUserRole role,
  }) async {
    final rangeErr =
        DummyAttendanceRecapApiService.validateDateRange(startDate, endDate);
    if (rangeErr != null) {
      throw AttendanceRecapException(rangeErr);
    }

    final directory = await _ClassDirectory.fetch();
    final params = <String, dynamic>{
      'page': '1',
      'limit': '200',
      'date_from': _formatApiYmd(startDate),
      'date_to': _formatApiYmd(endDate),
    };

    if (classFilter != null &&
        classFilter.trim().isNotEmpty &&
        classFilter != 'Semua Kelas') {
      final matchedId = directory.nameToId[classFilter.trim()];
      if (matchedId != null) {
        params['class_id'] = matchedId.toString();
      }
    }

    final res = await ApiClient.get<Map<String, dynamic>>(
      '/api/v1/attendances/recap',
      queryParams: params,
    );

    if (!res.success || res.data == null) {
      throw AttendanceRecapException(res.bestErrorMessage);
    }

    final data = res.data!;
    final rawItems = (data['items'] as List<dynamic>?) ?? const [];
    final studentRows = <StudentAttendanceRecapRow>[];
    final groupedByClass = <String, List<StudentAttendanceRecapRow>>{};

    for (final item in rawItems.whereType<Map<String, dynamic>>()) {
      final row = StudentAttendanceRecapRow(
        studentId: (item['student_id'] as num?)?.toInt() ?? 0,
        studentName: item['student_name']?.toString() ?? '-',
        nis: item['nisn']?.toString() ?? '-',
        className: item['class_name']?.toString() ?? '-',
        hadir: (item['hadir_sessions'] as num?)?.toInt() ?? 0,
        izin: (item['izin_sessions'] as num?)?.toInt() ?? 0,
        sakit: (item['sakit_sessions'] as num?)?.toInt() ?? 0,
        alpha: (item['alpha_sessions'] as num?)?.toInt() ?? 0,
        dispensasi: (item['dispensasi_sessions'] as num?)?.toInt() ?? 0,
      );
      studentRows.add(row);
      groupedByClass.putIfAbsent(row.className, () => []).add(row);
    }

    final classRows = groupedByClass.entries.map((entry) {
      int h = 0, i = 0, s = 0, a = 0, d = 0;
      for (final r in entry.value) {
        h += r.hadir;
        i += r.izin;
        s += r.sakit;
        a += r.alpha;
        d += r.dispensasi;
      }
      return ClassAttendanceRecapRow(
        className: entry.key,
        hadir: h,
        izin: i,
        sakit: s,
        alpha: a,
        dispensasi: d,
      );
    }).toList();

    final rawSummary = data['summary'] as Map<String, dynamic>? ?? const {};
    final summary = RecapSummaryCounts(
      hadir: (rawSummary['hadir'] as num?)?.toInt() ?? 0,
      izin: (rawSummary['izin'] as num?)?.toInt() ?? 0,
      sakit: (rawSummary['sakit'] as num?)?.toInt() ?? 0,
      alpha: (rawSummary['alpha'] as num?)?.toInt() ?? 0,
      dispensasi: (rawSummary['dispensasi'] as num?)?.toInt() ?? 0,
    );

    final availableClasses = <String>{
      ...directory.names,
      ...groupedByClass.keys,
    }.where((c) => c.trim().isNotEmpty).toList()
      ..sort();

    return AttendanceRecapData(
      startDate: DateTime(startDate.year, startDate.month, startDate.day),
      endDate: DateTime(endDate.year, endDate.month, endDate.day),
      selectedClass: classFilter,
      availableClasses: availableClasses,
      summary: summary,
      studentRows: studentRows,
      classRows: classRows,
    );
  }

  @override
  Future<AttendanceExportResult> exportAttendanceRecap({
    required DateTime startDate,
    required DateTime endDate,
    String? classFilter,
    required ExportFileFormat format,
    required AttendanceRecapUserRole role,
  }) async {
    final rangeErr =
        DummyAttendanceRecapApiService.validateDateRange(startDate, endDate);
    if (rangeErr != null) {
      throw AttendanceRecapException(rangeErr);
    }

    final recap = await getAttendanceRecap(
      startDate: startDate,
      endDate: endDate,
      classFilter: classFilter,
      role: role,
    );

    if (!recap.hasData) {
      throw const AttendanceRecapException(
        'Tidak ada data untuk diekspor pada rentang ini',
      );
    }

    final classSlug = (classFilter ?? 'semua_kelas')
        .toLowerCase()
        .replaceAll(' ', '_');
    final isLarge =
        DummyAttendanceRecapApiService.isLargeDateRange(startDate, endDate);

    if (format == ExportFileFormat.excel) {
      final directory = await _ClassDirectory.fetch();
      final params = <String, dynamic>{
        'date_from': _formatApiYmd(startDate),
        'date_to': _formatApiYmd(endDate),
      };
      if (classFilter != null &&
          classFilter.trim().isNotEmpty &&
          classFilter != 'Semua Kelas') {
        final matchedId = directory.nameToId[classFilter.trim()];
        if (matchedId != null) {
          params['class_id'] = matchedId.toString();
        }
      }

      final binRes = await ApiClient.download(
        '/api/v1/attendances/export',
        queryParams: params,
      );
      if (!binRes.isSuccess) {
        throw AttendanceRecapException(
          binRes.error?.bestErrorMessage ??
              'Gagal mengekspor laporan absensi. Silakan coba lagi.',
        );
      }

      final fileName = binRes.filename ??
          'rekap_absensi_${classSlug}_${_formatApiYmd(startDate)}_sd_${_formatApiYmd(endDate)}.xlsx';
      final byteCount = binRes.bytes?.length ?? 0;

      return AttendanceExportResult(
        isAsyncJob: isLarge,
        fileName: fileName,
        format: format,
        contentPreview:
            'Berkas Excel ($byteCount bytes) berhasil diunduh dari backend.',
        message: isLarge
            ? 'Sedang memproses, kami akan memberi tahu saat file siap'
            : 'Laporan absensi telah berhasil diunduh.',
      );
    }

    // Format PDF disusun dari data rekap backend karena endpoint export backend menghasilkan .xlsx.
    final buffer = StringBuffer();
    buffer.writeln(
      'NISN,Nama Siswa,Kelas,Hadir,Izin,Sakit,Alpha,Dispensasi,Persentase',
    );
    for (final row in recap.studentRows) {
      buffer.writeln(
        '${row.nis},"${row.studentName}",${row.className},${row.hadir},${row.izin},${row.sakit},${row.alpha},${row.dispensasi},${formatRecapPercentage(row.attendancePercentage)}',
      );
    }
    final fileName =
        'rekap_absensi_${classSlug}_${startDate.year}${startDate.month.toString().padLeft(2, '0')}.pdf';

    return AttendanceExportResult(
      isAsyncJob: isLarge,
      fileName: fileName,
      format: format,
      contentPreview: buffer.toString(),
      message: isLarge
          ? 'Sedang memproses, kami akan memberi tahu saat file siap'
          : 'Laporan absensi telah berhasil diunduh.',
    );
  }
}

// =============================================================================
// F5.8 — Surat yang Diunggah (Pulang Tatib & Dispensasi) (HTTP)
// =============================================================================

class HttpUploadedLetterApiService implements UploadedLetterApiService {
  HttpUploadedLetterApiService();

  static final HttpUploadedLetterApiService shared =
      HttpUploadedLetterApiService();

  final Map<int, String> _evidenceUrlById = {};

  @override
  Future<UploadedLetterListResult> getUploadedLetters({
    String search = '',
    DateTime? dateFilter,
    String? classFilter,
    UploadedLetterType? typeFilter,
  }) async {
    final directory = await _ClassDirectory.fetch();
    final params = <String, dynamic>{
      'page': '1',
      'limit': '100',
    };

    if (dateFilter != null) {
      final ymd = _formatApiYmd(dateFilter);
      params['date_from'] = ymd;
      params['date_to'] = ymd;
    }
    if (classFilter != null &&
        classFilter.trim().isNotEmpty &&
        classFilter != 'Semua Kelas') {
      final matchedId = directory.nameToId[classFilter.trim()];
      if (matchedId != null) {
        params['class_id'] = matchedId.toString();
      }
    }
    if (typeFilter != null) {
      params['type'] = typeFilter == UploadedLetterType.dispensasi
          ? 'dispensasi'
          : 'pulang_tatib';
    }

    final res = await ApiClient.get<Map<String, dynamic>>(
      '/api/v1/permission-letters',
      queryParams: params,
    );

    if (!res.success || res.data == null) {
      throw UploadedLetterException(res.bestErrorMessage);
    }

    final rawItems = (res.data!['items'] as List<dynamic>?) ?? const [];
    final query = search.trim().toLowerCase();
    final items = <UploadedLetterItem>[];

    for (final json in rawItems.whereType<Map<String, dynamic>>()) {
      final id = (json['id'] as num?)?.toInt() ?? 0;
      final student = json['student'] as Map<String, dynamic>?;
      final studentName = student?['name']?.toString() ?? 'Siswa';
      final classId = (student?['class_id'] as num?)?.toInt();
      final className =
          classId != null ? (directory.idToName[classId] ?? '-') : '-';
      final uploaderName = json['uploader_name']?.toString().trim();
      final rawType = json['type']?.toString().toLowerCase() ?? '';
      final letterType = rawType == 'dispensasi'
          ? UploadedLetterType.dispensasi
          : UploadedLetterType.pulangTatib;
      final notes = json['note']?.toString().trim() ?? '';
      final evidenceUrl = json['evidence_file_url']?.toString().trim() ?? '';
      if (id > 0 && evidenceUrl.isNotEmpty) {
        _evidenceUrlById[id] = evidenceUrl;
      }

      final fileName = _fileNameFromUrl(evidenceUrl);
      final fileFormat = _fileFormatFromName(fileName);
      final uploadDate = _parseApiDateOnly(json['created_at']?.toString());

      final item = UploadedLetterItem(
        id: id,
        studentName: studentName,
        className: className,
        uploadDate: uploadDate,
        letterType: letterType,
        uploadedByName:
            (uploaderName != null && uploaderName.isNotEmpty)
                ? '$uploaderName (Siswa Inti)'
                : 'Siswa Inti',
        notes: notes.isEmpty ? '-' : notes,
        fileName: fileName,
        fileFormat: fileFormat,
        fileSizeLabel: 'Terlampir',
        previewSummary:
            'Surat ${letterType.label} untuk $studentName ($className) pada ${formatUploadedLetterDate(uploadDate)}. ${notes.isNotEmpty ? "Catatan: $notes" : ""}',
      );

      if (query.isNotEmpty &&
          !item.studentName.toLowerCase().contains(query) &&
          !item.uploadedByName.toLowerCase().contains(query) &&
          !item.notes.toLowerCase().contains(query)) {
        continue;
      }
      items.add(item);
    }

    final availableClasses = List<String>.from(directory.names)..sort();
    return UploadedLetterListResult(
      items: items,
      availableClasses: availableClasses,
    );
  }

  @override
  Future<String> downloadLetter(UploadedLetterItem item) async {
    final url = _evidenceUrlById[item.id] ?? '';
    if (url.startsWith('/')) {
      final res = await ApiClient.download(url);
      if (!res.isSuccess) {
        throw UploadedLetterException(
          res.error?.bestErrorMessage ?? 'Gagal mengunduh file surat.',
        );
      }
    }
    return 'Berkas ${item.fileName} (${item.fileFormat}) berhasil diunduh.';
  }
}

// =============================================================================
// F5.7 & F5.9 — Tinjau Pengajuan Izin/Sakit (Wali Kelas) (HTTP)
// =============================================================================

class HttpLeaveReviewApiService implements LeaveReviewApiService {
  HttpLeaveReviewApiService();

  static final HttpLeaveReviewApiService shared = HttpLeaveReviewApiService();

  final ValueNotifier<int> pendingCountNotifier = ValueNotifier<int>(0);

  @override
  ValueListenable<int> get pendingCountListenable => pendingCountNotifier;

  @override
  Future<LeaveReviewOverview> getDraftLeaveRequests({
    required String className,
  }) async {
    final directory = await _ClassDirectory.fetch();
    final matchedClassId = directory.nameToId[className.trim()];

    final draftParams = <String, dynamic>{
      'page': '1',
      'limit': '100',
      'status': 'draft',
      if (matchedClassId != null) 'class_id': matchedClassId.toString(),
    };
    final todayParams = <String, dynamic>{
      if (matchedClassId != null) 'class_id': matchedClassId.toString(),
    };

    final responses = await Future.wait([
      ApiClient.get<Map<String, dynamic>>(
        '/api/v1/leave-requests',
        queryParams: draftParams,
      ),
      ApiClient.get<Map<String, dynamic>>(
        '/api/v1/leave-requests/class-today',
        queryParams: todayParams.isEmpty ? null : todayParams,
      ),
    ]);

    final draftRes = responses[0];
    if (!draftRes.success || draftRes.data == null) {
      throw LeaveReviewException(draftRes.bestErrorMessage);
    }

    final rawDrafts = (draftRes.data!['items'] as List<dynamic>?) ?? const [];
    final draftRequests = <LeaveReviewDraftItem>[];
    String resolvedClassName = className;

    for (final json in rawDrafts.whereType<Map<String, dynamic>>()) {
      final id = (json['id'] as num?)?.toInt() ?? 0;
      final student = json['student'] as Map<String, dynamic>?;
      final cls = json['class'] as Map<String, dynamic>?;
      final studentName = student?['name']?.toString() ?? 'Siswa';
      final nis = student?['nisn']?.toString() ?? '-';
      final rowClassName = cls?['name']?.toString() ?? className;
      if (rowClassName.isNotEmpty) {
        resolvedClassName = rowClassName;
      }

      final rawType = json['type']?.toString().toLowerCase() ?? 'izin';
      final category = rawType == 'sakit'
          ? LeaveCategory.sakit
          : LeaveCategory.izinKeluarga;
      final date = _parseApiDateOnly(json['date']?.toString());
      final evidenceUrl = json['evidence_file_url']?.toString().trim() ?? '';
      final fileName = _fileNameFromUrl(evidenceUrl);
      final reason = json['reason']?.toString().trim() ?? '';

      draftRequests.add(
        LeaveReviewDraftItem(
          id: id,
          initials: _initialsFromName(studentName),
          studentName: studentName,
          nis: nis,
          className: rowClassName,
          dateRangeLabel: _formatIndoShortDate(date),
          durationDays: 1,
          category: category,
          reason: reason,
          attachmentName: fileName,
          attachmentType: _fileFormatFromName(fileName),
          attachmentPreviewNote:
              'Bukti pengajuan ${category.badgeLabel} tanggal ${_formatIndoLongDate(date)} atas nama $studentName ($rowClassName).',
        ),
      );
    }

    pendingCountNotifier.value = draftRequests.length;

    final todayLeaves = <TodayLeaveChipItem>[];
    final todayRes = responses[1];
    DateTime referenceDate = DateTime.now();
    if (todayRes.success && todayRes.data != null) {
      referenceDate = _parseApiDateOnly(todayRes.data!['date']?.toString());
      final rawToday =
          (todayRes.data!['items'] as List<dynamic>?) ?? const [];
      for (final item in rawToday.whereType<Map<String, dynamic>>()) {
        final id = (item['id'] as num?)?.toInt();
        final student = item['student'] as Map<String, dynamic>?;
        final studentName = student?['name']?.toString() ?? 'Siswa';
        final rawType = item['type']?.toString().toLowerCase() ?? 'izin';
        todayLeaves.add(
          TodayLeaveChipItem(
            draftRequestId: id,
            studentName: studentName,
            shortStatus: rawType == 'sakit' ? 'Sakit' : 'Izin',
          ),
        );
      }
    }

    return LeaveReviewOverview(
      className: resolvedClassName,
      referenceDateLabel: _formatIndoDayFullDate(referenceDate),
      todayLeaves: todayLeaves,
      draftRequests: draftRequests,
    );
  }

  @override
  Future<String> submitDecision({
    required int requestId,
    required LeaveDecision decision,
  }) async {
    final action = decision == LeaveDecision.approve ? 'approve' : 'reject';
    final res = await ApiClient.patch<Map<String, dynamic>>(
      '/api/v1/leave-requests/$requestId/$action',
    );

    if (!res.success) {
      if (res.statusCode == 409 ||
          res.code == 'LEAVE_REQUEST_ALREADY_REVIEWED') {
        throw const LeaveReviewException(
          'Pengajuan ini sudah direspons',
          isAlreadyResponded: true,
        );
      }
      throw LeaveReviewException(res.bestErrorMessage);
    }

    if (pendingCountNotifier.value > 0) {
      pendingCountNotifier.value = pendingCountNotifier.value - 1;
    }

    if (res.message.trim().isNotEmpty) {
      return res.message.trim();
    }
    return decision == LeaveDecision.approve
        ? 'Pengajuan izin/sakit berhasil disetujui.'
        : 'Pengajuan izin/sakit berhasil ditolak.';
  }
}

// =============================================================================
// F5.6 — Status Pengajuan Saya (Siswa) (HTTP)
// =============================================================================

class HttpMyLeaveStatusApiService implements MyLeaveStatusApiService {
  HttpMyLeaveStatusApiService();

  static final HttpMyLeaveStatusApiService shared =
      HttpMyLeaveStatusApiService();

  final Map<int, String> _attachmentUrlById = {};

  @override
  Future<List<MyLeaveSubmissionItem>> getMySubmissions() async {
    final res = await ApiClient.get<Map<String, dynamic>>(
      '/api/v1/leave-requests',
      queryParams: {'page': '1', 'limit': '100'},
    );

    if (!res.success || res.data == null) {
      throw MyLeaveStatusException(res.bestErrorMessage);
    }

    final rawItems = (res.data!['items'] as List<dynamic>?) ?? const [];
    return rawItems.whereType<Map<String, dynamic>>().map((json) {
      final id = (json['id'] as num?)?.toInt() ?? 0;
      final rawType = json['type']?.toString().toLowerCase() ?? 'izin';
      final type = rawType == 'sakit'
          ? MyLeaveSubmissionType.sakit
          : MyLeaveSubmissionType.izin;
      final rawStatus = json['status']?.toString().toLowerCase() ?? 'draft';
      final status = rawStatus == 'disetujui'
          ? MyLeaveSubmissionStatus.approved
          : (rawStatus == 'ditolak'
              ? MyLeaveSubmissionStatus.rejected
              : MyLeaveSubmissionStatus.draft);

      final date = _parseApiDateOnly(json['date']?.toString());
      final createdRaw = json['created_at']?.toString();
      final createdAt =
          createdRaw != null ? (DateTime.tryParse(createdRaw)?.toLocal() ?? date) : date;
      final hh = createdAt.hour.toString().padLeft(2, '0');
      final mm = createdAt.minute.toString().padLeft(2, '0');

      final reason = json['reason']?.toString().trim() ?? '-';
      final cls = json['class'] as Map<String, dynamic>?;
      final className = cls?['name']?.toString() ?? 'Kelas';
      final evidenceUrl = json['evidence_file_url']?.toString().trim() ?? '';
      if (id > 0 && evidenceUrl.isNotEmpty) {
        _attachmentUrlById[id] = evidenceUrl;
      }

      final attachments = evidenceUrl.isEmpty
          ? const <MyLeaveAttachment>[]
          : [
              MyLeaveAttachment(
                fileName: _fileNameFromUrl(evidenceUrl),
                format: _fileFormatFromName(_fileNameFromUrl(evidenceUrl)),
                sizeLabel: 'Terlampir',
              ),
            ];

      return MyLeaveSubmissionItem(
        id: id,
        type: type,
        titleOverride: type.detailTitle,
        submittedAtLabel: '${_formatIndoShortDate(createdAt)}, $hh:$mm WIB',
        submittedDateLine: _formatIndoLongDate(createdAt),
        submittedTimeLine: '($hh:$mm WIB)',
        dateRangeFullLabel: _formatIndoLongDate(date),
        dateRangeCompactLabel: _formatIndoShortDate(date),
        durationDays: 1,
        reason: reason,
        shortReason: reason.length > 60 ? '${reason.substring(0, 57)}...' : reason,
        reviewerName: 'Wali Kelas $className',
        status: status,
        attachments: attachments,
      );
    }).toList();
  }

  @override
  Future<String> downloadReceipt(MyLeaveSubmissionItem item) async {
    final url = _attachmentUrlById[item.id] ?? '';
    if (url.startsWith('/')) {
      final res = await ApiClient.download(url);
      if (!res.isSuccess) {
        throw MyLeaveStatusException(
          res.error?.bestErrorMessage ?? 'Gagal mengunduh tanda bukti.',
        );
      }
    }
    return 'Tanda bukti pengajuan #${item.id} (${item.titleOverride}) berhasil diunduh.';
  }
}
