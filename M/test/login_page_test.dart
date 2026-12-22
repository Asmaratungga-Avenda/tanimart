import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tokotani/pages/login_page.dart';

import 'test_support.dart';

void main() {
  setUp(configureUnavailableApi);

  testWidgets('login page offers real sign-in and registration forms', (
    tester,
  ) async {
    await tester.pumpWidget(testApp(const LoginPage()));
    await tester.pumpAndSettle();

    expect(find.text('Selamat Datang'), findsOneWidget);
    expect(find.text('Masuk ke akun TaniMart Anda'), findsOneWidget);
    expect(find.text('Login'), findsOneWidget);
    expect(find.bySemanticsLabel('Logo TaniMart'), findsOneWidget);
    expect(find.text('Email'), findsOneWidget);
    expect(find.text('Kata Sandi'), findsOneWidget);
    expect(find.byKey(const ValueKey('demo-admin-login')), findsOneWidget);
    expect(find.byKey(const ValueKey('demo-customer-login')), findsOneWidget);

    await tester.ensureVisible(find.text('Belum memiliki akun? Daftar'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Belum memiliki akun? Daftar'));
    await tester.pumpAndSettle();

    expect(find.text('Buat Akun TaniMart'), findsOneWidget);
    expect(find.text('Nama Lengkap'), findsOneWidget);
    expect(find.text('Ulangi Kata Sandi'), findsOneWidget);
    expect(find.byKey(const ValueKey('demo-admin-login')), findsNothing);
    expect(find.byKey(const ValueKey('demo-customer-login')), findsNothing);
  });

  testWidgets('demo account buttons fill the credentials from the seeder', (
    tester,
  ) async {
    await tester.pumpWidget(testApp(const LoginPage()));
    await tester.pumpAndSettle();

    final emailField = tester.widget<TextFormField>(
      find.byType(TextFormField).first,
    );
    final passwordField = tester.widget<TextFormField>(
      find.byType(TextFormField).last,
    );

    await tester.tap(find.byKey(const ValueKey('demo-admin-login')));
    await tester.pump();
    expect(emailField.controller?.text, 'Admin@tokotani.com');
    expect(passwordField.controller?.text, 'password');

    await tester.tap(find.byKey(const ValueKey('demo-customer-login')));
    await tester.pump();
    expect(emailField.controller?.text, 'User@tokotani.com');
    expect(passwordField.controller?.text, 'password');
  });

  testWidgets('login form stays scrollable on compact screens', (tester) async {
    tester.view.physicalSize = const Size(320, 480);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(testApp(const LoginPage()));
    await tester.pumpAndSettle();

    expect(find.byType(SingleChildScrollView), findsOneWidget);
    expect(find.text('Selamat Datang'), findsOneWidget);
  });
}
