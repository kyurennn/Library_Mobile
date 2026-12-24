import 'package:library_mobile/data/models/sample_model.dart';

// Model kategori buku sesuai GET /api/categories di backend NestJS
class CategoryModel {
  final int id;
  final String name;

  const CategoryModel({required this.id, required this.name});

  factory CategoryModel.fromJson(Map<String, dynamic> json) {
    return CategoryModel(
      id: (json['id'] as num?)?.toInt() ?? 0,
      name: json['name'] as String? ?? '',
    );
  }
}

// Model buku sesuai respons toBookView() di backend NestJS (Neon Lib-web)
class BookModel {
  final int id;
  final String title;
  final String author;
  final String? isbn;
  final int categoryId;
  final String categoryName;
  final String? genre;
  final int publishYear;
  final String? publishedAt; // YYYY-MM-DD
  final String shelf;
  final String? locationDetail;
  final String? synopsis;
  final int totalCopies;
  final int activeLoans;
  final int availableCopies;
  final String status; // AVAILABLE | UNAVAILABLE
  final bool inCatalog;
  final bool featured;
  final String coverType; // IMAGE | GRAPHIC
  final String? coverKey;
  final String? coverUrl;

  const BookModel({
    required this.id,
    required this.title,
    required this.author,
    this.isbn,
    required this.categoryId,
    required this.categoryName,
    this.genre,
    required this.publishYear,
    this.publishedAt,
    required this.shelf,
    this.locationDetail,
    this.synopsis,
    required this.totalCopies,
    required this.activeLoans,
    required this.availableCopies,
    required this.status,
    this.inCatalog = true,
    this.featured = false,
    this.coverType = 'IMAGE',
    this.coverKey,
    this.coverUrl,
  });

  bool get isAvailable => status == 'AVAILABLE' && availableCopies > 0;

  String get fullLocation {
    if (locationDetail != null && locationDetail!.trim().isNotEmpty) {
      return '$shelf, ${locationDetail!.trim()}';
    }
    return shelf;
  }

  // Peta coverKey dari backend Athenaeum ke asset lokal Flutter (jika coverUrl kosong)
  static const Map<String, String> _localCoverByKey = {
    'LP': 'assets/images/Books/laskarPelangi.jpg',
    'BM': 'assets/images/Books/Book cover Bumi Manusia.png',
    'N5M': 'assets/images/Books/Book cover (1).png',
    'AH': 'assets/images/Books/Book cover Atomic habtis.png',
    'ARW': 'assets/images/Books/ARW.jpg',
    'DTL': 'assets/images/Books/DTL.jpg',
    'MRI': 'assets/images/Books/MRI.jpg',
    'surrounded': 'assets/images/Books/surrounded.jpg',
  };

  static String? resolveCover(String? key, String? url) {
    final source = url?.trim();
    if (source != null && source.isNotEmpty) return source;
    return _localCoverByKey[key?.trim()];
  }

  String? get resolvedCover => resolveCover(coverKey, coverUrl);

  BookModel copyWith({
    int? id,
    String? title,
    String? author,
    String? isbn,
    int? categoryId,
    String? categoryName,
    String? genre,
    int? publishYear,
    String? publishedAt,
    String? shelf,
    String? locationDetail,
    String? synopsis,
    int? totalCopies,
    int? activeLoans,
    int? availableCopies,
    String? status,
    bool? inCatalog,
    bool? featured,
    String? coverType,
    String? coverKey,
    String? coverUrl,
  }) {
    return BookModel(
      id: id ?? this.id,
      title: title ?? this.title,
      author: author ?? this.author,
      isbn: isbn ?? this.isbn,
      categoryId: categoryId ?? this.categoryId,
      categoryName: categoryName ?? this.categoryName,
      genre: genre ?? this.genre,
      publishYear: publishYear ?? this.publishYear,
      publishedAt: publishedAt ?? this.publishedAt,
      shelf: shelf ?? this.shelf,
      locationDetail: locationDetail ?? this.locationDetail,
      synopsis: synopsis ?? this.synopsis,
      totalCopies: totalCopies ?? this.totalCopies,
      activeLoans: activeLoans ?? this.activeLoans,
      availableCopies: availableCopies ?? this.availableCopies,
      status: status ?? this.status,
      inCatalog: inCatalog ?? this.inCatalog,
      featured: featured ?? this.featured,
      coverType: coverType ?? this.coverType,
      coverKey: coverKey ?? this.coverKey,
      coverUrl: coverUrl ?? this.coverUrl,
    );
  }

