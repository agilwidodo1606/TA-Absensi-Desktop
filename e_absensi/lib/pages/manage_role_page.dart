import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../services/auth_service.dart';
import '../services/user_management_service.dart';
import '../widgets/app_sidebar.dart';

void main() {
  runApp(const _StandaloneManageRoleApp());
}

class _StandaloneManageRoleApp extends StatelessWidget {
  const _StandaloneManageRoleApp();

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'E-Absensi - Kelola Role',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        textTheme: GoogleFonts.poppinsTextTheme(),
        scaffoldBackgroundColor: const Color(0xFFF5F6FA),
      ),
      home: const ManageRolePage(),
    );
  }
}

/// Data akun yang akan dikelola rolenya
class ManageRoleData {
  final int? userId;
  final String nama;
  final String email;
  final List<String> currentRoles; // Role staf yang dapat diubah
  final List<String> lockedRoles; // Role terkunci (Wali Kelas, Siswa, Siswa Inti)
  final bool isAdminSelf; // True jika akun yang diedit adalah akun Admin login sendiri
  final bool isSiswa; // True jika akun siswa
  final bool hasActiveTeachingAssignment; // True jika guru masih punya jadwal/penugasan aktif

  const ManageRoleData({
    this.userId,
    required this.nama,
    required this.email,
    required this.currentRoles,
    this.lockedRoles = const ['Wali Kelas'],
    this.isAdminSelf = false,
    this.isSiswa = false,
    this.hasActiveTeachingAssignment = true,
  });

  static const defaultData = ManageRoleData(
    nama: 'Ahmad Fauzi',
    email: 'ahmadfauzi@gmail.com',
    currentRoles: ['Guru Mata Pelajaran', 'Waka Kurikulum'],
    lockedRoles: ['Wali Kelas'],
    isAdminSelf: false,
    isSiswa: false,
    hasActiveTeachingAssignment: true,
  );
}

/// Panel Kelola Role (Sesuai Spesifikasi 6. Panel Kelola Role)
/// Dipicu dari tombol "Kelola Role" di Detail Akun.
class ManageRolePage extends StatefulWidget {
  final ManageRoleData data;

  const ManageRolePage({
    super.key,
    this.data = ManageRoleData.defaultData,
  });

  @override
  State<ManageRolePage> createState() => _ManageRolePageState();
}

class _ManageRolePageState extends State<ManageRolePage> {
  // ── Warna tema ────────────────────────────────────────────
  static const Color sidebarBg = Color(0xFF221C38);
  static const Color sidebarActivePill = Color(0xFF383153);
  static const Color sidebarTextMuted = Color(0xFF9E9AA8);
  static const Color pageBg = Color(0xFFF5F6FA);
  static const Color cardBorderColor = Color(0xFFE5E7EB);
  static const Color textDark = Color(0xFF1E1B2E);
  static const Color textMuted = Color(0xFF6B7280);
  static const Color textSubtle = Color(0xFF9CA3AF);
  static const Color primaryPurple = Color(0xFF6C4AB6);
  static const Color successGreen = Color(0xFF16A34A);
  static const Color errorRed = Color(0xFFDC2626);

  final String _selectedMenu = 'Manajemen akun';

  // 4 Role Staf yang dapat diubah sesuai spesifikasi
  final List<String> _availableRoles = [
    'Admin/Staf Kurikulum',
    'Waka Kurikulum',
    'Waka Kesiswaan',
    'Guru Mata Pelajaran',
  ];

  // Role yang saat ini dipilih
  late Set<String> _selectedRoles;
  late Set<String> _initialRoles;

  // State Error
  String? _roleError;
  String? _teachingAssignmentBannerError;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    // Sinkronisasi nama role jika nama lama menggunakan 'Admin'
    final mappedRoles = widget.data.currentRoles.map((r) {
      if (r == 'Admin') return 'Admin/Staf Kurikulum';
      return r;
    }).toSet();

