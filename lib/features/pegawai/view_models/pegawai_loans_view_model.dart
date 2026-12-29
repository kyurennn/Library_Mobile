import 'package:flutter/foundation.dart';
import 'package:library_mobile/core/network/api_exception.dart';
import 'package:library_mobile/core/network/auth_session.dart';
import 'package:library_mobile/data/models/loan_model.dart';
import 'package:library_mobile/data/repositories/loan_repository.dart';
import 'package:library_mobile/data/services/loan_service.dart';

enum LoanMonitorFilter { all, overdue, dueSoon, normal }

enum LoanMonitorKind { overdue, dueSoon, normal }

// State daftar peminjaman aktif untuk halaman pantau petugas dan admin (hanya baca)
class PegawaiLoansViewModel extends ChangeNotifier {
  PegawaiLoansViewModel({
    LoanRepository? repository,
    LoanService? loanService,
    AuthSession? session,
    this.clock = DateTime.now,
  }) : _repository = repository ??
            LoanRepository(loanService: loanService, session: session);

  final LoanRepository _repository;
  final DateTime Function() clock;
  bool _disposed = false;

  List<LoanModel> _loans = const [];
  LoanMonitorFilter _filter = LoanMonitorFilter.all;
  String _query = '';
  bool _isLoading = false;
  bool _hasLoaded = false;
  String? _errorMessage;

  // Dihitung ulang setiap dipakai, karena halaman ini bisa terbuka
  // berhari-hari di meja petugas
  DateTime get today {
    final now = clock();
    return DateTime(now.year, now.month, now.day);
  }

  List<LoanModel> get allActiveLoans => List.unmodifiable(_loans);
  LoanMonitorFilter get filter => _filter;
  String get query => _query;
  bool get isLoading => _isLoading;
  bool get hasLoaded => _hasLoaded;
  String? get errorMessage => _errorMessage;
  bool get isOfflinePreview => _repository.isOfflineMode;

  bool get hasActiveFilter =>
      _filter != LoanMonitorFilter.all || _query.trim().isNotEmpty;

  // Jatuh tempo dalam 3 hari ke depan dianggap mendekati tenggat
  LoanMonitorKind kindOf(LoanModel loan) {
    if (loan.effectiveLateDays(now: today) > 0) {
      return LoanMonitorKind.overdue;
    }
    if (loan.isDueSoon(now: today)) {
      return LoanMonitorKind.dueSoon;
    }
    return LoanMonitorKind.normal;
  }

  String statusLabelOf(LoanModel loan) {
    final late = loan.effectiveLateDays(now: today);
    if (late > 0) return 'Terlambat $late hari';
    final left = loan.daysUntilDue(now: today);
    if (left == 0) return 'Tenggat Hari Ini';
    if (left != null && left > 0 && left <= LoanModel.defaultDueSoonDays) {
      return '$left hari lagi';
    }
    return 'Dipinjam';
  }

  int get totalActiveCount => _loans.length;

  int get overdueCount =>
      _loans.where((l) => kindOf(l) == LoanMonitorKind.overdue).length;

  int get dueSoonCount =>
      _loans.where((l) => kindOf(l) == LoanMonitorKind.dueSoon).length;

  int get normalCount =>
      _loans.where((l) => kindOf(l) == LoanMonitorKind.normal).length;

  int get totalRunningFines => _loans.fold<int>(
        0,
        (sum, loan) => sum + loan.effectiveFine(now: today),
      );

  int countForFilter(LoanMonitorFilter target) {
    switch (target) {
      case LoanMonitorFilter.all:
        return totalActiveCount;
      case LoanMonitorFilter.overdue:
        return overdueCount;
      case LoanMonitorFilter.dueSoon:
        return dueSoonCount;
      case LoanMonitorFilter.normal:
        return normalCount;
    }
  }

  List<LoanModel> get filteredLoans {
    final q = _query.trim().toLowerCase();
    return List.unmodifiable(
      _loans.where((loan) {
        if (_filter != LoanMonitorFilter.all) {
          final kind = kindOf(loan);
          if (_filter == LoanMonitorFilter.overdue &&
              kind != LoanMonitorKind.overdue) {
            return false;
          }
          if (_filter == LoanMonitorFilter.dueSoon &&
              kind != LoanMonitorKind.dueSoon) {
            return false;
          }
          if (_filter == LoanMonitorFilter.normal &&
              kind != LoanMonitorKind.normal) {
            return false;
          }
        }

        if (q.isEmpty) return true;
        final memberName = loan.member?.name.toLowerCase() ?? '';
        final memberUsername = loan.member?.username.toLowerCase() ?? '';
        final memberCode = loan.member?.memberCode?.toLowerCase() ?? '';
        final bookTitle = loan.book?.title.toLowerCase() ?? '';
        final bookAuthor = loan.book?.author.toLowerCase() ?? '';
        final bookShelf = loan.book?.shelf.toLowerCase() ?? '';

        return memberName.contains(q) ||
            memberUsername.contains(q) ||
            memberCode.contains(q) ||
            bookTitle.contains(q) ||
            bookAuthor.contains(q) ||
            bookShelf.contains(q);
      }),
    );
  }

  Future<void> ensureLoaded() async {
    if (_hasLoaded || _isLoading) return;
    await loadLoans();
  }

  Future<void> loadLoans() async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      _loans = await _repository.getActiveLoans(referenceDate: today);
      _hasLoaded = true;
      _errorMessage = null;
    } on ApiException catch (e) {
      _errorMessage = e.message;
    } catch (_) {
      _errorMessage = 'Gagal memuat daftar peminjaman dari server.';
    } finally {
      _isLoading = false;
      // Petugas bisa sudah keluar sebelum server menjawab
      if (!_disposed) notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  void setQuery(String value) {
    if (_query == value) return;
    _query = value;
    notifyListeners();
  }

  void setFilter(LoanMonitorFilter value) {
    if (_filter == value) return;
    _filter = value;
    notifyListeners();
  }

  void resetFilters() {
    if (!hasActiveFilter) return;
    _query = '';
    _filter = LoanMonitorFilter.all;
    notifyListeners();
  }
}
