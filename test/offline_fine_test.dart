import 'package:flutter/material.dart';
import 'package:library_mobile/core/network/auth_session.dart';
import 'package:library_mobile/core/network/api_exception.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:library_mobile/data/models/borrowing_model.dart';
import 'package:library_mobile/data/models/loan_model.dart';
import 'package:library_mobile/data/repositories/book_repository.dart';
import 'package:library_mobile/features/shared/catalog/view_models/catalog_view_model.dart';
import 'package:library_mobile/features/shared/detail/views/detail_view.dart';
import 'package:library_mobile/features/user/home/views/home_view.dart';
import 'package:library_mobile/features/user/profile/views/fine_page.dart';
import 'package:provider/provider.dart';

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
  tearDown(() {
    AuthSession.instance.clear();
    vm.dispose();
  });

  void offline() {
    AuthSession.instance.startOffline();
    vm.enterOfflineMode();
  }

  Widget app(Widget page) => ChangeNotifierProvider.value(
    value: vm,
    child: MaterialApp(home: page),
  );

  testWidgets('Koneksi gagal tidak mengaktifkan data contoh', (tester) async {
    await tester.pumpWidget(app(const HomeView()));
    await tester.pumpAndSettle();
    expect(find.text('Gunakan mode offline'), findsNothing);
    vm.enterOfflineMode();
    expect(vm.isUsingFallback, isFalse);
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

  test('Katalog offline mendukung cari, pinjam, perpanjang dan kembali secara lokal', () async {
    offline();
    expect(vm.categoryLabels, contains('Self Help'));
    vm.setSearchQuery('atomic');
    final book = vm.filteredBooks.single;
    expect((await vm.refreshBookDetail(book.id))?.id, book.id);
    expect((await vm.borrowBook(book: book, durationDays: 7)).success, isTrue);
    expect(vm.findBookById(book.id)!.availableCopies, book.availableCopies - 1);
    expect((await vm.borrowBook(book: book)).success, isFalse);
    final item = vm.borrowings.first;
    final due = item.dueDate;
    expect((await vm.extendLoan(item)).success, isTrue);
    expect(item.dueDate, due.add(const Duration(days: 7)));
    expect((await vm.extendLoan(item)).success, isFalse);
    final loan = vm.activeLoans.first;
    expect((await vm.returnLoan(loan)).success, isTrue);
    expect((await vm.returnLoan(loan)).success, isFalse);
    expect(vm.findBookById(book.id)!.availableCopies, book.availableCopies);
    expect(item.status, BorrowStatus.returned);
    await vm.refresh();
    expect(vm.isUsingFallback, isTrue);
    expect(vm.borrowings.first.status, BorrowStatus.returned);
    final reservedBook = vm.books.firstWhere((b) => b.title == 'Art of Wars');
    expect(reservedBook.resolvedCover, endsWith('ARW.jpg'));
    expect((await vm.reserveBook(reservedBook)).success, isFalse);
    final unpaid = vm.borrowings
        .where((i) => i.fineStatus == FineStatus.unpaid)
        .toList();
    final running = vm.borrowings.firstWhere(
      (i) => i.fineStatus == FineStatus.running,
    );
    final unpaidTotal = vm.outstandingFine;
    expect(
      (await vm.payFines(unpaid, FinePaymentMethod.qris)).success,
      isFalse,
    );
    expect(vm.outstandingFine, unpaidTotal);
    expect(repo.payments, isEmpty);
    AuthSession.instance.clear();
    vm.reset();
    repo.online = true;
    await vm.refresh();
    expect(vm.isUsingFallback, isFalse);
    expect(vm.outstandingFine, 4000);
    expect((await vm.returnLoan(loan)).success, isFalse);
    expect((await vm.extendLoan(running)).success, isFalse);
    expect((await vm.borrowBook(book: book)).success, isFalse);
  });

  testWidgets(
    'Konfirmasi peminjaman dari detail offline hanya mengubah stok contoh',
    (tester) async {
      offline();
      final book = vm.books.firstWhere((book) => book.title == 'Bumi Manusia');
      await tester.pumpWidget(app(DetailView(bookModel: book)));
      await tester.pumpAndSettle();
      final borrow = find.text('Ajukan Peminjaman');
      await tester.ensureVisible(borrow);
      await tester.tap(borrow);
      await tester.pumpAndSettle();
      expect(find.text('Simulasi peminjaman'), findsOneWidget);
      await tester.ensureVisible(find.text('Konfirmasi Pinjam'));
      await tester.tap(find.text('Konfirmasi Pinjam'));
      await tester.pumpAndSettle();
      expect(
        vm.findBookById(book.id)!.availableCopies,
        book.availableCopies - 1,
      );
      expect(find.text('Sedang Kamu Pinjam'), findsWidgets);
    },
  );

  testWidgets('Mode offline tidak menawarkan pelunasan', (tester) async {
    offline();
    await tester.pumpWidget(app(const FinePage()));
    await tester.pumpAndSettle();
    expect(find.text('Bayar Sekarang'), findsNothing);
    expect(repo.payments, isEmpty);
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
