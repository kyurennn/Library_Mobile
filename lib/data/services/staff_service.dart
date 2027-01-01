import 'package:library_mobile/core/constants/api_endpoints.dart';
import 'package:library_mobile/core/network/api_client.dart';
import 'package:library_mobile/data/models/loan_model.dart';
import 'package:library_mobile/data/models/loan_rules.dart';
import 'package:library_mobile/data/models/room_model.dart';
import 'package:library_mobile/data/models/staff_summary.dart';

// Akses API khusus petugas dan admin
class StaffService {
  StaffService({ApiClient? client}) : _client = client ?? ApiClient.instance;

  final ApiClient _client;

  // refresh melewati cache 30 detik di server, supaya angkanya langsung berubah
  // setelah petugas memproses sesuatu
  Future<StaffSummary> getSummary() async {
    final data = await _client.get(
      ApiEndpoints.dashboard,
      queryParameters: {'refresh': 'true'},
    );
    return StaffSummary.fromJson(data as Map<String, dynamic>);
  }

  Future<LoanRules> getLoanRules() async {
    final data = await _client.get(ApiEndpoints.loanRules);
    return LoanRules.fromJson(data as Map<String, dynamic>);
  }

  Future<List<RoomReservationItem>> getReservations(String status) async {
    final data = await _client.get(
      ApiEndpoints.reservations,
      queryParameters: {'status': status},
    ) as List<dynamic>;
    return [
      for (final row in data.cast<Map<String, dynamic>>())
        RoomReservationItem.fromJson(row),
    ];
  }

  Future<void> reviewReservation(int id, {required bool approve}) async {
    await _client.patch(
      approve
          ? ApiEndpoints.approveReservation(id)
          : ApiEndpoints.rejectReservation(id),
    );
  }

  // Denda yang sudah diajukan anggota, yang paling lama menunggu di atas
  Future<List<LoanModel>> getSubmittedFines() async {
    final data = await _client.get(
      ApiEndpoints.loans,
      queryParameters: {'status': 'RETURNED'},
    ) as List<dynamic>;
    return [
      for (final row in data.cast<Map<String, dynamic>>())
        LoanModel.fromJson(row),
    ].where((loan) => loan.isFineSubmitted).toList()
      ..sort((a, b) => a.fineSubmittedAt!.compareTo(b.fineSubmittedAt!));
  }

  Future<void> confirmFine(int loanId) async {
    await _client.patch(ApiEndpoints.confirmFine(loanId));
  }
}
