import 'package:library_mobile/data/models/loan_model.dart';
import 'package:library_mobile/data/services/loan_service.dart';

// Mengambil data peminjaman aktif dari API
class LoanRepository {
  LoanRepository({LoanService? loanService})
      : _loanService = loanService ?? LoanService();

  final LoanService _loanService;

  // Ambil peminjaman aktif lalu urutkan dari jatuh tempo paling dekat
  Future<List<LoanModel>> getActiveLoans() async {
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
}
