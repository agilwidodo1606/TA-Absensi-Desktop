import 'package:flutter/material.dart';

import 'api_client.dart';

enum ScheduleDotColor {
  blue,
  red,
  grey,
}

extension ScheduleDotColorX on ScheduleDotColor {
  Color get color {
    switch (this) {
      case ScheduleDotColor.blue:
        return const Color(0xFF2563EB);
      case ScheduleDotColor.red:
        return const Color(0xFFDC2626);
      case ScheduleDotColor.grey:
        return const Color(0xFF9CA3AF);
    }
  }
}

enum ScheduleType {
  kegiatan,
  reguler,
}

extension ScheduleTypeX on ScheduleType {
  String get label {
    switch (this) {
      case ScheduleType.kegiatan:
        return 'KEGIATAN';
      case ScheduleType.reguler:
        return 'PELAJARAN';
    }
  }

  Color get backgroundColor {
    switch (this) {
      case ScheduleType.kegiatan:
        return const Color(0xFFF3E8FF);
      case ScheduleType.reguler:
        return const Color(0xFFEFF6FF);
    }
  }

  Color get textColor {
    switch (this) {
      case ScheduleType.kegiatan:
        return const Color(0xFF7C3AED);
      case ScheduleType.reguler:
        return const Color(0xFF2563EB);
    }
  }
}

class ScheduleItem {
  final String id;
  final DateTime date;
  final String dayAndDate;
  final String timeRange;
  final String subjectName;
  final String subjectCodeAndNote;
  final String teacherName;
  final String room;
  final ScheduleType type;
  final ScheduleDotColor dotColor;
  final bool isActiveSession;
  final String className;
  final String dayName;
  final String roomType;
  final String allocationStatus;
  final bool hasRelatedData; // True = sudah ada data absensi/jurnal terkait (tidak boleh dihapus)
  final String? originalSubjectName; // Nama mapel awal sebelum diubah ke kegiatan

  const ScheduleItem({
    required this.id,
    required this.date,
    required this.dayAndDate,
    required this.timeRange,
    required this.subjectName,
    required this.subjectCodeAndNote,
    required this.teacherName,
    required this.room,
    required this.type,
    this.dotColor = ScheduleDotColor.grey,
    this.isActiveSession = false,
    this.className = 'Kelas X-A (MIPA)',
    this.dayName = 'Senin',
    this.roomType = 'Kelas',
    this.allocationStatus = 'Terjadwal',
    this.hasRelatedData = false,
    this.originalSubjectName,
  });

  ScheduleItem copyWith({
    String? id,
    DateTime? date,
    String? dayAndDate,
    String? timeRange,
    String? subjectName,
    String? subjectCodeAndNote,
    String? teacherName,
    String? room,
    ScheduleType? type,
    ScheduleDotColor? dotColor,
    bool? isActiveSession,
    String? className,
    String? dayName,
    String? roomType,
    String? allocationStatus,
    bool? hasRelatedData,
    String? originalSubjectName,
  }) {
    return ScheduleItem(
      id: id ?? this.id,
      date: date ?? this.date,
      dayAndDate: dayAndDate ?? this.dayAndDate,
      timeRange: timeRange ?? this.timeRange,
      subjectName: subjectName ?? this.subjectName,
      subjectCodeAndNote: subjectCodeAndNote ?? this.subjectCodeAndNote,
      teacherName: teacherName ?? this.teacherName,
      room: room ?? this.room,
      type: type ?? this.type,
      dotColor: dotColor ?? this.dotColor,
      isActiveSession: isActiveSession ?? this.isActiveSession,
      className: className ?? this.className,
      dayName: dayName ?? this.dayName,
      roomType: roomType ?? this.roomType,
      allocationStatus: allocationStatus ?? this.allocationStatus,
      hasRelatedData: hasRelatedData ?? this.hasRelatedData,
      originalSubjectName: originalSubjectName ?? this.originalSubjectName,
    );
  }

