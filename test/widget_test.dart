import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:library_mobile/app/app.dart';
import 'package:library_mobile/core/network/api_client.dart';
import 'package:library_mobile/core/network/auth_session.dart';
import 'package:library_mobile/features/auth/register_view.dart';
import 'package:library_mobile/features/pegawai/views/pegawai_main_view.dart';
import 'package:library_mobile/features/user/main/views/main_view.dart';

import 'fixtures.dart';

void main() {
  // LoginView memakai ApiClient.instance, jadi server tiruannya dipasang di sana
  setUpAll(() {
    http.runWithClient(
      () => ApiClient.instance,
      () => MockClient((request) async => request.url.path.endsWith('/login')
          ? http.Response('{"statusCode":401}', 401)
          : http.Response('{"message":"Server sibuk"}', 500)),
    );
  });

  tearDown(() {
    AuthSession.instance.clear();
  });

  testWidgets('App dimulai dari halaman Login saat belum ada sesi',
      (WidgetTester tester) async {
    AuthSession.instance.clear();
    await tester.pumpWidget(const App());
    await tester.pumpAndSettle();

    expect(find.text('Masuk ke akun Anda'), findsOneWidget);
    expect(find.text('Anggota'), findsOneWidget);
    expect(find.text('Petugas'), findsOneWidget);
    expect(find.text('Admin'), findsOneWidget);
    expect(find.textContaining('offline'), findsNothing);
  });

  testWidgets('App menampilkan Beranda dan Tersimpan untuk anggota yang masih login',
      (WidgetTester tester) async {
    signIn();
    await tester.pumpWidget(const App());
    await tester.pumpAndSettle();

    expect(find.text('Beranda'), findsWidgets);
    expect(find.text('Tersimpan'), findsWidgets);
  });

  testWidgets('Tombol Back di halaman Login tidak membuka Beranda tanpa login',
      (WidgetTester tester) async {
    AuthSession.instance.clear();
    await tester.pumpWidget(const App());
    await tester.pumpAndSettle();
    expect(find.byType(MainView, skipOffstage: false), findsNothing);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    expect(find.text('Masuk ke akun Anda'), findsOneWidget);
    expect(find.byType(MainView), findsNothing);
  });

  testWidgets('Tombol Daftar di halaman Login membuka halaman pendaftaran',
      (WidgetTester tester) async {
    await tester.pumpWidget(const App());
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Daftar'));
    await tester.tap(find.text('Daftar'));
    await tester.pumpAndSettle();

    expect(find.byType(RegisterView), findsOneWidget);
  });

  testWidgets('Login yang ditolak ikut mengingatkan peran yang dipilih',
      (WidgetTester tester) async {
    await tester.pumpWidget(const App());
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextFormField).first, 'wisadel');
    await tester.enterText(find.byType(TextFormField).last, 'staff123');
    await tester.ensureVisible(find.text('Masuk'));
    await tester.tap(find.text('Masuk'));
    await tester.pumpAndSettle();

    expect(
      find.text('Username, password, atau peran tidak sesuai.'),
      findsOneWidget,
    );
  });

  testWidgets('Tombol Back di halaman petugas tidak membuka Beranda anggota',
      (WidgetTester tester) async {
    signIn(role: 'STAFF');
    await tester.pumpWidget(const App());
    await tester.pumpAndSettle();

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    expect(find.byType(PegawaiMainView), findsOneWidget);
    expect(find.byType(MainView), findsNothing);
  });
}
