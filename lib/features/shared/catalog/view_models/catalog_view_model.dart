import 'package:flutter/foundation.dart';
import 'package:library_mobile/core/network/api_exception.dart';
import 'package:library_mobile/core/network/auth_session.dart';
import 'package:library_mobile/data/models/book_model.dart';
import 'package:library_mobile/data/models/book_reservation.dart';
import 'package:library_mobile/data/models/borrowing_model.dart';
import 'package:library_mobile/data/models/loan_model.dart';
import 'package:library_mobile/data/repositories/book_repository.dart';

class ActionResult {
  final bool success;
  final String message;
  final bool requiresStaffDesk;

  const ActionResult({
    required this.success,
    required this.message,
    this.requiresStaffDesk = false,
  });
}

// ViewModel / ChangeNotifier (PPB Modul 9 Provider + MVVM) untuk FR-02, FR-03, dan FR-04
class CatalogViewModel extends ChangeNotifier {
  CatalogViewModel({BookRepository? repository})
    : _repository = repository ?? BookRepository();

  final BookRepository _repository;

  static const int maxActiveLoans = 3;
  static const List<int> allowedDurations = [7, 14, 21];
  static const List<String> sortOptions = [
    'Judul A-Z',
    'Terbaru',
    'Stok Terbanyak',
  ];

  List<BookModel> _books = const [];
  List<CategoryModel> _categories = const [];
  List<LoanModel> _myLoans = const [];

  bool _isLoading = false;
  bool _hasLoaded = false;
  bool _isSubmitting = false;
  String? _errorMessage;

  String _searchQuery = '';
  String _selectedCategory = 'Semua';
  String _selectedSort = 'Judul A-Z';
  bool _onlyAvailable = false;

  // ---------- Getters ----------

  List<BookModel> get books => List.unmodifiable(_books);
  List<CategoryModel> get categories => List.unmodifiable(_categories);
  List<LoanModel> get myLoans => List.unmodifiable(_myLoans);
  List<LoanModel> get activeLoans =>
      _myLoans.where((loan) => loan.isActive).toList();

  bool get isLoading => _isLoading;
  bool get hasLoaded => _hasLoaded;
  bool get isSubmitting => _isSubmitting;
  String? get errorMessage => _errorMessage;

  String get searchQuery => _searchQuery;
  String get selectedCategory => _selectedCategory;
  String get selectedSort => _selectedSort;
  bool get onlyAvailable => _onlyAvailable;

  int get activeLoanCount => activeLoans.length;
  bool get isLoanLimitReached => activeLoanCount >= maxActiveLoans;
  int get activeFilterCount =>
      (_onlyAvailable ? 1 : 0) + (_selectedSort != 'Judul A-Z' ? 1 : 0);

  List<String> get categoryLabels => [
    'Semua',
    ..._categories.map((c) => c.name),
  ];

  BookModel? get featuredBook {
    if (_books.isEmpty) return null;
    for (final book in _books) {
      if (book.featured) return book;
    }
    return _books.first;
  }

  BookModel? findBookById(int id) {
    for (final book in _books) {
      if (book.id == id) return book;
    }
    return null;
  }

  bool isBookBorrowedByMe(int bookId) {
    return activeLoans.any((loan) => loan.bookId == bookId);
  }

  // FR-06: hanya tampilkan reservasi yang dikonfirmasi oleh server.
  List<BookReservation> _reservations = const [];
  String? _reservationError;
  String? get reservationError => _reservationError;
  List<BookReservation> get myReservations => List.unmodifiable(_reservations);

  bool isReservedByMe(int bookId) =>
      _reservations.any((r) => r.book.id == bookId);

