// Daftar alamat endpoint API backend
class ApiEndpoints {
  ApiEndpoints._();

  // Default mengarah ke server Render; bisa diganti lewat:
  // flutter run --dart-define=API_BASE_URL=http://10.0.2.2:3000/api
  static const String baseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'https://library-web-an5n.onrender.com/api',
  );

  static const String login = '$baseUrl/auth/login';
  static const String register = '$baseUrl/auth/register';
  static const String me = '$baseUrl/auth/me';
  static const String changePassword = '$baseUrl/auth/password';

  static const String books = '$baseUrl/books';
  static String bookDetail(int id) => '$baseUrl/books/$id';
  static const String categories = '$baseUrl/categories';
  static const String events = '$baseUrl/events';
  static String eventDetail(int id) => '$baseUrl/events/$id';
  static const String libraryInfo = '$baseUrl/library/info';
  static const String rooms = '$baseUrl/rooms';
  static const String roomAvailability = '$rooms/availability';

  static const String loans = '$baseUrl/loans';
  static const String myLoans = '$baseUrl/loans/mine';
  static String returnLoan(int id) => '$baseUrl/loans/$id/return';

  static String payFine(int id) => '$baseUrl/loans/$id/pay-fine';
  static String confirmFine(int id) => '$loans/$id/confirm-fine';
  static String extendLoan(int id) => '$baseUrl/loans/$id/extend';
  static const String loanRules = '$loans/rules';

  static const String bookReservations = '$baseUrl/book-reservations';
  static const String myBookReservations = '$bookReservations/mine';
  static String cancelBookReservation(int id) => '$bookReservations/$id';

  static const String reservations = '$baseUrl/reservations';
  static String approveReservation(int id) => '$reservations/$id/approve';
  static String rejectReservation(int id) => '$reservations/$id/reject';
  static const String dashboard = '$baseUrl/dashboard';
  static const String savedBooks = '$baseUrl/saved-books';
  static const String friends = '$baseUrl/friends';
  static const String friendRequests = '$friends/requests';
  static const String friendSearch = '$friends/search';
  static String acceptFriendRequest(String id) => '$friendRequests/$id/accept';
  static String declineFriendRequest(String id) =>
      '$friendRequests/$id/decline';
  static String removeFriend(String id) => '$friends/$id';

  static const String notifications = '$baseUrl/notifications';
  static String readNotification(String id) => '$notifications/$id/read';
  static const String readAllNotifications = '$notifications/read-all';

  static const String locationZones = '$baseUrl/locations/zones';
  static const String myLocation = '$baseUrl/locations/me';
  static const String locationMap = '$baseUrl/locations/map';

  static const String presence = '$baseUrl/presence';

  // Disepakati lebih dulu, tetapi belum ada di server
  static const String myAvatar = '$me/avatar';
  static String bookEbook(int id) => '$books/$id/ebook';
  static String cancelReservation(int id) => '$reservations/$id';
}