  /// Konversi dari JSON DTO backend Go (/api/v1/schedules)
  factory ScheduleItem.fromBackendJson(Map<String, dynamic> json) {
    final rawDate = json['date']?.toString() ?? '';
    final parsedDate = DateTime.tryParse(rawDate) ?? DateTime.now();

    final startTime = json['start_time']?.toString() ?? '07.00';
    final endTime = json['end_time']?.toString() ?? '08.30';
    final timeRange = '$startTime - $endTime';

    final isKegiatan = json['type'] == 'kegiatan';
    final actName = json['activity_name']?.toString();

    final subjectMap = json['subject'] is Map<String, dynamic>
        ? json['subject'] as Map<String, dynamic>
        : null;
    final classMap = json['class'] is Map<String, dynamic>
        ? json['class'] as Map<String, dynamic>
        : null;
    final teacherMap = json['teacher'] is Map<String, dynamic>
        ? json['teacher'] as Map<String, dynamic>
        : null;

    final subjectName = isKegiatan
        ? (actName ?? 'Kegiatan Sekolah')
        : (subjectMap?['name']?.toString() ?? 'Mata Pelajaran');

    final subjectCode = subjectMap?['code']?.toString() ?? '';
    final className = classMap?['name']?.toString() ?? 'Kelas';
    final teacherName = teacherMap?['name']?.toString() ?? 'Guru Pengampu';

    final String? originalSubject =
        isKegiatan && subjectMap != null ? subjectMap['name']?.toString() : null;

    return ScheduleItem(
      id: json['id']?.toString() ?? '',
      date: parsedDate,
      dayAndDate: DummyScheduleService.formatDayAndDate(parsedDate),
      timeRange: timeRange,
      subjectName: subjectName,
      subjectCodeAndNote: subjectCode,
      teacherName: teacherName,
      room: 'Ruang Kelas',
      type: isKegiatan ? ScheduleType.kegiatan : ScheduleType.reguler,
      className: className,
      dayName: DummyScheduleService.formatFullDayName(parsedDate.weekday),
      originalSubjectName: originalSubject,
      allocationStatus: 'Terjadwal',
      hasRelatedData: false,
    );
  }
}

class ScheduleQueryResult {
  final List<ScheduleItem> items;
  final int total;
  final int page;
  final int limit;
  final int totalPages;

  const ScheduleQueryResult({
    required this.items,
    required this.total,
    required this.page,
    required this.limit,
    required this.totalPages,
  });
}

class DummyScheduleService {
  DummyScheduleService._();
  static final DummyScheduleService shared = DummyScheduleService._();

