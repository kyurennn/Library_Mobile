import 'dart:async';

import 'package:library_mobile/core/constants/api_endpoints.dart';
import 'package:library_mobile/core/network/api_client.dart';
import 'package:library_mobile/core/network/auth_session.dart';
import 'package:library_mobile/data/models/user_model.dart';
import 'package:library_mobile/data/services/location_service.dart';
import 'package:library_mobile/data/services/presence_service.dart';

class AuthService {
  AuthService({ApiClient? client, AuthSession? session})
      : _client = client ?? ApiClient.instance,
        _session = session ?? AuthSession.instance;

  final ApiClient _client;
  final AuthSession _session;

  Future<UserModel> login({
    required String username,
    required String password,
    String? role,
  }) async {
    final payload = <String, dynamic>{
      'username': username.trim(),
      'password': password,
      'role': ?role,
    };
    final data = await _client.post(
      ApiEndpoints.login,
      body: payload,
      requireAuth: false,
    ) as Map<String, dynamic>;

    final token = data['accessToken'] as String;
    final user = UserModel.fromJson(data['user'] as Map<String, dynamic>);
    _session.setSession(accessToken: token, user: user);
    return user;
  }

  // Daftar akun anggota baru. Mengembalikan user bila server langsung memberi
  // token (otomatis masuk), atau null bila akun dibuat tetapi harus login manual.
  // Catatan: endpoint POST /auth/register harus disediakan backend.
  Future<UserModel?> register({
    required String name,
    required String username,
    required String email,
    required String password,
  }) async {
    final data = await _client.post(
      ApiEndpoints.register,
      body: {
        'name': name.trim(),
        'username': username.trim(),
        'email': email.trim(),
        'password': password,
      },
      requireAuth: false,
    );

    if (data is Map<String, dynamic>) {
      final token = data['accessToken'] as String?;
      final userJson = data['user'] as Map<String, dynamic>?;
      if (token != null && userJson != null) {
        final user = UserModel.fromJson(userJson);
        _session.setSession(accessToken: token, user: user);
        return user;
      }
    }
    return null;
  }

  Future<UserModel> getMe() async {
    final data = await _client.get(ApiEndpoints.me) as Map<String, dynamic>;
    final user = UserModel.fromJson(data);
    _session.updateUser(user);
    return user;
  }

  // Username sekaligus jadi nama yang tampil, supaya sama di semua halaman
  Future<UserModel> updateProfile({String? username, String? email}) async {
    final payload = <String, dynamic>{
      if (username != null) ...{
        'username': username.trim(),
        'name': username.trim(),
      },
      if (email != null) 'email': email.trim(),
    };
    final data = await _client.patch(ApiEndpoints.me, body: payload)
        as Map<String, dynamic>;
    final user = UserModel.fromJson(data);
    _session.updateUser(user);
    return user;
  }

  // Server membalas profil terbaru, jadi foto langsung berganti di semua halaman
  Future<UserModel> uploadAvatar(List<int> bytes) async => _saveAvatar(
    await _client.upload(
      ApiEndpoints.myAvatar,
      bytes: bytes,
      filename: 'avatar',
    ),
  );

  Future<UserModel> deleteAvatar() async =>
      _saveAvatar(await _client.delete(ApiEndpoints.myAvatar));

  UserModel _saveAvatar(dynamic data) {
    final user = UserModel.fromJson(data as Map<String, dynamic>);
    _session.updateUser(user);
    return user;
  }

  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    await _client.patch(
      ApiEndpoints.changePassword,
      body: {
        'currentPassword': currentPassword,
        'newPassword': newPassword,
      },
      expireOn401: false,
    );
  }

  void logout() {
    // Posisi di Live Map dan status online dihapus selagi token masih ada
    if (_session.isAuthenticated && !_session.isOffline && _session.isMember) {
      unawaited(
        LocationService(client: _client)
            .deleteMyLocation()
            .catchError((Object _) {}),
      );
      unawaited(
        PresenceService(client: _client)
            .goOffline()
            .catchError((Object _) {}),
      );
    }
    _session.clear();
  }
}
