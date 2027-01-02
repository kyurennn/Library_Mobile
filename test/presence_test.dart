import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:library_mobile/app/app.dart';
import 'package:library_mobile/core/network/api_client.dart';
import 'package:library_mobile/core/network/auth_session.dart';
import 'package:library_mobile/data/models/user_model.dart';
import 'package:library_mobile/data/services/auth_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late List<String> sent;
  late Future<void> Function() respond;

  // App memakai ApiClient.instance, jadi server tiruannya dipasang di sana
  setUpAll(() {
    http.runWithClient(
      () => ApiClient.instance,
      () => MockClient((request) async {
        if (!request.url.path.endsWith('/presence')) {
          return http.Response('{"message":"gagal"}', 500);
        }
        sent.add('${request.method} ${request.headers['authorization']}');
        await respond();
        return http.Response('', 204);
      }),
    );
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    sent = [];
    respond = () async {};
  });

  tearDown(() => AuthSession.instance.clear());

  void login({String token = 'a', String role = 'MEMBER'}) =>
      AuthSession.instance.setSession(
        accessToken: token,
        user: UserModel(
          id: 7,
          username: 'kane',
          name: 'Kane',
          email: 'kane@email.com',
          role: role,
        ),
      );

  void lifecycle(List<AppLifecycleState> states) => states.forEach(
    TestWidgetsFlutterBinding.instance.handleAppLifecycleStateChanged,
  );
  void leaveApp() => lifecycle([
    AppLifecycleState.inactive,
    AppLifecycleState.hidden,
    AppLifecycleState.paused,
  ]);
  void returnToApp() => lifecycle([
    AppLifecycleState.hidden,
    AppLifecycleState.inactive,
    AppLifecycleState.resumed,
  ]);

  // Aplikasi dibuka di halaman login, lalu anggota masuk
  Future<void> open(WidgetTester tester) async {
    await tester.pumpWidget(const App());
    await tester.pump();
  }

  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(minutes: 2));
  }

  testWidgets('Dikirim saat login, lalu tiap 30 detik', (tester) async {
    await open(tester);
    expect(sent, isEmpty);

    login();
    await tester.pump();
    expect(sent, ['PUT Bearer a']);

    await tester.pump(const Duration(seconds: 29));
    expect(sent, hasLength(1));
    await tester.pump(const Duration(seconds: 1));
    expect(sent, hasLength(2));

    await close(tester);
    expect(sent, hasLength(2));
  });

  testWidgets('Berhenti saat aplikasi ditinggalkan, lanjut saat dibuka lagi', (
    tester,
  ) async {
    await open(tester);
    login();
    await tester.pump();

    leaveApp();
    await tester.pump(const Duration(minutes: 2));
    expect(sent, ['PUT Bearer a', 'DELETE Bearer a']);

    returnToApp();
    await tester.pump();
    expect(sent.last, 'PUT Bearer a');
    expect(sent, hasLength(3));
    await close(tester);
  });

  testWidgets('DELETE menunggu PUT yang belum dijawab', (tester) async {
    final answer = Completer<void>();
    respond = () => answer.future;
    await open(tester);
    login();
    await tester.pump();

    leaveApp();
    await tester.pump();
    expect(sent, ['PUT Bearer a']);

    answer.complete();
    await tester.pump();
    expect(sent, ['PUT Bearer a', 'DELETE Bearer a']);
    returnToApp();
    await close(tester);
  });

  testWidgets('Logout menghapus status dengan token lama lalu berhenti', (
    tester,
  ) async {
    await open(tester);
    login();
    await tester.pump();

    AuthService().logout();
    await tester.pump(const Duration(minutes: 2));
    expect(sent, ['PUT Bearer a', 'DELETE Bearer a']);

    login(token: 'b');
    await tester.pump();
    expect(sent.last, 'PUT Bearer b');
    await close(tester);
  });

  testWidgets('Petugas dan pengguna yang keluar tidak mengirim status', (tester) async {
    await open(tester);
    login(role: 'STAFF');
    await tester.pump(const Duration(minutes: 1));
    AuthSession.instance.clear();
    await tester.pump(const Duration(minutes: 1));
    expect(sent, isEmpty);
    await close(tester);
  });
}
