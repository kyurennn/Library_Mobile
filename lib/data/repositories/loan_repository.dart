import 'package:library_mobile/core/network/auth_session.dart';
import 'package:library_mobile/data/models/loan_model.dart';
import 'package:library_mobile/data/services/loan_service.dart';

// Mengambil data peminjaman aktif dari API atau data contoh saat mode offline
class LoanRepository {
  LoanRepository({
    LoanService? loanService,
    AuthSession? session,
  })  : _loanService = loanService ?? LoanService(),
        _session = session ?? AuthSession.instance;

  final LoanService _loanService;
  final AuthSession _session;

  bool get isOfflineMode => _session.isOffline;

  // Ambil peminjaman aktif lalu urutkan dari jatuh tempo paling dekat
  Future<List<LoanModel>> getActiveLoans({DateTime? referenceDate}) async {
    final today = _dateOnly(referenceDate ?? DateTime.now());

    if (_session.isOffline) {
      return _sortByDueDate(_buildOfflineSamples(today));
    }

    final fetched = await _loanService.getAllLoans(status: 'ACTIVE');
    final activeOnly = fetched.where((loan) => loan.isActive).toList();
    return _sortByDueDate(activeOnly);
  }

  List<LoanModel> _sortByDueDate(List<LoanModel> list) {
    final sorted = List<LoanModel>.from(list);
    sorted.sort((a, b) {
      final da = a.dueDate;
      final db = b.dueDate;
      if (da != null && db != null) {
        final cmp = da.compareTo(db);
        if (cmp != 0) return cmp;
      }
      return a.id.compareTo(b.id);
    });
    return sorted;
  }

  static DateTime _dateOnly(DateTime dt) => DateTime(dt.year, dt.month, dt.day);

  static String _iso(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';

  // Data contoh saat mode offline aktif
  static List<LoanModel> _buildOfflineSamples(DateTime ref) {
    return [
      LoanModel(
        id: 1,
        bookId: 1,
        memberId: 11,
        book: const LoanBookSummary(
          id: 1,
          title: 'Laskar Pelangi',
          author: 'Andrea Hirata',
          shelf: 'Rak B-09',
          coverKey: 'LP',
        ),
        member: const LoanMemberSummary(
          id: 11,
          name: 'Kane Fukukitaru',
          username: 'Kane Fukukitaru',
          memberCode: 'LIB-2026-0142',
        ),
        borrowedAt: _iso(ref.subtract(const Duration(days: 19))),
        durationDays: 14,
        dueAt: _iso(ref.subtract(const Duration(days: 5))),
        status: 'ACTIVE',
        lateDays: 5,
        fineAmount: 0,
        fineEstimate: 5000,
      ),
      LoanModel(
        id: 2,
        bookId: 2,
        memberId: 12,
        book: const LoanBookSummary(
          id: 2,
          title: 'Atomic Habits',
          author: 'James Clear',
          shelf: 'Rak A-04',
          coverKey: 'AH',
        ),
        member: const LoanMemberSummary(
          id: 12,
          name: 'Raka Pratama',
          username: 'rakapratama',
          memberCode: 'LIB-2026-0155',
        ),
        borrowedAt: _iso(ref.subtract(const Duration(days: 16))),
        durationDays: 14,
        dueAt: _iso(ref.subtract(const Duration(days: 2))),
        status: 'ACTIVE',
        lateDays: 2,
        fineAmount: 0,
        fineEstimate: 2000,
      ),
      LoanModel(
        id: 3,
        bookId: 3,
        memberId: 13,
        book: const LoanBookSummary(
          id: 3,
          title: 'Bumi Manusia',
          author: 'Pramoedya Ananta Toer',
          shelf: 'Rak B-03',
          coverKey: 'BM',
        ),
        member: const LoanMemberSummary(
          id: 13,
          name: 'Siti Aisyah',
          username: 'sitiaisyah',
          memberCode: 'LIB-2026-0168',
        ),
        borrowedAt: _iso(ref.subtract(const Duration(days: 12))),
        durationDays: 14,
        dueAt: _iso(ref.add(const Duration(days: 2))),
        status: 'ACTIVE',
        lateDays: 0,
        fineAmount: 0,
        fineEstimate: 0,
      ),
      LoanModel(
        id: 4,
        bookId: 4,
        memberId: 14,
        book: const LoanBookSummary(
          id: 4,
          title: 'Clean Code',
          author: 'Robert C. Martin',
          shelf: 'Rak C-11',
          coverKey: 'CL',
        ),
        member: const LoanMemberSummary(
          id: 14,
          name: 'Dimas Wijaya',
          username: 'dimaswijaya',
          memberCode: 'LIB-2026-0171',
        ),
        borrowedAt: _iso(ref.subtract(const Duration(days: 4))),
        durationDays: 14,
        dueAt: _iso(ref.add(const Duration(days: 10))),
        status: 'ACTIVE',
        lateDays: 0,
        fineAmount: 0,
        fineEstimate: 0,
      ),
    ];
  }
}