  final List<ScheduleItem> _schedules = [
    // --- Minggu Berjalan 1 (12 - 16 Okt 2026) ---
    ScheduleItem(
      id: 'SCH-01',
      date: DateTime(2026, 10, 12),
      dayAndDate: 'Sen, 12 Okt 2026',
      timeRange: '07.00 - 08.00',
      subjectName: 'Upacara Bendera & Pembinaan',
      subjectCodeAndNote: 'KOD-UPC-01',
      teacherName: 'Wali Kelas X-A & Pembina OSIS',
      room: 'Lapangan Utama',
      type: ScheduleType.kegiatan,
      dotColor: ScheduleDotColor.blue,
      isActiveSession: false,
      className: 'Kelas X-A (MIPA)',
      dayName: 'Senin',
      roomType: 'Lapangan',
      allocationStatus: 'Selesai',
      hasRelatedData: true, // Ada presensi kegiatan -> tidak bisa dihapus
    ),
    ScheduleItem(
      id: 'SCH-02',
      date: DateTime(2026, 10, 13),
      dayAndDate: 'Sel, 13 Okt 2026',
      timeRange: '08.45 - 10.15',
      subjectName: 'Matematika Wajib',
      subjectCodeAndNote: 'MAT-101 • Kurikulum Merdeka',
      teacherName: 'Drs. Bambang Sutrisno, M.Pd.',
      room: 'Lab Komputer 1',
      type: ScheduleType.reguler,
      dotColor: ScheduleDotColor.red,
      isActiveSession: true, // Sesi aktif berjalan
      className: 'Kelas X-A (MIPA)',
      dayName: 'Selasa',
      roomType: 'Lab',
      allocationStatus: 'Sedang Berlangsung',
      hasRelatedData: true, // Sedang ada absensi berjalan -> tidak bisa dihapus
    ),
    ScheduleItem(
      id: 'SCH-03',
      date: DateTime(2026, 10, 13),
      dayAndDate: 'Sel, 13 Okt 2026',
      timeRange: '10.30 - 12.00',
      subjectName: 'Fisika Dasar',
      subjectCodeAndNote: 'FIS-102 • Fase E Eksperimen',
      teacherName: 'Siti Rahmawati, S.Si., M.Sc.',
      room: 'Lab Fisika Gedung B',
      type: ScheduleType.reguler,
      dotColor: ScheduleDotColor.blue,
      isActiveSession: false,
      className: 'Kelas X-A (MIPA)',
      dayName: 'Selasa',
      roomType: 'Lab',
      allocationStatus: 'Terjadwal',
      hasRelatedData: false, // Belum ada data terkait -> boleh dihapus oleh Admin
    ),
    ScheduleItem(
      id: 'SCH-04',
      date: DateTime(2026, 10, 14),
      dayAndDate: 'Rab, 14 Okt 2026',
      timeRange: '07.15 - 08.45',
      subjectName: 'Kimia Terapan',
      subjectCodeAndNote: 'KIM-104 • Praktik Kimia',
      teacherName: 'Ahmad Fauzi, M.Pd.',
      room: 'Lab Kimia Terpadu',
      type: ScheduleType.reguler,
      dotColor: ScheduleDotColor.grey,
      isActiveSession: false,
      className: 'Kelas X-A (MIPA)',
      dayName: 'Rabu',
      roomType: 'Lab',
      allocationStatus: 'Terjadwal',
      hasRelatedData: false, // Belum ada data terkait -> boleh dihapus oleh Admin
    ),
    ScheduleItem(
      id: 'SCH-05',
      date: DateTime(2026, 10, 15),
      dayAndDate: 'Kam, 15 Okt 2026',
      timeRange: '09.00 - 10.30',
      subjectName: 'Bahasa Indonesia',
      subjectCodeAndNote: 'BIN-101 • Literasi & Karya Tulis',
      teacherName: 'Dewi Sartika, S.Pd.',
      room: 'Ruang Teori X-A',
      type: ScheduleType.reguler,
      dotColor: ScheduleDotColor.grey,
      isActiveSession: false,
      className: 'Kelas X-A (MIPA)',
      dayName: 'Kamis',
      roomType: 'Kelas',
      allocationStatus: 'Terjadwal',
      hasRelatedData: false, // Belum ada data terkait -> boleh dihapus
    ),
    ScheduleItem(
      id: 'SCH-06',
      date: DateTime(2026, 10, 16),
      dayAndDate: 'Jum, 16 Okt 2026',
      timeRange: '07.15 - 09.30',
      subjectName: 'Biologi Keanekaragaman Hayati',
      subjectCodeAndNote: 'BIO-103 • Siklus Sel',
      teacherName: 'Dr. Hendra Gunawan',
      room: 'Lab Biologi Lantai 2',
      type: ScheduleType.reguler,
      dotColor: ScheduleDotColor.grey,
      isActiveSession: false,
      className: 'Kelas X-A (MIPA)',
      dayName: 'Jumat',
      roomType: 'Lab',
      allocationStatus: 'Terjadwal',
      hasRelatedData: false, // Belum ada data terkait -> boleh dihapus
    ),

    // --- Minggu Berjalan 2 (19 - 23 Okt 2026) ---
    ScheduleItem(
      id: 'SCH-07',
      date: DateTime(2026, 10, 19),
      dayAndDate: 'Sen, 19 Okt 2026',
      timeRange: '08.15 - 09.45',
      subjectName: 'Bahasa Inggris Lanjutan',
      subjectCodeAndNote: 'ENG-101 • Academic Communication',
      teacherName: 'Sarah Jenkins, M.Ed.',
      room: 'Lab Bahasa 2',
      type: ScheduleType.reguler,
      dotColor: ScheduleDotColor.grey,
      isActiveSession: false,
      className: 'Kelas X-B (MIPA)',
      dayName: 'Senin',
      roomType: 'Lab',
      allocationStatus: 'Terjadwal',
      hasRelatedData: false,
    ),
    ScheduleItem(
      id: 'SCH-08',
      date: DateTime(2026, 10, 19),
      dayAndDate: 'Sen, 19 Okt 2026',
      timeRange: '10.15 - 11.45',
      subjectName: 'Pendidikan Pancasila',
      subjectCodeAndNote: 'PPN-101 • Kewarganegaraan Digital',
      teacherName: 'Dra. Endang Purwanti',
      room: 'Ruang Teori X-B',
      type: ScheduleType.reguler,
      dotColor: ScheduleDotColor.grey,
      isActiveSession: false,
      className: 'Kelas X-B (MIPA)',
      dayName: 'Senin',
      roomType: 'Kelas',
      allocationStatus: 'Terjadwal',
      hasRelatedData: false,
    ),
    ScheduleItem(
      id: 'SCH-09',
      date: DateTime(2026, 10, 20),
      dayAndDate: 'Sel, 20 Okt 2026',
      timeRange: '07.15 - 08.45',
      subjectName: 'Informatika & Pemrograman',
      subjectCodeAndNote: 'INF-101 • Algoritma Dasar',
      teacherName: 'Budi Santoso, S.Kom',
      room: 'Lab Komputer 2',
      type: ScheduleType.reguler,
      dotColor: ScheduleDotColor.grey,
      isActiveSession: false,
      className: 'Kelas XI-A (MIPA)',
      dayName: 'Selasa',
      roomType: 'Lab',
      allocationStatus: 'Terjadwal',
      hasRelatedData: false,
    ),
    ScheduleItem(
      id: 'SCH-10',
      date: DateTime(2026, 10, 21),
      dayAndDate: 'Rab, 21 Okt 2026',
      timeRange: '09.00 - 10.30',
      subjectName: 'Sejarah Indonesia',
      subjectCodeAndNote: 'SEJ-101 • Peradaban Nusantara',
      teacherName: 'Bambang Irawan, M.Hum.',
      room: 'Ruang Teori XI-A',
      type: ScheduleType.reguler,
      dotColor: ScheduleDotColor.grey,
      isActiveSession: false,
      className: 'Kelas XI-A (MIPA)',
      dayName: 'Rabu',
      roomType: 'Kelas',
      allocationStatus: 'Terjadwal',
      hasRelatedData: false,
    ),
    ScheduleItem(
      id: 'SCH-11',
      date: DateTime(2026, 10, 22),
      dayAndDate: 'Kam, 22 Okt 2026',
      timeRange: '07.15 - 08.45',
      subjectName: 'Pendidikan Jasmani & Olahraga',
      subjectCodeAndNote: 'PJO-101 • Kebugaran Atletik',
      teacherName: 'Agus Salim, S.Pd.',
      room: 'Lapangan Basket / Hall',
      type: ScheduleType.kegiatan,
      dotColor: ScheduleDotColor.grey,
      isActiveSession: false,
      className: 'Kelas XII-A (MIPA)',
      dayName: 'Kamis',
      roomType: 'Lapangan',
      allocationStatus: 'Terjadwal',
      hasRelatedData: false,
    ),
    ScheduleItem(
      id: 'SCH-12',
      date: DateTime(2026, 10, 23),
      dayAndDate: 'Jum, 23 Okt 2026',
      timeRange: '08.00 - 09.30',
      subjectName: 'Seni Budaya & Keterampilan',
      subjectCodeAndNote: 'SNB-101 • Eksplorasi Seni Rupa',
      teacherName: 'Ratna Kusuma, S.Sn.',
      room: 'Studio Seni Budaya',
      type: ScheduleType.reguler,
      dotColor: ScheduleDotColor.grey,
      isActiveSession: false,
      className: 'Kelas XII-A (MIPA)',
      dayName: 'Jumat',
      roomType: 'Lab',
      allocationStatus: 'Terjadwal',
      hasRelatedData: false,
    ),
  ];