    _selectedRoles = Set.from(mappedRoles);
    _initialRoles = Set.from(mappedRoles);
  }

  // Interaksi toggle checkbox dengan dialog konfirmasi saat mencabut role
  Future<void> _handleRoleToggle(String role) async {
    // 1. Akun siswa read-only
    if (widget.data.isSiswa) return;

    // 2. Admin pada akun sendiri tidak dapat dicabut
    if (role == 'Admin/Staf Kurikulum' && widget.data.isAdminSelf) return;

    final isCurrentlySelected = _selectedRoles.contains(role);

    if (isCurrentlySelected) {
      // Dialog konfirmasi tambahan saat role di-uncheck (dicabut, bukan ditambah)
      final confirmed = await _showRevokeRoleDialog(role);
      if (confirmed == true) {
        setState(() {
          _selectedRoles.remove(role);
          _validateMinimumRole();
        });
      }
    } else {
      // Menambah role (langsung dicentang tanpa konfirmasi)
      setState(() {
        _selectedRoles.add(role);
        _roleError = null;
        _teachingAssignmentBannerError = null;
      });
    }
  }

  void _validateMinimumRole() {
    final totalRemaining = _selectedRoles.length + widget.data.lockedRoles.length;
    if (totalRemaining == 0) {
      _roleError = 'Akun harus memiliki minimal 1 role';
    } else {
      _roleError = null;
    }
  }

  // Dialog Konfirmasi Pencabutan Role
  Future<bool?> _showRevokeRoleDialog(String roleTitle) {
    return showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
        ),
        title: Text(
          'Konfirmasi Pencabutan Role',
          style: GoogleFonts.poppins(
            fontWeight: FontWeight.w700,
            fontSize: 16,
            color: textDark,
          ),
        ),
        content: Text(
          'Yakin mencabut role $roleTitle dari akun ini?',
          style: GoogleFonts.poppins(
            fontSize: 13.5,
            color: textDark,
          ),
        ),
        actions: [
          OutlinedButton(
            onPressed: () => Navigator.pop(ctx, false),
            style: OutlinedButton.styleFrom(
              side: const BorderSide(color: cardBorderColor),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            child: Text(
              'Batal',
              style: GoogleFonts.poppins(
                fontWeight: FontWeight.w500,
                color: textMuted,
              ),
            ),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: errorRed,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
              elevation: 0,
            ),
            child: Text(
              'Ya, Cabut',
              style: GoogleFonts.poppins(
                fontWeight: FontWeight.w600,
                color: Colors.white,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _saveRoles() async {
    if (_isSaving) return;

    // 1. Validasi minimal 1 role
    final totalRoles = _selectedRoles.length + widget.data.lockedRoles.length;
    if (totalRoles == 0) {
      setState(() {
        _roleError = 'Akun harus memiliki minimal 1 role';
      });
      return;
    }

    final canCallBackend = widget.data.userId != null &&
        AuthService.accessToken != null &&
        AuthService.accessToken!.isNotEmpty;

    if (canCallBackend) {
      setState(() {
        _isSaving = true;
        _roleError = null;
        _teachingAssignmentBannerError = null;
      });
      try {
        final updated = await UserManagementService.shared.replaceUserRoles(
          id: widget.data.userId!,
          roles: _selectedRoles.toList(),
        );
        if (!mounted) return;
        setState(() => _isSaving = false);

        final updatedRoles = updated.roles
            .map((r) => UserManagementService.backendRoleToUiLabel(r.name, r.label))
            .toList();

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Role akun "${widget.data.nama}" berhasil diperbarui!',
              style: GoogleFonts.poppins(fontSize: 13),
            ),
            backgroundColor: successGreen,
            duration: const Duration(seconds: 2),
          ),
        );

        if (Navigator.canPop(context)) {
          Navigator.pop(context, updatedRoles);
        }
        return;
      } on UserAdminApiException catch (e) {
        if (!mounted) return;
        setState(() {
          _isSaving = false;
          _teachingAssignmentBannerError = e.message;
        });
        return;
      } catch (e) {
        if (!mounted) return;
        setState(() {
          _isSaving = false;
          _teachingAssignmentBannerError = 'Gagal memperbarui role: $e';
        });
        return;
      }
    }

    // 2. Validasi offline: Guru Mapel masih punya penugasan aktif saat dicabut
    final wasGuruMapel = _initialRoles.contains('Guru Mata Pelajaran');
    final isGuruMapelNow = _selectedRoles.contains('Guru Mata Pelajaran');
    if (wasGuruMapel && !isGuruMapelNow && widget.data.hasActiveTeachingAssignment) {
      setState(() {
        _teachingAssignmentBannerError =
            'Role Guru Mata Pelajaran tidak dapat dicabut karena masih memiliki penugasan mengajar aktif. Selesaikan atau pindahkan penugasannya terlebih dahulu.';
      });
      return;
    }

    setState(() {
      _roleError = null;
      _teachingAssignmentBannerError = null;
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Role akun "${widget.data.nama}" berhasil diperbarui!',
          style: GoogleFonts.poppins(fontSize: 13),
        ),
        backgroundColor: successGreen,
        duration: const Duration(seconds: 2),
      ),
    );

    final updatedRoles = [
      ..._selectedRoles,
      ...widget.data.lockedRoles,
    ];

    if (Navigator.canPop(context)) {
      Navigator.pop(context, updatedRoles);
    }
  }

  // Menghitung akses gabungan akun secara live dari seluruh role yang aktif
  List<String> get _liveCombinedPermissions {
    final permissions = <String>{};
    final allActive = {..._selectedRoles, ...widget.data.lockedRoles};

    if (allActive.contains('Admin/Staf Kurikulum')) {
      permissions.addAll([
        'Manajemen Pengguna, Staf & Akun Sekolah',
        'Pengaturan Hak Akses & Matriks Kebijakan',
        'Konfigurasi Sistem Aplikasi E-Absensi',
        'Akses Log Aktivitas & Rekapitulasi Menyeluruh',
      ]);
    }
    if (allActive.contains('Waka Kurikulum')) {
      permissions.addAll([
        'Penyusunan & Pengelolaan Jadwal Pelajaran',
        'Monitoring & Verifikasi Jurnal Mengajar Guru',
        'Rekapitulasi KBM & Kalender Akademik',
      ]);
    }
    if (allActive.contains('Waka Kesiswaan')) {
      permissions.addAll([
        'Rekap & Monitoring Kehadiran Siswa per Angkatan',
        'Pencatatan Rekap Pelanggaran Siswa',
        'Pengelolaan Presensi Kegiatan Sekolah',
      ]);
    }
    if (allActive.contains('Guru Mata Pelajaran')) {
      permissions.addAll([
        'Pengisian Jurnal Mata Pelajaran Harian',
        'Presensi Siswa Saat Jam Pembelajaran',
        'Melihat Jadwal Mengajar Pribadi',
      ]);
    }
    if (allActive.contains('Wali Kelas')) {
      permissions.addAll([
        'Monitoring & Rekap Kehadiran Siswa Kelas Binaan',
        'Validasi Surat Izin/Sakit Siswa',
      ]);
    }
    if (allActive.contains('Siswa') || allActive.contains('Siswa Inti')) {
      permissions.addAll([
        'Presensi Kehadiran Mandiri',
        'Melihat Jadwal Pelajaran Kelas & Riwayat Kehadiran',
      ]);
    }

    return permissions.toList();
  }

  @override
  Widget build(BuildContext context) {
    final hideSidebar = EmbeddedSidebarScope.isEmbedded(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth >= 960;
        return Scaffold(
          backgroundColor: pageBg,
          drawer: (isWide || hideSidebar) ? null : _buildSidebarDrawer(context),
          body: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (isWide && !hideSidebar)
                SizedBox(
                  width: 250,
                  child: _buildSidebarContent(context),
                ),
              Expanded(
                child: Column(
                  children: [
                    _buildTopHeader(isWide),
                    Expanded(
                      child: SingleChildScrollView(
                        padding: EdgeInsets.symmetric(
                          horizontal: isWide ? 36.0 : 16.0,
                          vertical: 22.0,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Heading: "Kelola Role — [Nama Akun]"
                            _buildPageHeading(),
                            const SizedBox(height: 20),

                            // Banner Error jika Guru Mapel penugasan masih aktif
                            if (_teachingAssignmentBannerError != null) ...[
                              _buildAssignmentErrorBanner(),
                              const SizedBox(height: 20),
                            ],

                            // Profil Akun
                            _buildProfileCard(),
                            const SizedBox(height: 20),

                            // Dua Kolom: Pindah Role (Kiri) & Akses Gabungan Live (Kanan)
                            _buildMainSection(isWide),
                            const SizedBox(height: 28),

                            // Tombol Batal & Simpan
                            _buildBottomActions(),
                            const SizedBox(height: 40),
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

  // ── Heading ─────────────────────────────────────────────────
  Widget _buildPageHeading() {
    // Sesuai spesifikasi: Judul panel: "Kelola Role — [Nama Akun]"
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Kelola Role — ${widget.data.nama}',
          style: GoogleFonts.poppins(
            fontSize: 22,
            fontWeight: FontWeight.w700,
            color: textDark,
            letterSpacing: -0.2,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Atur Role Yang Dimiliki Pengguna.',
          style: GoogleFonts.poppins(
            fontSize: 13.5,
            fontWeight: FontWeight.w400,
            color: textMuted,
          ),
        ),
      ],
    );
  }

  // Banner Error Penugasan Guru Mata Pelajaran
  Widget _buildAssignmentErrorBanner() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: const Color(0xFFFEE2E2),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFFECACA)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.error_outline_rounded,
            size: 20,
            color: errorRed,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              _teachingAssignmentBannerError!,
              style: GoogleFonts.poppins(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: const Color(0xFF991B1B),
                height: 1.4,
              ),
            ),
          ),
          GestureDetector(
            onTap: () {
              setState(() => _teachingAssignmentBannerError = null);
            },
            child: const Icon(
              Icons.close_rounded,
              size: 18,
              color: Color(0xFF991B1B),
            ),
          ),
        ],
      ),
    );
  }

  // ── Profil Akun ──────────────────────────────────────────────
  Widget _buildProfileCard() {
    final initials = widget.data.nama
        .trim()
        .split(' ')
        .take(2)
        .map((w) => w.isNotEmpty ? w[0].toUpperCase() : '')
        .join();

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: cardBorderColor),
      ),
      child: Row(
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: const Color(0xFFD1D5DB),
              borderRadius: BorderRadius.circular(28),
            ),
            alignment: Alignment.center,
            child: Text(
              initials,
              style: GoogleFonts.poppins(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: const Color(0xFF374151),
              ),
            ),
          ),
          const SizedBox(width: 16),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                widget.data.nama,
                style: GoogleFonts.poppins(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: textDark,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                widget.data.email,
                style: GoogleFonts.poppins(
                  fontSize: 13,
                  fontWeight: FontWeight.w400,
                  color: textMuted,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ── Dua kartu: Pindah Role + Akses Gabungan Live ────────────
  Widget _buildMainSection(bool isWide) {
    if (isWide) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(flex: 5, child: _buildPindahRoleCard()),
          const SizedBox(width: 20),
          Expanded(flex: 5, child: _buildAksesGabunganCard()),
        ],
      );
    }
    return Column(
      children: [
        _buildPindahRoleCard(),
        const SizedBox(height: 16),
        _buildAksesGabunganCard(),
      ],
    );
  }

  // Kartu Kiri: Pindah Role (4 baris checkbox role + Role Terkunci)
  Widget _buildPindahRoleCard() {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: cardBorderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Pindah Role',
            style: GoogleFonts.poppins(
              fontSize: 17,
              fontWeight: FontWeight.w700,
              color: textDark,
            ),
          ),
          const SizedBox(height: 16),

          // 4 Baris Checkbox Role yang bisa diubah:
          // Tiap baris: checkbox + label role + Badge Role kecil di sampingnya untuk pratinjau warna
          ..._availableRoles.map((role) {
            final isChecked = _selectedRoles.contains(role);
            final isAdminSelf =
                role == 'Admin/Staf Kurikulum' && widget.data.isAdminSelf;
            final isReadOnly = widget.data.isSiswa || isAdminSelf;

            Widget tile = Material(
              color: Colors.transparent,
              child: InkWell(
                borderRadius: BorderRadius.circular(8),
                onTap: isReadOnly ? null : () => _handleRoleToggle(role),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 9),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 22,
                        height: 22,
                        child: Checkbox(
                          value: isChecked,
                          onChanged:
                              isReadOnly ? null : (_) => _handleRoleToggle(role),
                          activeColor: primaryPurple,
                          side: const BorderSide(
                            color: Color(0xFFD1D5DB),
                            width: 1.5,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(4),
                          ),
                          materialTapTargetSize:
                              MaterialTapTargetSize.shrinkWrap,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          role,
                          style: GoogleFonts.poppins(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w500,
                            color: isReadOnly ? textSubtle : textDark,
                          ),
                        ),
                      ),
                      // Badge Role kecil di sampingnya untuk pratinjau warna
                      _buildRoleBadgePreview(role),
                    ],
                  ),
                ),
              ),
            );

            // Tooltip jika admin akun sendiri
            if (isAdminSelf) {
              return Tooltip(
                message: 'Tidak dapat mengubah role Admin pada akun sendiri',
                child: tile,
              );
            }

            return tile;
          }),

          // Pesan error di bawah grup checkbox: "Akun harus memiliki minimal 1 role"
          if (_roleError != null) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                const Icon(
                  Icons.error_outline,
                  size: 15,
                  color: errorRed,
                ),
                const SizedBox(width: 6),
                Text(
                  _roleError!,
                  style: GoogleFonts.poppins(
                    fontSize: 12.5,
                    color: errorRed,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ],

          // Garis pembatas & Bagian "Role Lain (Dikelola di Luar Epic 2)"
          if (widget.data.lockedRoles.isNotEmpty) ...[
            const SizedBox(height: 14),
            const Divider(height: 1, color: Color(0xFFE5E7EB)),
            const SizedBox(height: 14),
            Text(
              'Role Lain (Dikelola di Luar Epic 2)',
              style: GoogleFonts.poppins(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: textMuted,
              ),
            ),
            const SizedBox(height: 10),

            // Tiap baris: Badge Role abu-abu + ikon gembok + teks keterangan kecil rata kanan
            ...widget.data.lockedRoles.map((lockedRole) {
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 7),
                child: Row(
                  children: [
                    _buildLockedRoleBadge(lockedRole),
                    const SizedBox(width: 8),
                    const Icon(
                      Icons.lock_outline_rounded,
                      size: 14,
                      color: textSubtle,
                    ),
                    const Spacer(),
                    Text(
                      _getLockedRoleDescription(lockedRole),
                      style: GoogleFonts.poppins(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w400,
                        color: textSubtle,
                      ),
                    ),
                  ],
                ),
              );
            }),
          ],
        ],
      ),
    );
  }

  // Kartu Kanan: Akses Gabungan Live
  Widget _buildAksesGabunganCard() {
    final permissions = _liveCombinedPermissions;
    final allActiveRoles = {..._selectedRoles, ...widget.data.lockedRoles};

    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: cardBorderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Ringkasan Role',
            style: GoogleFonts.poppins(
              fontSize: 17,
              fontWeight: FontWeight.w700,
              color: textDark,
            ),
          ),
          const SizedBox(height: 14),

          // Tag/Chip Role yang aktif
          if (allActiveRoles.isEmpty)
            Text(
              'Belum ada role yang dipilih.',
              style: GoogleFonts.poppins(
                fontSize: 13,
                color: textSubtle,
              ),
            )
          else
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: allActiveRoles.map((role) {
                return Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: primaryPurple,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    role,
                    style: GoogleFonts.poppins(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: Colors.white,
                    ),
                  ),
                );
              }).toList(),
            ),

          const SizedBox(height: 20),
          const Divider(height: 1, color: Color(0xFFF1F2F6)),
          const SizedBox(height: 16),

          // Judul kecil: "Akses gabungan akun ini setelah perubahan:"
          Text(
            'Akses gabungan akun ini setelah perubahan:',
            style: GoogleFonts.poppins(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: textDark,
            ),
          ),
          const SizedBox(height: 12),

          // Daftar menu/fitur yang diperbarui secara live
          if (permissions.isEmpty)
            Text(
              'Tidak ada hak akses aktif.',
              style: GoogleFonts.poppins(fontSize: 12.5, color: textSubtle),
            )
          else
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: permissions.length,
              separatorBuilder: (_, __) => const SizedBox(height: 8),
              itemBuilder: (ctx, i) {
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Padding(
                      padding: EdgeInsets.only(top: 2),
                      child: Icon(
                        Icons.check_circle_rounded,
                        size: 15,
                        color: successGreen,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        permissions[i],
                        style: GoogleFonts.poppins(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w400,
                          color: textDark,
                          height: 1.35,
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
        ],
      ),
    );
  }

  // Badge Role kecil untuk pratinjau warna
  Widget _buildRoleBadgePreview(String role) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: const Color(0xFFF3E8FF),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: const Color(0xFFDDD6FE), width: 0.8),
      ),
      child: Text(
        role.contains('/') ? 'Admin' : role,
        style: GoogleFonts.poppins(
          fontSize: 10.5,
          fontWeight: FontWeight.w600,
          color: const Color(0xFF6D28D9),
        ),
      ),
    );
  }

  // Badge Role abu-abu untuk role terkunci
  Widget _buildLockedRoleBadge(String role) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: const Color(0xFFF3F4F6),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: const Color(0xFFE5E7EB), width: 0.8),
      ),
      child: Text(
        role,
        style: GoogleFonts.poppins(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: const Color(0xFF4B5563),
        ),
      ),
    );
  }

  String _getLockedRoleDescription(String role) {
    if (role == 'Wali Kelas') {
      return 'Diatur di Manajemen Wali Kelas';
    } else if (role == 'Siswa Inti') {
      return 'Diatur Wali Kelas lewat fitur Kelas';
    } else if (role == 'Siswa') {
      return 'Otomatis dari registrasi';
    }
    return 'Diatur di luar panel ini';
  }

  // ── Tombol Batal & Simpan ───────────────────────────────────
  Widget _buildBottomActions() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        // Tombol "Batal" (outline)
        OutlinedButton(
          onPressed: () {
            if (Navigator.canPop(context)) Navigator.pop(context);
          },
          style: OutlinedButton.styleFrom(
            side: const BorderSide(color: Color(0xFFD1D5DB)),
            padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 14),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
          child: Text(
            'Batal',
            style: GoogleFonts.poppins(
              fontSize: 14,
              fontWeight: FontWeight.w500,
              color: textDark,
            ),
          ),
        ),
        const SizedBox(width: 12),

        // Tombol "Simpan" (solid/primary)
        ElevatedButton(
          onPressed: _saveRoles,
          style: ElevatedButton.styleFrom(
            backgroundColor: primaryPurple,
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 14),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
            elevation: 0,
          ),
          child: Text(
            'Simpan',
            style: GoogleFonts.poppins(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: Colors.white,
            ),
          ),
        ),
      ],
    );
  }

  // ── Top Header (Navbar Atas) ─────────────────────────────────
  Widget _buildTopHeader(bool isWide) {
    return Container(
      height: 68,
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(bottom: BorderSide(color: Color(0xFFF0F1F5))),
      ),
      padding: EdgeInsets.symmetric(horizontal: isWide ? 40 : 16),
      child: Row(
        children: [
          if (EmbeddedSidebarScope.shouldShowMenuButton(context, isWide))
            Builder(
              builder: (ctx) => IconButton(
                icon: const Icon(Icons.menu_rounded, color: textDark),
                onPressed: () => EmbeddedSidebarScope.openDrawer(ctx),
              ),
            ),
          Text(
            'Manajemen Akun',
            style: GoogleFonts.poppins(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: textDark,
            ),
          ),
          const Spacer(),
          // Bell
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: const Color(0xFFF3F4F6),
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(
              Icons.notifications_none_rounded,
              size: 20,
              color: Color(0xFF374151),
            ),
          ),
          const SizedBox(width: 14),
          // User Avatar Admin
          Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: primaryPurple,
                  borderRadius: BorderRadius.circular(10),
                ),
                alignment: Alignment.center,
                child: Text(
                  'A',
                  style: GoogleFonts.poppins(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Admin',
                    style: GoogleFonts.poppins(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: textDark,
                      height: 1.2,
                    ),
                  ),
                  Text(
                    'Super Administrator',
                    style: GoogleFonts.poppins(
                      fontSize: 11,
                      fontWeight: FontWeight.w400,
                      color: textSubtle,
                      height: 1.2,
                    ),
                  ),
                ],
              ),
              const SizedBox(width: 6),
              const Icon(
                Icons.keyboard_arrow_down_rounded,
                size: 18,
                color: textSubtle,
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ── Sidebar ──────────────────────────────────────────────────
  Widget _buildSidebarDrawer(BuildContext context) {
    return Drawer(
      backgroundColor: sidebarBg,
      child: SafeArea(child: _buildSidebarContent(context)),
    );
  }

  Widget _buildSidebarContent(BuildContext context) {
    return Container(
      color: sidebarBg,
      child: Column(
        children: [
          // Logo & Brand
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 28, 24, 24),
            child: Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(9),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.15),
                        blurRadius: 6,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  padding: const EdgeInsets.all(6),
                  child: Image.asset(
                    'assets/images/logo_emblem_transparent.png',
                    fit: BoxFit.contain,
                    errorBuilder: (_, __, ___) => const Icon(
                      Icons.dashboard_customize_rounded,
                      color: sidebarBg,
                      size: 20,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Text(
                  'E- Absensi',
                  style: GoogleFonts.poppins(
                    fontSize: 17,
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                    letterSpacing: 0.3,
                  ),
                ),
              ],
            ),
          ),

          // Menu items
          Expanded(
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              children: [
                _buildMenuItem(
                    icon: Icons.grid_view_rounded, title: 'Dashboard'),
                _buildMenuItem(
                    icon: Icons.calendar_today_outlined, title: 'Jadwal'),
                _buildMenuItem(
                    icon: Icons.assignment_outlined, title: 'Rekap absensi'),
                _buildMenuItem(
                    icon: Icons.verified_outlined, title: 'Kegiatan sekolah'),
                _buildMenuItem(
                    icon: Icons.badge_outlined, title: 'Kehadiran guru'),
                _buildMenuItem(
                    icon: Icons.menu_book_outlined, title: 'Rekap jurnal'),
                const SizedBox(height: 8),
                _buildExpandableGroup(
                  icon: Icons.dns_outlined,
                  title: 'Data master',
                  children: [
                    _buildSubMenuItem(
                      icon: Icons.manage_accounts_outlined,
                      title: 'Manajemen akun',
                      isActive: _selectedMenu == 'Manajemen akun',
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                _buildMenuItem(icon: Icons.shield_outlined, title: 'Hak akses'),
                _buildMenuItem(
                    icon: Icons.swap_horiz_rounded, title: 'Migrasi'),
                _buildMenuItem(
                    icon: Icons.insights_rounded, title: 'Log aktivitas'),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMenuItem({
    required IconData icon,
    required String title,
    bool isActive = false,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: () {},
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
          margin: const EdgeInsets.symmetric(vertical: 2),
          decoration: BoxDecoration(
            color: isActive ? sidebarActivePill : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Row(
            children: [
              Icon(icon,
                  size: 19,
                  color: isActive ? Colors.white : sidebarTextMuted),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  title,
                  style: GoogleFonts.poppins(
                    fontSize: 13.5,
                    fontWeight: isActive ? FontWeight.w600 : FontWeight.w400,
                    color: isActive ? Colors.white : sidebarTextMuted,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSubMenuItem({
    required IconData icon,
    required String title,
    bool isActive = false,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: () {},
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          margin: const EdgeInsets.symmetric(vertical: 2),
          decoration: BoxDecoration(
            color: isActive ? sidebarActivePill : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Row(
            children: [
              Icon(icon,
                  size: 17,
                  color: isActive ? Colors.white : sidebarTextMuted),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  title,
                  style: GoogleFonts.poppins(
                    fontSize: 13,
                    fontWeight: isActive ? FontWeight.w600 : FontWeight.w400,
                    color: isActive ? Colors.white : sidebarTextMuted,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildExpandableGroup({
    required IconData icon,
    required String title,
    required List<Widget> children,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
          child: Row(
            children: [
              Icon(icon, size: 19, color: sidebarTextMuted),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  title,
                  style: GoogleFonts.poppins(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w400,
                    color: sidebarTextMuted,
                  ),
                ),
              ),
              const Icon(Icons.keyboard_arrow_down_rounded,
                  size: 18, color: sidebarTextMuted),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(left: 8),
          child: Column(children: children),
        ),
      ],
    );
  }
}
