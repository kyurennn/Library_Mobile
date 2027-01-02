import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:library_mobile/core/network/api_exception.dart';
import 'package:library_mobile/core/network/auth_session.dart';

// HTTP client utama untuk request ke backend
class ApiClient {
  ApiClient({http.Client? client, AuthSession? session})
      : _client = client ?? http.Client(),
        _session = session ?? AuthSession.instance;

  static final ApiClient instance = ApiClient();

  // Timeout dibuat agak longgar karena server Render free tier kadang cold start ~30 detik
  static const Duration _timeout = Duration(seconds: 90);

  final http.Client _client;
  final AuthSession _session;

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

  // Tolak request berautentikasi jika belum login agar UI mengarahkan balik ke halaman login
  void _requireSession() {
    if (!_session.isAuthenticated) {
      throw const ApiException(
        'Silakan masuk terlebih dahulu.',
        statusCode: 401,
      );
    }
  }

  Future<dynamic> get(
    String url, {
    Map<String, String?>? queryParameters,
    bool requireAuth = true,
  }) async {
    if (requireAuth) _requireSession();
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
    if (requireAuth) _requireSession();
    return _send(
      () => _client.post(
        Uri.parse(url),
        headers: _buildHeaders(includeBody: body != null),
        body: body != null ? jsonEncode(body) : null,
      ),
    );
  }

  // Pakai expireOn401: false jika 401 berasal dari salah input (mis. ganti sandi), supaya sesi tidak ikut keluar
  Future<dynamic> patch(
    String url, {
    Map<String, dynamic>? body,
    bool requireAuth = true,
    bool expireOn401 = true,
  }) async {
    if (requireAuth) _requireSession();
    return _send(
      () => _client.patch(
        Uri.parse(url),
        headers: _buildHeaders(includeBody: body != null),
        body: body != null ? jsonEncode(body) : null,
      ),
      expireOn401: expireOn401,
    );
  }

  Future<dynamic> put(
    String url, {
    Map<String, dynamic>? body,
    bool requireAuth = true,
  }) async {
    if (requireAuth) _requireSession();
    return _send(
      () => _client.put(
        Uri.parse(url),
        headers: _buildHeaders(includeBody: body != null),
        body: body != null ? jsonEncode(body) : null,
      ),
    );
  }

  Future<dynamic> delete(String url, {bool requireAuth = true}) async {
    if (requireAuth) _requireSession();
    return _send(
      () => _client.delete(Uri.parse(url), headers: _buildHeaders()),
    );
  }

  // Unggah satu file lewat field "file" (multipart)
  Future<dynamic> upload(
    String url, {
    required List<int> bytes,
    required String filename,
  }) async {
    _requireSession();
    return _send(() async {
      final request = http.MultipartRequest('POST', Uri.parse(url))
        ..headers.addAll(_buildHeaders())
        ..files.add(
          http.MultipartFile.fromBytes('file', bytes, filename: filename),
        );
      return http.Response.fromStream(await _client.send(request));
    });
  }

  Future<dynamic> _send(
    Future<http.Response> Function() request, {
    bool expireOn401 = true,
  }) async {
    final token = _session.accessToken;
    http.Response response;
    try {
      response = await request().timeout(_timeout);
    } on IOException {
      // Mencakup koneksi putus dan sertifikat yang ditolak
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

    if (token != _session.accessToken) {
      throw const ApiException('Sesi telah berubah.');
    }
    if (response.statusCode >= 200 && response.statusCode < 300) {
      if (response.statusCode == 204 || response.body.trim().isEmpty) {
        return null;
      }
      try {
        return jsonDecode(response.body);
      } on FormatException {
        // Biasanya halaman HTML dari Wi-Fi yang minta login dulu
        throw const ApiException(
          'Jawaban server tidak bisa dibaca. Periksa koneksi internet Anda.',
        );
      }
    }

    if (response.statusCode == 401 && expireOn401 && _session.isAuthenticated) {
      _session.expire();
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
        if (msg is List) {
          final text = msg.join(' ');
          // Aplikasi mengirim kolom baru yang belum dikenal server
          if (text.contains('should not exist')) {
            return 'Server belum diperbarui untuk fitur ini.';
          }
          return text;
        }
        if (msg is String && msg.isNotEmpty) return msg;
      }
    } catch (_) {
      // Abaikan jika body bukan JSON
    }
    if (response.statusCode == 429) {
      return 'Terlalu banyak permintaan. Coba lagi sebentar.';
    }
    // Render menjawab begini selagi server baru dinyalakan
    if (response.statusCode >= 502 && response.statusCode <= 504) {
      return 'Server sedang disiapkan. Coba lagi sebentar.';
    }
    return 'Permintaan gagal (${response.statusCode}).';
  }
}
