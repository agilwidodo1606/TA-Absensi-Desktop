import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../services/auth_service.dart';
import '../services/user_management_service.dart';
import '../widgets/app_sidebar.dart';
import '../widgets/master_data_navigator.dart';
import '../widgets/master_data_top_bar.dart';
import 'access_denied_page.dart';

/// Halaman Hak Akses Pengguna & Kondisi Sistem (Epic 2 & 3 - RBAC & State)
///
/// Menggabungkan:
/// - Tema & sidebar gelap reusable (`AppSidebar` dengan menu `Hak akses` aktif)
/// - Header atas `Hak Akses` (`16px` bold)
/// - Matriks Hak Akses Master Data (F3.1–F3.5) + Matriks Permission Live (`GET /api/v1/permissions/matrix`)
/// - 3 Kartu Kondisi Sistem: Akses Ditolak (403), Data Kosong, Data Tidak Ditemukan
/// - 4 Banner Notifikasi & Pesan Sistem (Sukses, Error, Peringatan, Info)
class AccessControlPage extends StatefulWidget {
  final String roleBadgeLabel;
  final String userName;
  final String userSubtitle;
  final bool enableRoleSwitcher;
  final ValueChanged<String>? onSidebarNavigate;

  const AccessControlPage({
    super.key,
    this.roleBadgeLabel = 'Admin',
    this.userName = 'Budi Santoso, S.Kom',
    this.userSubtitle = 'Administrator Sistem',
    this.enableRoleSwitcher = false,
    this.onSidebarNavigate,
  });

  @override
  State<AccessControlPage> createState() => _AccessControlPageState();
}

class _AccessControlPageState extends State<AccessControlPage> {
  static const Color _pageBg = Color(0xFFF5F6FA);
  static const Color _borderColor = Color(0xFFE5E7EB);
  static const Color _textDark = Color(0xFF1E1B2E);
  static const Color _textMuted = Color(0xFF6B7280);
  static const Color _tableHeaderBg = Color(0xFFF3F4F6);

  PermissionMatrixData? _liveMatrix;
  bool _isLoadingMatrix = false;
  String? _matrixError;

  @override
  void initState() {
    super.initState();
    if (AuthService.accessToken != null &&
        AuthService.accessToken!.isNotEmpty) {
      _loadPermissionMatrix();
    }
  }

