import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:library_mobile/app/config/routes.dart';
import 'package:library_mobile/core/network/auth_session.dart';
import 'package:library_mobile/core/utils/formatters.dart';
import 'package:library_mobile/data/models/book_model.dart';
import 'package:library_mobile/data/models/loan_model.dart';
import 'package:library_mobile/data/models/sample_model.dart';
import 'package:library_mobile/data/models/borrowing_model.dart';
import 'package:library_mobile/data/models/book_reservation.dart';
import 'package:library_mobile/data/repositories/book_repository.dart';
import 'package:library_mobile/features/shared/catalog/view_models/catalog_view_model.dart';
import 'package:library_mobile/features/shared/detail/views/detail_view.dart';
import 'package:library_mobile/features/user/home/views/home_view.dart';
import 'package:provider/provider.dart';

class _TestRepository extends BookRepository {
  bool offline = false;
  final books = SampleModel.sampleList.map(BookModel.fromSampleModel).toList();
  List<LoanModel> loans = [];
  final List<BookReservation> reservations = [];

  @override
  Future<BookReservation> reserveBook(int bookId) async {
    if (offline) throw Exception('Offline');
    final reservation = BookReservation(
      id: 75,
      memberId: 3,
      position: 1,
      createdAt: DateTime.now(),
      book: await fetchBookDetail(bookId),
    );
    reservations.add(reservation);
    return reservation;
  }

  @override
  Future<void> cancelBookReservation(int id) async {
    if (offline) throw Exception('Offline');
    reservations.removeWhere((r) => r.id == id);
  }

  @override
  Future<LoanModel> extendLoan(int loanId) async {
    final before = loans.single;
    final after = LoanModel.fromJson({
      'id': loanId,
      'bookId': before.bookId,
      'borrowedAt': before.borrowedAt,
      'dueAt': DateTime.parse(before.dueAt)
          .add(const Duration(days: 7))
          .toIso8601String(),
      'status': 'ACTIVE',
      'renewalCount': 1,
    });
    loans = [after];
    return after;
  }

  @override
  Future<LibrarySnapshot> fetchLibrarySnapshot() async {
    if (offline) throw Exception('Offline');
    return LibrarySnapshot(
      books: books,
      categories: const [],
      myLoans: loans,
      reservations: [...reservations],
    );
  }

  @override
  Future<BookModel> fetchBookDetail(int bookId) async =>
      books.firstWhere((book) => book.id == bookId);

  @override
  Future<LoanModel> createLoan({
    required int bookId,
    int durationDays = 14,
  }) async {
    throw Exception('Offline');
  }
}

