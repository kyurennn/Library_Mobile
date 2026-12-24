import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:library_mobile/core/constants/api_endpoints.dart';
import 'package:library_mobile/core/network/api_exception.dart';
import 'package:library_mobile/core/network/auth_session.dart';
import 'package:library_mobile/data/models/user_model.dart';

// HTTP client tunggal untuk berkomunikasi dengan backend NestJS (Neon Lib-web)
class ApiClient {
  ApiClient({http.Client? client, AuthSession? session})
      : _client = client ?? http.Client(),
        _session = session ?? AuthSession.instance;

  static final ApiClient instance = ApiClient();

  // Timeout cukup longgar karena server Render free tier butuh cold start ~30 detik
  static const Duration _timeout = Duration(seconds: 45);

  final http.Client _client;
  final AuthSession _session;

  Future<void>? _pendingAutoLogin;

  Map<String, String> _buildHeaders({bool includeBody = false}) {
    final headers = <String, String>{
      HttpHeaders.acceptHeader: 'application/json',
    };
    if (includeBody) {
      headers[HttpHeaders.contentTypeHeader] = 'application/json; charset=UTF-8';
    }
    final token = _session.accessToken;
    if (token != null && token.isNotEmpty) {
      headers[HttpHeaders.authorizationHeader] = 'Bearer $token';
    }
    return headers;
  }

  Uri _buildUri(String url, Map<String, String?>? queryParameters) {
    final base = Uri.parse(url);
    if (queryParameters == null || queryParameters.isEmpty) return base;
    final clean = <String, String>{};
    queryParameters.forEach((key, value) {
      if (value != null && value.isNotEmpty) {
        clean[key] = value;
      }
    });
    if (clean.isEmpty) return base;
    return base.replace(queryParameters: {...base.queryParameters, ...clean});
  }

  // Pastikan sesi memiliki JWT. Sementara LoginView (FR-01) belum terhubung,
  // otomatis masuk menggunakan akun demo member agar fitur API langsung bisa diuji.
  Future<void> ensureAuthenticated({
    String demoUsername = 'Kane Fukukitaru',
    String demoPassword = 'user123',
  }) async {
    if (_session.isAuthenticated) return;
    _pendingAutoLogin ??= _loginDemo(demoUsername, demoPassword).whenComplete(
      () => _pendingAutoLogin = null,
    );
    await _pendingAutoLogin;
  }

  Future<void> _loginDemo(String username, String password) async {
    final data = await post(
      ApiEndpoints.login,
      body: {'username': username, 'password': password, 'role': 'MEMBER'},
      requireAuth: false,
    );
    if (data is Map<String, dynamic>) {
      final token = data['accessToken'] as String?;
      final userJson = data['user'] as Map<String, dynamic>?;
      if (token != null && userJson != null) {
        _session.setSession(
          accessToken: token,
          user: UserModel.fromJson(userJson),
        );
      }
    }
  }

  Future<dynamic> get(
    String url, {
    Map<String, String?>? queryParameters,
    bool requireAuth = true,
  }) async {
    if (requireAuth) await ensureAuthenticated();
    return _send(
      () => _client.get(
        _buildUri(url, queryParameters),
        headers: _buildHeaders(),
      ),
    );
  }

  Future<dynamic> post(
    String url, {
    Map<String, dynamic>? body,
    bool requireAuth = true,
  }) async {
    if (requireAuth) await ensureAuthenticated();
    return _send(
      () => _client.post(
        Uri.parse(url),
        headers: _buildHeaders(includeBody: body != null),
        body: body != null ? jsonEncode(body) : null,
      ),
    );
  }

  Future<dynamic> patch(
    String url, {
    Map<String, dynamic>? body,
    bool requireAuth = true,
  }) async {
    if (requireAuth) await ensureAuthenticated();
    return _send(
      () => _client.patch(
        Uri.parse(url),
        headers: _buildHeaders(includeBody: body != null),
        body: body != null ? jsonEncode(body) : null,
      ),
    );
  }

  Future<dynamic> delete(String url, {bool requireAuth = true}) async {
    if (requireAuth) await ensureAuthenticated();
    return _send(
      () => _client.delete(Uri.parse(url), headers: _buildHeaders()),
    );
  }

  Future<dynamic> _send(Future<http.Response> Function() request) async {
    http.Response response;
    try {
      response = await request().timeout(_timeout);
    } on SocketException {
      throw const ApiException(
        'Tidak dapat terhubung ke server. Periksa koneksi internet Anda.',
      );
    } on TimeoutException {
      throw const ApiException(
        'Server terlalu lama merespons. Coba lagi sebentar.',
      );
    } on http.ClientException {
      throw const ApiException('Gagal menghubungi server API.');
    }

    if (response.statusCode >= 200 && response.statusCode < 300) {
      if (response.statusCode == 204 || response.body.trim().isEmpty) {
        return null;
      }
      return jsonDecode(response.body);
    }

    if (response.statusCode == 401 && _session.isAuthenticated) {
      _session.clear();
    }

    throw ApiException(
      _extractErrorMessage(response),
      statusCode: response.statusCode,
    );
  }

  String _extractErrorMessage(http.Response response) {
    try {
      final decoded = jsonDecode(response.body);
      if (decoded is Map<String, dynamic>) {
        final msg = decoded['message'];
        if (msg is List) return msg.join(' ');
        if (msg is String && msg.isNotEmpty) return msg;
      }
    } catch (_) {
      // Abaikan jika body bukan JSON
    }
    if (response.statusCode == 429) {
      return 'Terlalu banyak permintaan. Coba lagi sebentar.';
    }
    return 'Permintaan gagal (${response.statusCode}).';
  }
}
