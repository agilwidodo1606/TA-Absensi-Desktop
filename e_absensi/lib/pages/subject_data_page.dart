import 'dart:async';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../services/subject_service.dart';
import '../widgets/app_sidebar.dart';
import '../widgets/master_data_navigator.dart';
import '../widgets/master_data_top_bar.dart';
import 'access_denied_page.dart';
import 'subject_form_page.dart';

export '../services/subject_service.dart';

/// Halaman Daftar Data Master Mata Pelajaran (Epic 3 - F3.4) -> GET /subjects
///
/// Menggabungkan:
/// - Tema gelap & sidebar reusable terbaru (`AppSidebar` dengan menu `Mata Pelajaran` aktif)
/// - Header atas `Mata Pelajaran` (`16px` bold) tanpa mini breadcrumb dobel
/// - Konten daftar, filter status, aksi Nonaktifkan/Aktifkan/Hapus kondisional,
///   serta tampilan mobile ringkas read-only khusus Guru Mata Pelajaran sesuai PRD F3.4
class SubjectDataPage extends StatefulWidget {
  final SubjectApiService apiService;
  final SubjectUserRole currentRole;
  final String currentUserName;

  /// Daftar ID mata pelajaran yang diampu oleh Guru Mapel yang sedang login.
  /// PRD F3.4: Guru hanya dapat melihat mata pelajaran yang diampunya sendiri.
  final List<int> assignedSubjectIdsForTeacher;

  /// Role switcher hanya untuk pengujian standalone (`subject_module_main.dart`),
  /// default `false` agar tidak tampil di aplikasi produksi.
  final bool enableRoleSwitcher;
  final ValueChanged<String>? onSidebarNavigate;

  const SubjectDataPage({
    super.key,
    required this.apiService,
    this.currentRole = SubjectUserRole.admin,
    this.currentUserName = 'Budi Santoso, S.Kom',
    this.assignedSubjectIdsForTeacher = const [1, 2],
    this.enableRoleSwitcher = false,
    this.onSidebarNavigate,
  });

  @override
  State<SubjectDataPage> createState() => _SubjectDataPageState();
}

