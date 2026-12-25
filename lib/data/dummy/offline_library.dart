import 'package:library_mobile/data/dummy/borrowing_dummy.dart';
import 'package:library_mobile/data/models/book_model.dart';
import 'package:library_mobile/data/models/borrowing_model.dart';
import 'package:library_mobile/data/models/loan_model.dart';
import 'package:library_mobile/data/models/sample_model.dart';

// Satu sesi simulasi. ID buku negatif memisahkan contoh dari katalog server.
class OfflineLibrary {
  final books = [
    for (final sample in SampleModel.sampleList)
      BookModel.fromSampleModel(sample).copyWith(id: -sample.id),
  ];
  final items = <BorrowingItem>[];
  int _nextId = 1;

  OfflineLibrary() {
    // Pertahankan satu slot untuk mencoba pinjam dari katalog.
    for (final item in BorrowingDummy.items) {
      final match = books.where((b) => b.title == item.title).firstOrNull;
      if (match == null && item.status == BorrowStatus.active) continue;
      final book =
          match ??
          BookModel.fromSampleModel(item.toSampleModel()).copyWith(
            id: -100 - item.id,
            activeLoans: item.returnDate == null ? 1 : 0,
            availableCopies: item.returnDate == null ? 0 : 1,
            status: item.returnDate == null ? 'UNAVAILABLE' : 'AVAILABLE',
          );
      if (match == null) books.add(book);
      items.add(
        BorrowingItem(
          id: _nextId++,
          bookId: book.id,
          title: book.title,
          author: book.author,
          category: book.categoryName,
          coverAsset: book.resolvedCover,
          location: book.fullLocation,
          borrowDate: item.borrowDate,
          dueDate: item.dueDate,
          returnDate: item.returnDate,
          extendCount: item.extendCount,
          finePaidDate: item.finePaidDate,
          finePaymentMethod: item.finePaymentMethod,
        ),
      );
    }
  }

  List<CategoryModel> get categories {
    final names = books.map((book) => book.categoryName).toSet().toList()
      ..sort();
    return [
      for (final (i, name) in names.indexed)
        CategoryModel(id: i + 1, name: name),
    ];
  }

  // Halaman pengembalian menggunakan format LoanModel.
  List<LoanModel> get loans => [
    for (final item in items)
      LoanModel(
        id: item.id,
        bookId: item.bookId!,
        memberId: 0,
        book: LoanBookSummary(
          id: item.bookId!,
          title: item.title,
          author: item.author,
          shelf: item.location,
          coverUrl: item.coverAsset,
        ),
        borrowedAt: _date(item.borrowDate),
        durationDays: item.totalDays,
        dueAt: _date(item.dueDate),
        returnedAt: item.returnDate == null ? null : _date(item.returnDate!),
        status: item.returnDate == null ? 'ACTIVE' : 'RETURNED',
        lateDays: item.lateDays,
        fineAmount: item.fine,
        fineEstimate: item.fine,
        renewalCount: item.extendCount,
      ),
  ];

  static String _date(DateTime date) => date.toIso8601String().split('T').first;

  void borrow(BookModel book, int days) {
    final today = BorrowingItem.today;
    items.insert(
      0,
      BorrowingItem(
        id: _nextId++,
        bookId: book.id,
        title: book.title,
        author: book.author,
        category: book.categoryName,
        coverAsset: book.resolvedCover,
        location: book.fullLocation,
        borrowDate: today,
        dueDate: today.add(Duration(days: days)),
      ),
    );
    _adjustStock(book.id, -1);
  }

  void returnBook(int id) {
    final item = items.firstWhere((item) => item.id == id);
    item.returnDate = BorrowingItem.today;
    _adjustStock(item.bookId!, 1);
  }

  void _adjustStock(int bookId, int delta) {
    final index = books.indexWhere((b) => b.id == bookId);
    final book = books[index];
    final available = book.availableCopies + delta;
    books[index] = book.copyWith(
      availableCopies: available,
      activeLoans: book.activeLoans - delta,
      status: available > 0 ? 'AVAILABLE' : 'UNAVAILABLE',
    );
  }
}
