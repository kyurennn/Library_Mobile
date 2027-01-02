import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:library_mobile/core/network/api_client.dart';
import 'package:library_mobile/core/network/api_exception.dart';
import 'package:library_mobile/core/network/auth_session.dart';
import 'package:library_mobile/data/models/book_model.dart';
import 'package:library_mobile/data/models/book_reservation.dart';
import 'package:library_mobile/data/models/loan_model.dart';
import 'package:library_mobile/data/models/user_model.dart';
import 'package:library_mobile/data/repositories/book_repository.dart';
import 'package:library_mobile/data/services/book_service.dart';
import 'package:library_mobile/data/services/loan_service.dart';
import 'package:library_mobile/features/shared/catalog/view_models/catalog_view_model.dart';
import 'package:library_mobile/features/shared/catalog/views/catalog_view.dart';
import 'package:library_mobile/features/shared/catalog/widgets/return_book_sheet.dart';
import 'package:library_mobile/features/shared/detail/views/detail_view.dart';
import 'package:library_mobile/features/user/book_reservation/views/book_reservations_view.dart';
import 'package:library_mobile/features/user/main/views/main_view.dart';
import 'package:library_mobile/features/user/main/widgets/user_bottom_nav.dart';
import 'package:provider/provider.dart';

import 'fixtures.dart';

// Repository tiruan untuk pengujian tanpa koneksi jaringan
class _FakeBookRepository extends BookRepository {
  _FakeBookRepository({
    required List<BookModel> books,
    List<LoanModel> loans = const [],
    this.reservations = const [],
    this.loadTime,
  })  : _books = List<BookModel>.from(books),
        _loans = List<LoanModel>.from(loans);

  final List<BookModel> _books;
  final List<LoanModel> _loans;
  final List<BookReservation> reservations;
  final Duration? loadTime;
  bool returnedAtDesk = false; // sudah dicatat petugas lebih dulu
  int _nextLoanId = 500;
  int? lastBorrowedDuration;

  @override
  Future<LibrarySnapshot> fetchLibrarySnapshot() async {
    if (loadTime case final time?) await Future<void>.delayed(time);
    return LibrarySnapshot(
      books: List<BookModel>.from(_books),
      categories: const [
        CategoryModel(id: 1, name: 'Fiksi & Sastra'),
        CategoryModel(id: 2, name: 'Self Help'),
      ],
      myLoans: List<LoanModel>.from(_loans),
      reservations: reservations,
      rules: testRules,
    );
  }

  @override
  Future<void> cancelBookReservation(int id) async {
    throw const ApiException('Reservasi tidak ditemukan.', statusCode: 404);
  }

  @override
  Future<List<LoanModel>> fetchMyLoans({String? status}) async =>
      List<LoanModel>.from(_loans);

  @override
  Future<BookModel> fetchBookDetail(int bookId) async {
    return _books.firstWhere((b) => b.id == bookId);
  }

  @override
  Future<LoanModel> createLoan({
    required int bookId,
    int durationDays = 14,
  }) async {
    lastBorrowedDuration = durationDays;
    final idx = _books.indexWhere((b) => b.id == bookId);
    final book = _books[idx];
    _books[idx] = book.copyWith(
      activeLoans: book.activeLoans + 1,
      availableCopies: book.availableCopies - 1,
    );
    final loan = LoanModel(
      id: _nextLoanId++,
      bookId: bookId,
      memberId: 8,
      book: LoanBookSummary(
        id: book.id,
        title: book.title,
        author: book.author,
        shelf: book.shelf,
      ),
      borrowedAt: '2026-12-24',
      durationDays: durationDays,
      dueAt: '2027-01-14',
      status: 'ACTIVE',
      lateDays: 0,
      fineAmount: 0,
      fineEstimate: 0,
    );
    _loans.insert(0, loan);
    return loan;
  }

