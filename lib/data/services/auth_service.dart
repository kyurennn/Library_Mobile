import 'package:library_mobile/core/constants/api_endpoints.dart';
import 'package:library_mobile/core/network/api_client.dart';
import 'package:library_mobile/core/network/auth_session.dart';
import 'package:library_mobile/data/models/user_model.dart';

// Layanan autentikasi & profil ke backend NestJS (Neon Lib-web)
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

  Future<UserModel> getMe() async {
    final data = await _client.get(ApiEndpoints.me) as Map<String, dynamic>;
    final user = UserModel.fromJson(data);
    _session.updateUser(user);
    return user;
  }

  Future<UserModel> updateProfile({String? name, String? email}) async {
    final payload = <String, dynamic>{
      if (name != null) 'name': name.trim(),
      if (email != null) 'email': email.trim(),
    };
    final data = await _client.patch(ApiEndpoints.me, body: payload)
        as Map<String, dynamic>;
    final user = UserModel.fromJson(data);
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
    );
  }

  void logout() => _session.clear();
}
