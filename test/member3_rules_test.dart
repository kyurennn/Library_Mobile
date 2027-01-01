import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:library_mobile/core/network/api_client.dart';
import 'package:library_mobile/core/network/auth_session.dart';
import 'package:library_mobile/data/models/loan_rules.dart';
import 'package:library_mobile/data/models/user_model.dart';
import 'package:library_mobile/data/repositories/book_repository.dart';
import 'package:library_mobile/data/services/book_service.dart';
import 'package:library_mobile/data/services/loan_service.dart';
import 'package:library_mobile/features/shared/catalog/view_models/catalog_view_model.dart';

void main() {
  final rules = {
    'finePerDay': 1000,
    'maxActiveLoans': 4,
    'defaultDuration': 10,
    'durations': [5, 10],
    'maxRenewals': 2,
    'renewalDays': 4,
    'dueSoonDays': 1,
  };
  test('menolak aturan tanpa pilihan durasi bawaan', () {
    expect(
      () => LoanRules.fromJson({...rules, 'defaultDuration': 9}),
      throwsFormatException,
    );
  });
  test('katalog memakai durasi, batas dan perpanjangan dari server', () async {
    AuthSession.instance.setSession(
      accessToken: 'token',
      user: const UserModel(
        id: 5,
        name: 'A',
        username: 'a',
        email: 'a@example.com',
        role: 'MEMBER',
        isActive: true,
      ),
    );
    addTearDown(AuthSession.instance.clear);
    addTearDown(() => LoanRules.active = null);
    var valid = true;
    final api = ApiClient(
      client: MockClient((req) async {
        final path = req.url.path;
        Object data = [];
        if (path == '/api/loans/rules') {
          expect(req.headers['Authorization'], 'Bearer token');
          if (!valid) return http.Response('{}', 503);
          data = rules;
        }
        if (path == '/api/books') {
          data = {
            'data': [
              {'id': 3, 'title': 'Judul', 'availableCopies': 2},
            ],
          };
        }
        if (path == '/api/loans/mine' &&
            req.url.queryParameters['status'] == 'ACTIVE') {
          data = [
            {
              'id': 9,
              'bookId': 2,
              'borrowedAt': '2026-01-01',
              'dueAt': '2099-01-10',
              'renewalCount': 1,
            },
          ];
        }
        return http.Response(jsonEncode(data), 200);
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
    expect(vm.allowedDurations, [5, 10]);
    expect(vm.maxActiveLoans, 4);
    expect(vm.rules!.defaultDuration, 10);
    expect(vm.nextDue!.canExtend, isTrue);
    expect(vm.nextDue!.extendedDueDate, DateTime(2099, 1, 14));
    expect(
      (await vm.borrowBook(book: vm.books.single, durationDays: 7)).success,
      isFalse,
    );
    valid = false;
    await vm.refresh();
    expect(vm.books, isNotEmpty);
    expect(vm.rules, isNull);
    expect(vm.nextDue!.canExtend, isFalse);
    expect((await vm.borrowBook(book: vm.books.single)).success, isFalse);
  });
}
