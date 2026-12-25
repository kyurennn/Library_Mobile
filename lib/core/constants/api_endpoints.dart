// Konfigurasi endpoint REST API backend Athenaeum (NestJS + Prisma + Neon Lib-web)
class ApiEndpoints {
  ApiEndpoints._();

  // Default ke backend Render (terhubung ke Neon project Lib-web).
  // Bisa di-override saat menjalankan aplikasi dengan:
  //   flutter run --dart-define=API_BASE_URL=http://10.0.2.2:3000/api
  static const String baseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'https://library-web-an5n.onrender.com/api',
  );

  // Health check
  static const String health = '$baseUrl/health';

  // Autentikasi & profil
  static const String login = '$baseUrl/auth/login';
  static const String register = '$baseUrl/auth/register';
  static const String me = '$baseUrl/auth/me';
  static const String changePassword = '$baseUrl/auth/password';

  // Katalog, kategori, acara, statistik & ruangan
  static const String books = '$baseUrl/books';
  static String bookDetail(int id) => '$baseUrl/books/$id';
  static const String categories = '$baseUrl/categories';
  static const String events = '$baseUrl/events';
  static const String libraryStats = '$baseUrl/library/stats';
  static const String rooms = '$baseUrl/rooms';

  // Transaksi peminjaman
  static const String loans = '$baseUrl/loans';
  static const String myLoans = '$baseUrl/loans/mine';
  static String returnLoan(int id) => '$baseUrl/loans/$id/return';

  static String extendLoan(int id) => '$baseUrl/loans/$id/extend';

  static const String bookReservations = '$baseUrl/book-reservations';
  static const String myBookReservations = '$bookReservations/mine';
  static String cancelBookReservation(int id) => '$bookReservations/$id';

  // Reservasi ruangan & anggota
  static const String reservations = '$baseUrl/reservations';
  static const String members = '$baseUrl/members';
}
