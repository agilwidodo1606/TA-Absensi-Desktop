import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../services/auth_service.dart';
import '../services/user_management_service.dart';
import '../widgets/app_sidebar.dart';
import '../widgets/master_data_navigator.dart';
import '../widgets/master_data_top_bar.dart';
import 'account_list_page.dart';

/// Entrypoint standalone: Memungkinkan file ini dijalankan langsung
/// dengan perintah: `flutter run -t lib/pages/add_staff_account_page.dart`
void main() {
  runApp(const _StandaloneAddStaffApp());
}

class _StandaloneAddStaffApp extends StatelessWidget {
  const _StandaloneAddStaffApp();

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'E-Absensi - Tambah Akun Staf',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        textTheme: GoogleFonts.poppinsTextTheme(),
        scaffoldBackgroundColor: const Color(0xFFF5F6FA),
      ),
      home: const AddStaffAccountPage(),
    );
  }
}

/// Halaman Tambah Akun Staf (Sesuai Spesifikasi Form Tambah Akun Staf)
/// Form bagi Admin menambah akun Guru, Admin, Waka Kurikulum, atau Waka Kesiswaan secara manual.
class AddStaffAccountPage extends StatefulWidget {
  const AddStaffAccountPage({super.key});

  @override
  State<AddStaffAccountPage> createState() => _AddStaffAccountPageState();
}

class _AddStaffAccountPageState extends State<AddStaffAccountPage> {
  // Warna tema konsisten dengan dashboard E-Absensi
  static const Color sidebarBg = Color(0xFF221C38);
  static const Color pageBg = Color(0xFFF5F6FA);
  static const Color cardBorderColor = Color(0xFFE5E7EB);
  static const Color textDark = Color(0xFF1E1B2E);
  static const Color textMuted = Color(0xFF6B7280);
  static const Color textSubtle = Color(0xFF9CA3AF);
  static const Color primaryPurple = Color(0xFF6C4AB6);
  static const Color successGreen = Color(0xFF16A34A);
  static const Color infoBoxBg = Color(0xFFEFF6FF); // Biru muda
  static const Color infoBoxBorder = Color(0xFFBFDBFE);
  static const Color infoBoxIcon = Color(0xFF2563EB);
  static const Color errorRed = Color(0xFFDC2626);

  void _handleSidebarMenu(String menu) {
    if (menu == AppSidebar.menuManajemenAkun) {
      if (Navigator.canPop(context)) {
        Navigator.pop(context);
      }
      return;
    }
    MasterDataNavigator.navigate(
      context,
      menu,
      currentMenu: AppSidebar.menuManajemenAkun,
    );
  }

  // Form Controllers
  final _namaController = TextEditingController();
  final _emailController = TextEditingController();

  // State Pesan Error Validasi
  String? _namaError;
  String? _emailError;
  String? _roleError;
  bool _isSaving = false;

  // Selected Roles (Hanya 4 pilihan staf sesuai spesifikasi)
  final Set<String> _selectedRoles = {};

  // 4 Pilihan Role Staf sesuai spesifikasi:
  // "Admin/Staf Kurikulum", "Waka Kurikulum", "Waka Kesiswaan", "Guru Mata Pelajaran"
  final List<String> _availableRoles = [
    'Admin/Staf Kurikulum',
    'Waka Kurikulum',
    'Waka Kesiswaan',
    'Guru Mata Pelajaran',
  ];

  // Daftar email yang sudah terdaftar (untuk validasi duplikat email akun lain / siswa)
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
  void dispose() {
    _namaController.dispose();
    _emailController.dispose();
    super.dispose();
  }

  void _toggleRole(String role) {
    setState(() {
      if (_selectedRoles.contains(role)) {
        _selectedRoles.remove(role);
      } else {
        _selectedRoles.add(role);
      }
      if (_selectedRoles.isNotEmpty) {
        _roleError = null;
      }
    });
  }

