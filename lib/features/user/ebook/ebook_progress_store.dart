import 'package:shared_preferences/shared_preferences.dart';

// Menyimpan halaman terakhir e-book yang dibaca per buku dan pengguna di perangkat.
class EbookProgressStore {
  const EbookProgressStore();

  static const String _prefix = 'ebook_last_page';

  static String keyFor({required int bookId, int? userId}) =>
      userId == null ? '${_prefix}_b$bookId' : '${_prefix}_u${userId}_b$bookId';

  Future<int> loadPage({required int bookId, int? userId}) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final page = prefs.getInt(keyFor(bookId: bookId, userId: userId));
      return page != null && page >= 1 ? page : 1;
    } catch (_) {
      return 1;
    }
  }

  Future<void> savePage({
    required int bookId,
    required int page,
    int? userId,
  }) async {
    if (page < 1) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(keyFor(bookId: bookId, userId: userId), page);
    } catch (_) {
      // Gagal menyimpan posisi baca tidak boleh mengganggu pembacaan
    }
  }
}
