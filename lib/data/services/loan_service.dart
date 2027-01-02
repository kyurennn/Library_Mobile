import 'package:library_mobile/data/models/loan_rules.dart';
import 'package:library_mobile/core/constants/api_endpoints.dart';
import 'package:library_mobile/core/network/api_client.dart';
import 'package:library_mobile/data/models/book_reservation.dart';
import 'package:library_mobile/data/models/loan_model.dart';

class LoanService {
  LoanService({ApiClient? client}) : _client = client ?? ApiClient.instance;

  final ApiClient _client;

  Future<LoanRules> getRules() async {
    final data = await _client.get('${ApiEndpoints.loans}/rules');
    if (data is! Map<String, dynamic>) throw const FormatException('Aturan tidak tersedia.');
    return LoanRules.fromJson(data);
  }

  Future<List<LoanModel>> getMyLoans({String? status}) async {
    final data = await _client.get(
      ApiEndpoints.myLoans,
      queryParameters: {'status': status},
    ) as List<dynamic>;
    return data
        .map((e) => LoanModel.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<List<LoanModel>> getAllLoans({String? status}) async {
    final data = await _client.get(
      ApiEndpoints.loans,
      queryParameters: {'status': status},
    ) as List<dynamic>;
    return data
        .map((e) => LoanModel.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<LoanModel> createLoan({
    required int bookId,
    int? durationDays,
    int? memberId,
  }) async {
    final data = await _client.post(
      ApiEndpoints.loans,
      body: {
        'bookId': bookId,
        'durationDays': ?durationDays,
        'memberId': ?memberId,
      },
    ) as Map<String, dynamic>;
    return LoanModel.fromJson(data);
  }

  Future<LoanModel> payFine(int loanId, FinePaymentMethod method) async {
    final data = await _client.patch(
      ApiEndpoints.payFine(loanId),
      body: {'method': method.code},
    );
    return LoanModel.fromJson(data as Map<String, dynamic>);
  }

  Future<LoanModel> extendLoan(int loanId) async {
    final data = await _client.patch(ApiEndpoints.extendLoan(loanId));
    return LoanModel.fromJson(data as Map<String, dynamic>);
  }

  Future<List<BookReservation>> getMyBookReservations() async {
    final data = await _client.get(ApiEndpoints.myBookReservations) as List;
    return data
        .map((row) => BookReservation.fromJson(row as Map<String, dynamic>))
        .toList();
  }

  Future<BookReservation> reserveBook(int bookId) async {
    final data = await _client.post(
      ApiEndpoints.bookReservations,
      body: {'bookId': bookId},
    );
    return BookReservation.fromJson(data as Map<String, dynamic>);
  }

  Future<void> cancelBookReservation(int id) async {
    await _client.delete(ApiEndpoints.cancelBookReservation(id));
  }

  Future<LoanModel> returnLoan(int loanId) async {
    final data = await _client.patch(
      ApiEndpoints.returnLoan(loanId),
    ) as Map<String, dynamic>;
    return LoanModel.fromJson(data);
  }
}