  Future<ActionResult> _submit(Future<String> Function() action) async {
    if (_isLoading || _isSubmitting || !_hasLoaded) {
      return const ActionResult(
        success: false,
        message: 'Tunggu hingga data selesai dimuat.',
      );
    }
    _isSubmitting = true;
    notifyListeners();
    bool reload = false;
    try {
      return ActionResult(success: true, message: await action());
    } on ApiException catch (e) {
      reload = e.isConflict || e.isNotFound || e.statusCode == null;
      return ActionResult(
        success: false,
        message: e.isNotFound
            ? 'Data atau layanan belum tersedia di server. Muat ulang untuk memeriksa.'
            : e.message,
      );
    } catch (_) {
      reload = true;
      return const ActionResult(
        success: false,
        message: 'Transaksi belum terkonfirmasi. Periksa kembali daftar.',
      );
    } finally {
      _isSubmitting = false;
      if (reload) {
        await refresh();
      } else {
        notifyListeners();
      }
    }
  }

  Future<ActionResult> reserveBook(BookModel book) async {
    final current = findBookById(book.id);
    if (current?.availableCopies != 0 ||
        isBookBorrowedByMe(book.id) ||
        isReservedByMe(book.id)) {
      return const ActionResult(
        success: false,
        message: 'Buku tidak dapat direservasi.',
      );
    }
    return _submit(() async {
      final reservation = await _repository.reserveBook(book.id);
      if (reservation.book.id != book.id || reservation.id <= 0) {
        throw const ApiException('Reservasi belum terkonfirmasi.');
      }
      _reservations = [reservation, ..._reservations];
      _reservationError = null;
      return 'Reservasi berhasil. Nomor antrean ${reservation.position}.';
    });
  }

  Future<ActionResult> cancelReservation(int id) => _submit(() async {
    await _repository.cancelBookReservation(id);
    _reservations = _reservations.where((r) => r.id != id).toList();
    return 'Reservasi buku dibatalkan.';
  });

  // FR-05: server memeriksa kembali antrean di dalam transaksi.
  bool canExtend(BorrowingItem item) => item.canExtend;

  Future<ActionResult> extendLoan(BorrowingItem item) async {
    if (!item.canExtend) {
      return const ActionResult(
        success: false,
        message: 'Pinjaman tidak dapat diperpanjang.',
      );
    }
    return _submit(() async {
      final updated = await _repository.extendLoan(item.id);
      if (updated.id != item.id ||
          updated.bookId != item.bookId ||
          !updated.isActive ||
          updated.renewalCount <= item.extendCount ||
          !DateTime.parse(updated.dueAt).isAfter(item.dueDate)) {
        throw const ApiException('Perpanjangan belum terkonfirmasi.');
      }
      _myLoans = [
        for (final loan in _myLoans) loan.id == item.id ? updated : loan,
      ];
      return 'Berhasil diperpanjang hingga ${updated.dueAt}.';
    });
  }

  List<BorrowingItem> get borrowings {
    final booksById = {for (final book in _books) book.id: book};
    return [
      for (final loan in _myLoans)
        BorrowingItem.fromLoan(loan, booksById[loan.bookId]),
    ];
  }

  BorrowingItem? get nextDue {
    final items = borrowings.where((item) => item.returnDate == null).toList()
      ..sort((a, b) => a.dueDate.compareTo(b.dueDate));
    return items.firstOrNull;
  }

  int get outstandingFine =>
      borrowings.fold(0, (sum, item) => sum + item.outstandingFine);

