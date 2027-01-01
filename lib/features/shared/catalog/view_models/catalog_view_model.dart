import 'dart:async';
import 'package:library_mobile/data/models/loan_rules.dart';


import 'package:flutter/foundation.dart';
import 'package:library_mobile/core/network/api_exception.dart';
import 'package:library_mobile/core/network/auth_session.dart';
import 'package:library_mobile/core/utils/formatters.dart';
import 'package:library_mobile/core/utils/member_card.dart';
import 'package:library_mobile/data/dummy/offline_library.dart';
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

// Mengelola state katalog, pencarian buku, dan transaksi peminjaman
class CatalogViewModel extends ChangeNotifier {
  CatalogViewModel({BookRepository? repository})
    : _repository = repository ?? BookRepository();

  final BookRepository _repository;

  LoanRules? _rules;
  LoanRules? get rules => _rules;
  int get maxActiveLoans => _rules?.maxActiveLoans ?? 0;
  List<int> get allowedDurations => _rules?.durations ?? const [];
  static const missingRules = 'Aturan pinjam belum tersedia. Muat ulang katalog.';
  static const List<String> sortOptions = [
    'Judul A-Z',
    'Terbaru',
    'Stok Terbanyak',
  ];

  List<BookModel> _books = const [];
  List<CategoryModel> _categories = const [];
  List<LoanModel> _myLoans = const [];

  OfflineLibrary? _offline;
  bool get isUsingFallback => _offline != null;
  static const offlineMessage =
      'Mode offline. Data contoh hanya berlaku selama sesi ini.';

  void enterOfflineMode() {
    if (!AuthSession.instance.isOffline) return;
    reset();
    final demo = OfflineLibrary();
    _offline = demo;
    _rules = LoanRules.active = LoanRules.offline;
    _books = demo.books;
    _categories = demo.categories;
    _myLoans = demo.loans;
    _selectedCategory = 'Semua';
    _reservations = const [];
    _reservationError = 'Sambungkan kembali ke server untuk reservasi buku.';
    _errorMessage = offlineMessage;
    _hasLoaded = true;
    notifyListeners();
  }

  int _generation = 0;
  bool _isLoading = false;
  bool _hasLoaded = false;
  bool _isSubmitting = false;
  String? _errorMessage;

  String _searchQuery = '';
  String _selectedCategory = 'Semua';
  String _selectedSort = 'Judul A-Z';
  bool _onlyAvailable = false;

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
  bool get isLoanLimitReached => _rules != null && activeLoanCount >= maxActiveLoans;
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

  BookReservation? reservationFor(int bookId) =>
      _reservations.where((item) => item.book.id == bookId).firstOrNull;

  bool isReservedByMe(int bookId) => reservationFor(bookId) != null;

  Future<ActionResult> _submit(Future<String> Function() action) async {
    if (_isLoading || _isSubmitting || !_hasLoaded) {
      return const ActionResult(
        success: false,
        message: 'Tunggu hingga data selesai dimuat.',
      );
    }
    _isSubmitting = true;
    notifyListeners();
    final session = _generation;
    bool reload = false;
    try {
      return ActionResult(success: true, message: await action());
    } on ApiException catch (e) {
      reload = _isOutdated(e);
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
      if (session == _generation) {
        _isSubmitting = false;
        if (reload) {
          await refresh();
        } else {
          notifyListeners();
        }
      }
    }
  }

