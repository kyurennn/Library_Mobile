import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:library_mobile/core/constants/api_endpoints.dart';
import 'package:library_mobile/core/network/api_exception.dart';
import 'package:library_mobile/core/network/auth_session.dart';

// Mengambil berkas PDF inline dari GET /api/books/:id/ebook ke memori untuk dibaca saja.
class EbookService {
  EbookService({http.Client? client, AuthSession? session})
      : _client = client ?? http.Client(),
        _session = session ?? AuthSession.instance;

  static final EbookService instance = EbookService();
  static const Duration _timeout = Duration(seconds: 90);
  static const List<int> _pdfMagic = [0x25, 0x50, 0x44, 0x46, 0x2D]; // %PDF-

  final http.Client _client;
  final AuthSession _session;

  Future<Uint8List> fetchPdf(int bookId) async {
    if (!_session.isAuthenticated) {
      throw const ApiException(
        'Silakan masuk terlebih dahulu.',
        statusCode: 401,
      );
    }

    final token = _session.accessToken;
    final headers = <String, String>{
      HttpHeaders.acceptHeader: 'application/pdf',
      if (token != null && token.isNotEmpty)
        HttpHeaders.authorizationHeader: 'Bearer $token',
    };

    http.Response response;
    try {
      response = await _client
          .get(
            Uri.parse('${ApiEndpoints.bookDetail(bookId)}/ebook'),
            headers: headers,
          )
          .timeout(_timeout);
    } on IOException {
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
      final bytes = response.bodyBytes;
      if (!_looksLikePdf(bytes)) {
        throw const ApiException('Berkas e-book tidak valid atau rusak.');
      }
      return bytes;
    }

    if (response.statusCode == 401 && _session.isAuthenticated) {
      _session.expire();
    }

    throw ApiException(
      _extractErrorMessage(response),
      statusCode: response.statusCode,
    );
  }

  static bool _looksLikePdf(Uint8List bytes) {
    if (bytes.length < _pdfMagic.length) return false;
    for (var i = 0; i < _pdfMagic.length; i++) {
      if (bytes[i] != _pdfMagic[i]) return false;
    }
    return true;
  }

  static String _extractErrorMessage(http.Response response) {
    try {
      final decoded = jsonDecode(response.body);
      if (decoded is Map<String, dynamic>) {
        final msg = decoded['message'];
        if (msg is List) return msg.join(' ');
        if (msg is String && msg.isNotEmpty) return msg;
      }
    } catch (_) {
      // Abaikan jika respons bukan JSON
    }
    if (response.statusCode == 404) {
      return 'E-book belum tersedia untuk buku ini.';
    }
    if (response.statusCode == 429) {
      return 'Terlalu banyak permintaan. Coba lagi sebentar.';
    }
    if (response.statusCode >= 502 && response.statusCode <= 504) {
      return 'Server PDF sedang disiapkan atau belum merespons. Coba lagi sebentar.';
    }
    return 'Gagal memuat e-book (${response.statusCode}).';
  }
}
