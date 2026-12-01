import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../services/academic_year_service.dart';
import '../widgets/app_sidebar.dart';
import '../widgets/master_data_navigator.dart';
import '../widgets/master_data_top_bar.dart';
import 'access_denied_page.dart';
import 'academic_year_form_page.dart';

export '../services/academic_year_service.dart';

/// Halaman Daftar Data Master Tahun Ajaran (Epic 3 - F3.5) -> GET /academic-years
///
/// Menggabungkan:
/// - Tema gelap & sidebar reusable terbaru (`AppSidebar` dengan menu `Tahun Ajaran` aktif)
/// - Header atas `Tahun Ajaran` (`16px` bold) tanpa mini breadcrumb dobel
/// - Banner Catatan Operasional Epic 10, tombol `+ Tambah Tahun Ajaran (Setup Awal)` khusus Admin,
///   aksi `Edit Tahun Ajaran` (Admin/Waka Kurikulum) dan `Hapus` kondisional khusus Admin
/// - Tidak menyediakan tombol Next Semester / Naik Kelas (kewenangan penuh Epic 10)
class AcademicYearDataPage extends StatefulWidget {
  final AcademicYearApiService apiService;
  final AcademicYearUserRole currentRole;
  final String currentUserName;

  /// Role switcher hanya untuk pengujian standalone (`academic_year_module_main.dart`),
  /// default `false` agar tidak tampil di aplikasi produksi.
  final bool enableRoleSwitcher;
  final ValueChanged<String>? onSidebarNavigate;

  const AcademicYearDataPage({
    super.key,
    required this.apiService,
    this.currentRole = AcademicYearUserRole.admin,
    this.currentUserName = 'Budi Santoso, S.Kom',
    this.enableRoleSwitcher = false,
    this.onSidebarNavigate,
  });

  @override
  State<AcademicYearDataPage> createState() => _AcademicYearDataPageState();
}

