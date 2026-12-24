import 'package:flutter/foundation.dart';
import 'package:library_mobile/core/network/api_exception.dart';
import 'package:library_mobile/core/network/auth_session.dart';
import 'package:library_mobile/data/dummy/borrowing_dummy.dart';
import 'package:library_mobile/data/models/book_model.dart';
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
  bool _isUsingFallback = false;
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
  bool get isUsingFallback => _isUsingFallback;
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

  // FR-02: Cari berdasarkan judul, penulis, kategori, genre, atau ISBN
  List<BookModel> get filteredBooks {
    final rawQuery = _searchQuery.trim().toLowerCase();
    final normalizedIsbnQuery = _normalizeIsbn(rawQuery);
    final selectedCat = _selectedCategory.toLowerCase();

    final list = _books.where((book) {
      final matchesCategory = _selectedCategory == 'Semua' ||
          book.categoryName.toLowerCase() == selectedCat;
      final matchesAvailability = !_onlyAvailable || book.isAvailable;

      if (rawQuery.isEmpty) {
        return matchesCategory && matchesAvailability;
      }

      final matchesTitle = book.title.toLowerCase().contains(rawQuery);
      final matchesAuthor = book.author.toLowerCase().contains(rawQuery);
      final matchesCatName = book.categoryName.toLowerCase().contains(rawQuery);
      final matchesGenre =
          (book.genre ?? '').toLowerCase().contains(rawQuery);
      final bookIsbn = _normalizeIsbn(book.isbn ?? '');
      final matchesIsbn = normalizedIsbnQuery.isNotEmpty &&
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
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final snapshot = await _repository.fetchLibrarySnapshot();
      _books = snapshot.books;
      _categories = snapshot.categories;
      _myLoans = snapshot.myLoans;
      _isUsingFallback = false;
      _hasLoaded = true;
    } catch (e) {
      _errorMessage =
          e is ApiException ? e.message : 'Gagal memuat katalog dari server.';
      if (_books.isEmpty) {
        final fallback = _repository.fallbackSnapshot();
        _books = fallback.books;
        _categories = fallback.categories;
        _myLoans = fallback.myLoans;
        _isUsingFallback = true;
      }
      _hasLoaded = true;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  // FR-03: Ambil detail buku terbaru (termasuk stok aktual) dari server
  Future<BookModel?> refreshBookDetail(int bookId) async {
    if (_isUsingFallback) return findBookById(bookId);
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
    if (!allowedDurations.contains(durationDays)) {
      return const ActionResult(
        success: false,
        message: 'Lama peminjaman harus 7, 14, atau 21 hari.',
      );
    }
    if (!book.isAvailable) {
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
      if (_isUsingFallback) {
        final now = BorrowingItem.today;
        final due = now.add(Duration(days: durationDays));
        final localLoan = LoanModel(
          id: DateTime.now().millisecondsSinceEpoch % 100000,
          bookId: book.id,
          memberId: AuthSession.instance.currentUser?.id ?? 0,
          book: LoanBookSummary(
            id: book.id,
            title: book.title,
            author: book.author,
            shelf: book.shelf,
            coverType: book.coverType,
            coverKey: book.coverKey,
            coverUrl: book.resolvedCover,
          ),
          borrowedAt: _fmtIsoDate(now),
          durationDays: durationDays,
          dueAt: _fmtIsoDate(due),
          status: 'ACTIVE',
          lateDays: 0,
          fineAmount: 0,
          fineEstimate: 0,
        );
        _applyLocalBorrow(book, localLoan);
        return ActionResult(
          success: true,
          message:
              'Berhasil meminjam "${book.title}" (mode offline) selama $durationDays hari.',
        );
      }

      final createdLoan = await _repository.createLoan(
        bookId: book.id,
        durationDays: durationDays,
      );
      _applyLocalBorrow(book, createdLoan);
      // Sinkronkan ulang stok aktual dari server tanpa memblokir hasil
      await refreshBookDetail(book.id);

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
    _isSubmitting = true;
    notifyListeners();

    try {
      if (_isUsingFallback) {
        _applyLocalReturn(loan);
        return ActionResult(
          success: true,
          message:
              'Buku "${loan.book?.title ?? '#${loan.bookId}'}" ditandai dikembalikan (mode offline).',
        );
      }

      final updated = await _repository.returnLoan(loan.id);
      _applyLocalReturn(updated);
      await refreshBookDetail(loan.bookId);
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

  void _applyLocalBorrow(BookModel book, LoanModel loan) {
    _myLoans = [loan, ..._myLoans];
    final idx = _books.indexWhere((b) => b.id == book.id);
    if (idx != -1) {
      final current = _books[idx];
      final nextAvail = (current.availableCopies - 1).clamp(0, current.totalCopies);
      final next = List<BookModel>.from(_books);
      next[idx] = current.copyWith(
        activeLoans: current.activeLoans + 1,
        availableCopies: nextAvail,
      );
      _books = next;
    }

    // Mirror ringan ke BorrowingDummy agar ringkasan ProfilePage & BorrowingListPage langsung terupdate
    final borrowDate = DateTime.tryParse(loan.borrowedAt) ?? BorrowingItem.today;
    final dueDate = DateTime.tryParse(loan.dueAt) ??
        borrowDate.add(Duration(days: loan.durationDays));
    BorrowingDummy.items.insert(
      0,
      BorrowingItem(
        id: loan.id,
        title: book.title,
        author: book.author,
        category: book.categoryName,
        coverAsset: book.resolvedCover,
        location: book.fullLocation,
        borrowDate: borrowDate,
        dueDate: dueDate,
      ),
    );
  }

  void _applyLocalReturn(LoanModel loan) {
    final nowIso = _fmtIsoDate(BorrowingItem.today);
    _myLoans = _myLoans
        .map(
          (item) => item.id == loan.id
              ? LoanModel(
                  id: item.id,
                  bookId: item.bookId,
                  memberId: item.memberId,
                  handledById: item.handledById,
                  book: item.book,
                  member: item.member,
                  borrowedAt: item.borrowedAt,
                  durationDays: item.durationDays,
                  dueAt: item.dueAt,
                  returnedAt: loan.returnedAt ?? nowIso,
                  status: 'RETURNED',
                  lateDays: loan.lateDays,
                  fineAmount: loan.fineAmount,
                  fineEstimate: loan.fineEstimate,
                )
              : item,
        )
        .toList();

    final idx = _books.indexWhere((b) => b.id == loan.bookId);
    if (idx != -1) {
      final current = _books[idx];
      final nextAvail = (current.availableCopies + 1).clamp(0, current.totalCopies);
      final next = List<BookModel>.from(_books);
      next[idx] = current.copyWith(
        activeLoans: (current.activeLoans - 1).clamp(0, current.totalCopies),
        availableCopies: nextAvail,
      );
      _books = next;
    }
  }

  static String _fmtIsoDate(DateTime d) {
    final m = d.month.toString().padLeft(2, '0');
    final day = d.day.toString().padLeft(2, '0');
    return '${d.year}-$m-$day';
  }
}