  // Validasi format email regex
  bool _isValidEmail(String email) {
    return RegExp(r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$').hasMatch(email);
  }

  Future<void> _saveStaffAccount() async {
    if (_isSaving) return;
    final nama = _namaController.text.trim();
    final email = _emailController.text.trim();
    final hasToken =
        AuthService.accessToken != null && AuthService.accessToken!.isNotEmpty;

    String? namaErr;
    String? emailErr;
    String? roleErr;

    // 1. Validasi Nama Lengkap
    if (nama.isEmpty) {
      namaErr = 'Nama lengkap wajib diisi';
    } else if (nama.length < 2) {
      namaErr = 'Nama lengkap minimal 2 karakter';
    }

    // 2. Validasi Email
    if (email.isEmpty) {
      emailErr = 'Email wajib diisi';
    } else if (!_isValidEmail(email)) {
      emailErr = 'Format email tidak valid';
    } else if (!hasToken && _existingEmails.contains(email.toLowerCase())) {
      emailErr = 'Email sudah terdaftar. Gunakan email lain.';
    }

    // 3. Validasi Role
    if (_selectedRoles.isEmpty) {
      roleErr = 'Pilih minimal 1 role';
    }

    setState(() {
      _namaError = namaErr;
      _emailError = emailErr;
      _roleError = roleErr;
    });

    // Jika ada error, hentikan proses simpan
    if (namaErr != null || emailErr != null || roleErr != null) {
      return;
    }

    if (hasToken) {
      setState(() => _isSaving = true);
      try {
        final created = await UserManagementService.shared.createUser(
          name: nama,
          email: email,
          roles: _selectedRoles.toList(),
        );
        if (!mounted) return;
        setState(() => _isSaving = false);

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Akun staf "${created.name}" berhasil disimpan!'),
            backgroundColor: successGreen,
          ),
        );

        final uiRoles = created.roles
            .map((r) => UserManagementService.backendRoleToUiLabel(r.name, r.label))
            .toList();
        final lockedRoles = created.roles
            .where((r) => !r.assignable)
            .map((r) => UserManagementService.backendRoleToUiLabel(r.name, r.label))
            .toList();

        final newAccount = UserAccountItem(
          id: created.id,
          nama: created.name,
          email: created.email,
          username: created.email.split('@').first,
          roles: uiRoles,
          lockedRoles: lockedRoles,
          status: created.isActive ? 'Aktif' : 'Nonaktif',
          isArchived: created.isArchived,
          nisn: created.nisn,
          updatedAt: created.updatedAt,
          kelas: 'Tenaga Pendidik',
          jurusan: 'Pendidik / Tenaga Kependidikan',
          deskripsiRole:
              'Hak akses tenaga pendidik / staf untuk mengelola sistem aplikasi E-Absensi.',
          isRoleLocked: false,
        );

        if (Navigator.canPop(context)) {
          Navigator.pop(context, newAccount);
        }
        return;
      } on UserAdminApiException catch (e) {
        if (!mounted) return;
        setState(() {
          _isSaving = false;
          if (e.isEmailAlreadyExists) {
            _emailError = e.message;
          } else if (e.field == 'name') {
            _namaError = e.message;
          } else if (e.field == 'roles') {
            _roleError = e.message;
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
            content: Text('Gagal menyimpan akun staf: $e'),
            backgroundColor: errorRed,
          ),
        );
        return;
      }
    }

    // Fallback mode offline / preview tanpa login
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Akun staf "$nama" berhasil disimpan!'),
        backgroundColor: successGreen,
      ),
    );

    final newAccount = UserAccountItem(
      nama: nama,
      email: email,
      username: email.split('@').first,
      roles: _selectedRoles.toList(),
      status: 'Aktif',
      isArchived: false,
      nisn: null,
      kelas: 'Tenaga Pendidik',
      jurusan: 'Pendidik / Tenaga Kependidikan',
      deskripsiRole:
          'Hak akses tenaga pendidik / staf untuk mengelola sistem aplikasi E-Absensi.',
      isRoleLocked: false,
    );

    if (Navigator.canPop(context)) {
      Navigator.pop(context, newAccount);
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
          drawer: (isWide || hideSidebar)
              ? null
              : AppSidebarDrawer(
                  selectedMenu: AppSidebar.menuManajemenAkun,
                  onSelectMenu: _handleSidebarMenu,
                ),
          body: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Sidebar Navigation Kiri (Reusable Terbaru)
              if (isWide && !hideSidebar)
                SizedBox(
                  width: AppSidebar.sidebarWidth,
                  child: AppSidebar(
                    selectedMenu: AppSidebar.menuManajemenAkun,
                    onSelectMenu: _handleSidebarMenu,
                  ),
                ),

              // Area Konten Utama Kanan
              Expanded(
                child: Column(
                  children: [
                    // Navbar Atas Reusable
                    MasterDataTopBar(
                      isWide: isWide,
                      breadcrumbs: const [
                        'Master Data',
                        'Manajemen Akun',
                        'Tambah Akun Staf',
                      ],
                      clickableBreadcrumbs: {
                        'Manajemen Akun': () {
                          if (Navigator.canPop(context)) {
                            Navigator.pop(context);
                          }
                        },
                      },
                      roleBadgeLabel: 'Admin',
                      userName: 'Budi Santoso, S.Kom',
                      userSubtitle: 'Super Administrator',
                    ),

                    // Scrollable Konten Utama
                    Expanded(
                      child: SingleChildScrollView(
                        padding: EdgeInsets.symmetric(
                          horizontal: isWide ? 36.0 : 16.0,
                          vertical: 22.0,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Heading: Judul Halaman "Tambah Akun Staf"
                            _buildPageHeading(),
                            const SizedBox(height: 24),

                            // Grid Form: Informasi Akun (Kiri) & Grup Checkbox Role (Kanan)
                            _buildFormSection(isWide),
                            const SizedBox(height: 24),

                            // Kotak Info Warna Biru Muda
                            _buildInfoBox(),
                            const SizedBox(height: 28),

                            // Tombol Batal & Simpan
                            _buildBottomActionButtons(),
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

  // ===========================================================================
  // PAGE HEADING
  // ===========================================================================

  Widget _buildPageHeading() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Tambah Akun Staf',
          style: GoogleFonts.poppins(
            fontSize: 24,
            fontWeight: FontWeight.w700,
            color: textDark,
            letterSpacing: -0.2,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Form bagi Admin menambah akun Guru, Admin, Waka Kurikulum, atau Waka Kesiswaan secara manual.',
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
  // FORM SECTION (2 KOLOM: INFORMASI AKUN & PILIH ROLE PENGGUNA)
  // ===========================================================================

  Widget _buildFormSection(bool isWide) {
    if (isWide) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Kartu Kiri: Informasi Akun (Nama Lengkap, Email)
          Expanded(child: _buildInformasiAkunCard()),
          const SizedBox(width: 24),

          // Kartu Kanan: Grup Checkbox Role
          Expanded(child: _buildPilihRoleCard()),
        ],
      );
    } else {
      return Column(
        children: [
          _buildInformasiAkunCard(),
          const SizedBox(height: 20),
          _buildPilihRoleCard(),
        ],
      );
    }
  }

  // Kartu 1: Informasi Akun
  Widget _buildInformasiAkunCard() {
    return Container(
      padding: const EdgeInsets.all(28),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: cardBorderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Informasi Akun',
            style: GoogleFonts.poppins(
              fontSize: 17,
              fontWeight: FontWeight.w700,
              color: textDark,
            ),
          ),
          const SizedBox(height: 22),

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
          // Pesan Error di bawah kolom Nama Lengkap
          if (_namaError != null) ...[
            const SizedBox(height: 6),
            _buildErrorMessage(_namaError!),
          ],
          const SizedBox(height: 20),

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
        ],
      ),
    );
  }

  // Kartu 2: Grup Checkbox Role
  Widget _buildPilihRoleCard() {
    return Container(
      padding: const EdgeInsets.all(28),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: cardBorderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Judul kecil di atasnya: "Pilih Role (boleh lebih dari satu)"
          Text(
            'Pilih Role (boleh lebih dari satu)',
            style: GoogleFonts.poppins(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: textDark,
            ),
          ),
          const SizedBox(height: 18),

          // 4 Checkbox disusun dalam grid 2 kolom x 2 baris:
          // "Admin/Staf Kurikulum", "Waka Kurikulum", "Waka Kesiswaan", "Guru Mata Pelajaran"
          GridView.count(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisCount: 2,
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            childAspectRatio: 2.1,
            children: _availableRoles.map((role) {
              final isSelected = _selectedRoles.contains(role);
              return _buildRoleCheckboxTile(role, isSelected);
            }).toList(),
          ),

          // Pesan Error di bawah grup checkbox: "Pilih minimal 1 role"
          if (_roleError != null) ...[
            const SizedBox(height: 10),
            _buildErrorMessage(_roleError!),
          ],

          const SizedBox(height: 16),
          // Teks bantuan tepat di bawah grup role, font kecil abu-abu dengan ikon info:
          // "Role Wali Kelas diatur lewat Manajemen Wali Kelas"
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              const Icon(
                Icons.info_rounded,
                size: 15,
                color: Color(0xFF3B82F6),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Role Wali Kelas diatur lewat Manajemen Wali Kelas',
                  style: GoogleFonts.poppins(
                    fontSize: 12,
                    fontWeight: FontWeight.w400,
                    color: textMuted,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // Item Checkbox Role dalam Grid 2x2
  Widget _buildRoleCheckboxTile(String roleTitle, bool isSelected) {
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: () => _toggleRole(roleTitle),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFFF5F3FF) : Colors.white,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: isSelected ? primaryPurple : cardBorderColor,
            width: isSelected ? 1.4 : 1.0,
          ),
        ),
        child: Row(
          children: [
            SizedBox(
              width: 20,
              height: 20,
              child: Checkbox(
                value: isSelected,
                activeColor: primaryPurple,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(4),
                ),
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                onChanged: (_) => _toggleRole(roleTitle),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                roleTitle,
                style: GoogleFonts.poppins(
                  fontSize: 12,
                  fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                  color: isSelected ? primaryPurple : textDark,
                  height: 1.25,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // Pesan Error Merah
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

  // ===========================================================================
  // KOTAK INFO (WARNA BIRU MUDA, BUKAN KUNING/MERAH)
  // ===========================================================================
  Widget _buildInfoBox() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
      decoration: BoxDecoration(
        color: infoBoxBg,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: infoBoxBorder),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.info_outline_rounded,
            size: 19,
            color: infoBoxIcon,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              'Pengguna akan membuat password sendiri lewat menu Lupa Password, atau langsung masuk pakai akun Google dengan email yang sama.',
              style: GoogleFonts.poppins(
                fontSize: 13,
                fontWeight: FontWeight.w400,
                color: const Color(0xFF1E3A8A),
                height: 1.45,
              ),
            ),
          ),
        ],
      ),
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
        style: GoogleFonts.poppins(fontSize: 13.5, color: textDark),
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
    return Row(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        // Tombol "Batal" (outline/secondary, di kiri tombol Simpan)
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

        // Tombol "Simpan" (solid/primary, kanan)
        ElevatedButton(
          onPressed: _saveStaffAccount,
          style: ElevatedButton.styleFrom(
            backgroundColor: sidebarBg, // Solid/primary dark purple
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
              color: Colors.white,
            ),
          ),
        ),
      ],
    );
  }
}
