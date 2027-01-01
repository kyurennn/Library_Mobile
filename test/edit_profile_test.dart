import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:library_mobile/core/network/api_client.dart';
import 'package:library_mobile/core/network/auth_session.dart';
import 'package:library_mobile/core/utils/member_card.dart';
import 'package:library_mobile/data/models/user_model.dart';
import 'package:library_mobile/data/services/auth_service.dart';
import 'package:library_mobile/features/user/profile/views/edit_profile_view.dart';
import 'package:library_mobile/features/user/profile/widgets/member_card_tile.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late Map<String, dynamic> account;
  late http.Response? rejection;
  late List<Object?> bodies;

  // EditProfileView memakai ApiClient.instance, jadi server tiruannya dipasang di sana
  setUpAll(() {
    http.runWithClient(
      () => ApiClient.instance,
      () => MockClient((request) async {
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        bodies.add(body);
        return rejection ??
            http.Response(jsonEncode(account..addAll(body)), 200);
      }),
    );
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    rejection = null;
    bodies = [];
    account = {
      'id': 7,
      'username': 'kanefuku',
      'name': 'Kane Fukukitaru',
      'email': 'kane@email.com',
      'role': 'MEMBER',
      'memberCode': 'LIB-2026-0142',
    };
  });

  tearDown(() => AuthSession.instance.clear());

  Future<void> open(WidgetTester tester) async {
    AuthSession.instance.setSession(
      accessToken: 'token',
      user: UserModel.fromJson(account),
    );
    await tester.pumpWidget(const MaterialApp(home: EditProfileView()));
  }

  Future<void> save(WidgetTester tester, String label, String value) async {
    await tester.enterText(find.widgetWithText(TextFormField, label), value);
    await tester.tap(find.text('Simpan Perubahan'));
    await tester.pumpAndSettle();
  }

  // Baris Username di kartu Informasi Akun, bukan isi kolomnya
  Finder infoUsername(String value) => find.byWidgetPredicate(
    (widget) => widget is Text && widget.data == value,
  );

  testWidgets('Username baru langsung tampil di Informasi Akun', (tester) async {
    await open(tester);
    expect(find.text('Nama lengkap'), findsNothing);
    expect(infoUsername('kanefuku'), findsOneWidget);

    await save(tester, 'Username', ' dapa ');

    expect(bodies, [
      {'username': 'dapa', 'name': 'dapa', 'email': 'kane@email.com'},
    ]);
    expect(infoUsername('dapa'), findsOneWidget);
    expect(infoUsername('kanefuku'), findsNothing);
    expect(MemberCard.fullName, 'dapa');
  });

  testWidgets('Kartu anggota ikut memakai username baru', (tester) async {
    AuthSession.instance.setSession(
      accessToken: 'token',
      user: UserModel.fromJson(account),
    );
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: MemberCardTile())),
    );
    expect(find.text('Kane Fukukitaru'), findsOneWidget);

    await AuthService().updateProfile(username: 'dapa');
    await tester.pump();

    expect(find.text('dapa'), findsOneWidget);
    expect(find.text('Kane Fukukitaru'), findsNothing);
  });

  testWidgets('Mengganti email saja tidak mengubah nama', (tester) async {
    await open(tester);

    await save(tester, 'Email', 'baru@email.com');

    expect(bodies, [
      {'email': 'baru@email.com'},
    ]);
    expect(MemberCard.fullName, 'Kane Fukukitaru');
  });

  testWidgets('Username yang sudah dipakai tidak mengubah Informasi Akun', (
    tester,
  ) async {
    await open(tester);
    rejection = http.Response('{"message":"Username sudah dipakai."}', 409);

    await save(tester, 'Username', 'dapa');

    expect(find.text('Username sudah dipakai.'), findsOneWidget);
    expect(infoUsername('kanefuku'), findsOneWidget);
  });

  testWidgets('Server lama yang belum menerima username memberi pesan jelas', (
    tester,
  ) async {
    await open(tester);
    rejection = http.Response(
      '{"message":["property username should not exist"]}',
      400,
    );

    await save(tester, 'Username', 'dapa');

    expect(
      find.text('Server belum diperbarui untuk fitur ini.'),
      findsOneWidget,
    );
    expect(infoUsername('kanefuku'), findsOneWidget);
  });
}
