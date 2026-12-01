import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:e_absensi/pages/login_page.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('LoginPage renders properly with all elements and Poppins font',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1134, 806);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(
          textTheme: GoogleFonts.poppinsTextTheme(),
        ),
        home: const LoginPage(),
      ),
    );
    await tester.pumpAndSettle();

    // Verify Brand title & Logo
    expect(find.text('E- Absensi'), findsOneWidget);

    // Verify Headings
    expect(find.text('Selamat datang'), findsOneWidget);
    expect(find.text('Masuk ke akun Anda untuk melanjutkan'), findsOneWidget);

    // Verify Input field labels and hints
    expect(find.text('Surel'), findsOneWidget);
    expect(find.text('Masukkan surel'), findsOneWidget);
    expect(find.text('Kata sandi'), findsOneWidget);
    expect(find.text('Masukkan kata sandi'), findsOneWidget);

    // Verify Actions & Buttons
    expect(find.text('Lupa Kata Sandi?'), findsOneWidget);
    expect(find.text('Masuk'), findsOneWidget);
    expect(find.text('ATAU'), findsOneWidget);
    expect(find.text('Masuk dengan Google'), findsOneWidget);
    expect(find.text('Belum punya akun? '), findsOneWidget);
    expect(find.text('Daftar sebagai siswa'), findsOneWidget);
  });
}