  @override
  Future<LoanModel> returnLoan(int loanId) async {
    if (returnedAtDesk) {
      _loans.removeWhere((l) => l.id == loanId);
      throw const ApiException('Buku sudah dikembalikan.', statusCode: 409);
    }
    final idx = _loans.indexWhere((l) => l.id == loanId);
    final loan = _loans[idx];
    final bIdx = _books.indexWhere((b) => b.id == loan.bookId);
    if (bIdx != -1) {
      final b = _books[bIdx];
      _books[bIdx] = b.copyWith(
        activeLoans: (b.activeLoans - 1).clamp(0, b.totalCopies),
        availableCopies: (b.availableCopies + 1).clamp(0, b.totalCopies),
      );
    }
    final returned = LoanModel(
      id: loan.id,
      bookId: loan.bookId,
      memberId: loan.memberId,
      book: loan.book,
      borrowedAt: loan.borrowedAt,
      durationDays: loan.durationDays,
      dueAt: loan.dueAt,
      returnedAt: '2026-12-24',
      status: 'RETURNED',
      lateDays: 0,
      fineAmount: 0,
      fineEstimate: 0,
    );
    _loans[idx] = returned;
    return returned;
  }
}

// Eksemplar terakhir keburu dipinjam anggota lain
class _SoldOutRepository extends _FakeBookRepository {
  _SoldOutRepository({required super.books});

  @override
  Future<LoanModel> createLoan({
    required int bookId,
    int durationDays = 14,
  }) async {
    final index = _books.indexWhere((b) => b.id == bookId);
    _books[index] = _books[index].copyWith(availableCopies: 0);
    throw const ApiException('Stok buku sedang habis.', statusCode: 409);
  }
}

List<BookModel> _sampleBooks() => const [
      BookModel(
        id: 1,
        title: 'Laskar Pelangi',
        author: 'Andrea Hirata',
        isbn: '978-979-3062-79-2',
        categoryId: 1,
        categoryName: 'Fiksi & Sastra',
        genre: 'Fiksi Indonesia',
        publishYear: 2005,
        publishedAt: '2005-09-01',
        shelf: 'Rak B-12',
        locationDetail: 'Lantai 2 (Fiksi Indonesia)',
        synopsis: 'Kisah sepuluh anak di Belitung.',
        totalCopies: 4,
        activeLoans: 1,
        availableCopies: 3,
        status: 'AVAILABLE',
        featured: true,
      ),
      BookModel(
        id: 2,
        title: 'Atomic Habits',
        author: 'James Clear',
        isbn: '978-0-7352-1129-2',
        categoryId: 2,
        categoryName: 'Self Help',
        genre: 'Pengembangan Diri',
        publishYear: 2018,
        shelf: 'Rak D-02',
        locationDetail: 'Lantai 2',
        synopsis: 'Perubahan kecil yang berdampak besar.',
        totalCopies: 2,
        activeLoans: 2,
        availableCopies: 0,
        status: 'AVAILABLE',
      ),
    ];

