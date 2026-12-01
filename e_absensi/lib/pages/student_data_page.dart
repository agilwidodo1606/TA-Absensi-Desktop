import 'dart:async';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../services/student_service.dart';
import '../widgets/app_sidebar.dart';
import '../widgets/master_data_navigator.dart';
import '../widgets/master_data_top_bar.dart';
import 'access_denied_page.dart';
import 'student_detail_page.dart';
import 'student_form_page.dart';

export '../services/student_service.dart';

/// Halaman Daftar Data Master Siswa (Epic 3 - F3.1) -> GET /students
///
/// Menggabungkan:
/// - Sidebar reusable gaya Gema (`AppSidebar` dengan menu `Data Siswa` aktif)
/// - Konten utama sesuai desain Figma Data Master Siswa (F3.1)
/// - Seluruh aturan bisnis, hak akses role, validasi, dan skenario Epic 3 F3.1
class StudentDataPage extends StatefulWidget {
  final StudentApiService apiService;
  final List<ClassOptionItem> classOptions;
  final StudentUserRole currentRole;
  final String currentUserName;
  final String academicYearLabel;
  final int? assignedClassIdForWaliKelas;
  final bool enableRoleSwitcher;
  final ValueChanged<String>? onSidebarNavigate;

  const StudentDataPage({
    super.key,
    required this.apiService,
    required this.classOptions,
    this.currentRole = StudentUserRole.admin,
    this.currentUserName = 'Budi Santoso, S.Kom',
    this.academicYearLabel = '2026/2027 · Semester 1',
    this.assignedClassIdForWaliKelas = 1,
    this.enableRoleSwitcher = true,
    this.onSidebarNavigate,
  });

  @override
  State<StudentDataPage> createState() => _StudentDataPageState();
}