  // FR-02: Cari berdasarkan judul, penulis, kategori, genre, atau ISBN
  List<BookModel> get filteredBooks {
    final rawQuery = _searchQuery.trim().toLowerCase();
    final normalizedIsbnQuery = _normalizeIsbn(rawQuery);
    final selectedCat = _selectedCategory.toLowerCase();

    final list = _books.where((book) {
      final matchesCategory =
          _selectedCategory == 'Semua' ||
          book.categoryName.toLowerCase() == selectedCat;
      final matchesAvailability = !_onlyAvailable || book.isAvailable;

      if (rawQuery.isEmpty) {
        return matchesCategory && matchesAvailability;
      }

      final matchesTitle = book.title.toLowerCase().contains(rawQuery);
      final matchesAuthor = book.author.toLowerCase().contains(rawQuery);
      final matchesCatName = book.categoryName.toLowerCase().contains(rawQuery);
      final matchesGenre = (book.genre ?? '').toLowerCase().contains(rawQuery);
      final bookIsbn = _normalizeIsbn(book.isbn ?? '');
      final matchesIsbn =
          normalizedIsbnQuery.isNotEmpty &&
          bookIsbn.isNotEmpty &&
          bookIsbn.contains(normalizedIsbnQuery);

      return matchesCategory &&
          matchesAvailability &&
          (matchesTitle ||
              matchesAuthor ||
              matchesCatName ||
              matchesGenre ||
              matchesIsbn);
    }).toList();

    switch (_selectedSort) {
      case 'Terbaru':
        list.sort((a, b) => b.publishYear.compareTo(a.publishYear));
      case 'Stok Terbanyak':
        list.sort((a, b) => b.availableCopies.compareTo(a.availableCopies));
      default:
        list.sort(
          (a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()),
        );
    }

    return list;
  }

  static String _normalizeIsbn(String value) {
    return value.toLowerCase().replaceAll(RegExp(r'[\s-]'), '');
  }

  // ---------- Filter & Search Mutators ----------

  void setSearchQuery(String query) {
    if (_searchQuery == query) return;
    _searchQuery = query;
    notifyListeners();
  }

  void setCategory(String category) {
    if (_selectedCategory == category) return;
    _selectedCategory = category;
    notifyListeners();
  }

  void setSort(String sort) {
    if (_selectedSort == sort) return;
    _selectedSort = sort;
    notifyListeners();
  }

  void setOnlyAvailable(bool value) {
    if (_onlyAvailable == value) return;
    _onlyAvailable = value;
    notifyListeners();
  }

  void resetFilters() {
    _searchQuery = '';
    _selectedCategory = 'Semua';
    _selectedSort = 'Judul A-Z';
    _onlyAvailable = false;
    notifyListeners();
  }

  // ---------- Data Loading ----------

  Future<void> ensureLoaded() async {
    if (_hasLoaded || _isLoading) return;
    await refresh();
  }

