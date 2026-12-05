import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../services/auth_service.dart';
import '../services/user_management_service.dart';
import '../widgets/app_sidebar.dart';

/// Entrypoint standalone: Memungkinkan file ini dijalankan langsung
/// dengan perintah: `flutter run -t lib/pages/edit_account_page.dart`
void main() {
  runApp(const _StandaloneEditAccountApp());
}

class _StandaloneEditAccountApp extends StatelessWidget {
  const _StandaloneEditAccountApp();

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'E-Absensi - Ubah Data Akun',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        textTheme: GoogleFonts.poppinsTextTheme(),
        scaffoldBackgroundColor: const Color(0xFFF5F6FA),
      ),
      home: const EditAccountPage(),
    );
  }
}

/// Model data untuk edit akun staf
class AccountEditData {
  final int? userId;
  final String nama;
  final String email;
  final String? username;
  final String? updatedAt;

  const AccountEditData({
    this.userId,
    required this.nama,
    required this.email,
    this.username,
    this.updatedAt,
  });

  static const defaultData = AccountEditData(
    nama: 'Ahmad Fauzi',
    email: 'ahmadfauzi@gmail.com',
    username: 'ahmadf',
  );
}

/// Halaman Ubah Data Akun (Sesuai Spesifikasi Dokumen 4. Form Ubah Data Akun)
/// Form bagi Admin memperbaiki nama atau email akun staf.
class EditAccountPage extends StatefulWidget {
  final AccountEditData data;
  final bool initialConflict;
  final bool initialDeleted;

  const EditAccountPage({
    super.key,
    this.data = AccountEditData.defaultData,
    this.initialConflict = false,
    this.initialDeleted = false,
  });

  @override
  State<EditAccountPage> createState() => _EditAccountPageState();
}

class _EditAccountPageState extends State<EditAccountPage> {
  // Warna tema konsisten dengan dashboard E-Absensi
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

  String _selectedMenu = 'Manajemen akun';

  // Form Controllers
  late final TextEditingController _namaController;
  late final TextEditingController _emailController;

  // State Pesan Error Validasi
  String? _namaError;
  String? _emailError;
  bool _isSaving = false;

  // State Banner Tingkat Form
  late bool _isDataConflict;
  late bool _isAccountDeleted;

  // Daftar email terdaftar untuk cek duplikasi
  static final Set<String> _existingEmails = {
    'ahmadfauzi@gmail.com',
    'siti.aminah@sekolah.sch.id',
    'yanto.sanso@sekolah.sch.id',
    'amanda.thea@gmail.com',
    'budi.santoso@sekolah.sch.id',
    'dina.marlina@gmail.com',
    'hendra.gunawan@sekolah.sch.id',
    'ratna.sari@gmail.com',
    'eko.prasetyo@sekolah.sch.id',
    'rian.hidayat@sekolah.sch.id',
  };

  @override
  void initState() {
    super.initState();
    // Input Nama dan Email sudah terisi data lama saat form dibuka (bukan kosong)
    _namaController = TextEditingController(text: widget.data.nama);
    _emailController = TextEditingController(text: widget.data.email);

    _isDataConflict = widget.initialConflict;
    _isAccountDeleted = widget.initialDeleted;
  }

  @override
  void dispose() {
    _namaController.dispose();
    _emailController.dispose();
    super.dispose();
  }