  List<ScheduleItem> get schedules => List.unmodifiable(_schedules);

  List<String> get classOptions => [
        'Semua Kelas',
        'Kelas X-A (MIPA)',
        'Kelas X-B (MIPA)',
        'Kelas XI-A (MIPA)',
        'Kelas XII-A (MIPA)',
      ];

  List<String> get teacherOptions => [
        'Semua Guru',
        'Drs. Bambang Sutrisno, M.Pd.',
        'Siti Rahmawati, S.Si., M.Sc.',
        'Ahmad Fauzi, M.Pd.',
        'Dewi Sartika, S.Pd.',
        'Dr. Hendra Gunawan',
        'Sarah Jenkins, M.Ed.',
        'Dra. Endang Purwanti',
        'Budi Santoso, S.Kom',
        'Bambang Irawan, M.Hum.',
        'Agus Salim, S.Pd.',
        'Ratna Kusuma, S.Sn.',
        'Wali Kelas X-A & Pembina OSIS',
      ];

  List<String> get typeOptions => [
        'Semua',
        'Pelajaran',
        'Kegiatan',
      ];

  ScheduleQueryResult querySchedulesPRD({
    DateTime? startDate,
    DateTime? endDate,
    String? className,
    String? teacherName,
    String? typeFilter,
    int page = 1,
    int limit = 6,
  }) {
    List<ScheduleItem> filtered = List.from(_schedules);

    // Filter Rentang Tanggal
    if (startDate != null && endDate != null) {
      final start = DateTime(startDate.year, startDate.month, startDate.day);
      final end =
          DateTime(endDate.year, endDate.month, endDate.day, 23, 59, 59);
      filtered = filtered.where((s) {
        return s.date.isAfter(start.subtract(const Duration(seconds: 1))) &&
            s.date.isBefore(end.add(const Duration(seconds: 1)));
      }).toList();
    }

    // Filter Kelas
    if (className != null && className != 'Semua Kelas') {
      filtered = filtered.where((s) => s.className == className).toList();
    }

    // Filter Guru
    if (teacherName != null && teacherName != 'Semua Guru') {
      filtered = filtered.where((s) => s.teacherName == teacherName).toList();
    }

    // Filter Tipe: Semua / Pelajaran / Kegiatan
    if (typeFilter != null && typeFilter != 'Semua') {
      if (typeFilter == 'Pelajaran') {
        filtered = filtered
            .where((s) => s.type == ScheduleType.reguler)
            .toList();
      } else if (typeFilter == 'Kegiatan') {
        filtered = filtered
            .where((s) => s.type == ScheduleType.kegiatan)
            .toList();
      }
    }

    final total = filtered.length;
    final totalPages = (total / limit).ceil().clamp(1, 999);
    final currentPage = page.clamp(1, totalPages);
    final startIndex = (currentPage - 1) * limit;
    final endIndex = (startIndex + limit).clamp(0, total);

    final pagedItems = startIndex < total
        ? filtered.sublist(startIndex, endIndex)
        : <ScheduleItem>[];

    return ScheduleQueryResult(
      items: pagedItems,
      total: total,
      page: currentPage,
      limit: limit,
      totalPages: totalPages,
    );
  }

