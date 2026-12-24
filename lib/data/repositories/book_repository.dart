import 'package:library_mobile/data/models/book_model.dart';
import 'package:library_mobile/data/models/loan_model.dart';
import 'package:library_mobile/data/models/sample_model.dart';
import 'package:library_mobile/data/services/book_service.dart';
import 'package:library_mobile/data/services/loan_service.dart';

// Snapshot hasil pemuatan data katalog + kategori + pinjaman pengguna
class LibrarySnapshot {
  final List<BookModel> books;
  final List<CategoryModel> categories;
  final List<LoanModel> myLoans;
  final bool isFallback;

  const LibrarySnapshot({
    required this.books,
    required this.categories,
    required this.myLoans,
    this.isFallback = false,
  });
}

// Repository tunggal untuk katalog buku dan transaksi peminjaman (sesuai Architecture Best Practices)
class BookRepository {
  BookRepository({
    BookService? bookService,
    LoanService? loanService,
  })  : _bookService = bookService ?? BookService(),
        _loanService = loanService ?? LoanService();

  final BookService _bookService;
  final LoanService _loanService;

  Future<LibrarySnapshot> fetchLibrarySnapshot() async {
    final results = await Future.wait([
      _bookService.getBooks(limit: 100),
      _bookService.getCategories(),
      _loanService.getMyLoans(),
    ]);

    final bookPage = results[0] as BookPageResult;
    final categories = results[1] as List<CategoryModel>;
    final loans = results[2] as List<LoanModel>;

    return LibrarySnapshot(
      books: bookPage.books,
      categories: categories,
      myLoans: loans,
      isFallback: false,
    );
  }

  Future<BookModel> fetchBookDetail(int bookId) {
    return _bookService.getBookDetail(bookId);
  }

  Future<LoanModel> createLoan({
    required int bookId,
    int durationDays = 14,
  }) {
    return _loanService.createLoan(bookId: bookId, durationDays: durationDays);
  }

  Future<LoanModel> returnLoan(int loanId) {
    return _loanService.returnLoan(loanId);
  }

  Future<List<LoanModel>> fetchMyLoans({String? status}) {
    return _loanService.getMyLoans(status: status);
  }

  // Data cadangan lokal jika server tidak dapat dijangkau (offline)
  LibrarySnapshot fallbackSnapshot() {
    final books = SampleModel.sampleList
        .map(BookModel.fromSampleModel)
        .toList();
    final uniqueCategories = books
        .map((b) => b.categoryName)
        .toSet()
        .toList()
      ..sort();
    final categories = [
      for (int i = 0; i < uniqueCategories.length; i++)
        CategoryModel(id: i + 1, name: uniqueCategories[i]),
    ];

    return LibrarySnapshot(
      books: books,
      categories: categories,
      myLoans: const [],
      isFallback: true,
    );
  }
}
