import 'package:flutter/material.dart';
import 'package:library_mobile/core/network/api_exception.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:library_mobile/data/models/borrowing_model.dart';
import 'package:library_mobile/data/models/loan_model.dart';
import 'package:library_mobile/data/repositories/book_repository.dart';
import 'package:library_mobile/features/shared/catalog/view_models/catalog_view_model.dart';
import 'package:library_mobile/features/user/home/views/home_view.dart';
import 'package:library_mobile/features/user/profile/views/fine_page.dart';
import 'package:provider/provider.dart';

import 'fixtures.dart';

class _Repository extends BookRepository {
  bool online = false;
  int memberId = 4;
  final payments = <(int, int), FinePaymentMethod>{};
  int? rejectedId;

  @override
  Future<LoanModel> payFine(int id, FinePaymentMethod method) async {
    if (id == rejectedId) {
      throw const ApiException('Pelunasan ditolak.', statusCode: 409);
    }
    payments[(memberId, id)] = method;
    return _loan(id);
  }

  LoanModel _loan(int id) => LoanModel(
    id: id,
    bookId: id,
    memberId: memberId,
    borrowedAt: '2026-01-01',
    durationDays: 7,
    dueAt: '2026-01-08',
    returnedAt: '2026-01-10',
    status: 'RETURNED',
    lateDays: 2,
    fineAmount: 2000,
    finePaymentMethod: payments[(memberId, id)],
    finePaidAt: payments.containsKey((memberId, id))
        ? DateTime(2026, 1, 11)
        : null,
    fineEstimate: 0,
  );

  @override
  Future<LibrarySnapshot> fetchLibrarySnapshot() async {
    if (!online) throw Exception('Offline');
    return LibrarySnapshot(
      books: const [],
      categories: const [],
      myLoans: [_loan(1), _loan(2)],
      rules: testRules,
    );
  }
}

void main() {
  late _Repository repo;
  late CatalogViewModel vm;
  setUp(() async {
    repo = _Repository();
    vm = CatalogViewModel(repository: repo);
    await vm.refresh();
  });
  tearDown(() => vm.dispose());

  Widget app(Widget page) => ChangeNotifierProvider.value(
    value: vm,
    child: MaterialApp(home: page),
  );

  testWidgets('Koneksi gagal tidak mengaktifkan data contoh', (tester) async {
    await tester.pumpWidget(app(const HomeView()));
    await tester.pumpAndSettle();
    expect(vm.books, isEmpty);
    expect(vm.borrowings, isEmpty);
    expect(vm.errorMessage, isNotNull);
  });

  test('Pelunasan sebagian tetap tersimpan bila tagihan kedua gagal', () async {
    repo.online = true;
    repo.rejectedId = 2;
    await vm.refresh();
    final result = await vm.payFines(vm.borrowings, FinePaymentMethod.va);
    expect(result.success, isFalse);
    expect(result.message, contains('1 dari 2'));
    expect(vm.outstandingFine, 2000);
    expect(vm.borrowings.last.finePaidDate, isNull);
    expect(vm.borrowings.first.fineStatus, FineStatus.paid);
  });

  for (final method in ['QRIS', 'Virtual Account', 'Bayar di Loket']) {
    testWidgets(
      'Pembayaran $method mengambil riwayat dari server setelah muat ulang',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(390, 844));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        repo.online = true;
        await vm.refresh();
        await tester.pumpWidget(app(const FinePage()));
        await tester.pumpAndSettle();
        final single = method == 'Virtual Account';
        if (single) {
          await tester.tap(find.text('Buku #1'));
          await tester.pumpAndSettle();
          await tester.tap(find.text('Bayar Denda Ini'));
        } else {
          await tester.tap(find.text('Bayar Sekarang'));
        }
        await tester.pumpAndSettle();
        await tester.tap(find.text(method));
        await tester.pumpAndSettle();
        await tester.tap(
          find.text(
            single ? 'Ajukan pembayaran Rp 2.000' : 'Ajukan pembayaran Rp 4.000',
          ),
        );
        await tester.pump();
        await tester.pumpAndSettle();
        expect(vm.outstandingFine, single ? 2000 : 0);
        expect(vm.myLoans.first.fineAmount, 2000);
        await vm.refresh();
        await tester.pumpAndSettle();
        await tester.tap(find.text('Riwayat'));
        await tester.pumpAndSettle();
        expect(vm.borrowings.first.finePaymentMethod, method);
        expect(find.textContaining('via $method'), findsWidgets);
        repo.memberId++;
        await vm.refresh();
        await tester.pumpAndSettle();
        expect(vm.outstandingFine, 4000);
        expect(find.text('Belum ada riwayat'), findsOneWidget);
      },
    );
  }
}