  ScheduleItem? findById(String id) {
    for (final s in _schedules) {
      if (s.id == id) return s;
    }
    return null;
  }

  void convertToActivity(String id, String activityName) {
    final index = _schedules.indexWhere((s) => s.id == id);
    if (index != -1) {
      final current = _schedules[index];
      _schedules[index] = current.copyWith(
        type: ScheduleType.kegiatan,
        originalSubjectName: current.originalSubjectName ?? current.subjectName,
        subjectName: activityName,
      );
    }
  }

  void revertToLesson(String id) {
    final index = _schedules.indexWhere((s) => s.id == id);
    if (index != -1) {
      final current = _schedules[index];
      _schedules[index] = current.copyWith(
        type: ScheduleType.reguler,
        subjectName: current.originalSubjectName ?? current.subjectName,
      );
    }
  }

  void toggleScheduleType(String id) {
    final index = _schedules.indexWhere((s) => s.id == id);
    if (index != -1) {
      final current = _schedules[index];
      final newType = current.type == ScheduleType.reguler
          ? ScheduleType.kegiatan
          : ScheduleType.reguler;
      _schedules[index] = current.copyWith(type: newType);
    }
  }

  void deleteSchedule(String id) {
    _schedules.removeWhere((s) => s.id == id);
  }

  static String formatDayAndDate(DateTime date) {
    const days = ['Sen', 'Sel', 'Rab', 'Kam', 'Jum', 'Sab', 'Min'];
    const months = [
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
      'Des'
    ];
    final dayStr = days[(date.weekday - 1).clamp(0, 6)];
    final monthStr = months[(date.month - 1).clamp(0, 11)];
    return '$dayStr, ${date.day} $monthStr ${date.year}';
  }

