import 'package:library_mobile/core/constants/api_endpoints.dart';
import 'package:library_mobile/core/network/api_client.dart';
import 'package:library_mobile/data/models/book_model.dart';

// Layanan katalog, kategori, detail buku, dan cek kesehatan server (Neon Lib-web)
class BookService {
  BookService({ApiClient? client}) : _client = client ?? ApiClient.instance;

  final ApiClient _client;

  Future<bool> checkHealth() async {
    final data = await _client.get(ApiEndpoints.health, requireAuth: false);
    if (data is Map<String, dynamic>) {
      return data['status'] == 'ok' && data['database'] == 'up';
    }
    return false;
  }

  Future<BookPageResult> getBooks({
    String? search,
    int? categoryId,
    bool? featured,
    String sort = 'title', // title | newest | year
    int page = 1,
    int limit = 50,
  }) async {
    final data = await _client.get(
      ApiEndpoints.books,
      queryParameters: {
        'search': search?.trim(),
        'categoryId': categoryId?.toString(),
        'featured': featured == true ? 'true' : null,
        'sort': sort,
        'page': page.toString(),
        'limit': limit.toString(),
      },
    ) as Map<String, dynamic>;

    return BookPageResult.fromJson(data);
  }

  Future<BookModel> getBookDetail(int id) async {
    final data = await _client.get(ApiEndpoints.bookDetail(id))
        as Map<String, dynamic>;
    return BookModel.fromJson(data);
  }

  Future<List<CategoryModel>> getCategories() async {
    final data = await _client.get(ApiEndpoints.categories) as List<dynamic>;
    return data
        .map((e) => CategoryModel.fromJson(e as Map<String, dynamic>))
        .toList();
  }
}
