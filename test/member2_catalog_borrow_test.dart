import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:library_mobile/data/models/book_model.dart';
import 'package:library_mobile/data/models/loan_model.dart';
import 'package:library_mobile/data/repositories/book_repository.dart';
import 'package:library_mobile/features/shared/catalog/view_models/catalog_view_model.dart';
import 'package:library_mobile/features/shared/catalog/views/catalog_view.dart';
import 'package:library_mobile/features/shared/catalog/widgets/return_book_sheet.dart';
import 'package:library_mobile/features/shared/detail/views/detail_view.dart';
import 'package:provider/provider.dart';

// Fake repository deterministik untuk menguji FR-02, FR-03, dan FR-04 tanpa jaringan
class _FakeBookRepository extends BookRepository {
  _FakeBookRepository({
    required List<BookModel> books,
    List<LoanModel> loans = const [],
  })  : _books = List<BookModel>.from(books),
        _loans = List<LoanModel>.from(loans);

  final List<BookModel> _books;
  final List<LoanModel> _loans;
  int _nextLoanId = 500;
  int? lastBorrowedDuration;

  @override
  Future<LibrarySnapshot> fetchLibrarySnapshot() async {
    return LibrarySnapshot(
      books: List<BookModel>.from(_books),
      categories: const [
        CategoryModel(id: 1, name: 'Fiksi & Sastra'),
        CategoryModel(id: 2, name: 'Self Help'),
      ],
      myLoans: List<LoanModel>.from(_loans),
    );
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

    // Kedua buku muncul di katalog
    expect(find.text('Laskar Pelangi'), findsWidgets);
    expect(find.text('Atomic Habits'), findsWidgets);

    // Cari berdasarkan ISBN tanpa tanda minus
    await tester.enterText(find.byType(TextField), '9780735211292');
    await tester.pumpAndSettle();
    expect(find.text('Atomic Habits'), findsWidgets);
    expect(find.text('Laskar Pelangi'), findsNothing);

    // Hapus pencarian, lalu aktifkan filter "Hanya buku tersedia"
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

    // FR-03: ISBN, stok, dan lokasi rak tampil
    expect(find.text('978-979-3062-79-2'), findsOneWidget);
    expect(find.text('Tersedia untuk Dipinjam'), findsOneWidget);
    expect(find.text('3 tersedia / 4 total'), findsOneWidget);
    expect(find.text('Rak B-12, Lantai 2 (Fiksi Indonesia)'), findsOneWidget);

    // FR-04: Klik Ajukan Peminjaman -> pilih 21 hari -> Konfirmasi Pinjam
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
  });
}
