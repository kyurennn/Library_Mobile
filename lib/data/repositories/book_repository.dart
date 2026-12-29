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
  final List<BookReservation> reservations;
  final String? reservationError;

  const LibrarySnapshot({
    required this.books,
    required this.categories,
    required this.myLoans,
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
    // Katalog dan pinjaman tetap dapat dibaca saat API reservasi belum tersedia.
    String? reservationError;
    final results = await Future.wait([
      _loanService.getMyBookReservations().catchError((Object error) {
        reservationError = error is ApiException && error.isNotFound
            ? 'Server ini belum mendukung reservasi dan perpanjangan buku.'
            : 'Gagal memuat reservasi buku. Silakan coba lagi.';
        return <BookReservation>[];
      }),
      _bookService.getBooks(limit: 100),
      _bookService.getCategories(),
      _loanService.getMyLoans(status: 'ACTIVE'),
      _loanService.getMyLoans(status: 'RETURNED'),
    ]);

    final bookPage = results[1] as BookPageResult;
    final categories = results[2] as List<CategoryModel>;
    // Bila pengembalian terjadi di antara kedua GET, utamakan data yang selesai.
    final loans = <int, LoanModel>{
      for (final loan in results[3] as List<LoanModel>) loan.id: loan,
      for (final loan in results[4] as List<LoanModel>) loan.id: loan,
    };

    return LibrarySnapshot(
      books: bookPage.books,
      categories: categories,
      myLoans: loans.values.toList(),
      reservations: results[0] as List<BookReservation>,
      reservationError: reservationError,
    );
  }

  Future<BookModel> fetchBookDetail(int bookId) {
    return _bookService.getBookDetail(bookId);
  }

  Future<LoanModel> createLoan({required int bookId, int durationDays = 14}) {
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