  static String formatFullDayName(int weekday) {
    const days = [
      'Senin',
      'Selasa',
      'Rabu',
      'Kamis',
      'Jumat',
      'Sabtu',
      'Minggu'
    ];
    return days[(weekday - 1).clamp(0, 6)];
  }

  static int? parseTimeToMinutes(String timeStr) {
    final clean = timeStr.replaceAll(':', '.').trim();
    final parts = clean.split('.');
    if (parts.length != 2) return null;
    final h = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    if (h == null || m == null) return null;
    return h * 60 + m;
  }

  /// Memeriksa apakah ada jadwal bentrok pada tanggal, jam alokasi, dan kelas atau guru yang sama.
  ScheduleItem? findSlotConflict({
    required String currentId,
    required DateTime date,
    required String startTime,
    required String endTime,
    required String className,
    required String teacherName,
  }) {
    final startMin = parseTimeToMinutes(startTime);
    final endMin = parseTimeToMinutes(endTime);
    if (startMin == null || endMin == null || startMin >= endMin) return null;

    for (final s in _schedules) {
      if (s.id == currentId) continue;

      // Cek apakah tanggal sama
      final sameDate = s.date.year == date.year &&
          s.date.month == date.month &&
          s.date.day == date.day;
      if (!sameDate) continue;

      // Cek apakah jam bertabrakan (overlap)
      final sParts = s.timeRange.split('-');
      if (sParts.length < 2) continue;
      final sStart = parseTimeToMinutes(sParts[0].trim());
      final sEnd = parseTimeToMinutes(sParts[1].trim());
      if (sStart == null || sEnd == null) continue;

      // Overlap formula: max(start1, start2) < min(end1, end2)
      final overlaps = (startMin < sEnd) && (endMin > sStart);
      if (overlaps) {
        // Bentrok jika kelas sama ATAU guru sama
        if (s.className == className || s.teacherName == teacherName) {
          return s;
        }
      }
    }
    return null;
  }

  void updateSchedule(ScheduleItem updated) {
    final index = _schedules.indexWhere((s) => s.id == updated.id);
    if (index != -1) {
      final hasDay = updated.dayAndDate.contains(',');
      final fixed = hasDay
          ? updated
          : updated.copyWith(
              dayAndDate: formatDayAndDate(updated.date),
              dayName: formatFullDayName(updated.date.weekday),
            );
      _schedules[index] = fixed;
    }
  }

  void addSchedule(ScheduleItem newSchedule) {
    _schedules.insert(0, newSchedule);
  }

  void addSchedules(List<ScheduleItem> newItems) {
    _schedules.insertAll(0, newItems);
  }

  // =========================================================================
  // INTEGRASI API BACKEND (Go + Gin)
  // =========================================================================

  /// Sinkronisasi daftar jadwal dari API Backend (/api/v1/schedules)
  Future<bool> fetchFromBackend({
    String? dateFrom,
    String? dateTo,
    int page = 1,
    int limit = 50,
  }) async {
    try {
      final isUp = await ApiClient.isBackendAvailable();
      if (!isUp) return false;

      final params = <String, String>{
        'page': page.toString(),
        'limit': limit.toString(),
      };
      if (dateFrom != null) params['date_from'] = dateFrom;
      if (dateTo != null) params['date_to'] = dateTo;

      final res = await ApiClient.get<Map<String, dynamic>>(
        '/api/v1/schedules',
        queryParams: params,
      );

      if (res.success && res.data != null) {
        final itemsRaw = res.data!['items'];
        if (itemsRaw is List) {
          final fetched = itemsRaw
              .whereType<Map<String, dynamic>>()
              .map((j) => ScheduleItem.fromBackendJson(j))
              .toList();

          if (fetched.isNotEmpty) {
            _schedules.clear();
            _schedules.addAll(fetched);
            return true;
          }
        }
      }
      return false;
    } catch (e) {
      debugPrint('[fetchFromBackend Error] $e');
      return false;
    }
  }

