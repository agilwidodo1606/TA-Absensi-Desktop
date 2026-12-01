import 'dart:async';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../services/class_service.dart';
import '../widgets/app_sidebar.dart';
import '../widgets/master_data_navigator.dart';
import '../widgets/master_data_top_bar.dart';
import 'access_denied_page.dart';
import 'class_detail_page.dart';
import 'class_form_page.dart';

export '../services/class_service.dart';

/// Halaman Daftar Data Master Kelas (Epic 3 - F3.3) -> GET /classes
///
/// Menggabungkan:
/// - Sidebar reusable gaya Gema (`AppSidebar` dengan menu `Data Kelas` aktif)
/// - Header atas `Data Kelas` (`16px` bold) tanpa mini breadcrumb dobel
/// - Konten utama sesuai Figma Data Master Kelas + seluruh aturan bisnis PRD F3.3
class ClassDataPage extends StatefulWidget {
  final ClassApiService apiService;
  final List<AcademicYearOption> academicYearOptions;
  final ClassUserRole currentRole;
  final String currentUserName;
  final int? assignedClassIdForStudent;

  /// Role switcher hanya untuk pengujian standalone (`class_module_main.dart`),
  /// default `false` agar tidak tampil di aplikasi produksi.
  final bool enableRoleSwitcher;
  final ValueChanged<String>? onSidebarNavigate;

  const ClassDataPage({
    super.key,
    required this.apiService,
    required this.academicYearOptions,
    this.currentRole = ClassUserRole.admin,
    this.currentUserName = 'Budi Santoso, S.Kom',
    this.assignedClassIdForStudent = 1,
    this.enableRoleSwitcher = false,
    this.onSidebarNavigate,
  });

  @override
  State<ClassDataPage> createState() => _ClassDataPageState();
}

