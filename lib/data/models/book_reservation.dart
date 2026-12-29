import 'package:library_mobile/data/models/book_model.dart';

class BookReservation {
  final int id;
  final int position;
  final BookModel book;
  final int memberId;
  final DateTime createdAt;

  const BookReservation({
    required this.id,
    required this.position,
    required this.book,
    required this.memberId,
    required this.createdAt,
  });

  // Setiap eksemplar yang kembali bisa diambil sesuai urutan antrean.
  bool canBorrow(BookModel current) =>
      current.id == book.id &&
      current.isAvailable &&
      position <= current.availableCopies;

  factory BookReservation.fromJson(Map<String, dynamic> json) {
    return BookReservation(
      id: json['id'] as int,
      position: json['position'] as int,
      memberId: json['memberId'] as int,
      createdAt: DateTime.parse(json['createdAt'] as String).toLocal(),
      book: BookModel.fromJson(json['book'] as Map<String, dynamic>),
    );
  }
}