  /// Update Jadwal di Backend (PATCH /api/v1/schedules/:id)
  Future<bool> updateScheduleOnBackend(ScheduleItem updated) async {
    updateSchedule(updated); // Update cache lokal
    try {
      final isUp = await ApiClient.isBackendAvailable();
      if (!isUp) return true;

      final parts = updated.timeRange.split('-');
      final start = parts.isNotEmpty ? parts[0].trim().replaceAll('.', ':') : '07:00';
      final end = parts.length > 1 ? parts[1].trim().replaceAll('.', ':') : '08:30';
      final dateStr =
          "${updated.date.year.toString().padLeft(4, '0')}-${updated.date.month.toString().padLeft(2, '0')}-${updated.date.day.toString().padLeft(2, '0')}";

      final res = await ApiClient.patch(
        '/api/v1/schedules/${updated.id}',
        body: {
          'date': dateStr,
          'start_time': start,
          'end_time': end,
          'updated_at': DateTime.now().toUtc().toIso8601String(),
        },
      );
      return res.success;
    } catch (_) {
      return false;
    }
  }

  /// Ubah ke Kegiatan Sekolah di Backend (PATCH /api/v1/schedules/:id/convert-to-activity)
  Future<bool> convertToActivityOnBackend(String id, String activityName) async {
    final item = findById(id);
    if (item != null) {
      updateSchedule(item.copyWith(
        type: ScheduleType.kegiatan,
        subjectName: activityName,
        originalSubjectName: item.subjectName,
      ));
    }
    try {
      final isUp = await ApiClient.isBackendAvailable();
      if (!isUp) return true;

      final res = await ApiClient.patch(
        '/api/v1/schedules/$id/convert-to-activity',
        body: {
          'activity_name': activityName,
          'updated_at': DateTime.now().toUtc().toIso8601String(),
        },
      );
      return res.success;
    } catch (_) {
      return false;
    }
  }

  /// Kembalikan ke Pelajaran di Backend (PATCH /api/v1/schedules/:id/revert-to-lesson)
  Future<bool> revertToLessonOnBackend(String id) async {
    final item = findById(id);
    if (item != null) {
      updateSchedule(item.copyWith(
        type: ScheduleType.reguler,
        subjectName: item.originalSubjectName ?? 'Mata Pelajaran',
      ));
    }
    try {
      final isUp = await ApiClient.isBackendAvailable();
      if (!isUp) return true;

      final res = await ApiClient.patch(
        '/api/v1/schedules/$id/revert-to-lesson',
        body: {
          'updated_at': DateTime.now().toUtc().toIso8601String(),
        },
      );
      return res.success;
    } catch (_) {
      return false;
    }
  }

  /// Hapus Jadwal di Backend (DELETE /api/v1/schedules/:id)
  Future<bool> deleteScheduleOnBackend(String id) async {
    deleteSchedule(id); // Hapus lokal
    try {
      final isUp = await ApiClient.isBackendAvailable();
      if (!isUp) return true;

      final res = await ApiClient.delete('/api/v1/schedules/$id');
      return res.success;
    } catch (_) {
      return false;
    }
  }

  /// Unduh Template Excel dari Backend (GET /api/v1/schedules/template)
  Future<List<int>?> downloadTemplateOnBackend() async {
    try {
      final isUp = await ApiClient.isBackendAvailable();
      if (!isUp) return null;
      return await ApiClient.downloadBytes('/api/v1/schedules/template');
    } catch (_) {
      return null;
    }
  }

  /// Preview Validasi Import dari Backend (POST /api/v1/schedules/import/preview)
  Future<Map<String, dynamic>?> previewImportOnBackend(
    List<int> fileBytes,
    String filename,
  ) async {
    try {
      final isUp = await ApiClient.isBackendAvailable();
      if (!isUp) return null;

      final res = await ApiClient.uploadFile<Map<String, dynamic>>(
        '/api/v1/schedules/import/preview',
        fieldName: 'file',
        fileBytes: fileBytes,
        filename: filename,
      );
      if (res.success && res.data != null) {
        return res.data;
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  /// Konfirmasi Import Valid ke Backend (POST /api/v1/schedules/import/confirm)
  Future<Map<String, dynamic>?> confirmImportOnBackend(String importToken) async {
    try {
      final isUp = await ApiClient.isBackendAvailable();
      if (!isUp) return null;

      final res = await ApiClient.post<Map<String, dynamic>>(
        '/api/v1/schedules/import/confirm',
        body: {'import_token': importToken},
      );
      if (res.success && res.data != null) {
        return res.data;
      }
      return null;
    } catch (_) {
      return null;
    }
  }
}
