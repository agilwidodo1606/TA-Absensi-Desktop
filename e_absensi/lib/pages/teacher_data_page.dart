import 'dart:async';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../services/teacher_service.dart';
import '../widgets/app_sidebar.dart';
import '../widgets/master_data_navigator.dart';
import '../widgets/master_data_top_bar.dart';
import 'access_denied_page.dart';
import 'teacher_detail_page.dart';
import 'teacher_form_page.dart';

export '../services/teacher_service.dart';

/// Halaman Daftar Data Master Guru (Epic 3 - F3.2) -> GET /teachers
///
/// Mengikuti:
/// - Sidebar reusable gaya Gema (`AppSidebar` dengan menu `Data Guru` aktif)
/// - Header atas `Data Guru` (`16px` bold) tanpa mini breadcrumb dobel
/// - Konten utama sesuai Figma Data Master Guru + filter Mata Pelajaran (PRD F3.2)
/// - Aturan akses ketat: hanya Admin & Waka Kurikulum (selain itu 403 Forbidden)
class TeacherDataPage extends StatefulWidget {
  final TeacherApiService apiService;
  final List<SubjectOptionItem> subjectOptions;
  final TeacherUserRole currentRole;
  final String currentUserName;

  /// Role switcher hanya diaktifkan untuk pengujian standalone (`teacher_module_main.dart`),
  /// default `false` agar tidak tampil di aplikasi produksi.
  final bool enableRoleSwitcher;
  final ValueChanged<String>? onSidebarNavigate;

  const TeacherDataPage({
    super.key,
    required this.apiService,
    this.subjectOptions = const [],
    this.currentRole = TeacherUserRole.admin,
    this.currentUserName = 'Budi Santoso, S.Kom',
    this.enableRoleSwitcher = false,
    this.onSidebarNavigate,
  });

  @override
  State<TeacherDataPage> createState() => _TeacherDataPageState();
}