  Future<ActionResult> reserveBook(BookModel book) async {
    if (isUsingFallback || book.id < 0) {
      return const ActionResult(
        success: false,
        message: 'Reservasi memerlukan koneksi ke server.',
      );
    }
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
      final session = _generation;
      final reservation = await _repository.reserveBook(book.id);
      if (session != _generation) {
        throw const ApiException('Sesi telah berubah.');
      }
      if (reservation.book.id != book.id || reservation.id <= 0) {
        throw const ApiException('Reservasi belum terkonfirmasi.');
      }
      _reservations = [reservation, ..._reservations];
      _reservationError = null;
      return 'Reservasi berhasil. Nomor antrean ${reservation.position}.';
    });
  }

  Future<ActionResult> cancelReservation(int id) async {
    if (isUsingFallback) {
      return const ActionResult(
        success: false,
        message: 'Pembatalan reservasi memerlukan koneksi ke server.',
      );
    }
    return _submit(() async {
      final session = _generation;
      await _repository.cancelBookReservation(id);
      if (session != _generation) {
        throw const ApiException('Sesi telah berubah.');
      }
      _reservations = _reservations.where((r) => r.id != id).toList();
      return 'Reservasi buku dibatalkan.';
    });
  }

  // FR-05: server memeriksa kembali antrean di dalam transaksi.
  bool canExtend(BorrowingItem item) => item.canExtend;

  Future<ActionResult> extendLoan(BorrowingItem item) async {
    if (!item.canExtend ||
        !borrowings.any(
          (current) =>
              current.id == item.id &&
              current.bookId == item.bookId &&
              current.canExtend,
        )) {
      return const ActionResult(
        success: false,
        message: 'Pinjaman tidak dapat diperpanjang.',
      );
    }
    return _submit(() async {
      final demo = _offline;
      if (demo != null) {
        final local = demo.items.firstWhere((i) => i.id == item.id);
        local.dueDate = local.extendedDueDate;
        local.extendCount++;
        _myLoans = demo.loans;
        return 'Pinjaman diperpanjang ${item.rules!.renewalDays} hari (simulasi offline).';
      }
      final session = _generation;
      final updated = await _repository.extendLoan(item.id);
      if (session != _generation) {
        throw const ApiException('Sesi telah berubah.');
      }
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
      return 'Berhasil diperpanjang hingga ${_dueDateLabel(updated)}.';
    });
  }

  // Setiap transaksi dikonfirmasi sendiri oleh server. Jika satu gagal,
  // pertahankan pengajuan terdahulu dan hentikan permintaan selanjutnya.
  Future<ActionResult> payFines(
    List<BorrowingItem> selected,
    FinePaymentMethod method,
  ) async {
    if (isUsingFallback || AuthSession.instance.isOffline) {
      return const ActionResult(
        success: false,
        message: 'Masuk online untuk melunasi denda.',
      );
    }
    final unpaid = {
      for (final item in borrowings)
        if (item.fineStatus == FineStatus.unpaid) item.id: item,
    };
    if (selected.isEmpty ||
        selected.map((item) => item.id).toSet().length != selected.length ||
        selected.any(
          (item) =>
              unpaid[item.id]?.bookId != item.bookId ||
              unpaid[item.id]?.fine != item.fine,
        )) {
      return const ActionResult(
        success: false,
        message: 'Tagihan berubah. Periksa kembali daftar denda.',
      );
    }
    var paid = 0;
    final result = await _submit(() async {
      final session = _generation;
      for (final item in selected) {
        final source = _myLoans.firstWhere((loan) => loan.id == item.id);
        final updated = await _repository.payFine(item.id, method);
        if (session != _generation ||
            updated.id != item.id ||
            updated.memberId != source.memberId ||
            updated.bookId != item.bookId ||
            updated.status != 'RETURNED' ||
            updated.returnedAt == null ||
            updated.fineAmount != item.fine ||
            (updated.fineSubmittedAt ?? updated.finePaidAt) == null ||
            (updated.fineSubmittedMethod ?? updated.finePaymentMethod) !=
                method) {
          throw const ApiException(
            'Pembayaran belum tercatat. Muat ulang daftar denda.',
          );
        }
        _myLoans = [
          for (final row in _myLoans) row.id == updated.id ? updated : row,
        ];
        paid++;
      }
      return 'Pembayaran $paid denda lewat ${method.label} diajukan. '
          'Tunggu konfirmasi petugas.';
    });
    if (result.success || paid == 0) return result;
    return ActionResult(
      success: false,
      message:
          '$paid dari ${selected.length} tagihan berhasil. ${result.message}',
    );
  }

  List<BorrowingItem> get readingHistory {
    final items = borrowings.where((item) => item.returnDate != null).toList();
    items.sort((a, b) {
      final order = b.returnDate!.compareTo(a.returnDate!);
      return order == 0 ? b.id.compareTo(a.id) : order;
    });
    return items;
  }

  int get finishedTitleCount =>
      readingHistory.map((item) => item.bookId).toSet().length;

  List<BorrowingItem> get borrowings {
    final demo = _offline;
    if (demo != null) return List.unmodifiable(demo.items);
    final booksById = {for (final book in _books) book.id: book};
    return [
      for (final loan in _myLoans)
        BorrowingItem.fromLoan(loan, booksById[loan.bookId], rules: _rules),
    ];
  }

  BorrowingItem? get nextDue {
    final items = borrowings.where((item) => item.returnDate == null).toList()
      ..sort((a, b) => a.dueDate.compareTo(b.dueDate));
    return items.firstOrNull;
  }

  int get outstandingFine =>
      borrowings.fold(0, (sum, item) => sum + item.outstandingFine);

  // Pencarian mencakup judul, penulis, kategori, genre, dan nomor ISBN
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

  @override
  void dispose() {
    _generation++;
    super.dispose();
  }

  // Kosongkan semua data (logout, sesi berakhir, atau ganti akun)
  void reset() {
    _books = const [];
    _categories = const [];
    _myLoans = const [];
    _reservations = const [];
    _reservationError = null;
    _offline = null;
    _rules = LoanRules.active = null;
    _generation++;
    _isLoading = false;
    _isSubmitting = false;
    _hasLoaded = false;
    _errorMessage = null;
    _searchQuery = '';
    _selectedCategory = 'Semua';
    _selectedSort = 'Judul A-Z';
    _onlyAvailable = false;
    notifyListeners();
  }

  Future<void> ensureLoaded() async {
    if (_hasLoaded || _isLoading) return;
    await refresh();
  }

  Future<void> refresh() async {
    if (_isLoading ||
        _isSubmitting ||
        isUsingFallback ||
        AuthSession.instance.isOffline) {
      return;
    }
    final session = _generation;
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final snapshot = await _repository.fetchLibrarySnapshot();
      if (session != _generation) return;
      _rules = LoanRules.active = snapshot.rules;
      _books = snapshot.books;
      _categories = snapshot.categories;
      _reservations = snapshot.reservations;
      _reservationError = snapshot.reservationError;
      _errorMessage = snapshot.loanError;
      // Pinjaman yang gagal dimuat jangan sampai terbaca sebagai tidak ada
      if (snapshot.loanError == null) {
        _myLoans = snapshot.myLoans;
        _hasLoaded = true;
      }
    } catch (e) {
      if (session == _generation) {
        _errorMessage = e is ApiException
            ? e.message
            : 'Gagal memuat katalog dari server.';
      }
    } finally {
      if (session == _generation) {
        _isLoading = false;
        notifyListeners();
      }
    }
  }

  Future<BookModel?> refreshBookDetail(int bookId) async {
    if (isUsingFallback || bookId < 0) return findBookById(bookId);
    final session = _generation;
    try {
      final fresh = await _repository.fetchBookDetail(bookId);
      if (session != _generation) return null;
      final idx = _books.indexWhere((b) => b.id == fresh.id);
      if (idx != -1) {
        final next = List<BookModel>.from(_books);
        next[idx] = fresh;
        _books = next;
        notifyListeners();
      }
      return fresh;
    } catch (_) {
      return session == _generation ? findBookById(bookId) : null;
    }
  }

  // Validasi stok, pinjaman ganda, dan batas buku aktif sebelum kirim ke server
  Future<ActionResult> borrowBook({
    required BookModel book,
    int? durationDays,
  }) async {
    if (_isSubmitting || _isLoading || !_hasLoaded) {
      return const ActionResult(
        success: false,
        message: 'Tunggu hingga data peminjaman berhasil dimuat.',
      );
    }
    final policy = _rules;
    if (policy == null) return const ActionResult(success: false, message: missingRules);
    durationDays ??= policy.defaultDuration;
    if (!allowedDurations.contains(durationDays)) {
      return ActionResult(
        success: false,
        message: 'Pilihan lama peminjaman: ${allowedDurations.join(', ')} hari.',
      );
    }
    final current = findBookById(book.id);
    if (current == null || !current.isAvailable) {
      return ActionResult(
        success: false,
        message: 'Stok buku "${book.title}" sedang habis.',
      );
    }
    final reservation = reservationFor(book.id);
    if (reservation != null && !reservation.canBorrow(current)) {
      return const ActionResult(
        success: false,
        message: 'Tunggu giliranmu di antrean reservasi.',
      );
    }
    if (isBookBorrowedByMe(book.id)) {
      return const ActionResult(
        success: false,
        message: 'Kamu masih meminjam buku yang sama.',
      );
    }
    if (isLoanLimitReached) {
      return ActionResult(
        success: false,
        message:
            'Batas maksimal $maxActiveLoans peminjaman aktif telah tercapai.',
      );
    }

    final session = _generation;
    bool reload = false;
    _isSubmitting = true;
    notifyListeners();

    try {
      final demo = _offline;
      if (demo != null) {
        demo.borrow(current, durationDays);
        _myLoans = demo.loans;
        return ActionResult(
          success: true,
          message:
              'Berhasil meminjam "${current.title}" selama $durationDays hari (simulasi offline).',
        );
      }
      final createdLoan = await _repository.createLoan(
        bookId: book.id,
        durationDays: durationDays,
      );
      if (session != _generation) {
        throw const ApiException('Sesi telah berubah.');
      }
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
            'Berhasil meminjam "${book.title}"! Jatuh tempo: ${_dueDateLabel(createdLoan)}.',
      );
    } on ApiException catch (e) {
      reload = _isOutdated(e);
      return ActionResult(success: false, message: e.message);
    } catch (_) {
      return const ActionResult(
        success: false,
        message: 'Gagal mengajukan peminjaman. Periksa koneksi lalu coba lagi.',
      );
    } finally {
      if (session == _generation) {
        _isSubmitting = false;
        notifyListeners();
        // Tidak ditunggu, supaya pesan penolakannya langsung tampil
        if (reload) unawaited(refresh());
      }
    }
  }

  // Stok atau pinjaman di server kemungkinan sudah berbeda dari yang tampil
  static bool _isOutdated(ApiException error) =>
      error.isConflict || error.isNotFound || error.statusCode == null;

  static String _dueDateLabel(LoanModel loan) {
    final date = loan.dueDate;
    return date == null ? loan.dueAt : AppFormatters.formatDate(date);
  }

  Future<ActionResult> returnLoan(LoanModel loan) async {
    if (_isSubmitting ||
        _isLoading ||
        !loan.isActive ||
        !activeLoans.any(
          (current) => current.id == loan.id && current.bookId == loan.bookId,
        )) {
      return const ActionResult(
        success: false,
        message: 'Periksa kembali daftar pinjaman aktif.',
      );
    }
    final session = _generation;
    bool reload = false;
    _isSubmitting = true;
    notifyListeners();

    try {
      final demo = _offline;
      if (demo != null) {
        demo.returnBook(loan.id);
        _myLoans = demo.loans;
        return const ActionResult(
          success: true,
          message: 'Buku dikembalikan (simulasi offline).',
        );
      }
      final updated = await _repository.returnLoan(loan.id);
      if (session != _generation) {
        throw const ApiException('Sesi telah berubah.');
      }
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
        final memberCode = MemberCard.displayNumber;
        return ActionResult(
          success: false,
          requiresStaffDesk: true,
          message:
              'Konfirmasi pengembalian dicatat oleh petugas loket. Tunjukkan ID Pinjam #${loan.id} & Kartu $memberCode di meja sirkulasi.',
        );
      }
      reload = _isOutdated(e);
      return ActionResult(success: false, message: e.message);
    } catch (_) {
      return const ActionResult(
        success: false,
        message: 'Gagal memproses pengembalian. Coba lagi sebentar.',
      );
    } finally {
      if (session == _generation) {
        _isSubmitting = false;
        notifyListeners();
        if (reload) unawaited(refresh());
      }
    }
  }

  // Respons transaksi tetap sah jika pembacaan ulang gagal. Jangan ulangi POST.
  Future<void> _syncConfirmedLoan(LoanModel loan) async {
    final session = _generation;
    _myLoans = [loan, ..._myLoans.where((item) => item.id != loan.id)];
    final detail = refreshBookDetail(loan.bookId);
    try {
      final loans = await _repository.fetchMyLoans();
      if (session == _generation &&
          loans.any(
            (item) => item.id == loan.id && item.status == loan.status,
          )) {
        _myLoans = loans;
      }
    } catch (_) {
      if (session != _generation) return;
      _errorMessage =
          'Transaksi tersimpan. Segarkan daftar untuk memuat data terbaru.';
    }
    await detail;
  }
}
