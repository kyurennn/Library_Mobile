import 'package:library_mobile/data/models/loan_rules.dart';
import 'package:library_mobile/core/network/api_exception.dart';
import 'package:library_mobile/data/models/book_model.dart';
import 'package:library_mobile/data/models/book_reservation.dart';
import 'package:library_mobile/data/models/loan_model.dart';
import 'package:library_mobile/data/services/book_service.dart';
import 'package:library_mobile/data/services/loan_service.dart';

// Gabungan data katalog, kategori, pinjaman, dan reservasi dalam satu muatan
class LibrarySnapshot {
  final List<BookModel> books;
  final List<CategoryModel> categories;
  final List<LoanModel> myLoans;
  final LoanRules? rules;
  final String? loanError;
  final List<BookReservation> reservations;
  final String? reservationError;

  const LibrarySnapshot({
    required this.books,
    required this.categories,
    required this.myLoans,
    this.rules = LoanRules.offline,
    this.loanError,
    this.reservations = const [],
    this.reservationError,
  });
}

class BookRepository {
  BookRepository({BookService? bookService, LoanService? loanService})
    : _bookService = bookService ?? BookService(),
      _loanService = loanService ?? LoanService();

  final BookService _bookService;
  final LoanService _loanService;

  Future<LibrarySnapshot> fetchLibrarySnapshot() async {
    // Katalog tetap dapat dibaca walau pinjaman atau reservasi gagal dimuat.
    String? reservationError;
    String? loanError;
    Future<List<LoanModel>> loadLoans(String status) => _loanService
        .getMyLoans(status: status)
        .catchError((Object _) {
          loanError = 'Data pinjamanmu gagal dimuat. Coba lagi sebentar.';
          return <LoanModel>[];
        });

    Future<LoanRules?> loadRules() async {
      try {
        return await _loanService.getRules();
      } on ApiException {
        return null;
      } on FormatException {
        return null;
      }
    }

    final results = await Future.wait([
      _loanService.getMyBookReservations().catchError((Object error) {
        reservationError = error is ApiException && error.isNotFound
            ? 'Server ini belum mendukung reservasi dan perpanjangan buku.'
            : 'Gagal memuat reservasi buku. Silakan coba lagi.';
        return <BookReservation>[];
      }),
      _fetchAllBooks(),
      _bookService.getCategories(),
      loadLoans('ACTIVE'),
      loadLoans('RETURNED'),
      loadRules(),
    ]);

    final categories = results[2] as List<CategoryModel>;
    // Bila pengembalian terjadi di antara kedua GET, utamakan data yang selesai.
    final loans = <int, LoanModel>{
      for (final loan in results[3] as List<LoanModel>) loan.id: loan,
      for (final loan in results[4] as List<LoanModel>) loan.id: loan,
    };

    return LibrarySnapshot(
      rules: results[5] as LoanRules?,
      books: results[1] as List<BookModel>,
      categories: categories,
      myLoans: loans.values.toList(),
      loanError: loanError,
      reservations: results[0] as List<BookReservation>,
      reservationError: reservationError,
    );
  }

  // Server membatasi 100 buku per halaman
  Future<List<BookModel>> _fetchAllBooks() async {
    final first = await _bookService.getBooks(limit: 100);
    final rest = await Future.wait([
      for (var page = 2; page <= first.totalPages; page++)
        _bookService.getBooks(limit: 100, page: page),
    ]);
    return [...first.books, for (final result in rest) ...result.books];
  }

  Future<BookModel> fetchBookDetail(int bookId) {
    return _bookService.getBookDetail(bookId);
  }

  Future<LoanModel> createLoan({required int bookId, required int durationDays}) {
    return _loanService.createLoan(bookId: bookId, durationDays: durationDays);
  }

  Future<LoanModel> payFine(int loanId, FinePaymentMethod method) =>
      _loanService.payFine(loanId, method);

  Future<LoanModel> extendLoan(int loanId) => _loanService.extendLoan(loanId);

  Future<BookReservation> reserveBook(int bookId) =>
      _loanService.reserveBook(bookId);

  Future<void> cancelBookReservation(int id) =>
      _loanService.cancelBookReservation(id);

  Future<LoanModel> returnLoan(int loanId) {
    return _loanService.returnLoan(loanId);
  }

  Future<List<LoanModel>> fetchMyLoans({String? status}) {
    return _loanService.getMyLoans(status: status);
  }
}