void main() {
  late CatalogViewModel vm;
  late _TestRepository repo;

  setUp(() async {
    repo = _TestRepository();
    vm = CatalogViewModel(repository: repo);
    await vm.ensureLoaded();
  });

  tearDown(() {
    AuthSession.instance.clear();
    vm.dispose();
  });

  Widget app(Widget home) => ChangeNotifierProvider.value(
    value: vm,
    child: MaterialApp(home: home, onGenerateRoute: AppRoutes.onGenerateRoute),
  );

  test('Koneksi gagal tidak membuat transaksi atau stok lokal', () async {
    final book = vm.books.first;
    repo.offline = true;
    final fresh = CatalogViewModel(repository: repo);
    addTearDown(fresh.dispose);
    await fresh.refresh();
    expect(fresh.hasLoaded, isFalse);
    expect(fresh.books, isEmpty);
    expect(fresh.borrowings, isEmpty);
    expect(fresh.errorMessage, isNotNull);
    expect((await vm.borrowBook(book: book)).success, isFalse);
    expect(vm.borrowings, isEmpty);
    expect(vm.books.first.availableCopies, book.availableCopies);
  });

  testWidgets('FR-05 tanggal di Beranda dan daftar berasal dari server', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(360, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final due = BorrowingItem.today.add(const Duration(days: 7));
    final loan = LoanModel.fromJson({
      'id': 812,
      'bookId': repo.books.first.id,
      'borrowedAt': BorrowingItem.today.toIso8601String(),
      'dueAt': due.toIso8601String(),
      'durationDays': 7,
      'status': 'ACTIVE',
    });
    repo.loans = [loan];
    await vm.refresh();
    expect(vm.nextDue!.id, 812);
    expect(vm.nextDue!.toSampleModel().id, loan.bookId);
    await tester.pumpWidget(app(const HomeView()));
    await tester.pumpAndSettle();
    expect(find.text(repo.books.first.title), findsOneWidget);
    await tester.tap(find.text('Perpanjang'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Batas kembali baru'), findsOneWidget);
    await tester.tap(find.text('Batal'));
    await tester.pumpAndSettle();
    expect(vm.nextDue!.dueDate, due);
    await tester.tap(find.text('Perpanjang'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Perpanjang').last);
    await tester.pumpAndSettle();
    expect(vm.nextDue!.extendCount, 1);
    expect(find.text('Perpanjang'), findsNothing);
    await tester.tap(find.text('Lihat Semua').first);
    await tester.pumpAndSettle();
    expect(
      find.text(AppFormatters.formatDate(due.add(const Duration(days: 7)))),
      findsOneWidget,
    );
  });

  testWidgets('Beranda tanpa pinjaman tetap bisa membuka reservasi buku', (
    tester,
  ) async {
    await tester.pumpWidget(app(const HomeView()));
    await tester.pumpAndSettle();
    expect(find.text('Belum ada pinjaman aktif.'), findsOneWidget);
    await tester.tap(find.text('Reservasi Buku'));
    await tester.pumpAndSettle();
    expect(find.text('Belum ada reservasi buku'), findsOneWidget);
  });

  test('Pinjaman terlambat dan riwayat memakai denda dari server', () async {
    final fields = {
      'bookId': 1,
      'borrowedAt': '2026-01-01',
      'dueAt': '2026-01-08',
      'durationDays': 7,
      'lateDays': 2,
    };
    repo.loans = [
      LoanModel.fromJson({
        ...fields,
        'id': 11,
        'status': 'ACTIVE',
        'fineEstimate': 2000,
      }),
      LoanModel.fromJson({
        ...fields,
        'id': 12,
        'status': 'RETURNED',
        'returnedAt': '2026-01-10',
        'fineAmount': 1500,
      }),
    ];
    await vm.refresh();
    expect(vm.activeLoanCount, 1);
    expect(vm.borrowings.last.status, BorrowStatus.returned);
    expect(vm.outstandingFine, 3500);
    expect(vm.borrowings.any(vm.canExtend), isFalse);
  });

  test('FR-06 reservasi hanya berubah setelah server mengonfirmasi', () async {
    final book = vm.books.firstWhere((b) => b.availableCopies == 0);
    expect(
      (await vm.reserveBook(vm.books.firstWhere((b) => b.isAvailable))).success,
      isFalse,
    );
    expect((await vm.reserveBook(book)).success, isTrue);
    expect((await vm.reserveBook(book)).success, isFalse);
    final other = CatalogViewModel(repository: repo);
    addTearDown(other.dispose);
    await other.ensureLoaded();
    expect(other.myReservations.single.book.id, book.id);
    repo.offline = true;
    expect((await other.cancelReservation(75)).success, isFalse);
    expect(other.myReservations, hasLength(1));
    repo.offline = false;
    expect((await other.cancelReservation(75)).success, isTrue);
    await vm.refresh();
    expect(vm.myReservations, isEmpty);
  });

  testWidgets('FR-06 buku yang kembali mengikuti nomor antrean', (tester) async {
    final book = repo.books.first.copyWith(
      availableCopies: 1,
      status: 'AVAILABLE',
    );
    repo.books[0] = book;
    repo.reservations.add(
      BookReservation(
        id: 15,
        memberId: 3,
        position: 2,
        createdAt: DateTime.now(),
        book: book,
      ),
    );
    await vm.refresh();
    await tester.pumpWidget(app(DetailView(bookModel: book)));
    await tester.pumpAndSettle();
    expect(find.text('Lihat Reservasi'), findsOneWidget);
    expect(find.text('Ajukan Peminjaman'), findsNothing);
    expect((await vm.borrowBook(book: book)).message, contains('giliranmu'));

    repo.books[0] = book.copyWith(availableCopies: 2, totalCopies: 2);
    await vm.refresh();
    await tester.pumpAndSettle();
    expect(find.text('Ajukan Peminjaman'), findsOneWidget);
    expect(find.text('Lihat Reservasi'), findsNothing);
  });

  testWidgets('FR-05 antrean anggota lain menonaktifkan perpanjangan', (
    tester,
  ) async {
    repo.loans = [
      LoanModel.fromJson({
        'id': 813,
        'bookId': 1,
        'borrowedAt': '2026-01-01',
        'dueAt': '2026-01-15',
        'status': 'ACTIVE',
        'hasOtherReservation': true,
      }),
    ];
    await vm.refresh();
    await tester.pumpWidget(app(const HomeView()));
    await tester.pumpAndSettle();
    expect(find.text('Direservasi anggota lain'), findsOneWidget);
    expect(find.text('Perpanjang'), findsNothing);
    await tester.tap(find.text('Lihat Semua').first);
    await tester.pumpAndSettle();
    expect(
      find.text('Tidak bisa diperpanjang karena ada reservasi anggota lain.'),
      findsOneWidget,
    );
    expect(find.text('Perpanjang'), findsNothing);
  });

  testWidgets(
    'FR-06 reservasi dari detail, lihat antrean dan konfirmasi pembatalan',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(360, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final book = vm.books.firstWhere((b) => b.availableCopies == 0);
      await tester.pumpWidget(app(DetailView(bookModel: book)));
      await tester.pumpAndSettle();
      expect(find.text('Ajukan Peminjaman'), findsNothing);
      await tester.ensureVisible(find.text('Reservasi'));
      await tester.tap(find.text('Reservasi'));
      await tester.pumpAndSettle();
      expect(vm.myReservations.single.book.id, book.id);
      await tester.ensureVisible(find.text('Lihat Reservasi'));
      await tester.tap(find.text('Lihat Reservasi'));
      await tester.pumpAndSettle();
      expect(find.text(book.title), findsOneWidget);
      await tester.tap(find.text('Batalkan Reservasi'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Kembali'));
      await tester.pumpAndSettle();
      expect(vm.myReservations, hasLength(1));
      await tester.tap(find.text('Batalkan Reservasi'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ya, batalkan'));
      await tester.pumpAndSettle();
      expect(find.text('Belum ada reservasi buku'), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text('Reservasi'), findsOneWidget);
    },
  );
}