  factory BookModel.fromJson(Map<String, dynamic> json) {
    final category = json['category'] as Map<String, dynamic>?;
    final cover = json['cover'] as Map<String, dynamic>?;

    return BookModel(
      id: (json['id'] as num?)?.toInt() ?? 0,
      title: json['title'] as String? ?? '',
      author: json['author'] as String? ?? 'Penulis Tidak Diketahui',
      isbn: json['isbn'] as String?,
      categoryId: (category?['id'] as num?)?.toInt() ?? 0,
      categoryName: category?['name'] as String? ?? 'Umum',
      genre: json['genre'] as String?,
      publishYear: (json['publishYear'] as num?)?.toInt() ?? 2024,
      publishedAt: json['publishedAt'] as String?,
      shelf: json['shelf'] as String? ?? '-',
      locationDetail: json['locationDetail'] as String?,
      synopsis: json['synopsis'] as String?,
      totalCopies: (json['totalCopies'] as num?)?.toInt() ?? 0,
      activeLoans: (json['activeLoans'] as num?)?.toInt() ?? 0,
      availableCopies: (json['availableCopies'] as num?)?.toInt() ?? 0,
      status: json['status'] as String? ?? 'AVAILABLE',
      inCatalog: json['inCatalog'] as bool? ?? true,
      featured: json['featured'] as bool? ?? false,
      coverType: cover?['type'] as String? ?? 'IMAGE',
      coverKey: cover?['key'] as String?,
      coverUrl: cover?['url'] as String?,
    );
  }

  factory BookModel.fromSampleModel(SampleModel sample) {
    final loc = sample.shelfLocation ?? 'Rak Perpustakaan';
    final parts = loc.split(',');
    final shelf = parts.first.trim();
    final detail = parts.length > 1 ? parts.sublist(1).join(',').trim() : null;
    final total = sample.totalCopies > 0 ? sample.totalCopies : 1;
    final available = sample.isAvailable ? sample.availableCopies : 0;

    return BookModel(
      id: sample.id,
      title: sample.title,
      author: sample.author,
      isbn: sample.isbn,
      categoryId: 0,
      categoryName: sample.category,
      genre: sample.category,
      publishYear: sample.publishedYear,
      publishedAt: sample.publishedAt,
      shelf: shelf,
      locationDetail: detail,
      synopsis: sample.description,
      totalCopies: total,
      activeLoans: (total - available).clamp(0, total),
      availableCopies: available,
      status: available > 0 ? 'AVAILABLE' : 'UNAVAILABLE',
      coverUrl: sample.coverUrl,
    );
  }

  // Konversi ke SampleModel agar kompatibel dengan halaman lama yang masih memakai SampleModel
  SampleModel toSampleModel() {
    return SampleModel(
      id: id,
      title: title,
      author: author,
      category: categoryName,
      description: synopsis ?? '',
      coverUrl: resolvedCover,
      publishedYear: publishYear,
      isAvailable: isAvailable,
      borrowCount: activeLoans,
      isbn: isbn,
      totalCopies: totalCopies,
      availableCopies: availableCopies,
      shelfLocation: fullLocation,
      publishedAt: publishedAt,
    );
  }
}

class BookPageResult {
  final List<BookModel> books;
  final int page;
  final int limit;
  final int total;
  final int totalPages;

  const BookPageResult({
    required this.books,
    required this.page,
    required this.limit,
    required this.total,
    required this.totalPages,
  });

  factory BookPageResult.fromJson(Map<String, dynamic> json) {
    final items = (json['data'] as List<dynamic>? ?? const [])
        .map((e) => BookModel.fromJson(e as Map<String, dynamic>))
        .toList();
    final meta = json['meta'] as Map<String, dynamic>? ?? const {};

    return BookPageResult(
      books: items,
      page: (meta['page'] as num?)?.toInt() ?? 1,
      limit: (meta['limit'] as num?)?.toInt() ?? items.length,
      total: (meta['total'] as num?)?.toInt() ?? items.length,
      totalPages: (meta['totalPages'] as num?)?.toInt() ?? 1,
    );
  }
}