void main() {
  testWidgets('FR-02: CatalogView mendukung pencarian ISBN dan filter ketersediaan',
      (WidgetTester tester) async {
    final repo = _FakeBookRepository(books: _sampleBooks());
    final vm = CatalogViewModel(repository: repo);

    await tester.pumpWidget(
      ChangeNotifierProvider<CatalogViewModel>.value(
        value: vm,
        child: const MaterialApp(home: CatalogView()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Laskar Pelangi'), findsWidgets);
    expect(find.text('Atomic Habits'), findsWidgets);

    // Pencarian ISBN harus tetap cocok walau tanpa tanda hubung
    await tester.enterText(find.byType(TextField), '9780735211292');
    await tester.pumpAndSettle();
    expect(find.text('Atomic Habits'), findsWidgets);
    expect(find.text('Laskar Pelangi'), findsNothing);

    await tester.enterText(find.byType(TextField), '');
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Filter & Urutkan'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Hanya buku tersedia'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Terapkan Filter'));
    await tester.pumpAndSettle();

    expect(find.text('Laskar Pelangi'), findsWidgets);
    expect(find.text('Atomic Habits'), findsNothing);
  });

  testWidgets('FR-03 & FR-04: DetailView menampilkan stok/ISBN dan memproses pinjam buku',
      (WidgetTester tester) async {
    final repo = _FakeBookRepository(books: _sampleBooks());
    final vm = CatalogViewModel(repository: repo);
    await vm.refresh();

    await tester.pumpWidget(
      ChangeNotifierProvider<CatalogViewModel>.value(
        value: vm,
        child: MaterialApp(
          home: DetailView(bookModel: _sampleBooks().first),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('978-979-3062-79-2'), findsOneWidget);
    expect(find.text('Tersedia untuk Dipinjam'), findsOneWidget);
    expect(find.text('3 tersedia / 4 total'), findsOneWidget);
    expect(find.text('Rak B-12, Lantai 2 (Fiksi Indonesia)'), findsOneWidget);

    final borrowBtn = find.text('Ajukan Peminjaman');
    await tester.ensureVisible(borrowBtn);
    await tester.tap(borrowBtn);
    await tester.pumpAndSettle();

    await tester.tap(find.text('21 hari'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Konfirmasi Pinjam'));
    await tester.pumpAndSettle();

    expect(repo.lastBorrowedDuration, 21);
    expect(vm.activeLoanCount, 1);
    expect(vm.findBookById(1)?.availableCopies, 2);
    expect(find.text('Sedang Kamu Pinjam'), findsWidgets);
  });

  testWidgets('FR-04: DetailView menonaktifkan tombol saat stok buku habis',
      (WidgetTester tester) async {
    final repo = _FakeBookRepository(books: _sampleBooks());
    final vm = CatalogViewModel(repository: repo);
    await vm.refresh();

    await tester.pumpWidget(
      ChangeNotifierProvider<CatalogViewModel>.value(
        value: vm,
        child: MaterialApp(
          home: DetailView(bookModel: _sampleBooks().last),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Stok Habis · Sedang Dipinjam'), findsOneWidget);
    expect(find.text('Stok Sedang Habis'), findsOneWidget);
  });

  testWidgets('FR-04: ReturnBookSheet mengembalikan buku aktif dan memperbarui stok',
      (WidgetTester tester) async {
    final repo = _FakeBookRepository(books: _sampleBooks());
    final vm = CatalogViewModel(repository: repo);
    await vm.refresh();
    await vm.borrowBook(book: vm.findBookById(1)!, durationDays: 14);
    expect(vm.activeLoanCount, 1);
    expect(vm.findBookById(1)?.availableCopies, 2);

    await tester.pumpWidget(
      ChangeNotifierProvider<CatalogViewModel>.value(
        value: vm,
        child: MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () => showReturnBookSheet(context),
                child: const Text('Buka Pengembalian'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Buka Pengembalian'));
    await tester.pumpAndSettle();

    expect(find.text('Pengembalian Buku'), findsOneWidget);
    expect(find.text('Laskar Pelangi'), findsOneWidget);

    await tester.tap(find.text('Kembalikan').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Kembalikan').last);
    await tester.pumpAndSettle();

    expect(vm.activeLoanCount, 0);
    expect(vm.findBookById(1)?.availableCopies, 3);
    // Hasilnya harus kelihatan, bukan tertutup sheet
    expect(
      find.textContaining('berhasil dikembalikan').hitTestable(),
      findsOneWidget,
    );
  });

  testWidgets('Kotak cari di Jelajahi mengikuti pencarian dari halaman lain',
      (WidgetTester tester) async {
    final vm = CatalogViewModel(
      repository: _FakeBookRepository(books: _sampleBooks()),
    );
    await tester.pumpWidget(
      ChangeNotifierProvider<CatalogViewModel>.value(
        value: vm,
        child: const MaterialApp(home: CatalogView()),
      ),
    );
    await tester.pumpAndSettle();

    vm.setSearchQuery('atomic');
    await tester.pumpAndSettle();
    expect(find.widgetWithText(TextField, 'atomic'), findsOneWidget);
    expect(find.text('Laskar Pelangi'), findsNothing);

    vm.setSearchQuery('');
    await tester.pumpAndSettle();
    expect(find.widgetWithText(TextField, 'atomic'), findsNothing);
    expect(find.text('Laskar Pelangi'), findsWidgets);
  });

  testWidgets('Panah kembali di tab Tersimpan membuka Beranda',
      (WidgetTester tester) async {
    addTearDown(AuthSession.instance.clear);
    signIn();
    final vm = CatalogViewModel(
      repository: _FakeBookRepository(books: _sampleBooks()),
    );
    await tester.pumpWidget(
      ChangeNotifierProvider<CatalogViewModel>.value(
        value: vm,
        child: const MaterialApp(home: MainView(initialIndex: 2)),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.arrow_back));
    await tester.pumpAndSettle();
    expect(
      tester.widget<UserBottomNav>(find.byType(UserBottomNav)).selectedIndex,
      0,
    );
  });

  testWidgets('Pembatalan antrean yang gagal tetap memberi pesan',
      (WidgetTester tester) async {
    final vm = CatalogViewModel(
      repository: _FakeBookRepository(
        books: _sampleBooks(),
        loadTime: const Duration(milliseconds: 300),
        reservations: [
          BookReservation(
            id: 7,
            position: 1,
            memberId: 8,
            createdAt: DateTime(2026, 12, 28),
            book: _sampleBooks().last,
          ),
        ],
      ),
    );
    await tester.pumpWidget(
      ChangeNotifierProvider<CatalogViewModel>.value(
        value: vm,
        child: const MaterialApp(home: BookReservationsView()),
      ),
    );
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Batalkan Reservasi'));
    await tester.tap(find.text('Batalkan Reservasi'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ya, batalkan'));
    await tester.pumpAndSettle();

    expect(find.byType(SnackBar), findsOneWidget);
  });

  test('Stok ikut diperbarui saat server menolak peminjaman', () async {
    final vm = CatalogViewModel(
      repository: _SoldOutRepository(books: _sampleBooks()),
    );
    await vm.refresh();

    final result = await vm.borrowBook(book: _sampleBooks().first);
    expect(result.success, isFalse);
    await pumpEventQueue();
    expect(vm.findBookById(1)?.availableCopies, 0);
  });

  test('Pinjaman yang sudah dikembalikan di loket hilang dari daftar', () async {
    final repo = _FakeBookRepository(books: _sampleBooks());
    final vm = CatalogViewModel(repository: repo);
    await vm.refresh();
    await vm.borrowBook(book: _sampleBooks().first);
    expect(vm.activeLoanCount, 1);

    repo.returnedAtDesk = true;
    final result = await vm.returnLoan(vm.activeLoans.single);
    expect(result.success, isFalse);
    await pumpEventQueue();
    expect(vm.activeLoanCount, 0);
  });

  test('Katalog memuat semua halaman dan tetap tampil saat pinjaman gagal',
      () async {
    addTearDown(AuthSession.instance.clear);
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
    var loansDown = true;
    final api = ApiClient(
      client: MockClient((request) async {
        final path = request.url.path;
        if (path.endsWith('/loans/mine') && loansDown) {
          return http.Response('{"message":"Server sibuk"}', 500);
        }
        if (!path.endsWith('/books')) return http.Response('[]', 200);
        final page = int.parse(request.url.queryParameters['page']!);
        return http.Response(
          jsonEncode({
            'data': [
              {'id': page, 'title': 'Buku $page', 'author': 'Penulis'},
            ],
            'meta': {'page': page, 'limit': 100, 'total': 3, 'totalPages': 3},
          }),
          200,
        );
      }),
    );
    final vm = CatalogViewModel(
      repository: BookRepository(
        bookService: BookService(client: api),
        loanService: LoanService(client: api),
      ),
    );

    await vm.refresh();
    expect(vm.books.map((b) => b.title), ['Buku 1', 'Buku 2', 'Buku 3']);
    expect(vm.errorMessage, contains('pinjamanmu gagal dimuat'));

    loansDown = false;
    await vm.refresh();
    expect(vm.errorMessage, isNull);
    expect(vm.hasLoaded, isTrue);
  });
}
