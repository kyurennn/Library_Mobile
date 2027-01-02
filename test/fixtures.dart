import 'package:library_mobile/core/network/auth_session.dart';
import 'package:library_mobile/data/models/book_model.dart';
import 'package:library_mobile/data/models/loan_rules.dart';
import 'package:library_mobile/data/models/user_model.dart';

// Data buatan yang hanya dipakai oleh tes

const testRules = LoanRules(
  finePerDay: 1000,
  maxActiveLoans: 3,
  durations: [7, 14, 21],
  defaultDuration: 14,
  maxRenewals: 1,
  renewalDays: 7,
  dueSoonDays: 3,
);

// Buku terakhir sengaja habis, untuk menguji reservasi
List<BookModel> testBooks() => [
      _book(1, 'Laskar Pelangi', 'Andrea Hirata', total: 4, available: 3),
      _book(2, 'Bumi Manusia', 'Pramoedya Ananta Toer', total: 3, available: 2),
      _book(13, 'Atomic Habits', 'James Clear', total: 5, available: 4),
      _book(9, 'Art of Wars', 'Sun Tzu', total: 2, available: 0),
    ];

BookModel _book(
  int id,
  String title,
  String author, {
  required int total,
  required int available,
}) =>
    BookModel(
      id: id,
      title: title,
      author: author,
      categoryId: 1,
      categoryName: 'Fiksi & Sastra',
      publishYear: 2005,
      shelf: 'Rak B-12',
      totalCopies: total,
      activeLoans: total - available,
      availableCopies: available,
      status: available > 0 ? 'AVAILABLE' : 'UNAVAILABLE',
    );

void signIn({int id = 4, String role = 'MEMBER', String token = 'token-tes'}) =>
    AuthSession.instance.setSession(
      accessToken: token,
      user: UserModel(
        id: id,
        username: 'kane',
        name: 'Kane',
        email: 'kane@example.org',
        role: role,
        memberCode: role == 'MEMBER' ? '103022400147' : null,
      ),
    );