  Future<void> refresh() async {
    if (_isLoading || _isSubmitting) return;
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final snapshot = await _repository.fetchLibrarySnapshot();
      _books = snapshot.books;
      _categories = snapshot.categories;
      _myLoans = snapshot.myLoans;
      _reservations = snapshot.reservations;
      _reservationError = snapshot.reservationError;
      _hasLoaded = true;
    } catch (e) {
      _errorMessage = e is ApiException
          ? e.message
          : 'Gagal memuat katalog dari server.';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  // FR-03: Ambil detail buku terbaru (termasuk stok aktual) dari server
  Future<BookModel?> refreshBookDetail(int bookId) async {
    try {
      final fresh = await _repository.fetchBookDetail(bookId);
      final idx = _books.indexWhere((b) => b.id == fresh.id);
      if (idx != -1) {
        final next = List<BookModel>.from(_books);
        next[idx] = fresh;
        _books = next;
        notifyListeners();
      }
      return fresh;
    } catch (_) {
      return findBookById(bookId);
    }
  }

  // FR-04: Ajukan peminjaman buku dengan validasi stok, duplikat, dan batas 3 pinjaman aktif
  Future<ActionResult> borrowBook({
    required BookModel book,
    int durationDays = 14,
  }) async {
    if (_isSubmitting || _isLoading || !_hasLoaded) {
      return const ActionResult(
        success: false,
        message: 'Tunggu hingga data peminjaman berhasil dimuat.',
      );
    }
    if (!allowedDurations.contains(durationDays)) {
      return const ActionResult(
        success: false,
        message: 'Lama peminjaman harus 7, 14, atau 21 hari.',
      );
    }
    final current = findBookById(book.id);
    if (current == null || !current.isAvailable) {
      return ActionResult(
        success: false,
        message: 'Stok buku "${book.title}" sedang habis.',
      );
    }
    if (isBookBorrowedByMe(book.id)) {
      return const ActionResult(
        success: false,
        message: 'Kamu masih meminjam buku yang sama.',
      );
    }
    if (isLoanLimitReached) {
      return const ActionResult(
        success: false,
        message:
            'Batas maksimal $maxActiveLoans peminjaman aktif telah tercapai.',
      );
    }

    _isSubmitting = true;
    notifyListeners();

    try {
      final createdLoan = await _repository.createLoan(
        bookId: book.id,
        durationDays: durationDays,
      );
      if (createdLoan.bookId != book.id ||
          !createdLoan.isActive ||
          createdLoan.id <= 0 ||
          DateTime.tryParse(createdLoan.dueAt) == null ||
          DateTime.tryParse(createdLoan.borrowedAt) == null) {
        throw const ApiException(
          'Respons tidak valid. Periksa daftar peminjaman.',
        );
      }
      _reservations = _reservations.where((r) => r.book.id != book.id).toList();
      await _syncConfirmedLoan(createdLoan);

      return ActionResult(
        success: true,
        message:
            'Berhasil meminjam "${book.title}"! Jatuh tempo: ${createdLoan.dueAt}.',
      );
    } on ApiException catch (e) {
      return ActionResult(success: false, message: e.message);
    } catch (_) {
      return const ActionResult(
        success: false,
        message: 'Gagal mengajukan peminjaman. Periksa koneksi lalu coba lagi.',
      );
    } finally {
      _isSubmitting = false;
      notifyListeners();
    }
  }

  // FR-04: Pengembalian buku aktif
  Future<ActionResult> returnLoan(LoanModel loan) async {
    if (_isSubmitting || _isLoading || !loan.isActive) {
      return const ActionResult(
        success: false,
        message: 'Periksa kembali daftar pinjaman aktif.',
      );
    }
    _isSubmitting = true;
    notifyListeners();

    try {
      final updated = await _repository.returnLoan(loan.id);
      if (updated.id != loan.id ||
          updated.bookId != loan.bookId ||
          updated.status != 'RETURNED' ||
          updated.returnedAt == null) {
        throw const ApiException('Pengembalian belum dikonfirmasi server.');
      }
      await _syncConfirmedLoan(updated);
      return ActionResult(
        success: true,
        message:
            'Buku "${loan.book?.title ?? '#${loan.bookId}'}" berhasil dikembalikan.',
      );
    } on ApiException catch (e) {
      if (e.isForbidden) {
        final memberCode = AuthSession.instance.currentUser?.memberCode ?? '-';
        return ActionResult(
          success: false,
          requiresStaffDesk: true,
          message:
              'Konfirmasi pengembalian dicatat oleh petugas loket. Tunjukkan ID Pinjam #${loan.id} & Kartu $memberCode di meja sirkulasi.',
        );
      }
      return ActionResult(success: false, message: e.message);
    } catch (_) {
      return const ActionResult(
        success: false,
        message: 'Gagal memproses pengembalian. Coba lagi sebentar.',
      );
    } finally {
      _isSubmitting = false;
      notifyListeners();
    }
  }

  // Respons transaksi tetap sah jika pembacaan ulang gagal. Jangan ulangi POST.
  Future<void> _syncConfirmedLoan(LoanModel loan) async {
    _myLoans = [loan, ..._myLoans.where((item) => item.id != loan.id)];
    final detail = refreshBookDetail(loan.bookId);
    try {
      final loans = await _repository.fetchMyLoans();
      if (loans.any(
        (item) => item.id == loan.id && item.status == loan.status,
      )) {
        _myLoans = loans;
      }
    } catch (_) {
      _errorMessage =
          'Transaksi tersimpan. Segarkan daftar untuk memuat data terbaru.';
    }
    await detail;
  }
}