class _TeacherDataPageState extends State<TeacherDataPage>
    with SingleTickerProviderStateMixin {
  static const Color _pageBg = Color(0xFFF5F6FA);
  static const Color _borderColor = Color(0xFFE5E7EB);
  static const Color _textDark = Color(0xFF1E1B2E);
  static const Color _textMuted = Color(0xFF6B7280);
  static const Color _textSubtle = Color(0xFF9CA3AF);
  static const Color _primaryBlue = Color(0xFF1D5CE5);
  static const Color _ctaDarkBg = Color(0xFF221C38);
  static const Color _tableHeaderBg = Color(0xFFF3F4F6);

  final TextEditingController _searchController = TextEditingController();
  late final AnimationController _shimmerController;
  Timer? _debounceTimer;

  TeacherUserRole _activeRole = TeacherUserRole.admin;
  List<TeacherItem> _teachers = [];
  List<SubjectOptionItem> _subjectOptions = [];
  int _total = 0;
  int _totalPages = 1;
  int _page = 1;
  final int _limit = 4; // Sesuai Figma: Menampilkan 1–4 per halaman

  int? _selectedSubjectFilter; // null = Semua Mata Pelajaran
  bool _isLoading = true;
  String? _errorMessage;

  bool get _isAuthorized => _activeRole.canAccessTeacherModule;

  @override
  void initState() {
    super.initState();
    _activeRole = widget.currentRole;
    _subjectOptions = List<SubjectOptionItem>.from(widget.subjectOptions);
    _shimmerController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    );
    _loadSubjectOptions();
    _fetchTeachers();
  }

  Future<void> _loadSubjectOptions() async {
    try {
      final live = await widget.apiService.getSubjectOptions();
      if (mounted && live.isNotEmpty) {
        setState(() => _subjectOptions = live);
      }
    } catch (_) {}
  }

  @override
  void didUpdateWidget(covariant TeacherDataPage oldWidget) {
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
    setState(() {});
    _debounceTimer?.cancel();
    _debounceTimer = Timer(const Duration(milliseconds: 250), () {
      if (mounted) {
        _fetchTeachers(targetPage: 1);
      }
    });
  }

  void _switchRole(TeacherUserRole role) {
    // PRD F3.2 Security S1 & S2: semua role selain Admin & Waka Kurikulum ditolak 403
    // termasuk Guru yang mencoba mengakses/mengubah profilnya sendiri.
    if (!role.canAccessTeacherModule) {
      final msg = role == TeacherUserRole.guruMapel
          ? 'Role "Guru Mapel" tidak memiliki akses ke Data Master Guru (termasuk mengubah profil sendiri — 403 Forbidden).'
          : 'Role "${role.badgeLabel}" tidak memiliki izin untuk mengakses modul Data Master Guru (403 Forbidden).';
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => AccessDeniedPage(
            customMessage: msg,
            onBackToDashboard: () => Navigator.of(context).pop(),
          ),
        ),
      );
      return;
    }

    setState(() {
      _activeRole = role;
      _page = 1;
    });
    _fetchTeachers(targetPage: 1);
  }

  Future<void> _fetchTeachers({int? targetPage}) async {
    if (!_isAuthorized) {
      _shimmerController.stop();
      setState(() {
        _isLoading = false;
        _errorMessage =
            '403 — Anda tidak memiliki izin untuk mengakses Data Master Guru.';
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
      final res = await widget.apiService.getTeachers(
        page: nextPage,
        limit: _limit,
        search: _searchController.text.trim(),
        subjectId: _selectedSubjectFilter,
        actorRole: _activeRole,
      );

      if (!mounted) return;
      _shimmerController.stop();
      setState(() {
        _teachers = res.items;
        _total = res.total;
        _totalPages = res.totalPages < 1 ? 1 : res.totalPages;
        _page = nextPage.clamp(1, _totalPages);
        _isLoading = false;
      });
    } on TeacherApiException catch (e) {
      if (!mounted) return;
      _shimmerController.stop();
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
      }
      setState(() {
        _isLoading = false;
        _errorMessage = e.message;
      });
    } catch (_) {
      if (!mounted) return;
      _shimmerController.stop();
      setState(() {
        _isLoading = false;
        _errorMessage = 'Gagal memuat data guru. Coba lagi.';
      });
    }
  }

  void _resetFilters() {
    _searchController.clear();
    setState(() {
      _selectedSubjectFilter = null;
    });
    _fetchTeachers(targetPage: 1);
  }

  Future<List<SubjectOptionItem>> _resolveLatestSubjects() async {
    try {
      final latest = await widget.apiService.getSubjectOptions();
      if (latest.isNotEmpty) return latest;
    } catch (_) {}
    return widget.subjectOptions;
  }

  Future<void> _openCreateTeacher() async {
    if (!_isAuthorized) return;
    final latestSubjects = await _resolveLatestSubjects();
    if (!mounted) return;

    final created = await Navigator.push<TeacherItem>(
      context,
      MaterialPageRoute(
        builder: (_) => TeacherFormPage(
          apiService: widget.apiService,
          subjectOptions: latestSubjects,
          currentRole: _activeRole,
          currentUserName: widget.currentUserName,
          onSidebarNavigate: _handleSidebarMenu,
        ),
      ),
    );

    if (created != null && mounted) {
      _fetchTeachers(targetPage: 1);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Profil guru "${created.name}" berhasil ditambahkan (TEACHER_CREATED tercatat).',
            style: GoogleFonts.poppins(fontSize: 12.5),
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _openDetailTeacher(TeacherItem teacher) async {
    try {
      final verified = await widget.apiService.getTeacherById(
        teacher.id,
        actorRole: _activeRole,
      );
      final latestSubjects = await _resolveLatestSubjects();
      if (!mounted) return;

      final updated = await Navigator.push<TeacherItem>(
        context,
        MaterialPageRoute(
          builder: (_) => TeacherDetailPage(
            teacher: verified,
            subjectOptions: latestSubjects,
            apiService: widget.apiService,
            currentRole: _activeRole,
            currentUserName: widget.currentUserName,
            onSidebarNavigate: _handleSidebarMenu,
          ),
        ),
      );

      if (updated != null && mounted) {
        _fetchTeachers();
      }
    } on TeacherApiException catch (e) {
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

  Future<void> _openEditTeacher(TeacherItem teacher) async {
    if (!_isAuthorized) return;
    final latestSubjects = await _resolveLatestSubjects();
    if (!mounted) return;

    final updated = await Navigator.push<TeacherItem>(
      context,
      MaterialPageRoute(
        builder: (_) => TeacherFormPage(
          teacher: teacher,
          apiService: widget.apiService,
          subjectOptions: latestSubjects,
          currentRole: _activeRole,
          currentUserName: widget.currentUserName,
          onSidebarNavigate: _handleSidebarMenu,
        ),
      ),
    );

    if (updated != null && mounted) {
      _fetchTeachers();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Data guru "${updated.name}" berhasil diperbarui (TEACHER_UPDATED tercatat).',
            style: GoogleFonts.poppins(fontSize: 12.5),
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  void _handleSidebarMenu(String menu) {
    if (menu == AppSidebar.menuDataGuru) return;

    if (widget.onSidebarNavigate != null) {
      widget.onSidebarNavigate!(menu);
      return;
    }

    MasterDataNavigator.navigate(
      context,
      menu,
      currentMenu: AppSidebar.menuDataGuru,
      enableRoleSwitcher: widget.enableRoleSwitcher,
    );
  }

  @override
  Widget build(BuildContext context) {
    // Redirect penuh ke Halaman "Tidak Punya Akses" bila role tanpa kewenangan membuka halaman ini
    if (!_isAuthorized) {
      return AccessDeniedPage(
        customMessage:
            'Role "${_activeRole.badgeLabel}" tidak memiliki izin untuk mengakses halaman Daftar Data Guru (403 Forbidden).',
        onBackToDashboard: () {
          if (Navigator.canPop(context)) {
            Navigator.of(context).pop();
          } else {
            Navigator.pushReplacementNamed(context, '/beranda');
          }
        },
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth >= 960;
        final isCompact = constraints.maxWidth < 760;

        return Scaffold(
          backgroundColor: _pageBg,
          drawer: isWide
              ? null
              : AppSidebarDrawer(
                  selectedMenu: AppSidebar.menuDataGuru,
                  onSelectMenu: _handleSidebarMenu,
                ),
          body: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (isWide)
                SizedBox(
                  width: AppSidebar.sidebarWidth,
                  child: AppSidebar(
                    selectedMenu: AppSidebar.menuDataGuru,
                    onSelectMenu: _handleSidebarMenu,
                  ),
                ),
              Expanded(
                child: Column(
                  children: [
                    // Header atas: "Data Guru" (16px bold, tanpa mini breadcrumb dobel)
                    MasterDataTopBar(
                      isWide: isWide,
                      breadcrumbs: const ['Master Data', 'Data Guru'],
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
                            // Heading + Tombol "+ Tambah Data Guru"
                            _buildHeadingSection(isWide),
                            const SizedBox(height: 18),

                            // Role Switcher KHUSUS standalone testing (tidak tampil di produksi)
                            if (widget.enableRoleSwitcher) ...[
                              _buildStandaloneRoleTesterBar(isWide),
                              const SizedBox(height: 16),
                            ],

                            // Filter Card: Search panjang + Dropdown Semua Mata Pelajaran + Total
                            _buildFilterCard(isCompact),
                            const SizedBox(height: 18),

                            // Kartu Tabel + Pagination
                            _buildTeacherTableCard(isCompact),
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
          'Daftar Data Guru',
          style: GoogleFonts.poppins(
            fontSize: 24,
            fontWeight: FontWeight.w700,
            color: _textDark,
            letterSpacing: -0.2,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Kelola profil guru dari akun terdaftar, NIP, serta mata pelajaran yang diampu. Profil guru tidak dapat dihapus secara terpisah.',
          style: GoogleFonts.poppins(fontSize: 13, color: _textMuted),
        ),
      ],
    );

    final addButton = ElevatedButton.icon(
      onPressed: _openCreateTeacher,
      icon: const Icon(Icons.add_rounded, size: 18, color: Colors.white),
      label: Text(
        'Tambah Data Guru',
        style: GoogleFonts.poppins(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: Colors.white,
        ),
      ),
      style: ElevatedButton.styleFrom(
        backgroundColor: _ctaDarkBg,
        foregroundColor: Colors.white,
        elevation: 0,
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
        ),
      ),
    );

    if (isWide) {
      return Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: titleColumn),
          const SizedBox(width: 16),
          addButton,
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        titleColumn,
        const SizedBox(height: 12),
        addButton,
      ],
    );
  }

  /// Bar simulasi role KHUSUS mode standalone untuk menguji aturan 403 PRD F3.2.
  Widget _buildStandaloneRoleTesterBar(bool isWide) {
    final description = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(
          Icons.science_outlined,
          size: 17,
          color: Color(0xFF2563EB),
        ),
        const SizedBox(width: 8),
        Flexible(
          child: Text.rich(
            TextSpan(
              style: GoogleFonts.poppins(fontSize: 12, color: _textMuted),
              children: const [
                TextSpan(
                  text: 'Simulasi Role (Standalone Only):  ',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: _textDark,
                  ),
                ),
                TextSpan(
                  text:
                      'Hanya Admin & Waka Kurikulum berwenang (web/desktop). Role lain termasuk Guru ditolak 403.',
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
        _buildRolePill(
          label: 'Admin',
          isSelected: _activeRole == TeacherUserRole.admin,
          onTap: () => _switchRole(TeacherUserRole.admin),
        ),
        _buildRolePill(
          label: 'Waka Kurikulum',
          isSelected: _activeRole == TeacherUserRole.wakaKurikulum,
          onTap: () => _switchRole(TeacherUserRole.wakaKurikulum),
        ),
        _buildRolePill(
          label: 'Waka Kesiswaan (403)',
          isSelected: false,
          onTap: () => _switchRole(TeacherUserRole.wakaKesiswaan),
        ),
        _buildRolePill(
          label: 'Guru — Profil Sendiri (403)',
          isSelected: false,
          onTap: () => _switchRole(TeacherUserRole.guruMapel),
        ),
        _buildRolePill(
          label: 'Wali Kelas / Siswa (403)',
          isSelected: false,
          onTap: () => _switchRole(TeacherUserRole.waliKelas),
        ),
      ],
    );

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFF),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFDBEAFE)),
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
                const SizedBox(height: 10),
                buttons,
              ],
            ),
    );
  }

  Widget _buildRolePill({
    required String label,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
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
            fontSize: 11.5,
            fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
            color: isSelected ? Colors.white : _textDark,
          ),
        ),
      ),
    );
  }

  Widget _buildFilterCard(bool isCompact) {
    final activeSubjects =
        _subjectOptions.where((s) => s.isActive).toList();

    final searchField = Container(
      width: double.infinity,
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
          hintText: 'Cari nama atau NIP...',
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
                    _fetchTeachers(targetPage: 1);
                  },
                )
              : null,
          border: InputBorder.none,
        ),
      ),
    );

    final subjectDropdown = Container(
      height: 42,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: _borderColor),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<int?>(
          value: _selectedSubjectFilter,
          icon: const Icon(
            Icons.keyboard_arrow_down_rounded,
            size: 18,
            color: _textDark,
          ),
          style: GoogleFonts.poppins(fontSize: 12.5, color: _textDark),
          items: [
            const DropdownMenuItem<int?>(
              value: null,
              child: Text('Semua Mata Pelajaran'),
            ),
            ...activeSubjects.map(
              (s) => DropdownMenuItem<int?>(
                value: s.id,
                child: Text(s.name),
              ),
            ),
          ],
          onChanged: (val) {
            setState(() => _selectedSubjectFilter = val);
            _fetchTeachers(targetPage: 1);
          },
        ),
      ),
    );

    final totalLabel = Text(
      'Total: $_total guru terdaftar',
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
      child: isCompact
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
                    subjectDropdown,
                    totalLabel,
                  ],
                ),
              ],
            )
          : Row(
              children: [
                Expanded(child: searchField),
                const SizedBox(width: 12),
                subjectDropdown,
                const SizedBox(width: 16),
                totalLabel,
              ],
            ),
    );
  }

  Widget _buildTeacherTableCard(bool isCompact) {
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
          _buildTableHeader(),

          if (_isLoading)
            _buildLoadingSkeleton()
          else if (_errorMessage != null)
            _buildErrorState()
          else if (_teachers.isEmpty)
            _buildEmptyState()
          else
            _buildTeacherRows(),

          _buildPaginationFooter(isCompact),
        ],
      ),
    );
  }

  Widget _buildTableHeader() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
      decoration: const BoxDecoration(
        color: _tableHeaderBg,
        border: Border(bottom: BorderSide(color: _borderColor)),
      ),
      child: Row(
        children: [
          Expanded(
            flex: 3,
            child: Text(
              'Nama',
              style: GoogleFonts.poppins(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: _textMuted,
              ),
            ),
          ),
          Expanded(
            flex: 3,
            child: Text(
              'NIP',
              style: GoogleFonts.poppins(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: _textMuted,
              ),
            ),
          ),
          Expanded(
            flex: 4,
            child: Text(
              'Mata Pelajaran Diampu',
              style: GoogleFonts.poppins(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: _textMuted,
              ),
            ),
          ),
          Expanded(
            flex: 2,
            child: Text(
              'Status Akun',
              style: GoogleFonts.poppins(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: _textMuted,
              ),
            ),
          ),
          Expanded(
            flex: 3,
            child: Text(
              'Aksi',
              textAlign: TextAlign.right,
              style: GoogleFonts.poppins(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: _textMuted,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTeacherRows() {
    return ListView.separated(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: _teachers.length,
      separatorBuilder: (_, __) => const Divider(
        height: 1,
        thickness: 1,
        color: Color(0xFFF1F5F9),
      ),
      itemBuilder: (context, index) {
        final item = _teachers[index];
        return Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: () => _openDetailTeacher(item),
            hoverColor: const Color(0xFFF8FAFC),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 15),
              child: Row(
                children: [
                  // Nama Guru (Akun)
                  Expanded(
                    flex: 3,
                    child: Text(
                      item.name,
                      style: GoogleFonts.poppins(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: _textDark,
                      ),
                    ),
                  ),

                  // NIP (atau "—" bila kosong)
                  Expanded(
                    flex: 3,
                    child: Text(
                      item.nip.trim().isEmpty ? '—' : item.nip,
                      style: GoogleFonts.poppins(
                        fontSize: 13,
                        fontWeight: item.nip.trim().isEmpty
                            ? FontWeight.w400
                            : FontWeight.w500,
                        color: item.nip.trim().isEmpty ? _textSubtle : _textDark,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),

                  // Mata Pelajaran Diampu (chip biru muda sesuai Figma)
                  Expanded(
                    flex: 4,
                    child: Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: item.subjects.map((subject) {
                        return Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFEFF6FF),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            subject.name,
                            style: GoogleFonts.poppins(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: const Color(0xFF1D4ED8),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ),

                  // Status Akun (Read-Only dari users.is_active)
                  Expanded(
                    flex: 2,
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: MasterDataStatusBadge(isActive: item.isActive),
                    ),
                  ),

                  // Aksi: Detail + Edit (tanpa tombol Hapus sesuai PRD F3.2)
                  Expanded(
                    flex: 3,
                    child: Wrap(
                      alignment: WrapAlignment.end,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        InkWell(
                          borderRadius: BorderRadius.circular(6),
                          onTap: () => _openDetailTeacher(item),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 6,
                            ),
                            child: Text(
                              'Detail',
                              style: GoogleFonts.poppins(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: _primaryBlue,
                              ),
                            ),
                          ),
                        ),
                        OutlinedButton(
                          onPressed: () => _openEditTeacher(item),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: _textDark,
                            backgroundColor: Colors.white,
                            side: const BorderSide(color: Color(0xFFD1D5DB)),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 8,
                            ),
                            minimumSize: Size.zero,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                          child: Text(
                            'Edit',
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

  Widget _buildLoadingSkeleton() {
    return AnimatedBuilder(
      animation: _shimmerController,
      builder: (context, _) {
        final opacity = 0.4 + (_shimmerController.value * 0.45);
        return Column(
          children: List.generate(4, (_) {
            return Container(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
              decoration: const BoxDecoration(
                border: Border(bottom: BorderSide(color: Color(0xFFF1F5F9))),
              ),
              child: Opacity(
                opacity: opacity,
                child: Row(
                  children: [
                    Expanded(flex: 3, child: _skeletonBar(140)),
                    Expanded(flex: 3, child: _skeletonBar(120)),
                    Expanded(flex: 4, child: _skeletonBar(160)),
                    Expanded(flex: 2, child: _skeletonBar(64)),
                    Expanded(
                      flex: 3,
                      child: Align(
                        alignment: Alignment.centerRight,
                        child: _skeletonBar(90),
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
              'Guru tidak ditemukan',
              style: GoogleFonts.poppins(
                fontSize: 15.5,
                fontWeight: FontWeight.w700,
                color: _textDark,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Coba ubah kata kunci atau filter',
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
              _errorMessage ?? 'Gagal memuat data guru. Coba lagi.',
              style: GoogleFonts.poppins(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: _textDark,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 14),
            ElevatedButton.icon(
              onPressed: () => _fetchTeachers(),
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

  Widget _buildPaginationFooter(bool isCompact) {
    final startIdx = _teachers.isEmpty ? 0 : ((_page - 1) * _limit) + 1;
    final endIdx = _teachers.isEmpty ? 0 : startIdx + _teachers.length - 1;

    final infoText = Text(
      'Menampilkan $startIdx–$endIdx dari $_total guru',
      style: GoogleFonts.poppins(fontSize: 12.5, color: _textMuted),
    );

    final controls = Wrap(
      spacing: 6,
      runSpacing: 6,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        _buildPaginationTextButton(
          label: 'Sebelumnya',
          enabled: _page > 1 && !_isLoading,
          onTap: () => _fetchTeachers(targetPage: _page - 1),
        ),
        ...List.generate(_totalPages, (index) {
          final p = index + 1;
          final isCurrent = p == _page;
          return InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: _isLoading || isCurrent
                ? null
                : () => _fetchTeachers(targetPage: p),
            child: Container(
              width: 34,
              height: 34,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: isCurrent ? _primaryBlue : Colors.white,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: isCurrent ? _primaryBlue : _borderColor,
                ),
              ),
              child: Text(
                '$p',
                style: GoogleFonts.poppins(
                  fontSize: 12.5,
                  fontWeight: isCurrent ? FontWeight.w700 : FontWeight.w500,
                  color: isCurrent ? Colors.white : _textDark,
                ),
              ),
            ),
          );
        }),
        _buildPaginationTextButton(
          label: 'Berikutnya',
          enabled: _page < _totalPages && !_isLoading,
          onTap: () => _fetchTeachers(targetPage: _page + 1),
        ),
      ],
    );

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: Color(0xFFF1F5F9))),
      ),
      child: isCompact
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
    required VoidCallback onTap,
  }) {
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: enabled ? onTap : null,
      child: Opacity(
        opacity: enabled ? 1.0 : 0.45,
        child: Container(
          height: 34,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: _borderColor),
          ),
          child: Text(
            label,
            style: GoogleFonts.poppins(
              fontSize: 12.5,
              fontWeight: FontWeight.w500,
              color: _textDark,
            ),
          ),
        ),
      ),
    );
  }
}
