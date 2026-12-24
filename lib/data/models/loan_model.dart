import 'package:library_mobile/data/models/book_model.dart';

// Model peminjaman buku sesuai respons toLoanView() di backend NestJS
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

  String? get resolvedCover => BookModel.resolveCover(coverKey, coverUrl);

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
    this.renewalCount = 0,
    this.hasOtherReservation = false,
  });

  bool get isActive => status == 'ACTIVE';
  bool get isOverdue => isActive && lateDays > 0;

  factory LoanModel.fromJson(Map<String, dynamic> json) {
    return LoanModel(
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
      durationDays: (json['durationDays'] as num?)?.toInt() ?? 14,
      dueAt: json['dueAt'] as String? ?? '',
      returnedAt: json['returnedAt'] as String?,
      status: json['status'] as String? ?? 'ACTIVE',
      lateDays: (json['lateDays'] as num?)?.toInt() ?? 0,
      fineAmount: (json['fineAmount'] as num?)?.toInt() ?? 0,
      fineEstimate: (json['fineEstimate'] as num?)?.toInt() ?? 0,
    );
  }
}