class _AcademicYearDataPageState extends State<AcademicYearDataPage>
    with SingleTickerProviderStateMixin {
  static const Color _pageBg = Color(0xFFF5F6FA);
  static const Color _borderColor = Color(0xFFE5E7EB);
  static const Color _textDark = Color(0xFF1E1B2E);
  static const Color _textMuted = Color(0xFF6B7280);
  static const Color _textSubtle = Color(0xFF9CA3AF);
  static const Color _primaryBlue = Color(0xFF1D5CE5);
  static const Color _ctaDarkBg = Color(0xFF221C38);
  static const Color _dangerRed = Color(0xFFDC2626);
  static const Color _tableHeaderBg = Color(0xFFF3F4F6);

  late final AnimationController _shimmerController;
  AcademicYearUserRole _activeRole = AcademicYearUserRole.admin;

  List<AcademicYearItem> _items = [];
  int _total = 0;
  int _totalPages = 1;
  int _page = 1;
  final int _limit = 10;

  bool _isLoading = true;
  String? _errorMessage;

  bool get _canCreateOrDelete => _activeRole.canCreateOrDeleteAcademicYear;

  String? get _currentActiveYearName {
    for (final item in _items) {
      if (item.isActive) return item.name;
    }
    return null;
  }

  @override
  void initState() {
    super.initState();
    _activeRole = widget.currentRole;
    _shimmerController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    );
    if (_activeRole.canViewAcademicYear) {
      _fetchAcademicYears();
    } else {
      _isLoading = false;
    }
  }

  @override
  void didUpdateWidget(covariant AcademicYearDataPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.currentRole != widget.currentRole) {
      _switchRole(widget.currentRole);
    }
  }

  @override
  void dispose() {
    _shimmerController.dispose();
    super.dispose();
  }

  void _switchRole(AcademicYearUserRole role) {
    if (!role.canViewAcademicYear) {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => AccessDeniedPage(
            customMessage:
                'Anda tidak memiliki izin untuk mengakses modul Data Master Tahun Ajaran (403 Forbidden).',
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
    _fetchAcademicYears(targetPage: 1);
  }

  Future<void> _fetchAcademicYears({int? targetPage}) async {
    final nextPage = targetPage ?? _page;
    _shimmerController.repeat(reverse: true);
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final res = await widget.apiService.getAcademicYears(
        page: nextPage,
        limit: _limit,
        actorRole: _activeRole,
      );

      if (!mounted) return;
      _shimmerController.stop();
      setState(() {
        _items = res.items;
        _total = res.total;
        _totalPages = res.totalPages < 1 ? 1 : res.totalPages;
        _page = nextPage.clamp(1, _totalPages);
        _isLoading = false;
      });
    } on AcademicYearApiException catch (e) {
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
        _errorMessage = 'Gagal memuat data tahun ajaran. Silakan coba lagi.';
      });
    }
  }

  Future<void> _openCreateAcademicYear() async {
    if (!_canCreateOrDelete) return;
    final created = await Navigator.push<AcademicYearItem>(
      context,
      MaterialPageRoute(
        builder: (_) => AcademicYearFormPage(
          currentActiveYearName: _currentActiveYearName,
          apiService: widget.apiService,
          currentRole: _activeRole,
          currentUserName: widget.currentUserName,
          onSidebarNavigate: _handleSidebarMenu,
        ),
      ),
    );

    if (created != null && mounted) {
      _fetchAcademicYears(targetPage: 1);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Tahun ajaran "${created.name}" berhasil ditambahkan (ACADEMIC_YEAR_CREATED tercatat).',
            style: GoogleFonts.poppins(fontSize: 12.5),
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _openEditAcademicYear(AcademicYearItem item) async {
    final updated = await Navigator.push<AcademicYearItem>(
      context,
      MaterialPageRoute(
        builder: (_) => AcademicYearFormPage(
          academicYear: item,
          currentActiveYearName: _currentActiveYearName,
          apiService: widget.apiService,
          currentRole: _activeRole,
          currentUserName: widget.currentUserName,
          onSidebarNavigate: _handleSidebarMenu,
        ),
      ),
    );

    if (updated != null && mounted) {
      _fetchAcademicYears();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Tahun ajaran "${updated.name}" berhasil diperbarui (ACADEMIC_YEAR_UPDATED tercatat).',
            style: GoogleFonts.poppins(fontSize: 12.5),
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _confirmDeleteAcademicYear(AcademicYearItem item) async {
    if (!_canCreateOrDelete || !item.canBeDeletedPermanently) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        title: Text(
          'Hapus Tahun Ajaran?',
          style: GoogleFonts.poppins(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: _textDark,
          ),
        ),
        content: Text(
          'Tahun ajaran "${item.name}" belum memiliki kelas, jadwal, atau riwayat terkait. Hapus permanen baris ini?',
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
              'Ya, Hapus',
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
      await widget.apiService.deleteAcademicYear(
        id: item.id,
        actorRole: _activeRole,
      );
      if (!mounted) return;
      _fetchAcademicYears();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Tahun ajaran "${item.name}" berhasil dihapus permanen (ACADEMIC_YEAR_DELETED tercatat).',
            style: GoogleFonts.poppins(fontSize: 12.5),
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } on AcademicYearApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.message, style: GoogleFonts.poppins(fontSize: 12.5)),
          backgroundColor: _dangerRed,
          behavior: SnackBarBehavior.floating,
        ),
      );
      _fetchAcademicYears();
    }
  }

  void _handleSidebarMenu(String menu) {
    if (menu == AppSidebar.menuTahunAjaran) return;
    if (widget.onSidebarNavigate != null) {
      widget.onSidebarNavigate!(menu);
      return;
    }

    MasterDataNavigator.navigate(
      context,
      menu,
      currentMenu: AppSidebar.menuTahunAjaran,
      enableRoleSwitcher: widget.enableRoleSwitcher,
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!_activeRole.canViewAcademicYear) {
      return AccessDeniedPage(
        customMessage:
            'Role "${_activeRole.badgeLabel}" tidak memiliki izin untuk mengakses Data Master Tahun Ajaran (403 Forbidden).',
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
                  selectedMenu: AppSidebar.menuTahunAjaran,
                  onSelectMenu: _handleSidebarMenu,
                ),
          body: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (isWide)
                SizedBox(
                  width: AppSidebar.sidebarWidth,
                  child: AppSidebar(
                    selectedMenu: AppSidebar.menuTahunAjaran,
                    onSelectMenu: _handleSidebarMenu,
                  ),
                ),
              Expanded(
                child: Column(
                  children: [
                    MasterDataTopBar(
                      isWide: isWide,
                      breadcrumbs: const ['Master Data', 'Tahun Ajaran'],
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
                            const SizedBox(height: 16),

                            if (widget.enableRoleSwitcher) ...[
                              _buildStandaloneRoleTesterBar(isWide),
                              const SizedBox(height: 16),
                            ],

                            _buildOperationalNoteBanner(),
                            const SizedBox(height: 18),

                            _buildTableCard(isCompact),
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
          'Daftar Tahun Ajaran',
          style: GoogleFonts.poppins(
            fontSize: 24,
            fontWeight: FontWeight.w700,
            color: _textDark,
            letterSpacing: -0.2,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Hanya satu tahun ajaran yang boleh aktif pada satu waktu. Mengaktifkan tahun ajaran baru otomatis menonaktifkan tahun ajaran sebelumnya.',
          style: GoogleFonts.poppins(fontSize: 13, color: _textMuted),
        ),
      ],
    );

    // PRD F3.5: tombol Tambah Tahun Ajaran hanya tampil untuk Admin
    final addButton = ElevatedButton.icon(
      onPressed: _openCreateAcademicYear,
      icon: const Icon(Icons.add_rounded, size: 18, color: Colors.white),
      label: Text(
        'Tambah Tahun Ajaran (Setup Awal)',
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
          if (_canCreateOrDelete) ...[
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
        if (_canCreateOrDelete) ...[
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
                      'Admin penuh (termasuk Setup Awal & Hapus); Waka Kurikulum hanya lihat & koreksi metadata; role lain ditolak 403.',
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
          label: 'Admin (Penuh)',
          isSelected: _activeRole == AcademicYearUserRole.admin,
          onTap: () => _switchRole(AcademicYearUserRole.admin),
        ),
        _buildRolePill(
          label: 'Waka Kurikulum (Edit Metadata)',
          isSelected: _activeRole == AcademicYearUserRole.wakaKurikulum,
          onTap: () => _switchRole(AcademicYearUserRole.wakaKurikulum),
        ),
        _buildRolePill(
          label: 'Waka Kesiswaan / Guru (403)',
          isSelected: false,
          onTap: () => _switchRole(AcademicYearUserRole.guruMapel),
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

  /// Banner info biru persis sesuai desain Figma F3.5 & PRD.
  Widget _buildOperationalNoteBanner() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
      decoration: BoxDecoration(
        color: const Color(0xFFEFF6FF),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFBFDBFE)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.only(top: 1),
            child: Icon(
              Icons.info_outline_rounded,
              size: 18,
              color: Color(0xFF1D4ED8),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text.rich(
              TextSpan(
                style: GoogleFonts.poppins(
                  fontSize: 12.5,
                  color: const Color(0xFF1E3A8A),
                  height: 1.45,
                ),
                children: const [
                  TextSpan(
                    text: 'Catatan Operasional: ',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                  TextSpan(
                    text:
                        'Pembuatan tahun ajaran baru dalam operasional normal dilakukan melalui proses otomatis ',
                  ),
                  TextSpan(
                    text: 'Epic 10',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                  TextSpan(
                    text:
                        '. Tombol Tambah Tahun Ajaran pada F3.5 digunakan khusus untuk setup awal sistem dan pemulihan data terbatas.',
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTableCard(bool isCompact) {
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
          else if (_items.isEmpty)
            _buildEmptyState()
          else ...[
            if (isCompact)
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: SizedBox(
                  width: 820,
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
              Expanded(flex: 2, child: _buildHeaderCell('Nama Tahun Ajaran')),
              Expanded(flex: 2, child: _buildHeaderCell('Semester Aktif')),
              Expanded(flex: 2, child: _buildHeaderCell('Tanggal Mulai')),
              Expanded(flex: 2, child: _buildHeaderCell('Tanggal Selesai')),
              Expanded(flex: 2, child: _buildHeaderCell('Status')),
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

        for (int i = 0; i < _items.length; i++) ...[
          _buildRow(_items[i]),
          if (i < _items.length - 1)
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

  Widget _buildRow(AcademicYearItem item) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          // Nama Tahun Ajaran
          Expanded(
            flex: 2,
            child: Padding(
              padding: const EdgeInsets.only(right: 10),
              child: Text(
                item.name,
                style: GoogleFonts.poppins(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: _textDark,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ),

          // Semester Aktif
          Expanded(
            flex: 2,
            child: Padding(
              padding: const EdgeInsets.only(right: 10),
              child: Text(
                item.activeSemester.displayLabel,
                style: GoogleFonts.poppins(
                  fontSize: 13,
                  color: _textDark,
                ),
              ),
            ),
          ),

          // Tanggal Mulai
          Expanded(
            flex: 2,
            child: Padding(
              padding: const EdgeInsets.only(right: 10),
              child: Text(
                formatIndonesianDate(item.startDate),
                style: GoogleFonts.poppins(
                  fontSize: 12.5,
                  color: _textDark,
                ),
              ),
            ),
          ),

          // Tanggal Selesai
          Expanded(
            flex: 2,
            child: Padding(
              padding: const EdgeInsets.only(right: 10),
              child: Text(
                item.endDate != null ? formatIndonesianDate(item.endDate!) : '—',
                style: GoogleFonts.poppins(
                  fontSize: 12.5,
                  color: item.endDate != null ? _textDark : _textSubtle,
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

          // Aksi: Edit Tahun Ajaran + Hapus (khusus Admin & belum punya data terkait)
          Expanded(
            flex: 3,
            child: Align(
              alignment: Alignment.centerRight,
              child: Wrap(
                spacing: 8,
                runSpacing: 6,
                alignment: WrapAlignment.end,
                children: [
                  OutlinedButton(
                    onPressed: () => _openEditAcademicYear(item),
                    style: OutlinedButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: _textDark,
                      side: const BorderSide(color: Color(0xFFD1D5DB)),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 7,
                      ),
                      minimumSize: const Size(0, 32),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(7),
                      ),
                    ),
                    child: Text(
                      'Edit Tahun Ajaran',
                      style: GoogleFonts.poppins(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: _textDark,
                      ),
                    ),
                  ),
                  if (_canCreateOrDelete && item.canBeDeletedPermanently)
                    OutlinedButton(
                      onPressed: () => _confirmDeleteAcademicYear(item),
                      style: OutlinedButton.styleFrom(
                        backgroundColor: const Color(0xFFFEF2F2),
                        foregroundColor: _dangerRed,
                        side: const BorderSide(color: Color(0xFFFECACA)),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 7,
                        ),
                        minimumSize: const Size(0, 32),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(7),
                        ),
                      ),
                      child: Text(
                        'Hapus',
                        style: GoogleFonts.poppins(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: _dangerRed,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPaginationFooter(bool isCompact) {
    final start = _total == 0 ? 0 : ((_page - 1) * _limit) + 1;
    final end = (_page * _limit).clamp(0, _total);

    final infoText = Text(
      _total == 0
          ? 'Menampilkan 0 tahun ajaran'
          : 'Menampilkan $start–$end dari $_total tahun ajaran',
      style: GoogleFonts.poppins(fontSize: 12, color: _textMuted),
    );

    final controls = Wrap(
      spacing: 6,
      runSpacing: 6,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        for (int p = 1; p <= _totalPages; p++)
          InkWell(
            borderRadius: BorderRadius.circular(7),
            onTap: p == _page ? null : () => _fetchAcademicYears(targetPage: p),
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
              3,
              (index) => Padding(
                padding: EdgeInsets.only(bottom: index == 2 ? 0 : 14),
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
                Icons.calendar_month_outlined,
                size: 24,
                color: _textMuted,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'Belum ada data tahun ajaran',
              style: GoogleFonts.poppins(
                fontSize: 14.5,
                fontWeight: FontWeight.w600,
                color: _textDark,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Admin dapat menambahkan tahun ajaran pertama untuk setup awal sistem.',
              textAlign: TextAlign.center,
              style: GoogleFonts.poppins(fontSize: 12.5, color: _textMuted),
            ),
            if (_canCreateOrDelete) ...[
              const SizedBox(height: 14),
              ElevatedButton.icon(
                onPressed: _openCreateAcademicYear,
                icon: const Icon(Icons.add_rounded, size: 17),
                label: Text(
                  'Setup Tahun Ajaran Pertama',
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
              _errorMessage ?? 'Gagal memuat data tahun ajaran.',
              textAlign: TextAlign.center,
              style: GoogleFonts.poppins(
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                color: _textDark,
              ),
            ),
            const SizedBox(height: 14),
            ElevatedButton.icon(
              onPressed: () => _fetchAcademicYears(),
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