  Future<void> _loadPermissionMatrix() async {
    setState(() {
      _isLoadingMatrix = true;
      _matrixError = null;
    });
    try {
      final matrix = await UserManagementService.shared.getPermissionMatrix();
      if (!mounted) return;
      setState(() {
        _liveMatrix = matrix;
        _isLoadingMatrix = false;
      });
    } on UserAdminApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoadingMatrix = false;
        _matrixError = e.message;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoadingMatrix = false;
        _matrixError = 'Gagal memuat matriks hak akses dari backend: $e';
      });
    }
  }

  void _handleSidebarTap(BuildContext context, String menu) {
    if (menu == AppSidebar.menuHakAkses) return;
    if (widget.onSidebarNavigate != null) {
      widget.onSidebarNavigate!(menu);
      return;
    }
    MasterDataNavigator.navigate(
      context,
      menu,
      currentMenu: AppSidebar.menuHakAkses,
      enableRoleSwitcher: widget.enableRoleSwitcher,
    );
  }

  @override
  Widget build(BuildContext context) {
    final hideSidebar = EmbeddedSidebarScope.isEmbedded(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth >= 960;
        final isCompact = constraints.maxWidth < 760;

        return Scaffold(
          backgroundColor: _pageBg,
          drawer: (isWide || hideSidebar)
              ? null
              : AppSidebarDrawer(
                  selectedMenu: AppSidebar.menuHakAkses,
                  onSelectMenu: (menu) => _handleSidebarTap(context, menu),
                ),
          body: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (isWide && !hideSidebar)
                SizedBox(
                  width: AppSidebar.sidebarWidth,
                  child: AppSidebar(
                    selectedMenu: AppSidebar.menuHakAkses,
                    onSelectMenu: (menu) => _handleSidebarTap(context, menu),
                  ),
                ),
              Expanded(
                child: Column(
                  children: [
                    MasterDataTopBar(
                      isWide: isWide,
                      breadcrumbs: const ['Hak Akses'],
                      roleBadgeLabel: widget.roleBadgeLabel,
                      userName: widget.userName,
                      userSubtitle: widget.userSubtitle,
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
                            Text(
                              'Hak Akses Pengguna & Kondisi Sistem',
                              style: GoogleFonts.poppins(
                                fontSize: 24,
                                fontWeight: FontWeight.w700,
                                color: _textDark,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Matriks kewenangan 6 peran pengguna serta tampilan standar untuk state akses ditolak, data kosong, data tidak ditemukan, dan notifikasi sistem.',
                              style: GoogleFonts.poppins(
                                fontSize: 13,
                                color: _textMuted,
                              ),
                            ),
                            const SizedBox(height: 20),

                            // 1. Kartu Matriks Hak Akses Master Data
                            _buildPermissionMatrixCard(isCompact),
                            const SizedBox(height: 20),

                            // 1b. Matriks Permission Live dari Backend (GET /api/v1/permissions/matrix)
                            if (_isLoadingMatrix ||
                                _liveMatrix != null ||
                                _matrixError != null) ...[
                              _buildLiveBackendMatrixCard(),
                              const SizedBox(height: 20),
                            ],

                            // 2. Tiga Kartu Kondisi Sistem (403, Kosong, Tidak Ditemukan)
                            _buildSystemStatesSection(context, isCompact),
                            const SizedBox(height: 20),

                            // 3. Kartu Notifikasi & Pesan Sistem
                            _buildSystemNotificationsCard(isCompact),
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

  Widget _buildLiveBackendMatrixCard() {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _borderColor),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Matriks Permission RBAC (Backend Live)',
                  style: GoogleFonts.poppins(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: _textDark,
                  ),
                ),
                TextButton.icon(
                  onPressed: _isLoadingMatrix ? null : _loadPermissionMatrix,
                  icon: const Icon(Icons.refresh_rounded, size: 16),
                  label: Text(
                    'Muat Ulang',
                    style: GoogleFonts.poppins(fontSize: 12),
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1, color: _borderColor),
          if (_isLoadingMatrix)
            const Padding(
              padding: EdgeInsets.all(24),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_matrixError != null)
            Padding(
              padding: const EdgeInsets.all(20),
              child: Text(
                _matrixError!,
                style: GoogleFonts.poppins(
                  fontSize: 12.5,
                  color: const Color(0xFFDC2626),
                ),
              ),
            )
          else if (_liveMatrix != null)
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: DataTable(
                headingRowColor: WidgetStateProperty.all(_tableHeaderBg),
                columns: [
                  DataColumn(
                    label: Text(
                      'Permission',
                      style: GoogleFonts.poppins(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: _textDark,
                      ),
                    ),
                  ),
                  for (final role in _liveMatrix!.roles)
                    DataColumn(
                      label: Text(
                        UserManagementService.backendRoleToUiLabel(
                          role.name,
                          role.label,
                        ),
                        style: GoogleFonts.poppins(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: _textDark,
                        ),
                      ),
                    ),
                ],
                rows: _liveMatrix!.permissions.map((perm) {
                  return DataRow(
                    cells: [
                      DataCell(
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              perm.code,
                              style: GoogleFonts.poppins(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: _textDark,
                              ),
                            ),
                            if (perm.description != null &&
                                perm.description!.isNotEmpty)
                              Text(
                                perm.description!,
                                style: GoogleFonts.poppins(
                                  fontSize: 11,
                                  color: _textMuted,
                                ),
                              ),
                          ],
                        ),
                      ),
                      for (final role in _liveMatrix!.roles)
                        DataCell(
                          Center(
                            child: Icon(
                              _liveMatrix!.hasPermission(role.id, perm.id)
                                  ? Icons.check_circle_rounded
                                  : Icons.remove_circle_outline_rounded,
                              size: 18,
                              color: _liveMatrix!.hasPermission(role.id, perm.id)
                                  ? const Color(0xFF15803D)
                                  : const Color(0xFFD1D5DB),
                            ),
                          ),
                        ),
                    ],
                  );
                }).toList(),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildPermissionMatrixCard(bool isCompact) {
    const rows = [
      (
        role: 'Admin & Waka Kurikulum',
        siswa: 'Lihat & Ubah Seluruh Siswa',
        siswaColor: Color(0xFF15803D),
        others: 'Kelola Penuh',
        othersColor: Color(0xFF15803D),
      ),
      (
        role: 'Waka Kesiswaan',
        siswa: 'Lihat Seluruh Siswa (Read-Only)',
        siswaColor: Color(0xFF1D5CE5),
        others: 'Tidak Ada Akses',
        othersColor: Color(0xFF6B7280),
      ),
      (
        role: 'Wali Kelas',
        siswa: 'Lihat Siswa Kelas Tanggung Jawabnya',
        siswaColor: Color(0xFF1D5CE5),
        others: 'Tidak Ada Akses',
        othersColor: Color(0xFF6B7280),
      ),
      (
        role: 'Guru & Siswa',
        siswa: 'Akses Ditolak',
        siswaColor: Color(0xFFDC2626),
        others: 'Akses Ditolak',
        othersColor: Color(0xFFDC2626),
      ),
    ];

    Widget buildTable() {
      return Column(
        children: [
          Container(
            color: _tableHeaderBg,
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            child: Row(
              children: [
                Expanded(flex: 3, child: _headerText('Peran')),
                Expanded(flex: 4, child: _headerText('Data Siswa (F3.1)')),
                Expanded(
                  flex: 4,
                  child: _headerText('Guru, Kelas, Mapel, TA (F3.2–F3.5)'),
                ),
              ],
            ),
          ),
          for (int i = 0; i < rows.length; i++) ...[
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
              child: Row(
                children: [
                  Expanded(
                    flex: 3,
                    child: Padding(
                      padding: const EdgeInsets.only(right: 12),
                      child: Text(
                        rows[i].role,
                        style: GoogleFonts.poppins(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: _textDark,
                        ),
                      ),
                    ),
                  ),
                  Expanded(
                    flex: 4,
                    child: Padding(
                      padding: const EdgeInsets.only(right: 12),
                      child: Text(
                        rows[i].siswa,
                        style: GoogleFonts.poppins(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w500,
                          color: rows[i].siswaColor,
                        ),
                      ),
                    ),
                  ),
                  Expanded(
                    flex: 4,
                    child: Text(
                      rows[i].others,
                      style: GoogleFonts.poppins(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w500,
                        color: rows[i].othersColor,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            if (i < rows.length - 1)
              const Divider(height: 1, color: _borderColor),
          ],
        ],
      );
    }

    return Container(
      width: double.infinity,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 14),
            child: Text(
              'Matriks Hak Akses Master Data',
              style: GoogleFonts.poppins(
                fontSize: 15.5,
                fontWeight: FontWeight.w700,
                color: _textDark,
              ),
            ),
          ),
          const Divider(height: 1, color: _borderColor),
          if (isCompact)
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: SizedBox(width: 680, child: buildTable()),
            )
          else
            buildTable(),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 11),
            decoration: const BoxDecoration(
              color: Color(0xFFF9FAFB),
              border: Border(top: BorderSide(color: _borderColor)),
            ),
            child: Text(
              'Catatan PRD v1.1: Guru Mapel memiliki akses lihat-saja untuk mata pelajaran yang diampu (F3.4) & daftar kelas (F3.3); pembuatan & penghapusan Tahun Ajaran (F3.5) dibatasi khusus Admin.',
              style: GoogleFonts.poppins(
                fontSize: 11.5,
                color: _textMuted,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _headerText(String label) {
    return Text(
      label,
      style: GoogleFonts.poppins(
        fontSize: 12,
        fontWeight: FontWeight.w600,
        color: const Color(0xFF4B5563),
      ),
    );
  }

  Widget _buildSystemStatesSection(BuildContext context, bool isCompact) {
    final cards = [
      _buildStateCard(
        icon: Icons.gpp_bad_outlined,
        iconBg: const Color(0xFFFEE2E2),
        iconColor: const Color(0xFFDC2626),
        borderColor: const Color(0xFFFCA5A5),
        title: 'Akses Ditolak (403)',
        description:
            'Peran Guru dan Siswa tidak memiliki akses pengelolaan Master Data. Hubungi Admin jika memerlukan perubahan.',
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => AccessDeniedPage(
                onBackToDashboard: () => Navigator.of(context).pop(),
              ),
            ),
          );
        },
      ),
      _buildStateCard(
        icon: Icons.inbox_outlined,
        iconBg: const Color(0xFFF3F4F6),
        iconColor: const Color(0xFF4B5563),
        borderColor: _borderColor,
        title: 'Data Kosong',
        description:
            'Belum ada data yang terdaftar pada sistem. Gunakan tombol Tambah untuk membuat data pertama.',
      ),
      _buildStateCard(
        icon: Icons.find_in_page_outlined,
        iconBg: const Color(0xFFFEF3C7),
        iconColor: const Color(0xFFB45309),
        borderColor: _borderColor,
        title: 'Data Tidak Ditemukan',
        description:
            'Data yang Anda cari tidak ditemukan atau pencarian tidak menemukan hasil yang sesuai.',
      ),
    ];

    if (isCompact) {
      return Column(
        children: [
          for (int i = 0; i < cards.length; i++) ...[
            cards[i],
            if (i < cards.length - 1) const SizedBox(height: 14),
          ],
        ],
      );
    }

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(child: cards[0]),
          const SizedBox(width: 16),
          Expanded(child: cards[1]),
          const SizedBox(width: 16),
          Expanded(child: cards[2]),
        ],
      ),
    );
  }

  Widget _buildStateCard({
    required IconData icon,
    required Color iconBg,
    required Color iconColor,
    required Color borderColor,
    required String title,
    required String description,
    VoidCallback? onTap,
  }) {
    final content = Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 26),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: iconBg,
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 22, color: iconColor),
          ),
          const SizedBox(height: 14),
          Text(
            title,
            textAlign: TextAlign.center,
            style: GoogleFonts.poppins(
              fontSize: 14.5,
              fontWeight: FontWeight.w700,
              color: _textDark,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            description,
            textAlign: TextAlign.center,
            style: GoogleFonts.poppins(
              fontSize: 12,
              color: _textMuted,
              height: 1.5,
            ),
          ),
        ],
      ),
    );

    if (onTap != null) {
      return InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: content,
      );
    }
    return content;
  }

  Widget _buildSystemNotificationsCard(bool isCompact) {
    final alerts = [
      _buildNotificationTile(
        icon: Icons.check_circle_outline_rounded,
        bgColor: const Color(0xFFDCFCE7),
        borderColor: const Color(0xFFBBF7D0),
        textColor: const Color(0xFF166534),
        message: 'Data berhasil ditambahkan / Data berhasil diperbarui.',
      ),
      _buildNotificationTile(
        icon: Icons.error_outline_rounded,
        bgColor: const Color(0xFFFEE2E2),
        borderColor: const Color(0xFFF87171),
        textColor: const Color(0xFF991B1B),
        message:
            'Data gagal disimpan. Periksa kembali validasi NISN, kode mapel, atau nama kelas.',
      ),
      _buildNotificationTile(
        icon: Icons.block_rounded,
        bgColor: const Color(0xFFFEF3C7),
        borderColor: const Color(0xFFF59E0B),
        textColor: const Color(0xFF92400E),
        message:
            'Data tidak boleh dihapus karena masih digunakan oleh siswa, guru, atau jadwal.',
      ),
      _buildNotificationTile(
        icon: Icons.event_available_outlined,
        bgColor: const Color(0xFFE0F2FE),
        borderColor: const Color(0xFFBAE6FD),
        textColor: const Color(0xFF1E40AF),
        message:
            'Tahun ajaran sudah aktif. Mengaktifkan tahun ajaran baru menonaktifkan yang lama.',
      ),
    ];

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Notifikasi & Pesan Sistem',
            style: GoogleFonts.poppins(
              fontSize: 15.5,
              fontWeight: FontWeight.w700,
              color: _textDark,
            ),
          ),
          const SizedBox(height: 14),
          if (isCompact)
            Column(
              children: [
                for (int i = 0; i < alerts.length; i++) ...[
                  alerts[i],
                  if (i < alerts.length - 1) const SizedBox(height: 10),
                ],
              ],
            )
          else
            Column(
              children: [
                IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(child: alerts[0]),
                      const SizedBox(width: 14),
                      Expanded(child: alerts[1]),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(child: alerts[2]),
                      const SizedBox(width: 14),
                      Expanded(child: alerts[3]),
                    ],
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _buildNotificationTile({
    required IconData icon,
    required Color bgColor,
    required Color borderColor,
    required Color textColor,
    required String message,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(9),
        border: Border.all(color: borderColor),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Icon(icon, size: 18, color: textColor),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: GoogleFonts.poppins(
                fontSize: 12.5,
                fontWeight: FontWeight.w500,
                color: textColor,
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