class _StudentDataPageState extends State<StudentDataPage>
    with SingleTickerProviderStateMixin {
  static const Color _pageBg = Color(0xFFF5F6FA);
  static const Color _borderColor = Color(0xFFE5E7EB);
  static const Color _textDark = Color(0xFF1E1B2E);
  static const Color _textMuted = Color(0xFF6B7280);
  static const Color _textSubtle = Color(0xFF9CA3AF);
  static const Color _primaryBlue = Color(0xFF1D5CE5);
  static const Color _tableHeaderBg = Color(0xFFC4C8D0);

  final TextEditingController _searchController = TextEditingController();
  late final AnimationController _shimmerController;
  Timer? _debounceTimer;

  StudentUserRole _activeRole = StudentUserRole.admin;
  List<StudentItem> _students = [];
  int _total = 0;
  int _totalPages = 1;
  int _page = 1;
  final int _limit = 6; // Sesuai Figma: Menampilkan 1–6 per halaman

  int? _selectedClassFilter;
  bool? _selectedStatusFilter; // null = Semua Status, true = Aktif, false = Nonaktif
  bool _isLoading = true;
  String? _errorMessage;

  bool get _canEdit => _activeRole.canEditStudent;
  bool get _hasViewAccess => _activeRole.canViewStudent;

  String get _assignedClassName {
    final targetId = widget.assignedClassIdForWaliKelas;
    if (targetId == null) return 'X IPA 1';
    for (final c in widget.classOptions) {
      if (c.id == targetId) return c.name;
    }
    return 'X IPA 1';
  }

  @override
  void initState() {
    super.initState();
    _activeRole = widget.currentRole;
    _shimmerController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    );

    if (_activeRole == StudentUserRole.waliKelas) {
      _selectedClassFilter = widget.assignedClassIdForWaliKelas;
    }
    _fetchStudents();
  }

  @override
  void didUpdateWidget(covariant StudentDataPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.currentRole != widget.currentRole) {
      _switchRole(widget.currentRole);
    }
  }

  @override
  void dispose() {
    _debounceTimer?.cancel();
    _searchController.dispose();
    _shimmerController.dispose();
    super.dispose();
  }

  void _onSearchChanged(String _) {
    _debounceTimer?.cancel();
    _debounceTimer = Timer(const Duration(milliseconds: 250), () {
      if (mounted) {
        _fetchStudents(targetPage: 1);
      }
    });
  }

  void _switchRole(StudentUserRole role) {
    // PRD Security S1: role tanpa kewenangan (Guru/Siswa Inti/Siswa) -> 403 AccessDeniedPage
    if (!role.canViewStudent) {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => AccessDeniedPage(
            customMessage:
                'Role "${role.badgeLabel}" tidak memiliki izin untuk mengakses modul Data Master Siswa (403 Forbidden).',
            onBackToDashboard: () => Navigator.of(context).pop(),
          ),
        ),
      );
      return;
    }

    setState(() {
      _activeRole = role;
      _selectedClassFilter = role == StudentUserRole.waliKelas
          ? widget.assignedClassIdForWaliKelas
          : null;
      _page = 1;
    });
    _fetchStudents(targetPage: 1);
  }

  Future<void> _fetchStudents({int? targetPage}) async {
    if (!_hasViewAccess) {
      _shimmerController.stop();
      setState(() {
        _isLoading = false;
        _errorMessage =
            '403 — Anda tidak memiliki akses untuk melihat Data Master Siswa.';
      });
      return;
    }

    final nextPage = targetPage ?? _page;
    _shimmerController.repeat(reverse: true);
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      // PRD F3.1: Wali Kelas dibatasi otomatis ke kelas tanggung jawabnya.
      final effectiveClassId = _activeRole == StudentUserRole.waliKelas
          ? widget.assignedClassIdForWaliKelas
          : _selectedClassFilter;

      final res = await widget.apiService.getStudents(
        page: nextPage,
        limit: _limit,
        search: _searchController.text.trim(),
        classId: effectiveClassId,
        isActive: _selectedStatusFilter,
      );

      if (!mounted) return;
      _shimmerController.stop();
      setState(() {
        _students = res.items;
        _total = res.total;
        _totalPages = res.totalPages < 1 ? 1 : res.totalPages;
        _page = nextPage.clamp(1, _totalPages);
        _isLoading = false;
      });
    } on StudentApiException catch (e) {
      if (!mounted) return;
      _shimmerController.stop();
      setState(() {
        _isLoading = false;
        _errorMessage = e.message;
      });
    } catch (_) {
      if (!mounted) return;
      _shimmerController.stop();
      setState(() {
        _isLoading = false;
        _errorMessage = 'Gagal memuat data siswa. Silakan coba lagi.';
      });
    }
  }

  void _resetFilters() {
    _searchController.clear();
    setState(() {
      _selectedClassFilter = _activeRole == StudentUserRole.waliKelas
          ? widget.assignedClassIdForWaliKelas
          : null;
      _selectedStatusFilter = null;
    });
    _fetchStudents(targetPage: 1);
  }

  Future<void> _openDetailStudent(StudentItem student) async {
    // Validasi akses cakupan data (PRD Security S2) sebelum menampilkan detail.
    try {
      final verified = await widget.apiService.getStudentById(
        student.id,
        actorRole: _activeRole,
        assignedClassId: widget.assignedClassIdForWaliKelas,
      );
      if (!mounted) return;

      final updated = await Navigator.push<StudentItem>(
        context,
        MaterialPageRoute(
          builder: (_) => StudentDetailPage(
            student: verified,
            classOptions: widget.classOptions,
            apiService: widget.apiService,
            currentRole: _activeRole,
            currentUserName: widget.currentUserName,
            onSidebarNavigate: _handleSidebarMenu,
          ),
        ),
      );

      if (updated != null && mounted) {
        _fetchStudents();
      }
    } on StudentApiException catch (e) {
      if (!mounted) return;
      if (e.isForbidden) {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => AccessDeniedPage(
              customMessage: e.message,
              onBackToDashboard: () => Navigator.of(context).pop(),
            ),
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              e.message,
              style: GoogleFonts.poppins(fontSize: 12.5),
            ),
            backgroundColor: const Color(0xFFDC2626),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  Future<void> _openEditStudent(StudentItem student) async {
    if (!_canEdit) return;

    final updated = await Navigator.push<StudentItem>(
      context,
      MaterialPageRoute(
        builder: (_) => StudentFormPage(
          student: student,
          classOptions: widget.classOptions,
          apiService: widget.apiService,
          currentRole: _activeRole,
          currentUserName: widget.currentUserName,
          onSidebarNavigate: _handleSidebarMenu,
        ),
      ),
    );

    if (updated != null && mounted) {
      _fetchStudents();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Data siswa "${updated.name}" berhasil diperbarui (STUDENT_UPDATED tercatat).',
            style: GoogleFonts.poppins(fontSize: 12.5),
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  void _handleSidebarMenu(String menu) {
    if (menu == AppSidebar.menuDataSiswa) return;

    if (widget.onSidebarNavigate != null) {
      widget.onSidebarNavigate!(menu);
      return;
    }

    MasterDataNavigator.navigate(
      context,
      menu,
      currentMenu: AppSidebar.menuDataSiswa,
      enableRoleSwitcher: widget.enableRoleSwitcher,
    );
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth >= 960;
        final isMobileCompact = constraints.maxWidth < 760;

        return Scaffold(
          backgroundColor: _pageBg,
          drawer: isWide
              ? null
              : AppSidebarDrawer(
                  selectedMenu: AppSidebar.menuDataSiswa,
                  onSelectMenu: _handleSidebarMenu,
                ),
          body: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (isWide)
                SizedBox(
                  width: AppSidebar.sidebarWidth,
                  child: AppSidebar(
                    selectedMenu: AppSidebar.menuDataSiswa,
                    onSelectMenu: _handleSidebarMenu,
                  ),
                ),
              Expanded(
                child: Column(
                  children: [
                    MasterDataTopBar(
                      isWide: isWide,
                      breadcrumbs: const ['Master Data', 'Data Siswa'],
                      roleBadgeLabel: _activeRole.badgeLabel,
                      userName: widget.currentUserName,
                      userSubtitle: _activeRole.displaySubtitle,
                    ),
                    Expanded(
                      child: SingleChildScrollView(
                        padding: EdgeInsets.symmetric(
                          horizontal: isWide ? 36 : 16,
                          vertical: 22,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Heading + Pill info read-only
                            _buildHeadingSection(isWide),
                            const SizedBox(height: 18),

                            // Bar Hak Akses Aktif (Role Switcher sesuai Figma)
                            if (widget.enableRoleSwitcher) ...[
                              _buildRoleAccessBar(isWide),
                              const SizedBox(height: 16),
                            ],

                            // Kartu Filter (Search, Kelas, Status, Total)
                            _buildFilterCard(isMobileCompact),
                            const SizedBox(height: 18),

                            // Kartu Tabel / Kartu Mobile Read-Only + Pagination
                            _buildStudentDataCard(isWide, isMobileCompact),
                            const SizedBox(height: 32),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildHeadingSection(bool isWide) {
    final titleColumn = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Daftar Siswa',
          style: GoogleFonts.poppins(
            fontSize: 24,
            fontWeight: FontWeight.w700,
            color: _textDark,
            letterSpacing: -0.2,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Kelola data identitas siswa, penempatan kelas, dan pantau status keaktifan siswa secara terpusat.',
          style: GoogleFonts.poppins(fontSize: 13, color: _textMuted),
        ),
      ],
    );

    final readOnlyPill = Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
      decoration: BoxDecoration(
        color: const Color(0xFFC5C9D0),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.info_outline_rounded, size: 16, color: _textDark),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              'Status siswa bersifat read-only pada modul ini',
              style: GoogleFonts.poppins(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: _textDark,
              ),
            ),
          ),
        ],
      ),
    );

    if (isWide) {
      return Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: titleColumn),
          const SizedBox(width: 16),
          readOnlyPill,
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        titleColumn,
        const SizedBox(height: 12),
        readOnlyPill,
      ],
    );
  }

  Widget _buildRoleAccessBar(bool isWide) {
    final description = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(
          Icons.manage_accounts_outlined,
          size: 18,
          color: Color(0xFF2563EB),
        ),
        const SizedBox(width: 8),
        Flexible(
          child: Text.rich(
            TextSpan(
              style: GoogleFonts.poppins(fontSize: 12.5, color: _textMuted),
              children: [
                const TextSpan(
                  text: 'Hak Akses Aktif:  ',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: _textDark,
                  ),
                ),
                TextSpan(
                  text: _activeRole.accessDescription(
                    assignedClassName: _assignedClassName,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );

    final buttons = Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        _buildRoleButton(
          label: 'Admin / Waka Kurikulum',
          isSelected: _activeRole == StudentUserRole.admin ||
              _activeRole == StudentUserRole.wakaKurikulum,
          onTap: () => _switchRole(StudentUserRole.admin),
        ),
        _buildRoleButton(
          label: 'Waka Kesiswaan (Read-Only)',
          isSelected: _activeRole == StudentUserRole.wakaKesiswaan,
          onTap: () => _switchRole(StudentUserRole.wakaKesiswaan),
        ),
        _buildRoleButton(
          label: 'Wali Kelas ($_assignedClassName)',
          isSelected: _activeRole == StudentUserRole.waliKelas,
          onTap: () => _switchRole(StudentUserRole.waliKelas),
        ),
        _buildRoleButton(
          label: 'Guru / Siswa (403)',
          isSelected: false,
          onTap: () => _switchRole(StudentUserRole.guruMapel),
        ),
      ],
    );

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _borderColor),
      ),
      child: isWide
          ? Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(flex: 5, child: description),
                const SizedBox(width: 14),
                Flexible(
                  flex: 6,
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: buttons,
                  ),
                ),
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                description,
                const SizedBox(height: 12),
                buttons,
              ],
            ),
    );
  }

  Widget _buildRoleButton({
    required String label,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: isSelected ? _primaryBlue : Colors.white,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: isSelected ? _primaryBlue : const Color(0xFFD1D5DB),
          ),
        ),
        child: Text(
          label,
          style: GoogleFonts.poppins(
            fontSize: 12,
            fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
            color: isSelected ? Colors.white : _textDark,
          ),
        ),
      ),
    );
  }

  Widget _buildFilterCard(bool isMobileCompact) {
    // PRD F3.1: Wali Kelas tidak menampilkan filter Kelas karena dibatasi kelasnya sendiri.
    final showClassFilter = _activeRole != StudentUserRole.waliKelas;
    final activeClasses = widget.classOptions.where((c) => c.isActive).toList();

    final searchField = Container(
      width: isMobileCompact ? double.infinity : 340,
      height: 42,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: _borderColor),
      ),
      alignment: Alignment.center,
      child: TextField(
        controller: _searchController,
        onChanged: _onSearchChanged,
        textAlignVertical: TextAlignVertical.center,
        style: GoogleFonts.poppins(fontSize: 12.5, color: _textDark),
        decoration: InputDecoration(
          isCollapsed: true,
          contentPadding: const EdgeInsets.only(right: 12),
          hintText: 'Cari nama lengkap atau NISN (sebagian kata)...',
          hintStyle: GoogleFonts.poppins(fontSize: 12.5, color: _textSubtle),
          prefixIcon: const Icon(
            Icons.search_rounded,
            size: 18,
            color: _textMuted,
          ),
          prefixIconConstraints: const BoxConstraints(
            minWidth: 40,
            minHeight: 42,
          ),
          suffixIcon: _searchController.text.isNotEmpty
              ? IconButton(
                  icon: const Icon(
                    Icons.close_rounded,
                    size: 16,
                    color: _textSubtle,
                  ),
                  onPressed: () {
                    _searchController.clear();
                    _fetchStudents(targetPage: 1);
                  },
                )
              : null,
          border: InputBorder.none,
        ),
      ),
    );

    final classDropdown = Container(
      height: 42,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: _borderColor),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<int?>(
          value: _selectedClassFilter,
          icon: const Icon(
            Icons.keyboard_arrow_down_rounded,
            size: 18,
            color: _textDark,
          ),
          style: GoogleFonts.poppins(fontSize: 12.5, color: _textDark),
          items: [
            const DropdownMenuItem<int?>(
              value: null,
              child: Text('Semua Kelas'),
            ),
            ...activeClasses.map(
              (c) => DropdownMenuItem<int?>(
                value: c.id,
                child: Text(c.name),
              ),
            ),
            const DropdownMenuItem<int?>(
              value: StudentApiService.unassignedClassFilterId,
              child: Text('Tanpa Kelas'),
            ),
          ],
          onChanged: (val) {
            setState(() => _selectedClassFilter = val);
            _fetchStudents(targetPage: 1);
          },
        ),
      ),
    );

    final statusDropdown = Container(
      height: 42,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: _borderColor),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<bool?>(
          value: _selectedStatusFilter,
          icon: const Icon(
            Icons.keyboard_arrow_down_rounded,
            size: 18,
            color: _textDark,
          ),
          style: GoogleFonts.poppins(fontSize: 12.5, color: _textDark),
          items: const [
            DropdownMenuItem<bool?>(
              value: null,
              child: Text('Semua Status'),
            ),
            DropdownMenuItem<bool?>(
              value: true,
              child: Text('Aktif'),
            ),
            DropdownMenuItem<bool?>(
              value: false,
              child: Text('Nonaktif'),
            ),
          ],
          onChanged: (val) {
            setState(() => _selectedStatusFilter = val);
            _fetchStudents(targetPage: 1);
          },
        ),
      ),
    );

    final totalLabel = Text(
      'Total: ${_students.length} siswa ditampilkan',
      style: GoogleFonts.poppins(fontSize: 12.5, color: _textMuted),
    );

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _borderColor),
      ),
      child: isMobileCompact
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                searchField,
                const SizedBox(height: 10),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    if (showClassFilter) classDropdown,
                    statusDropdown,
                    totalLabel,
                  ],
                ),
              ],
            )
          : Row(
              children: [
                Flexible(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 340),
                    child: searchField,
                  ),
                ),
                if (showClassFilter) ...[
                  const SizedBox(width: 12),
                  classDropdown,
                ],
                const SizedBox(width: 12),
                statusDropdown,
                const Spacer(),
                totalLabel,
              ],
            ),
    );
  }

  Widget _buildStudentDataCard(bool isWide, bool isMobileCompact) {
    final bool useMobileWaliKelasCards =
        isMobileCompact && _activeRole == StudentUserRole.waliKelas;

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _borderColor),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          if (!useMobileWaliKelasCards) _buildTableHeader(),

          if (_isLoading)
            _buildLoadingSkeleton()
          else if (_errorMessage != null)
            _buildErrorState()
          else if (_students.isEmpty)
            _buildEmptyState()
          else if (useMobileWaliKelasCards)
            _buildMobileWaliKelasCards()
          else
            _buildDesktopTableRows(),

          _buildPaginationFooter(isMobileCompact),
        ],
      ),
    );
  }

  Widget _buildTableHeader() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
      color: _tableHeaderBg,
      child: Row(
        children: [
          Expanded(
            flex: 2,
            child: Text(
              'NISN',
              style: GoogleFonts.poppins(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: _textDark,
              ),
            ),
          ),
          Expanded(
            flex: 3,
            child: Text(
              'Nama Lengkap Siswa',
              style: GoogleFonts.poppins(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: _textDark,
              ),
            ),
          ),
          Expanded(
            flex: 2,
            child: Text(
              'Kelas',
              style: GoogleFonts.poppins(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: _textDark,
              ),
            ),
          ),
          Expanded(
            flex: 2,
            child: Text(
              'Status (Read-Only)',
              style: GoogleFonts.poppins(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: _textDark,
              ),
            ),
          ),
          Expanded(
            flex: 4,
            child: Text(
              'Aksi',
              textAlign: TextAlign.right,
              style: GoogleFonts.poppins(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: _textDark,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDesktopTableRows() {
    return ListView.separated(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: _students.length,
      separatorBuilder: (_, __) => const Divider(
        height: 1,
        thickness: 1,
        color: Color(0xFFF1F5F9),
      ),
      itemBuilder: (context, index) {
        final item = _students[index];
        return Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: () => _openDetailStudent(item),
            hoverColor: const Color(0xFFF8FAFC),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 15),
              child: Row(
                children: [
                  // NISN
                  Expanded(
                    flex: 2,
                    child: Text(
                      item.nisn,
                      style: GoogleFonts.poppins(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        color: _textDark,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),

                  // Nama Lengkap Siswa
                  Expanded(
                    flex: 3,
                    child: Text(
                      item.name,
                      style: GoogleFonts.poppins(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        color: _textDark,
                      ),
                    ),
                  ),

                  // Kelas / Tanpa Kelas pill
                  Expanded(
                    flex: 2,
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: item.isUnassigned
                          ? const StudentUnassignedClassBadge()
                          : Text(
                              item.className!,
                              style: GoogleFonts.poppins(
                                fontSize: 13,
                                color: _textMuted,
                              ),
                            ),
                    ),
                  ),

                  // Status (Read-Only)
                  Expanded(
                    flex: 2,
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: StudentStatusBadge(isActive: item.isActive),
                    ),
                  ),

                  // Aksi: Detail Siswa + Edit Data Siswa (hanya Admin/Waka Kurikulum)
                  Expanded(
                    flex: 4,
                    child: Wrap(
                      alignment: WrapAlignment.end,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        InkWell(
                          borderRadius: BorderRadius.circular(6),
                          onTap: () => _openDetailStudent(item),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 6,
                            ),
                            child: Text(
                              'Detail Siswa',
                              style: GoogleFonts.poppins(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: _primaryBlue,
                              ),
                            ),
                          ),
                        ),
                        if (_canEdit)
                          OutlinedButton(
                            onPressed: () => _openEditStudent(item),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: _textDark,
                              backgroundColor: Colors.white,
                              side: const BorderSide(color: Color(0xFFD1D5DB)),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 9,
                              ),
                              minimumSize: Size.zero,
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                            ),
                            child: Text(
                              'Edit Data Siswa',
                              style: GoogleFonts.poppins(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: _textDark,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  /// Tampilan kartu ringkas khusus Mobile untuk Wali Kelas (PRD KS-41 & F3.1 P3):
  /// tanpa tabel lebar, tanpa filter kelas, tanpa tombol edit.
  Widget _buildMobileWaliKelasCards() {
    return ListView.separated(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.all(14),
      itemCount: _students.length,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        final item = _students[index];
        return InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: () => _openDetailStudent(item),
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFFFAFAFC),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: _borderColor),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        item.name,
                        style: GoogleFonts.poppins(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          color: _textDark,
                        ),
                      ),
                    ),
                    StudentStatusBadge(isActive: item.isActive),
                  ],
                ),
                const SizedBox(height: 6),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'NISN: ${item.nisn}',
                      style: GoogleFonts.poppins(
                        fontSize: 12,
                        color: _textMuted,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    Text(
                      item.className ?? 'Tanpa Kelas',
                      style: GoogleFonts.poppins(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: _textDark,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildLoadingSkeleton() {
    return AnimatedBuilder(
      animation: _shimmerController,
      builder: (context, _) {
        final opacity = 0.4 + (_shimmerController.value * 0.45);
        return Column(
          children: List.generate(6, (_) {
            return Container(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
              decoration: const BoxDecoration(
                border: Border(bottom: BorderSide(color: Color(0xFFF1F5F9))),
              ),
              child: Opacity(
                opacity: opacity,
                child: Row(
                  children: [
                    Expanded(flex: 2, child: _skeletonBar(88)),
                    Expanded(flex: 3, child: _skeletonBar(150)),
                    Expanded(flex: 2, child: _skeletonBar(70)),
                    Expanded(flex: 2, child: _skeletonBar(64)),
                    Expanded(
                      flex: 4,
                      child: Align(
                        alignment: Alignment.centerRight,
                        child: _skeletonBar(120),
                      ),
                    ),
                  ],
                ),
              ),
            );
          }),
        );
      },
    );
  }

  Widget _skeletonBar(double width) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        height: 14,
        width: width,
        decoration: BoxDecoration(
          color: const Color(0xFFE5E7EB),
          borderRadius: BorderRadius.circular(6),
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 48, horizontal: 24),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 68,
              height: 68,
              decoration: BoxDecoration(
                color: const Color(0xFFF3F4F6),
                borderRadius: BorderRadius.circular(34),
              ),
              child: const Icon(
                Icons.search_off_rounded,
                size: 32,
                color: _textSubtle,
              ),
            ),
            const SizedBox(height: 14),
            Text(
              'Data siswa tidak ditemukan',
              style: GoogleFonts.poppins(
                fontSize: 15.5,
                fontWeight: FontWeight.w700,
                color: _textDark,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Coba ubah kata kunci pencarian atau filter yang dipilih.',
              style: GoogleFonts.poppins(fontSize: 13, color: _textMuted),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            OutlinedButton(
              onPressed: _resetFilters,
              style: OutlinedButton.styleFrom(
                side: const BorderSide(color: Color(0xFFD1D5DB)),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              child: Text(
                'Reset Filter',
                style: GoogleFonts.poppins(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: _textDark,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildErrorState() {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 48, horizontal: 24),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                color: const Color(0xFFFEE2E2),
                borderRadius: BorderRadius.circular(32),
              ),
              child: const Icon(
                Icons.error_outline_rounded,
                size: 30,
                color: Color(0xFFDC2626),
              ),
            ),
            const SizedBox(height: 14),
            Text(
              _errorMessage ?? 'Gagal memuat data siswa.',
              style: GoogleFonts.poppins(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: _textDark,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 14),
            ElevatedButton.icon(
              onPressed: () => _fetchStudents(),
              icon: const Icon(Icons.refresh_rounded, size: 16),
              label: Text(
                'Coba Lagi',
                style: GoogleFonts.poppins(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: _primaryBlue,
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPaginationFooter(bool isMobileCompact) {
    final startIdx = _students.isEmpty ? 0 : ((_page - 1) * _limit) + 1;
    final endIdx = _students.isEmpty ? 0 : startIdx + _students.length - 1;

    final infoText = Text(
      'Menampilkan $startIdx–$endIdx dari $_total siswa',
      style: GoogleFonts.poppins(fontSize: 12.5, color: _textMuted),
    );

    final controls = Wrap(
      spacing: 6,
      runSpacing: 6,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        // Sebelumnya
        _buildPaginationTextButton(
          label: 'Sebelumnya',
          enabled: _page > 1 && !_isLoading,
          bgColor: const Color(0xFFAEB5C0),
          onTap: () => _fetchStudents(targetPage: _page - 1),
        ),

        // Nomor halaman sesuai Figma
        ...List.generate(_totalPages, (index) {
          final p = index + 1;
          final isCurrent = p == _page;
          return InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: _isLoading || isCurrent
                ? null
                : () => _fetchStudents(targetPage: p),
            child: Container(
              width: 34,
              height: 34,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: isCurrent ? Colors.black : const Color(0xFF27272A),
                borderRadius: BorderRadius.circular(8),
                border: isCurrent
                    ? Border.all(color: _primaryBlue, width: 1.5)
                    : null,
              ),
              child: Text(
                '$p',
                style: GoogleFonts.poppins(
                  fontSize: 12.5,
                  fontWeight: isCurrent ? FontWeight.w700 : FontWeight.w500,
                  color: Colors.white,
                ),
              ),
            ),
          );
        }),

        // Berikutnya
        _buildPaginationTextButton(
          label: 'Berikutnya',
          enabled: _page < _totalPages && !_isLoading,
          bgColor: const Color(0xFFE5E7EB),
          onTap: () => _fetchStudents(targetPage: _page + 1),
        ),
      ],
    );

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: Color(0xFFF1F5F9))),
      ),
      child: isMobileCompact
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                infoText,
                const SizedBox(height: 10),
                controls,
              ],
            )
          : Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                infoText,
                controls,
              ],
            ),
    );
  }

  Widget _buildPaginationTextButton({
    required String label,
    required bool enabled,
    required Color bgColor,
    required VoidCallback onTap,
  }) {
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: enabled ? onTap : null,
      child: Opacity(
        opacity: enabled ? 1.0 : 0.55,
        child: Container(
          height: 34,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: bgColor,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(
            label,
            style: GoogleFonts.poppins(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: _textDark,
            ),
          ),
        ),
      ),
    );
  }
}