class _SubjectDataPageState extends State<SubjectDataPage>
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

  SubjectUserRole _activeRole = SubjectUserRole.admin;
  List<SubjectItem> _subjects = [];
  int _total = 0;
  int _totalPages = 1;
  int _page = 1;
  final int _limit = 4;

  bool? _selectedStatusFilter; // null = Semua Status
  bool _isLoading = true;
  String? _errorMessage;

  bool get _canManage => _activeRole.canManageSubject;

  @override
  void initState() {
    super.initState();
    _activeRole = widget.currentRole;
    _shimmerController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    );
    if (_activeRole.canViewSubject) {
      _fetchSubjects();
    } else {
      _isLoading = false;
    }
  }

  @override
  void didUpdateWidget(covariant SubjectDataPage oldWidget) {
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
      if (mounted) _fetchSubjects(targetPage: 1);
    });
  }

  void _switchRole(SubjectUserRole role) {
    if (!role.canViewSubject) {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => AccessDeniedPage(
            customMessage:
                'Anda tidak memiliki izin untuk mengakses modul Data Master Mata Pelajaran (403 Forbidden).',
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
    _fetchSubjects(targetPage: 1);
  }

  Future<void> _fetchSubjects({int? targetPage}) async {
    final nextPage = targetPage ?? _page;
    _shimmerController.repeat(reverse: true);
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final res = await widget.apiService.getSubjects(
        page: nextPage,
        limit: _limit,
        search: _searchController.text.trim(),
        isActive: _selectedStatusFilter,
        actorRole: _activeRole,
        assignedSubjectIdsForTeacher: _activeRole == SubjectUserRole.guruMapel
            ? widget.assignedSubjectIdsForTeacher
            : null,
      );

      if (!mounted) return;
      _shimmerController.stop();
      setState(() {
        _subjects = res.items;
        _total = res.total;
        _totalPages = res.totalPages < 1 ? 1 : res.totalPages;
        _page = nextPage.clamp(1, _totalPages);
        _isLoading = false;
      });
    } on SubjectApiException catch (e) {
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
        _errorMessage = 'Gagal memuat data mata pelajaran. Silakan coba lagi.';
      });
    }
  }

  void _resetFilters() {
    _searchController.clear();
    setState(() => _selectedStatusFilter = null);
    _fetchSubjects(targetPage: 1);
  }

  Future<void> _openCreateSubject() async {
    if (!_canManage) return;
    final created = await Navigator.push<SubjectItem>(
      context,
      MaterialPageRoute(
        builder: (_) => SubjectFormPage(
          apiService: widget.apiService,
          currentRole: _activeRole,
          currentUserName: widget.currentUserName,
          onSidebarNavigate: _handleSidebarMenu,
        ),
      ),
    );

    if (created != null && mounted) {
      _fetchSubjects(targetPage: 1);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Mata pelajaran "${created.code} — ${created.name}" berhasil ditambahkan (SUBJECT_CREATED tercatat).',
            style: GoogleFonts.poppins(fontSize: 12.5),
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _openEditSubject(SubjectItem item) async {
    if (!_canManage) return;
    final updated = await Navigator.push<SubjectItem>(
      context,
      MaterialPageRoute(
        builder: (_) => SubjectFormPage(
          subject: item,
          apiService: widget.apiService,
          currentRole: _activeRole,
          currentUserName: widget.currentUserName,
          onSidebarNavigate: _handleSidebarMenu,
        ),
      ),
    );

    if (updated != null && mounted) {
      _fetchSubjects();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Mata pelajaran "${updated.code} — ${updated.name}" berhasil diperbarui (SUBJECT_UPDATED tercatat).',
            style: GoogleFonts.poppins(fontSize: 12.5),
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _confirmToggleStatus(SubjectItem item) async {
    if (!_canManage) return;
    final nextActive = !item.isActive;
    final actionVerb = nextActive ? 'Aktifkan' : 'Nonaktifkan';

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        title: Text(
          '$actionVerb Mata Pelajaran?',
          style: GoogleFonts.poppins(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: _textDark,
          ),
        ),
        content: Text(
          nextActive
              ? 'Mata pelajaran "${item.code} — ${item.name}" akan diaktifkan kembali dan muncul pada pilihan mata pelajaran aktif.'
              : 'Mata pelajaran "${item.code} — ${item.name}" akan dinonaktifkan. Mata pelajaran nonaktif tidak muncul pada pilihan aktif, tetapi riwayat jadwal dan jurnal tetap tersimpan.',
          style: GoogleFonts.poppins(fontSize: 13, color: _textMuted),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(
              'Batal',
              style: GoogleFonts.poppins(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: _textMuted,
              ),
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
              'Ya, $actionVerb',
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
      await widget.apiService.setSubjectActive(
        id: item.id,
        isActive: nextActive,
        updatedAt: item.updatedAt,
        actorRole: _activeRole,
      );
      if (!mounted) return;
      _fetchSubjects();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Status "${item.code}" diubah menjadi ${nextActive ? "Aktif" : "Nonaktif"} (SUBJECT_UPDATED tercatat).',
            style: GoogleFonts.poppins(fontSize: 12.5),
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } on SubjectApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.message, style: GoogleFonts.poppins(fontSize: 12.5)),
          backgroundColor: _dangerRed,
          behavior: SnackBarBehavior.floating,
        ),
      );
      if (e.isStaleData) _fetchSubjects();
    }
  }

  Future<void> _confirmDeleteSubject(SubjectItem item) async {
    if (!_canManage || !item.canBeDeletedPermanently) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        title: Text(
          'Hapus Permanen Mata Pelajaran?',
          style: GoogleFonts.poppins(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: _textDark,
          ),
        ),
        content: Text(
          'Mata pelajaran "${item.code} — ${item.name}" belum digunakan oleh Data Guru, jadwal, atau jurnal. Data ini akan dihapus secara permanen dan tidak dapat dikembalikan.',
          style: GoogleFonts.poppins(fontSize: 13, color: _textMuted),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(
              'Batal',
              style: GoogleFonts.poppins(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: _textMuted,
              ),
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
              'Ya, Hapus Permanen',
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
      await widget.apiService.deleteSubject(
        id: item.id,
        actorRole: _activeRole,
      );
      if (!mounted) return;
      _fetchSubjects();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Mata pelajaran "${item.code} — ${item.name}" berhasil dihapus permanen (SUBJECT_DELETED tercatat).',
            style: GoogleFonts.poppins(fontSize: 12.5),
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } on SubjectApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.message, style: GoogleFonts.poppins(fontSize: 12.5)),
          backgroundColor: _dangerRed,
          behavior: SnackBarBehavior.floating,
        ),
      );
      _fetchSubjects();
    }
  }

  void _handleSidebarMenu(String menu) {
    if (menu == AppSidebar.menuMataPelajaran) return;
    if (widget.onSidebarNavigate != null) {
      widget.onSidebarNavigate!(menu);
      return;
    }

    MasterDataNavigator.navigate(
      context,
      menu,
      currentMenu: AppSidebar.menuMataPelajaran,
      enableRoleSwitcher: widget.enableRoleSwitcher,
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!_activeRole.canViewSubject) {
      return AccessDeniedPage(
        customMessage:
            'Role "${_activeRole.badgeLabel}" tidak memiliki izin untuk mengakses Data Master Mata Pelajaran (403 Forbidden).',
        onBackToDashboard: Navigator.canPop(context)
            ? () => Navigator.of(context).pop()
            : null,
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
                  selectedMenu: AppSidebar.menuMataPelajaran,
                  onSelectMenu: _handleSidebarMenu,
                ),
          body: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (isWide)
                SizedBox(
                  width: AppSidebar.sidebarWidth,
                  child: AppSidebar(
                    selectedMenu: AppSidebar.menuMataPelajaran,
                    onSelectMenu: _handleSidebarMenu,
                  ),
                ),
              Expanded(
                child: Column(
                  children: [
                    MasterDataTopBar(
                      isWide: isWide,
                      breadcrumbs: const ['Master Data', 'Mata Pelajaran'],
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

                            if (isCompact && !_canManage)
                              _buildMobileReadOnlyCardsSection()
                            else
                              _buildSubjectTableCard(isCompact),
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
    final subtitleText = _canManage
        ? 'Kelola kode dan nama mata pelajaran. Mata pelajaran yang sudah digunakan oleh Data Guru atau jadwal tidak boleh dihapus.'
        : 'Daftar mata pelajaran yang Anda ampu saat ini (mode lihat-saja).';

    final titleColumn = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Daftar Mata Pelajaran',
          style: GoogleFonts.poppins(
            fontSize: 24,
            fontWeight: FontWeight.w700,
            color: _textDark,
            letterSpacing: -0.2,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          subtitleText,
          style: GoogleFonts.poppins(fontSize: 13, color: _textMuted),
        ),
      ],
    );

    final addButton = ElevatedButton.icon(
      onPressed: _openCreateSubject,
      icon: const Icon(Icons.add_rounded, size: 18, color: Colors.white),
      label: Text(
        'Tambah Mata Pelajaran',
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
                      'Admin/Waka Kurikulum kelola penuh; Guru Mapel lihat mapel diampunya saja; role lain ditolak 403.',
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
          isSelected: _activeRole.canManageSubject,
          onTap: () => _switchRole(SubjectUserRole.admin),
        ),
        _buildRolePill(
          label: 'Guru Mapel (Mapel Diampu · Read-Only)',
          isSelected: _activeRole == SubjectUserRole.guruMapel,
          onTap: () => _switchRole(SubjectUserRole.guruMapel),
        ),
        _buildRolePill(
          label: 'Waka Kesiswaan / Siswa (403)',
          isSelected: false,
          onTap: () => _switchRole(SubjectUserRole.wakaKesiswaan),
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
          hintText: 'Cari kode (mis. MTK-107) atau nama mata pelajaran...',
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
                    setState(() {});
                    _fetchSubjects(targetPage: 1);
                  },
                )
              : null,
          border: InputBorder.none,
        ),
      ),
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
        _fetchSubjects(targetPage: 1);
      },
    );

    final totalLabel = Text(
      'Total: $_total mata pelajaran',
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
                    statusDropdown,
                    totalLabel,
                  ],
                ),
              ],
            )
          : Row(
              children: [
                Expanded(child: searchField),
                const SizedBox(width: 12),
                statusDropdown,
                const SizedBox(width: 16),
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
          items: items,
          onChanged: onChanged,
          icon: const Icon(
            Icons.keyboard_arrow_down_rounded,
            size: 18,
            color: _textMuted,
          ),
          style: GoogleFonts.poppins(
            fontSize: 12.5,
            fontWeight: FontWeight.w500,
            color: _textDark,
          ),
        ),
      ),
    );
  }

  /// Tampilan mobile ringkas read-only khusus Guru Mata Pelajaran (PRD F3.4).
  Widget _buildMobileReadOnlyCardsSection() {
    if (_isLoading) {
      return Container(
        width: double.infinity,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: _borderColor),
        ),
        child: _buildLoadingShimmer(),
      );
    }

    if (_errorMessage != null) {
      return Container(
        width: double.infinity,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: _borderColor),
        ),
        child: _buildErrorState(),
      );
    }

    if (_subjects.isEmpty) {
      return Container(
        width: double.infinity,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: _borderColor),
        ),
        child: _buildEmptyState(),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ..._subjects.map(
          (item) => Container(
            width: double.infinity,
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: _borderColor),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF3F4F6),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        item.code,
                        style: GoogleFonts.poppins(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: _textDark,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                    const Spacer(),
                    MasterDataStatusBadge(isActive: item.isActive),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  item.name,
                  style: GoogleFonts.poppins(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: _textDark,
                  ),
                ),
              ],
            ),
          ),
        ),
        Container(
          width: double.infinity,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: _borderColor),
          ),
          child: _buildPaginationFooter(true),
        ),
      ],
    );
  }

  Widget _buildSubjectTableCard(bool isCompact) {
    return Container(
      width: double.infinity,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _borderColor),
      ),
      child: Column(
        children: [
          if (_isLoading)
            _buildLoadingShimmer()
          else if (_errorMessage != null)
            _buildErrorState()
          else if (_subjects.isEmpty)
            _buildEmptyState()
          else ...[
            if (isCompact)
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: SizedBox(
                  width: 720,
                  child: _buildTableBody(),
                ),
              )
            else
              _buildTableBody(),
            _buildPaginationFooter(isCompact),
          ],
        ],
      ),
    );
  }

  Widget _buildTableBody() {
    return Column(
      children: [
        // Table Header
        Container(
          color: _tableHeaderBg,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 13),
          child: Row(
            children: [
              Expanded(
                flex: 2,
                child: _buildHeaderCell('Kode Mata Pelajaran'),
              ),
              Expanded(
                flex: 5,
                child: _buildHeaderCell('Nama Mata Pelajaran'),
              ),
              Expanded(
                flex: 2,
                child: _buildHeaderCell('Status'),
              ),
              if (_canManage)
                Expanded(
                  flex: 3,
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: _buildHeaderCell('Aksi'),
                  ),
                ),
            ],
          ),
        ),

        // Table Rows
        for (int i = 0; i < _subjects.length; i++) ...[
          _buildSubjectRow(_subjects[i]),
          if (i < _subjects.length - 1)
            const Divider(height: 1, color: _borderColor),
        ],
      ],
    );
  }

  Widget _buildHeaderCell(String label) {
    return Text(
      label,
      style: GoogleFonts.poppins(
        fontSize: 12,
        fontWeight: FontWeight.w600,
        color: const Color(0xFF4B5563),
      ),
    );
  }

  Widget _buildSubjectRow(SubjectItem item) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          // Kode Mata Pelajaran
          Expanded(
            flex: 2,
            child: Padding(
              padding: const EdgeInsets.only(right: 12),
              child: Text(
                item.code,
                style: GoogleFonts.poppins(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: _textDark,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ),

          // Nama Mata Pelajaran
          Expanded(
            flex: 5,
            child: Padding(
              padding: const EdgeInsets.only(right: 12),
              child: Text(
                item.name,
                style: GoogleFonts.poppins(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  color: _textDark,
                ),
              ),
            ),
          ),

          // Status
          Expanded(
            flex: 2,
            child: Align(
              alignment: Alignment.centerLeft,
              child: MasterDataStatusBadge(isActive: item.isActive),
            ),
          ),

          // Aksi (khusus Admin / Waka Kurikulum)
          if (_canManage)
            Expanded(
              flex: 3,
              child: Align(
                alignment: Alignment.centerRight,
                child: Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  alignment: WrapAlignment.end,
                  children: [
                    _buildTableActionButton(
                      label: 'Edit',
                      textColor: _textDark,
                      borderColor: const Color(0xFFD1D5DB),
                      onPressed: () => _openEditSubject(item),
                    ),
                    if (item.isActive)
                      _buildTableActionButton(
                        label: 'Nonaktifkan',
                        textColor: _dangerRed,
                        borderColor: const Color(0xFFFCA5A5),
                        onPressed: () => _confirmToggleStatus(item),
                      )
                    else
                      _buildTableActionButton(
                        label: 'Aktifkan',
                        textColor: _successGreen,
                        borderColor: const Color(0xFF86EFAC),
                        onPressed: () => _confirmToggleStatus(item),
                      ),
                    if (item.canBeDeletedPermanently)
                      _buildTableActionButton(
                        label: 'Hapus',
                        textColor: _dangerRed,
                        borderColor: const Color(0xFFFECACA),
                        backgroundColor: const Color(0xFFFEF2F2),
                        onPressed: () => _confirmDeleteSubject(item),
                      ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildTableActionButton({
    required String label,
    required Color textColor,
    required Color borderColor,
    Color backgroundColor = Colors.white,
    required VoidCallback onPressed,
  }) {
    return OutlinedButton(
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        backgroundColor: backgroundColor,
        foregroundColor: textColor,
        side: BorderSide(color: borderColor),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        minimumSize: const Size(0, 32),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(7)),
      ),
      child: Text(
        label,
        style: GoogleFonts.poppins(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: textColor,
        ),
      ),
    );
  }

  Widget _buildPaginationFooter(bool isCompact) {
    final start = _total == 0 ? 0 : ((_page - 1) * _limit) + 1;
    final end = (_page * _limit).clamp(0, _total);

    final infoText = Text(
      _total == 0
          ? 'Menampilkan 0 mata pelajaran'
          : 'Menampilkan $start–$end dari $_total mata pelajaran',
      style: GoogleFonts.poppins(fontSize: 12, color: _textMuted),
    );

    final controls = Wrap(
      spacing: 6,
      runSpacing: 6,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        _buildPageNavButton(
          label: 'Sebelumnya',
          enabled: _page > 1,
          onTap: () => _fetchSubjects(targetPage: _page - 1),
        ),
        for (int p = 1; p <= _totalPages; p++)
          InkWell(
            borderRadius: BorderRadius.circular(7),
            onTap: p == _page ? null : () => _fetchSubjects(targetPage: p),
            child: Container(
              width: 32,
              height: 32,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: p == _page ? _primaryBlue : Colors.white,
                borderRadius: BorderRadius.circular(7),
                border: Border.all(
                  color: p == _page ? _primaryBlue : _borderColor,
                ),
              ),
              child: Text(
                '$p',
                style: GoogleFonts.poppins(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: p == _page ? Colors.white : _textDark,
                ),
              ),
            ),
          ),
        _buildPageNavButton(
          label: 'Berikutnya',
          enabled: _page < _totalPages,
          onTap: () => _fetchSubjects(targetPage: _page + 1),
        ),
      ],
    );

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: _borderColor)),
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

  Widget _buildPageNavButton({
    required String label,
    required bool enabled,
    required VoidCallback onTap,
  }) {
    return OutlinedButton(
      onPressed: enabled ? onTap : null,
      style: OutlinedButton.styleFrom(
        foregroundColor: _textDark,
        disabledForegroundColor: _textSubtle,
        side: const BorderSide(color: _borderColor),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        minimumSize: const Size(0, 32),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(7)),
      ),
      child: Text(
        label,
        style: GoogleFonts.poppins(
          fontSize: 12,
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }

  Widget _buildLoadingShimmer() {
    return AnimatedBuilder(
      animation: _shimmerController,
      builder: (context, _) {
        final shade = Color.lerp(
          const Color(0xFFF3F4F6),
          const Color(0xFFE5E7EB),
          _shimmerController.value,
        )!;
        return Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            children: List.generate(
              4,
              (index) => Padding(
                padding: EdgeInsets.only(bottom: index == 3 ? 0 : 14),
                child: Row(
                  children: [
                    Container(
                      width: 90,
                      height: 18,
                      decoration: BoxDecoration(
                        color: shade,
                        borderRadius: BorderRadius.circular(6),
                      ),
                    ),
                    const SizedBox(width: 20),
                    Expanded(
                      child: Container(
                        height: 18,
                        decoration: BoxDecoration(
                          color: shade,
                          borderRadius: BorderRadius.circular(6),
                        ),
                      ),
                    ),
                    const SizedBox(width: 20),
                    Container(
                      width: 72,
                      height: 22,
                      decoration: BoxDecoration(
                        color: shade,
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildEmptyState() {
    final hasFilter = _searchController.text.trim().isNotEmpty ||
        _selectedStatusFilter != null;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 44),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: const Color(0xFFF3F4F6),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(
                Icons.auto_stories_outlined,
                size: 24,
                color: _textMuted,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              hasFilter
                  ? 'Tidak ada mata pelajaran yang cocok'
                  : 'Belum ada data mata pelajaran',
              style: GoogleFonts.poppins(
                fontSize: 14.5,
                fontWeight: FontWeight.w600,
                color: _textDark,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              hasFilter
                  ? 'Coba ubah kata kunci pencarian atau reset filter status.'
                  : 'Tambahkan mata pelajaran baru untuk mulai mengisi katalog.',
              textAlign: TextAlign.center,
              style: GoogleFonts.poppins(fontSize: 12.5, color: _textMuted),
            ),
            if (hasFilter) ...[
              const SizedBox(height: 14),
              OutlinedButton.icon(
                onPressed: _resetFilters,
                icon: const Icon(Icons.refresh_rounded, size: 16),
                label: Text(
                  'Reset Filter',
                  style: GoogleFonts.poppins(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                style: OutlinedButton.styleFrom(
                  foregroundColor: _primaryBlue,
                  side: const BorderSide(color: Color(0xFFBFDBFE)),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildErrorState() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 44),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.error_outline_rounded,
              size: 36,
              color: _dangerRed,
            ),
            const SizedBox(height: 10),
            Text(
              _errorMessage ?? 'Gagal memuat data mata pelajaran.',
              textAlign: TextAlign.center,
              style: GoogleFonts.poppins(
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                color: _textDark,
              ),
            ),
            const SizedBox(height: 14),
            ElevatedButton.icon(
              onPressed: () => _fetchSubjects(),
              icon: const Icon(Icons.refresh_rounded, size: 16),
              label: Text(
                'Coba Lagi',
                style: GoogleFonts.poppins(
                  fontSize: 12.5,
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
}
