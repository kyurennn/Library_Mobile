// Ringkasan dari GET /api/dashboard untuk halaman petugas
class StaffSummary {
  final int pendingReservations;
  final int activeMembers;
  final int totalBooks;

  const StaffSummary({
    required this.pendingReservations,
    required this.activeMembers,
    required this.totalBooks,
  });

  factory StaffSummary.fromJson(Map<String, dynamic> json) {
    final stats = json['stats'] as Map<String, dynamic>;
    int count(String key) => (stats[key] as num).toInt();
    return StaffSummary(
      pendingReservations: count('pendingReservations'),
      activeMembers: count('activeMembers'),
      totalBooks: count('totalBooks'),
    );
  }
}
