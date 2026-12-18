import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:uas_dimas/core/theme/app_theme.dart';
import 'package:uas_dimas/services/auth_service.dart';
import 'package:uas_dimas/viewmodels/auth_viewmodel.dart';
import 'package:uas_dimas/views/auth/login_page.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  Widget buildLoginApp() {
    return ChangeNotifierProvider<AuthViewModel>(
      create: (_) => AuthViewModel(authService: const AuthService()),
      child: MaterialApp(
        theme: AppTheme.buildLightTheme(),
        home: const LoginPage(),
      ),
    );
  }

  testWidgets('LoginPage memvalidasi email dan kata sandi secara blackbox', (
    tester,
  ) async {
    await tester.pumpWidget(buildLoginApp());

    await tester.tap(find.text('Masuk'));
    await tester.pump();

    expect(find.text('Masukkan alamat email yang valid.'), findsOneWidget);
    expect(find.text('Kata sandi minimal 6 karakter.'), findsOneWidget);

    await tester.enterText(
      find.byType(TextFormField).first,
      'dimas@student.unpam.ac.id',
    );
    await tester.enterText(find.byType(TextFormField).last, '123456');
    await tester.tap(find.text('Masuk'));
    await tester.pump();

    expect(find.text('Masukkan alamat email yang valid.'), findsNothing);
    expect(find.text('Kata sandi minimal 6 karakter.'), findsNothing);
  });

  testWidgets(
    'Navigasi dari LoginPage ke RegisterPage dan validasi form daftar',
    (tester) async {
      await tester.pumpWidget(buildLoginApp());

      await tester.tap(find.text('Daftar sekarang'));
      await tester.pumpAndSettle();

      expect(find.text('Buat akun Memorix'), findsOneWidget);

      await tester.tap(find.widgetWithText(FilledButton, 'Daftar'));
      await tester.pump();

      expect(find.text('Nama minimal 2 karakter.'), findsOneWidget);
      expect(find.text('Masukkan alamat email yang valid.'), findsOneWidget);
      expect(find.text('Kata sandi minimal 6 karakter.'), findsOneWidget);
    },
  );
}
