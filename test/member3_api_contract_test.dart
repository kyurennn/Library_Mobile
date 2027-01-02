import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:library_mobile/core/network/api_client.dart';
import 'package:library_mobile/core/network/api_exception.dart';
import 'package:library_mobile/core/network/auth_session.dart';
import 'package:library_mobile/data/models/loan_model.dart';
import 'package:library_mobile/data/models/user_model.dart';
import 'package:library_mobile/data/repositories/book_repository.dart';
import 'package:library_mobile/data/repositories/member_library.dart';
import 'package:library_mobile/data/services/book_service.dart';
import 'package:library_mobile/data/services/loan_service.dart';
import 'package:library_mobile/features/shared/catalog/view_models/catalog_view_model.dart';


void main() {
  final session = AuthSession.instance;

  void login(int id) {
    session.setSession(
      accessToken: 'token-$id',
      user: UserModel(
        id: id,
        username: 'member$id',
        name: 'Akun $id',
        email: 'member$id@example.org',
        role: 'MEMBER',
      ),
    );
  }

  // MemberLibrary memakai ApiClient.instance, jadi server tiruannya dipasang di sana
  setUpAll(() {
    http.runWithClient(
      () => ApiClient.instance,
      () => MockClient((request) async {
        final path = request.url.path;
        if (path.endsWith('/friends/requests')) return http.Response('[]', 200);
        return http.Response('[{"id":1,"title":"Buku","name":"Budi"}]', 200);
      }),
    );
  });

  setUp(() => login(7));
  tearDown(() => session.clear());

  Map<String, dynamic> returned(int id) => {
    'id': id,
    'bookId': 40,
    'memberId': 7,
    'borrowedAt': '2026-10-01',
    'dueAt': '2026-10-15',
    'returnedAt': '2026-10-1$id',
    'status': 'RETURNED',
    'fineAmount': 1000 * (id - 5),
    'lateDays': id - 5,
    'book': {'id': 40, 'title': 'Buku yang sama', 'author': 'Pengarang'},
  };

  test('GET RETURNED memisahkan riwayat dari pinjaman aktif dan menghitung judul unik', () async {
    final statuses = <String>[];
    final api = ApiClient(
      client: MockClient((request) async {
        expect(request.headers['Authorization'], 'Bearer token-7');
        expect(request.method, 'GET');
        final uri = request.url;
        if (uri.path.endsWith('/loans/mine')) {
          final status = uri.queryParameters['status']!;
          statuses.add(status);
          if (status == 'RETURNED') {
            return http.Response(jsonEncode([returned(6), returned(7)]), 200);
          }
          return http.Response(
            jsonEncode([
              {
                ...returned(8),
                'status': 'ACTIVE',
                'returnedAt': null,
                'bookId': 41,
              },
            ]),
            200,
          );
        }
        if (uri.path.endsWith('/books')) {
          return http.Response('{"data":[]}', 200);
        }
        return http.Response('[]', 200);
      }),
    );
    final vm = CatalogViewModel(
      repository: BookRepository(
        bookService: BookService(client: api),
        loanService: LoanService(client: api),
      ),
    );
    addTearDown(vm.dispose);
    await vm.refresh();
    expect(statuses, unorderedEquals(['ACTIVE', 'RETURNED']));
    expect(vm.readingHistory.map((item) => item.id), [7, 6]);
    expect(vm.finishedTitleCount, 1);
    expect(vm.activeLoanCount, 1);
  });

  for (final method in FinePaymentMethod.values) {
    test(
      'PATCH pay-fine hanya mengirim metode ${method.code} dan membaca tanggal server',
      () async {
        final api = ApiClient(
          client: MockClient((request) async {
            expect(request.method, 'PATCH');
            expect(request.url.path, '/api/loans/6/pay-fine');
            expect(request.headers['Authorization'], 'Bearer token-7');
            expect(jsonDecode(request.body), {'method': method.code});
            return http.Response(
              jsonEncode({
                ...returned(6),
                'finePaymentMethod': method.code,
                'finePaidAt': '2026-10-18T03:00:00.000Z',
              }),
              200,
            );
          }),
        );
        final result = await LoanService(client: api).payFine(6, method);
        expect(result.finePaymentMethod, method);
        expect(result.finePaidAt!.toUtc(), DateTime.utc(2026, 10, 18, 3));
        expect(result.fineAmount, 1000);
        expect(result.effectiveFine(), 0);
      },
    );
  }

  test('Respons yang terlambat tidak mengeluarkan akun baru atau membawa data akun lama', () async {
    final response = Completer<http.Response>();
    final api = ApiClient(client: MockClient((_) => response.future));
    final pending = LoanService(client: api).getMyLoans();
    await MemberLibrary.instance.loadSaved();
    await MemberLibrary.instance.loadFriends();
    expect(MemberLibrary.instance.saved, isNotEmpty);
    expect(MemberLibrary.instance.friends, isNotEmpty);
    login(8);
    response.complete(http.Response('{"message":"Token kedaluwarsa"}', 401));
    await expectLater(pending, throwsA(isA<ApiException>()));
    expect(session.currentUser?.id, 8);
    expect(MemberLibrary.instance.saved, isEmpty);
    expect(MemberLibrary.instance.friends, isEmpty);
    expect(MemberLibrary.instance.info, isNull);
  });
}
