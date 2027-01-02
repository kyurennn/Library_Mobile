import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:image_picker/image_picker.dart';
import 'package:library_mobile/core/network/api_client.dart';
import 'package:library_mobile/core/network/auth_session.dart';
import 'package:library_mobile/data/models/user_model.dart';
import 'package:library_mobile/features/user/profile/views/edit_profile_view.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  const newUrl = 'https://res.cloudinary.com/awan/baru.jpg';
  late List<http.Request> requests;
  late http.Response? rejection;

  Map<String, dynamic> account(String? avatarUrl) => {
    'id': 7,
    'username': 'kanefuku',
    'name': 'Kane',
    'email': 'kane@email.com',
    'role': 'MEMBER',
    'avatarUrl': avatarUrl,
  };

  setUpAll(() {
    http.runWithClient(
      () => ApiClient.instance,
      () => MockClient((request) async {
        requests.add(request);
        return rejection ??
            http.Response(
              jsonEncode(account(request.method == 'POST' ? newUrl : null)),
              200,
            );
      }),
    );
  });
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    requests = [];
    rejection = null;
  });
  tearDown(() => AuthSession.instance.clear());

  Future<void> choose(
    WidgetTester tester,
    String option, {
    String? avatarUrl,
    Future<XFile?> Function(ImageSource)? pick,
  }) async {
    AuthSession.instance.setSession(
      accessToken: 'token',
      user: UserModel.fromJson(account(avatarUrl)),
    );
    await tester.pumpWidget(
      MaterialApp(home: EditProfileView(pickPhoto: pick)),
    );
    await tester.tap(find.text('Ganti foto'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(option));
    await tester.pumpAndSettle();
  }

  XFile photo(int size) => XFile.fromData(Uint8List(size)..fillRange(0, size, 65));
  String? savedUrl() => AuthSession.instance.currentUser?.avatarUrl;

  for (final (option, source) in [
    ('Pilih dari galeri', ImageSource.gallery),
    ('Ambil foto', ImageSource.camera),
  ]) {
    testWidgets('$option mengunggah foto dan memperbarui profil', (tester) async {
      ImageSource? opened;
      await choose(tester, option, pick: (s) async {
        opened = s;
        return photo(20);
      });
      expect(opened, source);
      final request = requests.single;
      expect('${request.method} ${request.url.path}', 'POST /api/auth/me/avatar');
      expect(request.headers['authorization'], 'Bearer token');
      expect(request.headers['content-type'], startsWith('multipart/form-data'));
      expect(request.body, contains('name="file"'));
      expect(request.body, contains('A' * 20));
      expect(savedUrl(), newUrl);
      expect(find.text('Foto profil berhasil diganti.'), findsOneWidget);
    });
  }

  testWidgets('Hapus foto hanya ada kalau sudah punya foto', (tester) async {
    await choose(tester, 'Pilih dari galeri', pick: (_) async => null);
    expect(requests, isEmpty); // batal memilih
    await tester.tap(find.text('Ganti foto'));
    await tester.pumpAndSettle();
    expect(find.text('Hapus foto'), findsNothing);
    await tester.pumpWidget(const SizedBox());

    await choose(tester, 'Hapus foto', avatarUrl: newUrl);
    expect('${requests.single.method} ${requests.single.url.path}',
        'DELETE /api/auth/me/avatar');
    expect(savedUrl(), isNull);
  });

  testWidgets('Foto di atas 2 MB tidak dikirim', (tester) async {
    await choose(
      tester,
      'Pilih dari galeri',
      pick: (_) async => photo(2 * 1024 * 1024 + 1),
    );
    expect(requests, isEmpty);
    expect(find.text('Ukuran foto maksimal 2 MB.'), findsOneWidget);
  });

  testWidgets('Penolakan server dan izin HP dijelaskan, foto lama tetap', (
    tester,
  ) async {
    rejection = http.Response(
      '{"message":"Foto profil harus berupa JPG atau PNG."}',
      400,
    );
    await choose(
      tester,
      'Pilih dari galeri',
      avatarUrl: newUrl,
      pick: (_) async => photo(20),
    );
    expect(find.text('Foto profil harus berupa JPG atau PNG.'), findsOneWidget);
    expect(savedUrl(), newUrl);
    await tester.pumpWidget(const SizedBox());

    await choose(
      tester,
      'Ambil foto',
      pick: (_) async => throw PlatformException(code: 'camera_access_denied'),
    );
    expect(
      find.text('Izinkan akses kamera/galeri di pengaturan HP.'),
      findsOneWidget,
    );
    expect(find.text('Ganti foto'), findsOneWidget);
  });
}
