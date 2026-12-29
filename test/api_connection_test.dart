import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:library_mobile/core/network/api_client.dart';
import 'package:library_mobile/core/network/api_exception.dart';
import 'package:library_mobile/core/network/auth_session.dart';
import 'package:library_mobile/data/models/book_model.dart';
import 'package:library_mobile/data/models/loan_model.dart';
import 'package:library_mobile/data/models/user_model.dart';
import 'package:library_mobile/data/services/book_service.dart';
import 'package:library_mobile/data/services/loan_service.dart';

void main() {
  tearDown(() => AuthSession.instance.clear());

  test('BookModel.fromJson memetakan struktur respons toBookView NestJS', () {
    final book = BookModel.fromJson({
      'id': 1,
      'title': 'Laskar Pelangi',
      'author': 'Andrea Hirata',
      'isbn': '978-979-3062-79-2',
      'category': {'id': 1, 'name': 'Fiksi & Sastra'},
      'genre': 'Fiksi Indonesia',
      'publishYear': 2005,
      'publishedAt': '2005-09-01',
      'shelf': 'Rak B-12',
      'locationDetail': 'Lantai 2 (Fiksi Indonesia)',
      'synopsis': 'Kisah sepuluh anak di Belitung.',
      'totalCopies': 4,
      'activeLoans': 1,
      'availableCopies': 3,
      'status': 'AVAILABLE',
      'inCatalog': true,
      'featured': true,
      'cover': {'type': 'IMAGE', 'key': 'LP', 'url': null, 'style': {}},
    });

    expect(book.id, 1);
    expect(book.isbn, '978-979-3062-79-2');
    expect(book.categoryName, 'Fiksi & Sastra');
    expect(book.availableCopies, 3);
    expect(book.isAvailable, isTrue);
    expect(book.fullLocation, 'Rak B-12, Lantai 2 (Fiksi Indonesia)');
    expect(book.resolvedCover, 'assets/images/Books/laskarPelangi.jpg');
  });

  test('BookService & LoanService mengirim header Bearer dan parsing hasil', () async {
    AuthSession.instance.setSession(
      accessToken: 'jwt-test-token',
      user: const UserModel(
        id: 8,
        username: 'Kane Fukukitaru',
        name: 'Kane Fukukitaru',
        email: 'kane@example.id',
        role: 'MEMBER',
        memberCode: 'LIB-2026-0142',
      ),
    );

    final mockClient = MockClient((request) async {
      expect(request.headers['authorization'], 'Bearer jwt-test-token');

      if (request.url.path.endsWith('/api/books')) {
        return http.Response(
          jsonEncode({
            'data': [
              {
                'id': 1,
                'title': 'Laskar Pelangi',
                'author': 'Andrea Hirata',
                'isbn': null,
                'category': {'id': 1, 'name': 'Fiksi & Sastra'},
                'publishYear': 2005,
                'shelf': 'Rak B-12',
                'totalCopies': 4,
                'activeLoans': 1,
                'availableCopies': 3,
                'status': 'AVAILABLE',
                'cover': {'type': 'IMAGE', 'key': 'LP', 'url': null},
              },
            ],
            'meta': {'page': 1, 'limit': 50, 'total': 1, 'totalPages': 1},
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      }

      if (request.url.path.endsWith('/api/loans') && request.method == 'POST') {
        return http.Response(
          jsonEncode({
            'id': 9,
            'bookId': 1,
            'memberId': 8,
            'borrowedAt': '2026-12-24',
            'durationDays': 14,
            'dueAt': '2027-01-07',
            'returnedAt': null,
            'status': 'ACTIVE',
            'lateDays': 0,
            'fineAmount': 0,
            'fineEstimate': 0,
          }),
          201,
          headers: {'content-type': 'application/json'},
        );
      }

      return http.Response(
        jsonEncode({'message': 'Endpoint tidak ditemukan'}),
        404,
      );
    });

    final api = ApiClient(client: mockClient);
    final bookService = BookService(client: api);
    final loanService = LoanService(client: api);

    final page = await bookService.getBooks(search: 'Laskar');
    expect(page.books.length, 1);
    expect(page.books.first.title, 'Laskar Pelangi');

    final loan = await loanService.createLoan(bookId: 1, durationDays: 14);
    expect(loan, isA<LoanModel>());
    expect(loan.status, 'ACTIVE');
    expect(loan.durationDays, 14);
  });

  test('ApiClient meneruskan pesan error dari NestJS sebagai ApiException', () async {
    AuthSession.instance.setSession(
      accessToken: 'jwt-test-token',
      user: const UserModel(
        id: 8,
        username: 'Kane Fukukitaru',
        name: 'Kane Fukukitaru',
        email: 'kane@example.id',
        role: 'MEMBER',
      ),
    );

    final mockClient = MockClient((_) async {
      return http.Response(
        jsonEncode({
          'statusCode': 409,
          'message': 'Member sudah mencapai batas maksimal 3 peminjaman aktif.',
        }),
        409,
        headers: {'content-type': 'application/json'},
      );
    });

    final loanService = LoanService(client: ApiClient(client: mockClient));
    expect(
      () => loanService.createLoan(bookId: 1),
      throwsA(
        isA<ApiException>()
            .having((e) => e.statusCode, 'statusCode', 409)
            .having((e) => e.isConflict, 'isConflict', isTrue),
      ),
    );
  });

  test('ApiClient menjelaskan gangguan jaringan tanpa galat mentah', () async {
    Future<void> expectMessage(MockClientHandler server, String message) {
      final api = ApiClient(client: MockClient(server));
      return expectLater(
        api.get('https://contoh.id/api/books', requireAuth: false),
        throwsA(
          isA<ApiException>()
              .having((e) => e.message, 'message', contains(message)),
        ),
      );
    }

    // Wi-Fi yang minta login dulu membalas halaman HTML
    await expectMessage(
      (_) async => http.Response('<html>Login Wi-Fi</html>', 200),
      'Periksa koneksi internet',
    );
    await expectMessage(
      (_) async => throw const HandshakeException('sertifikat ditolak'),
      'Tidak dapat terhubung ke server',
    );
    // Render selagi servernya baru menyala
    await expectMessage(
      (_) async => http.Response('<html>502</html>', 502),
      'Server sedang disiapkan',
    );
  });
}