class _ClassDataPageState extends State<ClassDataPage>
    with SingleTickerProviderStateMixin {
  static const Color _pageBg = Color(0xFFF5F6FA);
  static const Color _borderColor = Color(0xFFE5E7EB);
  static const Color _textDark = Color(0xFF1E1B2E);
  static const Color _textMuted = Color(0xFF6B7280);
  static const Color _textSubtle = Color(0xFF9CA3AF);
  static const Color _primaryBlue = Color(0xFF1D5CE5);
  static const Color _ctaDarkBg = Color(0xFF221C38);
  static const Color _dangerRed = Color(0xFFDC2626);
  static const Color _successGreen = Color(0xFF15803D);
  static const Color _tableHeaderBg = Color(0xFFF3F4F6);

  final TextEditingController _searchController = TextEditingController();
  late final AnimationController _shimmerController;
  Timer? _debounceTimer;

  ClassUserRole _activeRole = ClassUserRole.admin;
  List<ClassItem> _classes = [];
  int _total = 0;
  int _totalPages = 1;
  int _page = 1;
  final int _limit = 4;

  int? _selectedGradeFilter; // null = Semua Tingkat
  int? _selectedYearFilter; // null = Semua Tahun Ajaran
  bool? _selectedStatusFilter; // null = Semua Status
  bool _isLoading = true;
  String? _errorMessage;

  bool get _canManage => _activeRole.canManageClass;

  @override
  void initState() {
    super.initState();
    _activeRole = widget.currentRole;
    _shimmerController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    );
    _fetchClasses();
  }

  @override
  void didUpdateWidget(covariant ClassDataPage oldWidget) {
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
      if (mounted) _fetchClasses(targetPage: 1);
    });
  }

  void _switchRole(ClassUserRole role) {
    if (!role.canViewClass) {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => AccessDeniedPage(
            customMessage:
                'Anda tidak memiliki izin untuk mengakses modul Data Master Kelas (403 Forbidden).',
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
    _fetchClasses(targetPage: 1);
  }

  Future<void> _fetchClasses({int? targetPage}) async {
    final nextPage = targetPage ?? _page;
    _shimmerController.repeat(reverse: true);
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final res = await widget.apiService.getClasses(
        page: nextPage,
        limit: _limit,
        search: _searchController.text.trim(),
        gradeLevel: _selectedGradeFilter,
        academicYearId: _selectedYearFilter,
        isActive: _selectedStatusFilter,
        actorRole: _activeRole,
      );

      if (!mounted) return;
      _shimmerController.stop();
      setState(() {
        _classes = res.items;
        _total = res.total;
        _totalPages = res.totalPages < 1 ? 1 : res.totalPages;
        _page = nextPage.clamp(1, _totalPages);
        _isLoading = false;
      });
    } on ClassApiException catch (e) {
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
        _errorMessage = 'Gagal memuat data kelas. Silakan coba lagi.';
      });
    }
  }

  void _resetFilters() {
    _searchController.clear();
    setState(() {
      _selectedGradeFilter = null;
      _selectedYearFilter = null;
      _selectedStatusFilter = null;
    });
    _fetchClasses(targetPage: 1);
  }

  Future<void> _openCreateClass() async {
    if (!_canManage) return;
    final created = await Navigator.push<ClassItem>(
      context,
      MaterialPageRoute(
        builder: (_) => ClassFormPage(
          apiService: widget.apiService,
          academicYearOptions: widget.academicYearOptions,
          currentRole: _activeRole,
          currentUserName: widget.currentUserName,
          onSidebarNavigate: _handleSidebarMenu,
        ),
      ),
    );

    if (created != null && mounted) {
      _fetchClasses(targetPage: 1);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Kelas "${created.name}" berhasil ditambahkan (CLASS_CREATED tercatat).',
            style: GoogleFonts.poppins(fontSize: 12.5),
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _openDetailClass(ClassItem item) async {
    try {
      final verified = await widget.apiService.getClassById(
        item.id,
        actorRole: _activeRole,
        assignedClassIdForStudent: widget.assignedClassIdForStudent,
      );
      if (!mounted) return;

      final result = await Navigator.push<ClassDetailResult>(
        context,
        MaterialPageRoute(
          builder: (_) => ClassDetailPage(
            classItem: verified,
            academicYearOptions: widget.academicYearOptions,
            apiService: widget.apiService,
            currentRole: _activeRole,
            currentUserName: widget.currentUserName,
            onSidebarNavigate: _handleSidebarMenu,
          ),
        ),
      );

      if (result != null && result.changed && mounted) {
        _fetchClasses();
        if (result.deleted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Kelas "${item.name}" berhasil dihapus permanen (CLASS_DELETED tercatat).',
                style: GoogleFonts.poppins(fontSize: 12.5),
              ),
              behavior: SnackBarBehavior.floating,
            ),
          );
        }
      }
    } on ClassApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.message, style: GoogleFonts.poppins(fontSize: 12.5)),
          backgroundColor: _dangerRed,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _openEditClass(ClassItem item) async {
    if (!_canManage) return;
    final updated = await Navigator.push<ClassItem>(
      context,
      MaterialPageRoute(
        builder: (_) => ClassFormPage(
          classItem: item,
          apiService: widget.apiService,
          academicYearOptions: widget.academicYearOptions,
          currentRole: _activeRole,
          currentUserName: widget.currentUserName,
          onSidebarNavigate: _handleSidebarMenu,
        ),
      ),
    );

    if (updated != null && mounted) {
      _fetchClasses();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Data kelas "${updated.name}" berhasil diperbarui (CLASS_UPDATED tercatat).',
            style: GoogleFonts.poppins(fontSize: 12.5),
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _confirmToggleActive(ClassItem item) async {
    if (!_canManage) return;
    final nextActive = !item.isActive;
    final actionLabel = nextActive ? 'Aktifkan' : 'Nonaktifkan';

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        title: Text(
          '$actionLabel Kelas "${item.name}"?',
          style: GoogleFonts.poppins(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: _textDark,
          ),
        ),
        content: Text(
          nextActive
              ? 'Kelas ini akan kembali aktif pada dropdown penempatan siswa & jadwal.'
              : 'Kelas nonaktif akan disembunyikan dari pilihan aktif tanpa menghapus riwayat historisnya.',
          style: GoogleFonts.poppins(fontSize: 13, color: _textMuted),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(
              'Batal',
              style: GoogleFonts.poppins(fontSize: 13, color: _textMuted),
            ),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: ElevatedButton.styleFrom(
              backgroundColor: nextActive ? _successGreen : _dangerRed,
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            child: Text(
              'Ya, $actionLabel',
              style: GoogleFonts.poppins(
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;
    try {
      await widget.apiService.setClassActive(
        id: item.id,
        isActive: nextActive,
        updatedAt: item.updatedAt,
        actorRole: _activeRole,
      );
      if (!mounted) return;
      _fetchClasses();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Kelas "${item.name}" berhasil di${nextActive ? 'aktifkan' : 'nonaktifkan'} (CLASS_UPDATED tercatat).',
            style: GoogleFonts.poppins(fontSize: 12.5),
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } on ClassApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.message, style: GoogleFonts.poppins(fontSize: 12.5)),
          backgroundColor: _dangerRed,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _confirmDeleteClass(ClassItem item) async {
    if (!_canManage || !item.canBeDeletedPermanently) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        title: Text(
          'Hapus Permanen Kelas "${item.name}"?',
          style: GoogleFonts.poppins(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: _textDark,
          ),
        ),
        content: Text(
          'Kelas ini belum memiliki siswa maupun riwayat. Yakin ingin menghapus kelas secara permanen?',
          style: GoogleFonts.poppins(fontSize: 13, color: _textMuted),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(
              'Batal',
              style: GoogleFonts.poppins(fontSize: 13, color: _textMuted),
            ),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: ElevatedButton.styleFrom(
              backgroundColor: _dangerRed,
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            child: Text(
              'Hapus Permanen',
              style: GoogleFonts.poppins(
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;
    try {
      await widget.apiService.deleteClass(
        id: item.id,
        actorRole: _activeRole,
      );
      if (!mounted) return;
      _fetchClasses();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Kelas "${item.name}" berhasil dihapus permanen (CLASS_DELETED tercatat).',
            style: GoogleFonts.poppins(fontSize: 12.5),
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } on ClassApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.message, style: GoogleFonts.poppins(fontSize: 12.5)),
          backgroundColor: _dangerRed,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  void _handleSidebarMenu(String menu) {
    if (menu == AppSidebar.menuDataKelas) return;

    if (widget.onSidebarNavigate != null) {
      widget.onSidebarNavigate!(menu);
      return;
    }

    MasterDataNavigator.navigate(
      context,
      menu,
      currentMenu: AppSidebar.menuDataKelas,
      enableRoleSwitcher: widget.enableRoleSwitcher,
    );
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth >= 960;
        final isCompact = constraints.maxWidth < 760;

        return Scaffold(
          backgroundColor: _pageBg,
          drawer: isWide
              ? null
              : AppSidebarDrawer(
                  selectedMenu: AppSidebar.menuDataKelas,
                  onSelectMenu: _handleSidebarMenu,
                ),
          body: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (isWide)
                SizedBox(
                  width: AppSidebar.sidebarWidth,
                  child: AppSidebar(
                    selectedMenu: AppSidebar.menuDataKelas,
                    onSelectMenu: _handleSidebarMenu,
                  ),
                ),
              Expanded(
                child: Column(
                  children: [
                    MasterDataTopBar(
                      isWide: isWide,
                      breadcrumbs: const ['Master Data', 'Data Kelas'],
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
                            _buildHeadingSection(isWide),
                            const SizedBox(height: 18),

                            if (widget.enableRoleSwitcher) ...[
                              _buildStandaloneRoleTesterBar(isWide),
                              const SizedBox(height: 16),
                            ],

                            _buildFilterCard(isCompact),
                            const SizedBox(height: 18),

                            _buildClassTableCard(isCompact),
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
          'Daftar Kelas',
          style: GoogleFonts.poppins(
            fontSize: 24,
            fontWeight: FontWeight.w700,
            color: _textDark,
            letterSpacing: -0.2,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Kelola rombongan belajar per tingkat dan tahun ajaran. Kelas yang memiliki siswa atau riwayat hanya dapat dinonaktifkan.',
          style: GoogleFonts.poppins(fontSize: 13, color: _textMuted),
        ),
      ],
    );

    final addButton = ElevatedButton.icon(
      onPressed: _openCreateClass,
      icon: const Icon(Icons.add_rounded, size: 18, color: Colors.white),
      label: Text(
        'Tambah Kelas',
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
          if (_canManage) ...[
            const SizedBox(width: 16),
            addButton,
          ],
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        titleColumn,
        if (_canManage) ...[
          const SizedBox(height: 12),
          addButton,
        ],
      ],
    );
  }

  Widget _buildStandaloneRoleTesterBar(bool isWide) {
    final description = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(Icons.science_outlined, size: 17, color: _primaryBlue),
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
                      'Admin/Waka Kurikulum kelola penuh; role lain lihat-saja (Siswa hanya lihat anggota kelasnya sendiri).',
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
          label: 'Admin / Waka Kurikulum',
          isSelected: _activeRole.canManageClass,
          onTap: () => _switchRole(ClassUserRole.admin),
        ),
        _buildRolePill(
          label: 'Waka Kesiswaan / Guru (Read-Only)',
          isSelected: _activeRole == ClassUserRole.guruMapel ||
              _activeRole == ClassUserRole.wakaKesiswaan,
          onTap: () => _switchRole(ClassUserRole.guruMapel),
        ),
        _buildRolePill(
          label: 'Siswa X IPA 1 (Read-Only)',
          isSelected: _activeRole == ClassUserRole.siswa,
          onTap: () => _switchRole(ClassUserRole.siswa),
        ),
        _buildRolePill(
          label: 'Tanpa Akses (403)',
          isSelected: false,
          onTap: () => _switchRole(ClassUserRole.unauthorized),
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
          hintText: 'Cari nama kelas...',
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
                    _fetchClasses(targetPage: 1);
                  },
                )
              : null,
          border: InputBorder.none,
        ),
      ),
    );

    final gradeDropdown = _buildDropdownBox<int?>(
      value: _selectedGradeFilter,
      items: const [
        DropdownMenuItem(value: null, child: Text('Semua Tingkat')),
        DropdownMenuItem(value: 10, child: Text('Kelas X')),
        DropdownMenuItem(value: 11, child: Text('Kelas XI')),
        DropdownMenuItem(value: 12, child: Text('Kelas XII')),
      ],
      onChanged: (val) {
        setState(() => _selectedGradeFilter = val);
        _fetchClasses(targetPage: 1);
      },
    );

    final yearDropdown = _buildDropdownBox<int?>(
      value: _selectedYearFilter,
      items: [
        const DropdownMenuItem(value: null, child: Text('Semua Tahun Ajaran')),
        ...widget.academicYearOptions.map(
          (y) => DropdownMenuItem<int?>(
            value: y.id,
            child: Text(y.dropdownLabel),
          ),
        ),
      ],
      onChanged: (val) {
        setState(() => _selectedYearFilter = val);
        _fetchClasses(targetPage: 1);
      },
    );

    final statusDropdown = _buildDropdownBox<bool?>(
      value: _selectedStatusFilter,
      items: const [
        DropdownMenuItem(value: null, child: Text('Semua Status')),
        DropdownMenuItem(value: true, child: Text('Aktif')),
        DropdownMenuItem(value: false, child: Text('Nonaktif')),
      ],
      onChanged: (val) {
        setState(() => _selectedStatusFilter = val);
        _fetchClasses(targetPage: 1);
      },
    );

    final totalLabel = Text(
      'Total: $_total kelas',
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
                    gradeDropdown,
                    yearDropdown,
                    statusDropdown,
                    totalLabel,
                  ],
                ),
              ],
            )
          : Row(
              children: [
                Expanded(child: searchField),
                const SizedBox(width: 10),
                gradeDropdown,
                const SizedBox(width: 10),
                yearDropdown,
                const SizedBox(width: 10),
                statusDropdown,
                const SizedBox(width: 14),
                totalLabel,
              ],
            ),
    );
  }

  Widget _buildDropdownBox<T>({
    required T value,
    required List<DropdownMenuItem<T>> items,
    required ValueChanged<T?> onChanged,
  }) {
    return Container(
      height: 42,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: _borderColor),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<T>(
          value: value,
          icon: const Icon(
            Icons.keyboard_arrow_down_rounded,
            size: 18,
            color: _textDark,
          ),
          style: GoogleFonts.poppins(fontSize: 12.5, color: _textDark),
          items: items,
          onChanged: onChanged,
        ),
      ),
    );
  }

  Widget _buildClassTableCard(bool isCompact) {
    // PRD KS-41: Mode mobile lihat-saja tampil dalam kartu ringkas tanpa tabel lebar
    final useMobileCards = isCompact && !_canManage;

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
          if (!useMobileCards) _buildTableHeader(),

          if (_isLoading)
            _buildLoadingSkeleton()
          else if (_errorMessage != null)
            _buildErrorState()
          else if (_classes.isEmpty)
            _buildEmptyState()
          else if (useMobileCards)
            _buildMobileReadOnlyCards()
          else
            _buildClassRows(),

          _buildPaginationFooter(isCompact),
        ],
      ),
    );
  }

  Widget _buildTableHeader() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
      decoration: const BoxDecoration(
        color: _tableHeaderBg,
        border: Border(bottom: BorderSide(color: _borderColor)),
      ),
      child: Row(
        children: [
          Expanded(
            flex: 3,
            child: Text(
              'Nama Kelas',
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
              'Tingkat',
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
              'Tahun Ajaran',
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
              'Wali Kelas',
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
              'Jumlah Siswa',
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
              'Status',
              style: GoogleFonts.poppins(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: _textMuted,
              ),
            ),
          ),
          Expanded(
            flex: 5,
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

  Widget _buildClassRows() {
    return ListView.separated(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: _classes.length,
      separatorBuilder: (_, __) => const Divider(
        height: 1,
        thickness: 1,
        color: Color(0xFFF1F5F9),
      ),
      itemBuilder: (context, index) {
        final item = _classes[index];
        return Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: () => _openDetailClass(item),
            hoverColor: const Color(0xFFF8FAFC),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 15),
              child: Row(
                children: [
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
                  Expanded(
                    flex: 2,
                    child: Text(
                      item.gradeLabel,
                      style: GoogleFonts.poppins(
                        fontSize: 13,
                        color: _textMuted,
                      ),
                    ),
                  ),
                  Expanded(
                    flex: 2,
                    child: Text(
                      item.academicYearName,
                      style: GoogleFonts.poppins(
                        fontSize: 13,
                        color: _textMuted,
                      ),
                    ),
                  ),
                  Expanded(
                    flex: 3,
                    child: Text(
                      item.waliKelasName ?? 'Belum Ditentukan',
                      style: GoogleFonts.poppins(
                        fontSize: 13,
                        color: item.waliKelasName == null
                            ? _textSubtle
                            : _textDark,
                        fontStyle: item.waliKelasName == null
                            ? FontStyle.italic
                            : FontStyle.normal,
                      ),
                    ),
                  ),
                  Expanded(
                    flex: 2,
                    child: Text(
                      '${item.studentCount} siswa',
                      style: GoogleFonts.poppins(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: _textDark,
                      ),
                    ),
                  ),
                  Expanded(
                    flex: 2,
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: MasterDataStatusBadge(isActive: item.isActive),
                    ),
                  ),
                  Expanded(
                    flex: 5,
                    child: Wrap(
                      alignment: WrapAlignment.end,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        InkWell(
                          borderRadius: BorderRadius.circular(6),
                          onTap: () => _openDetailClass(item),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 6,
                            ),
                            child: Text(
                              'Detail Kelas',
                              style: GoogleFonts.poppins(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: _primaryBlue,
                              ),
                            ),
                          ),
                        ),
                        if (_canManage) ...[
                          OutlinedButton(
                            onPressed: () => _openEditClass(item),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: _textDark,
                              backgroundColor: Colors.white,
                              side: const BorderSide(color: Color(0xFFD1D5DB)),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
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
                              ),
                            ),
                          ),
                          OutlinedButton(
                            onPressed: () => _confirmToggleActive(item),
                            style: OutlinedButton.styleFrom(
                              foregroundColor:
                                  item.isActive ? _dangerRed : _successGreen,
                              backgroundColor: Colors.white,
                              side: BorderSide(
                                color: item.isActive
                                    ? const Color(0xFFFCA5A5)
                                    : const Color(0xFF86EFAC),
                              ),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 8,
                              ),
                              minimumSize: Size.zero,
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                            ),
                            child: Text(
                              item.isActive ? 'Nonaktifkan' : 'Aktifkan',
                              style: GoogleFonts.poppins(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          if (item.canBeDeletedPermanently)
                            OutlinedButton(
                              onPressed: () => _confirmDeleteClass(item),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: _dangerRed,
                                backgroundColor: const Color(0xFFFEF2F2),
                                side: const BorderSide(
                                  color: Color(0xFFFCA5A5),
                                ),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 8,
                                ),
                                minimumSize: Size.zero,
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(8),
                                ),
                              ),
                              child: Text(
                                'Hapus',
                                style: GoogleFonts.poppins(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                        ],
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

  Widget _buildMobileReadOnlyCards() {
    return ListView.separated(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.all(14),
      itemCount: _classes.length,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (context, idx) {
        final item = _classes[idx];
        return InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: () => _openDetailClass(item),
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
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: _textDark,
                        ),
                      ),
                    ),
                    MasterDataStatusBadge(isActive: item.isActive),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  '${item.gradeLabel} · ${item.academicYearName} · ${item.studentCount} siswa',
                  style: GoogleFonts.poppins(fontSize: 12, color: _textMuted),
                ),
                const SizedBox(height: 4),
                Text(
                  'Wali Kelas: ${item.waliKelasName ?? 'Belum Ditentukan'}',
                  style: GoogleFonts.poppins(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: _textDark,
                  ),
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
          children: List.generate(4, (_) {
            return Container(
              padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 16),
              decoration: const BoxDecoration(
                border: Border(bottom: BorderSide(color: Color(0xFFF1F5F9))),
              ),
              child: Opacity(
                opacity: opacity,
                child: Row(
                  children: [
                    Expanded(flex: 3, child: _skeletonBar(100)),
                    Expanded(flex: 2, child: _skeletonBar(60)),
                    Expanded(flex: 2, child: _skeletonBar(76)),
                    Expanded(flex: 3, child: _skeletonBar(120)),
                    Expanded(flex: 2, child: _skeletonBar(64)),
                    Expanded(flex: 2, child: _skeletonBar(60)),
                    Expanded(
                      flex: 5,
                      child: Align(
                        alignment: Alignment.centerRight,
                        child: _skeletonBar(140),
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
              'Data kelas tidak ditemukan',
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
                color: _dangerRed,
              ),
            ),
            const SizedBox(height: 14),
            Text(
              _errorMessage ?? 'Gagal memuat data kelas.',
              style: GoogleFonts.poppins(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: _textDark,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 14),
            ElevatedButton.icon(
              onPressed: () => _fetchClasses(),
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
    final startIdx = _classes.isEmpty ? 0 : ((_page - 1) * _limit) + 1;
    final endIdx = _classes.isEmpty ? 0 : startIdx + _classes.length - 1;

    final infoText = Text(
      'Menampilkan $startIdx–$endIdx dari $_total kelas',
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
          onTap: () => _fetchClasses(targetPage: _page - 1),
        ),
        ...List.generate(_totalPages, (index) {
          final p = index + 1;
          final isCurrent = p == _page;
          return InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: _isLoading || isCurrent
                ? null
                : () => _fetchClasses(targetPage: p),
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
          onTap: () => _fetchClasses(targetPage: _page + 1),
        ),
      ],
    );

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 16),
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
