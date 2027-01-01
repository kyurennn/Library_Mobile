class LoanRules {
  final int finePerDay;
  final int maxActiveLoans;
  final List<int> durations;
  final int defaultDuration;
  final int maxRenewals;
  final int renewalDays;
  final int dueSoonDays;

  const LoanRules({
    required this.finePerDay,
    required this.maxActiveLoans,
    required this.durations,
    required this.defaultDuration,
    required this.maxRenewals,
    required this.renewalDays,
    required this.dueSoonDays,
  });

  // Data simulasi untuk sesi offline dan fixture pengujian.
  static const offline = LoanRules(
    finePerDay: 1000,
    maxActiveLoans: 3,
    durations: [7, 14, 21],
    defaultDuration: 14,
    maxRenewals: 1,
    renewalDays: 7,
    dueSoonDays: 3,
  );

  // Dipakai juga oleh halaman denda dan pengingat yang memakai getter statis.
  static LoanRules? active;

  factory LoanRules.fromJson(Map<String, dynamic> data) {
    int field(String key, {int min = 0}) {
      final value = data[key];
      if (value is! int || value < min) {
        throw FormatException('Aturan tidak valid: $key');
      }
      return value;
    }

    final days = data['durations'];
    final duration = field('defaultDuration', min: 1);
    if (days is! List ||
        days.any((n) => n is! int || n < 1) ||
        !days.contains(duration)) {
      throw const FormatException('Pilihan lama peminjaman tidak valid.');
    }
    return LoanRules(
      finePerDay: field('finePerDay'),
      maxActiveLoans: field('maxActiveLoans', min: 1),
      durations: List<int>.unmodifiable(days.toSet()),
      defaultDuration: duration,
      maxRenewals: field('maxRenewals'),
      renewalDays: field('renewalDays', min: 1),
      dueSoonDays: field('dueSoonDays'),
    );
  }
}
