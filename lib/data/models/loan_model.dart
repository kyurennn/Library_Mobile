import 'package:library_mobile/data/models/server_image_url.dart';

import 'package:library_mobile/data/models/loan_rules.dart';

class LoanBookSummary {
  final int id;
  final String title;
  final String author;
  final String shelf;
  final String? coverType;
  final String? coverKey;
  final String? coverUrl;

  const LoanBookSummary({
    required this.id,
    required this.title,
    required this.author,
    required this.shelf,
    this.coverType,
    this.coverKey,
    this.coverUrl,
  });

  String? get resolvedCover => serverImageUrl(coverUrl);

  factory LoanBookSummary.fromJson(Map<String, dynamic> json) {
    return LoanBookSummary(
      id: (json['id'] as num?)?.toInt() ?? 0,
      title: json['title'] as String? ?? '',
      author: json['author'] as String? ?? '',
      shelf: json['shelf'] as String? ?? '',
      coverType: json['coverType'] as String?,
      coverKey: json['coverKey'] as String?,
      coverUrl: json['coverUrl'] as String?,
    );
  }
}

class LoanMemberSummary {
  final int id;
  final String name;
  final String username;
  final String? memberCode;

  const LoanMemberSummary({
    required this.id,
    required this.name,
    required this.username,
    this.memberCode,
  });

  factory LoanMemberSummary.fromJson(Map<String, dynamic> json) {
    return LoanMemberSummary(
      id: (json['id'] as num?)?.toInt() ?? 0,
      name: json['name'] as String? ?? '',
      username: json['username'] as String? ?? '',
      memberCode: json['memberCode'] as String?,
    );
  }
}

enum FinePaymentMethod {
  qris('QRIS', 'QRIS'),
  va('VA', 'Virtual Account'),
  loket('LOKET', 'Bayar di Loket');

  const FinePaymentMethod(this.code, this.label);
  final String code;
  final String label;

  static FinePaymentMethod? parse(Object? raw) =>
      values.where((item) => item.code == raw).firstOrNull;
}

class LoanModel {
  final int id;
  final int bookId;
  final int memberId;
  final int? handledById;
  final LoanBookSummary? book;
  final LoanMemberSummary? member;
  final String borrowedAt; // YYYY-MM-DD
  final int durationDays;
  final String dueAt; // YYYY-MM-DD
  final String? returnedAt;
  final String status; // ACTIVE | RETURNED
  final int lateDays;
  final int fineAmount;
  final int fineEstimate;
  final DateTime? finePaidAt;
  final FinePaymentMethod? finePaymentMethod;
  final DateTime? fineSubmittedAt;
  final FinePaymentMethod? fineSubmittedMethod;
  final int renewalCount;
  final bool hasOtherReservation;

  const LoanModel({
    required this.id,
    required this.bookId,
    required this.memberId,
    this.handledById,
    this.book,
    this.member,
    required this.borrowedAt,
    required this.durationDays,
    required this.dueAt,
    this.returnedAt,
    required this.status,
    required this.lateDays,
    required this.fineAmount,
    required this.fineEstimate,
    this.finePaidAt,
    this.finePaymentMethod,
    this.fineSubmittedAt,
    this.fineSubmittedMethod,
    this.renewalCount = 0,
    this.hasOtherReservation = false,
  });

  bool get isActive => status == 'ACTIVE';
  bool get isFineSubmitted => fineSubmittedAt != null && finePaidAt == null;
  bool get isOverdue => isActive && effectiveLateDays() > 0;

  // Nol selama aturan dari server belum termuat
  static int get defaultDueSoonDays => LoanRules.active?.dueSoonDays ?? 0;
  static int get defaultFinePerDay => LoanRules.active?.finePerDay ?? 0;

  DateTime? get borrowedDate => _parseDateOnly(borrowedAt);
  DateTime? get dueDate => _parseDateOnly(dueAt);

  // Sisa hari sampai jatuh tempo; angka negatif berarti sudah lewat tenggat
  int? daysUntilDue({DateTime? now}) {
    final due = dueDate;
    if (due == null) return null;
    final ref = now ?? DateTime.now();
    final today = DateTime(ref.year, ref.month, ref.day);
    return due.difference(today).inDays;
  }

  // Pakai lateDays dari server jika ada, jika belum hitung dari tanggal dueAt
  int effectiveLateDays({DateTime? now}) {
    if (!isActive || lateDays > 0) return lateDays;
    final left = daysUntilDue(now: now);
    if (left != null && left < 0) return -left;
    return 0;
  }

  int effectiveFine({DateTime? now, int? finePerDay}) {
    if (finePaidAt != null) return 0;
    if (fineEstimate > 0) return fineEstimate;
    if (fineAmount > 0) return fineAmount;
    return effectiveLateDays(now: now) * (finePerDay ?? defaultFinePerDay);
  }

  bool isDueSoon({DateTime? now, int? dueSoonDays}) {
    if (!isActive || effectiveLateDays(now: now) > 0) return false;
    final left = daysUntilDue(now: now);
    return left != null && left >= 0 && left <= (dueSoonDays ?? defaultDueSoonDays);
  }

  static DateTime? _parseDateOnly(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return null;
    final parts = trimmed.split('T').first.split('-');
    if (parts.length != 3) return null;
    final y = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    final d = int.tryParse(parts[2]);
    if (y == null || m == null || d == null) return null;
    return DateTime(y, m, d);
  }

  factory LoanModel.fromJson(Map<String, dynamic> json) {
    return LoanModel(
      finePaidAt: DateTime.tryParse(json['finePaidAt'] as String? ?? '')?.toLocal(),
      finePaymentMethod: FinePaymentMethod.parse(json['finePaymentMethod']),
      fineSubmittedAt:
          DateTime.tryParse(json['fineSubmittedAt'] as String? ?? '')?.toLocal(),
      fineSubmittedMethod: FinePaymentMethod.parse(json['fineSubmittedMethod']),
      renewalCount: (json['renewalCount'] as num?)?.toInt() ?? 0,
      hasOtherReservation: json['hasOtherReservation'] == true,
      id: (json['id'] as num?)?.toInt() ?? 0,
      bookId: (json['bookId'] as num?)?.toInt() ?? 0,
      memberId: (json['memberId'] as num?)?.toInt() ?? 0,
      handledById: (json['handledById'] as num?)?.toInt(),
      book: json['book'] is Map<String, dynamic>
          ? LoanBookSummary.fromJson(json['book'] as Map<String, dynamic>)
          : null,
      member: json['member'] is Map<String, dynamic>
          ? LoanMemberSummary.fromJson(json['member'] as Map<String, dynamic>)
          : null,
      borrowedAt: json['borrowedAt'] as String? ?? '',
      durationDays: (json['durationDays'] as num?)?.toInt() ?? 0,
      dueAt: json['dueAt'] as String? ?? '',
      returnedAt: json['returnedAt'] as String?,
      status: json['status'] as String? ?? 'ACTIVE',
      lateDays: (json['lateDays'] as num?)?.toInt() ?? 0,
      fineAmount: (json['fineAmount'] as num?)?.toInt() ?? 0,
      fineEstimate: (json['fineEstimate'] as num?)?.toInt() ?? 0,
    );
  }
}