  // Validasi format email regex
  bool _isValidEmail(String email) {
    return RegExp(r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$').hasMatch(email);
  }

  Future<void> _saveAccountChanges() async {
    if (_isAccountDeleted || _isSaving) return;

    final nama = _namaController.text.trim();
    final email = _emailController.text.trim();
    final originalEmail = widget.data.email.trim().toLowerCase();
    final canCallBackend = widget.data.userId != null &&
        AuthService.accessToken != null &&
        AuthService.accessToken!.isNotEmpty;

    String? namaErr;
    String? emailErr;

    // 1. Validasi Nama Lengkap: Dikosongkan
    if (nama.isEmpty) {
      namaErr = 'Nama lengkap wajib diisi';
    } else if (nama.length < 2) {
      namaErr = 'Nama lengkap minimal 2 karakter';
    }

    // 2. Validasi Email:
    if (email.isEmpty) {
      emailErr = 'Email wajib diisi';
    } else if (!_isValidEmail(email)) {
      emailErr = 'Format email tidak valid';
    } else if (!canCallBackend &&
        email.toLowerCase() != originalEmail &&
        _existingEmails.contains(email.toLowerCase())) {
      emailErr = 'Email sudah terdaftar. Gunakan email lain.';
    }

    setState(() {
      _namaError = namaErr;
      _emailError = emailErr;
    });

    if (namaErr != null || emailErr != null) {
      return;
    }

    if (canCallBackend) {
      setState(() {
        _isSaving = true;
        _isDataConflict = false;
      });
      try {
        var updatedAt = widget.data.updatedAt ?? '';
        if (updatedAt.isEmpty) {
          final latest =
              await UserManagementService.shared.getUserById(widget.data.userId!);
          updatedAt = latest.updatedAt;
        }
        final updated = await UserManagementService.shared.updateUser(
          id: widget.data.userId!,
          name: nama,
          email: email,
          updatedAt: updatedAt,
        );
        if (!mounted) return;
        setState(() => _isSaving = false);

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Perubahan data akun "${updated.name}" berhasil disimpan!'),
            backgroundColor: successGreen,
          ),
        );

        final updatedData = AccountEditData(
          userId: updated.id,
          nama: updated.name,
          email: updated.email,
          username: updated.email.split('@').first,
          updatedAt: updated.updatedAt,
        );

        if (Navigator.canPop(context)) {
          Navigator.pop(context, updatedData);
        }
        return;
      } on UserAdminApiException catch (e) {
        if (!mounted) return;
        setState(() {
          _isSaving = false;
          if (e.isStaleData) {
            _isDataConflict = true;
          } else if (e.isNotFound) {
            _isAccountDeleted = true;
          } else if (e.isEmailAlreadyExists) {
            _emailError = e.message;
          } else if (e.field == 'name') {
            _namaError = e.message;
          }
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.message),
            backgroundColor: errorRed,
          ),
        );
        return;
      } catch (e) {
        if (!mounted) return;
        setState(() => _isSaving = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Gagal memperbarui data akun: $e'),
            backgroundColor: errorRed,
          ),
        );
        return;
      }
    }

    // Fallback mode offline / preview tanpa login
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Perubahan data akun "$nama" berhasil disimpan!'),
        backgroundColor: successGreen,
      ),
    );

    final updatedData = AccountEditData(
      userId: widget.data.userId,
      nama: nama,
      email: email,
      username: email.split('@').first,
      updatedAt: widget.data.updatedAt,
    );

    if (Navigator.canPop(context)) {
      Navigator.pop(context, updatedData);
    }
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
              // Sidebar Navigation Kiri
              if (isWide && !hideSidebar)
                SizedBox(
                  width: 250,
                  child: _buildSidebarContent(context),
                ),

              // Area Konten Utama Kanan
              Expanded(
                child: Column(
                  children: [
                    // Navbar Atas (Header Putih dengan Garis Border Bawah)
                    _buildTopHeader(isWide),

                    // Scrollable Konten Utama
                    Expanded(
                      child: SingleChildScrollView(
                        padding: EdgeInsets.symmetric(
                          horizontal: isWide ? 40.0 : 20.0,
                          vertical: 28.0,
                        ),
                        child: Center(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 860),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                // Heading Judul: "Ubah Data Akun — [Nama Akun]"
                                _buildPageHeading(),
                                const SizedBox(height: 20),

                                // Banner Error Seluruh Form (Bentrok Data / Akun Dihapus)
                                if (_isDataConflict) ...[
                                  _buildConflictBanner(),
                                  const SizedBox(height: 20),
                                ],
                                if (_isAccountDeleted) ...[
                                  _buildDeletedBanner(),
                                  const SizedBox(height: 20),
                                ],

                                // Kartu Form Ubah Data Akun (Nama & Email)
                                _buildFormCard(),
                                const SizedBox(height: 28),

                                // Tombol Batal & Simpan
                                _buildBottomActionButtons(),
                                const SizedBox(height: 40),
                              ],
                            ),
                          ),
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

  // ===========================================================================
  // BANNER ERROR TINGKAT FORM
  // ===========================================================================

  // Banner Kuning di atas form: Bentrok data
  Widget _buildConflictBanner() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: const Color(0xFFFEF3C7),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFFDE68A)),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.warning_amber_rounded,
            size: 20,
            color: Color(0xFFD97706),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Data telah diubah pihak lain, muat ulang halaman',
              style: GoogleFonts.poppins(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: const Color(0xFF92400E),
              ),
            ),
          ),
          TextButton(
            onPressed: () {
              setState(() {
                _isDataConflict = false;
                _namaController.text = widget.data.nama;
                _emailController.text = widget.data.email;
              });
            },
            child: Text(
              'Muat Ulang',
              style: GoogleFonts.poppins(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: const Color(0xFFB45309),
                decoration: TextDecoration.underline,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // Banner Merah di atas form: Akun sudah dihapus Admin lain
  Widget _buildDeletedBanner() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: const Color(0xFFFEE2E2),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFFECACA)),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.error_outline_rounded,
            size: 20,
            color: errorRed,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Akun tidak ditemukan, kemungkinan sudah dihapus',
              style: GoogleFonts.poppins(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: const Color(0xFF991B1B),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ===========================================================================
  // SIDEBAR
  // ===========================================================================

  Widget _buildSidebarDrawer(BuildContext context) {
    return Drawer(
      backgroundColor: sidebarBg,
      child: SafeArea(
        child: _buildSidebarContent(context),
      ),
    );
  }

  Widget _buildSidebarContent(BuildContext context) {
    return Container(
      color: sidebarBg,
      child: Column(
        children: [
          // Logo & Nama Brand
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

          // Menu Navigasi
          Expanded(
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              children: [
                _buildMenuItem(
                  icon: Icons.grid_view_rounded,
                  title: 'Dashboard',
                ),
                _buildMenuItem(
                  icon: Icons.calendar_today_outlined,
                  title: 'Jadwal',
                ),
                _buildMenuItem(
                  icon: Icons.assignment_outlined,
                  title: 'Rekap absensi',
                ),
                _buildMenuItem(
                  icon: Icons.verified_outlined,
                  title: 'Kegiatan sekolah',
                ),
                _buildMenuItem(
                  icon: Icons.badge_outlined,
                  title: 'Kehadiran guru',
                ),
                _buildMenuItem(
                  icon: Icons.menu_book_outlined,
                  title: 'Rekap jurnal',
                ),
                const SizedBox(height: 8),

                // Data Master Group
                _buildExpandableGroup(
                  icon: Icons.dns_outlined,
                  title: 'Data master',
                  isExpanded: true,
                  children: [
                    _buildSubMenuItem(
                      icon: Icons.manage_accounts_outlined,
                      title: 'Manajemen akun',
                      isActive: _selectedMenu == 'Manajemen akun',
                    ),
                  ],
                ),
                const SizedBox(height: 8),

                _buildMenuItem(
                  icon: Icons.shield_outlined,
                  title: 'Hak akses',
                ),
                _buildMenuItem(
                  icon: Icons.swap_horiz_rounded,
                  title: 'Migrasi',
                ),
                _buildMenuItem(
                  icon: Icons.insights_rounded,
                  title: 'Log aktivitas',
                ),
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
        onTap: () => setState(() => _selectedMenu = title),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
          margin: const EdgeInsets.symmetric(vertical: 2),
          decoration: BoxDecoration(
            color: isActive ? sidebarActivePill : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Row(
            children: [
              Icon(
                icon,
                size: 19,
                color: isActive ? Colors.white : sidebarTextMuted,
              ),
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

  Widget _buildExpandableGroup({
    required IconData icon,
    required String title,
    required bool isExpanded,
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
              Icon(
                isExpanded
                    ? Icons.keyboard_arrow_down_rounded
                    : Icons.keyboard_arrow_right_rounded,
                size: 18,
                color: sidebarTextMuted,
              ),
            ],
          ),
        ),
        if (isExpanded)
          Padding(
            padding: const EdgeInsets.only(left: 8),
            child: Column(children: children),
          ),
      ],
    );
  }

  Widget _buildSubMenuItem({
    required IconData icon,
    required String title,
    required bool isActive,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: () => setState(() => _selectedMenu = title),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
          margin: const EdgeInsets.symmetric(vertical: 2),
          decoration: BoxDecoration(
            color: isActive ? sidebarActivePill : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Row(
            children: [
              Icon(
                icon,
                size: 19,
                color: isActive ? Colors.white : sidebarTextMuted,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  title,
                  style: GoogleFonts.poppins(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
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

  // ===========================================================================
  // TOP NAVBAR (HEADER DENGAN GARIS BORDER)
  // ===========================================================================

  Widget _buildTopHeader(bool isWide) {
    return Container(
      height: 68,
      padding: EdgeInsets.symmetric(horizontal: isWide ? 40 : 16),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(
          bottom: BorderSide(color: Color(0xFFF0F1F5), width: 1),
        ),
      ),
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

          // Lonceng Notifikasi + Red Badge (3)
          Stack(
            clipBehavior: Clip.none,
            children: [
              IconButton(
                icon: const Icon(
                  Icons.notifications_none_rounded,
                  color: textMuted,
                  size: 22,
                ),
                onPressed: () {},
              ),
              Positioned(
                top: 8,
                right: 8,
                child: Container(
                  padding: const EdgeInsets.all(3.5),
                  decoration: const BoxDecoration(
                    color: Color(0xFFEF4444),
                    shape: BoxShape.circle,
                  ),
                  constraints:
                      const BoxConstraints(minWidth: 16, minHeight: 16),
                  child: Center(
                    child: Text(
                      '3',
                      style: GoogleFonts.poppins(
                        fontSize: 9.5,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                        height: 1,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(width: 14),

          // User Profile Pill (Admin)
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

  // ===========================================================================
  // PAGE HEADING
  // ===========================================================================

  Widget _buildPageHeading() {
    // Sesuai spesifikasi: Judul: "Ubah Data Akun — [Nama Akun]"
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Ubah Data Akun — ${widget.data.nama}',
          style: GoogleFonts.poppins(
            fontSize: 22,
            fontWeight: FontWeight.w700,
            color: textDark,
            letterSpacing: -0.2,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Form bagi Admin memperbaiki nama atau email akun staf.',
          style: GoogleFonts.poppins(
            fontSize: 13,
            fontWeight: FontWeight.w400,
            color: textMuted,
          ),
        ),
      ],
    );
  }

  // ===========================================================================
  // FORM CARD (KARTU UBAH DATA AKUN: NAMA & EMAIL)
  // ===========================================================================

  Widget _buildFormCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 32),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: cardBorderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Field: Nama Lengkap
          Text(
            'Nama Lengkap',
            style: GoogleFonts.poppins(
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
              color: textDark,
            ),
          ),
          const SizedBox(height: 8),
          _buildInputField(
            controller: _namaController,
            hintText: 'Masukkan nama lengkap',
            hasError: _namaError != null,
            onChanged: (val) {
              if (_namaError != null && val.trim().isNotEmpty) {
                setState(() => _namaError = null);
              }
            },
          ),
          // Pesan Error di bawah kolom Nama Lengkap: "Nama lengkap wajib diisi"
          if (_namaError != null) ...[
            const SizedBox(height: 6),
            _buildErrorMessage(_namaError!),
          ],
          const SizedBox(height: 22),

          // Field: Email
          Text(
            'Email',
            style: GoogleFonts.poppins(
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
              color: textDark,
            ),
          ),
          const SizedBox(height: 8),
          _buildInputField(
            controller: _emailController,
            hintText: 'nama@sekolah.sch.id',
            keyboardType: TextInputType.emailAddress,
            hasError: _emailError != null,
            onChanged: (val) {
              if (_emailError != null && val.trim().isNotEmpty) {
                setState(() => _emailError = null);
              }
            },
          ),
          // Pesan Error di bawah kolom Email
          if (_emailError != null) ...[
            const SizedBox(height: 6),
            _buildErrorMessage(_emailError!),
          ],

          const SizedBox(height: 10),
          // Peringatan kecil tepat di bawah kolom Email (bukan di atas form):
          // "⚠️ Mengubah email akan memutus tautan akun Google yang lama"
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              const Icon(
                Icons.warning_amber_rounded,
                size: 16,
                color: Color(0xFFD97706),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Mengubah email akan memutus tautan akun Google yang lama',
                  style: GoogleFonts.poppins(
                    fontSize: 12,
                    fontWeight: FontWeight.w400,
                    color: const Color(0xFFB45309),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildErrorMessage(String message) {
    return Row(
      children: [
        const Icon(
          Icons.error_outline_rounded,
          size: 14,
          color: errorRed,
        ),
        const SizedBox(width: 5),
        Expanded(
          child: Text(
            message,
            style: GoogleFonts.poppins(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: errorRed,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildInputField({
    required TextEditingController controller,
    required String hintText,
    TextInputType keyboardType = TextInputType.text,
    bool hasError = false,
    ValueChanged<String>? onChanged,
  }) {
    return Container(
      height: 46,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: hasError ? errorRed : cardBorderColor,
          width: hasError ? 1.2 : 1.0,
        ),
      ),
      alignment: Alignment.center,
      child: TextField(
        controller: controller,
        onChanged: onChanged,
        keyboardType: keyboardType,
        textAlignVertical: TextAlignVertical.center,
        style: GoogleFonts.poppins(
          fontSize: 13.5,
          fontWeight: FontWeight.w500,
          color: textDark,
        ),
        decoration: InputDecoration(
          isCollapsed: true,
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
          hintText: hintText,
          hintStyle: GoogleFonts.poppins(
            fontSize: 12.5,
            color: textSubtle,
          ),
          border: InputBorder.none,
        ),
      ),
    );
  }

  // ===========================================================================
  // TOMBOL SIMPAN & BATAL BERJAJAR DI BARIS PALING BAWAH
  // ===========================================================================
  Widget _buildBottomActionButtons() {
    final bool canSave = !_isAccountDeleted;

    return Row(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        // Tombol Batal (outline/secondary, di kiri tombol Simpan)
        OutlinedButton(
          onPressed: () {
            if (Navigator.canPop(context)) {
              Navigator.pop(context);
            }
          },
          style: OutlinedButton.styleFrom(
            backgroundColor: Colors.white,
            side: const BorderSide(color: cardBorderColor),
            padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 14),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8),
            ),
          ),
          child: Text(
            'Batal',
            style: GoogleFonts.poppins(
              fontSize: 13.5,
              fontWeight: FontWeight.w500,
              color: textDark,
            ),
          ),
        ),
        const SizedBox(width: 14),

        // Tombol Simpan (solid/primary, di kanan tombol Batal)
        // Tombol Simpan disabled jika akun dihapus
        ElevatedButton(
          onPressed: canSave ? _saveAccountChanges : null,
          style: ElevatedButton.styleFrom(
            backgroundColor: sidebarBg, // Solid/primary dark purple
            disabledBackgroundColor: const Color(0xFFD1D5DB),
            padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 14),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8),
            ),
            elevation: 0,
          ),
          child: Text(
            'Simpan',
            style: GoogleFonts.poppins(
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
              color: canSave ? Colors.white : const Color(0xFF9CA3AF),
            ),
          ),
        ),
      ],
    );
  }
}
