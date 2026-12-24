// Model data koleksi buku perpustakaan (kompatibel lintas halaman & mendukung FR-02/03/04)
class SampleModel {
  final int id;
  final String title;
  final String author;
  final String category;
  final String description;
  final String? coverUrl;
  final double rating;
  final int publishedYear;
  final bool isAvailable;
  final int borrowCount;
  final String? isbn;
  final int totalCopies;
  final int availableCopies;
  final String? shelfLocation;
  final String? publishedAt;

  const SampleModel({
    required this.id,
    required this.title,
    required this.author,
    required this.category,
    required this.description,
    this.coverUrl,
    this.rating = 0.0,
    this.publishedYear = 2024,
    this.isAvailable = true,
    this.borrowCount = 0,
    this.isbn,
    this.totalCopies = 1,
    this.availableCopies = 1,
    this.shelfLocation,
    this.publishedAt,
  });

  // Konversi dari data JSON API (mendukung format legacy & toBookView NestJS)
  factory SampleModel.fromJson(Map<String, dynamic> json) {
    final categoryField = json['category'];
    final categoryName = categoryField is Map<String, dynamic>
        ? (categoryField['name'] as String? ?? 'Umum')
        : (categoryField as String? ?? 'Umum');

    final coverField = json['cover'];
    final coverUrl = json['cover_url'] as String? ??
        (coverField is Map<String, dynamic>
            ? coverField['url'] as String?
            : null);

    final totalCopies = (json['totalCopies'] as num?)?.toInt() ??
        (json['total_copies'] as num?)?.toInt() ??
        1;
    final availableCopies = (json['availableCopies'] as num?)?.toInt() ??
        (json['available_copies'] as num?)?.toInt() ??
        ((json['is_available'] as bool? ?? true) ? totalCopies : 0);

    final shelf = json['shelf'] as String?;
    final locationDetail = json['locationDetail'] as String?;
    final combinedLocation = json['shelf_location'] as String? ??
        (shelf != null && locationDetail != null && locationDetail.isNotEmpty
            ? '$shelf, $locationDetail'
            : shelf);

    return SampleModel(
      id: (json['id'] as num?)?.toInt() ?? 0,
      title: json['title'] as String? ?? '',
      author: json['author'] as String? ?? 'Penulis Tidak Diketahui',
      category: categoryName,
      description:
          json['description'] as String? ?? json['synopsis'] as String? ?? '',
      coverUrl: coverUrl,
      rating: (json['rating'] as num?)?.toDouble() ?? 0.0,
      publishedYear: (json['publishYear'] as num?)?.toInt() ??
          (json['published_year'] as num?)?.toInt() ??
          2024,
      isAvailable: availableCopies > 0 &&
          (json['status'] as String? ?? 'AVAILABLE') == 'AVAILABLE',
      borrowCount: (json['activeLoans'] as num?)?.toInt() ??
          (json['borrow_count'] as num?)?.toInt() ??
          0,
      isbn: json['isbn'] as String?,
      totalCopies: totalCopies,
      availableCopies: availableCopies,
      shelfLocation: combinedLocation,
      publishedAt: json['publishedAt'] as String?,
    );
  }

  // Konversi objek ke Map JSON
  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'title': title,
      'author': author,
      'category': category,
      'description': description,
      'cover_url': coverUrl,
      'rating': rating,
      'published_year': publishedYear,
      'is_available': isAvailable,
      'borrow_count': borrowCount,
      'isbn': isbn,
      'total_copies': totalCopies,
      'available_copies': availableCopies,
      'shelf_location': shelfLocation,
      'published_at': publishedAt,
    };
  }

  // Salin objek dengan beberapa atribut baru
  SampleModel copyWith({
    int? id,
    String? title,
    String? author,
    String? category,
    String? description,
    String? coverUrl,
    double? rating,
    int? publishedYear,
    bool? isAvailable,
    int? borrowCount,
    String? isbn,
    int? totalCopies,
    int? availableCopies,
    String? shelfLocation,
    String? publishedAt,
  }) {
    return SampleModel(
      id: id ?? this.id,
      title: title ?? this.title,
      author: author ?? this.author,
      category: category ?? this.category,
      description: description ?? this.description,
      coverUrl: coverUrl ?? this.coverUrl,
      rating: rating ?? this.rating,
      publishedYear: publishedYear ?? this.publishedYear,
      isAvailable: isAvailable ?? this.isAvailable,
      borrowCount: borrowCount ?? this.borrowCount,
      isbn: isbn ?? this.isbn,
      totalCopies: totalCopies ?? this.totalCopies,
      availableCopies: availableCopies ?? this.availableCopies,
      shelfLocation: shelfLocation ?? this.shelfLocation,
      publishedAt: publishedAt ?? this.publishedAt,
    );
  }

  // Data tiruan untuk pengujian UI & fallback lokal
  static List<SampleModel> get sampleList => const [
        SampleModel(
          id: 1,
          title: 'Laskar Pelangi',
          author: 'Andrea Hirata',
          category: 'Fiksi & Sastra',
          isbn: '978-979-3062-79-2',
          description:
              'Kisah inspiratif tentang sepuluh anak di Belitung yang berjuang menuntut ilmu di tengah keterbatasan fasilitas sekolah.',
          coverUrl: 'assets/images/Books/laskarPelangi.jpg',
          rating: 4.9,
          publishedYear: 2005,
          isAvailable: true,
          borrowCount: 310,
          totalCopies: 4,
          availableCopies: 3,
          shelfLocation: 'Rak B-12, Lantai 2 (Fiksi Indonesia)',
        ),
        SampleModel(
          id: 2,
          title: 'Bumi Manusia',
          author: 'Pramoedya Ananta Toer',
          category: 'Fiksi & Sastra',
          isbn: '978-979-9731-23-4',
          description:
              'Mahakarya sastra Indonesia yang mengisahkan perjuangan Minke di era kolonial Hindia Belanda dengan latar sosial-politik yang kuat.',
          coverUrl: 'assets/images/Books/Book cover Bumi Manusia.png',
          rating: 4.9,
          publishedYear: 1980,
          isAvailable: true,
          borrowCount: 230,
          totalCopies: 3,
          availableCopies: 2,
          shelfLocation: 'Rak B-08, Lantai 2 (Sastra Klasik)',
        ),
        SampleModel(
          id: 11,
          title: 'Negeri 5 Menara',
          author: 'A. Fuadi',
          category: 'Fiksi & Sastra',
          isbn: '978-979-22-4861-6',
          description:
              'Kisah persahabatan enam santri di Pondok Madani dengan kekuatan mantra Man Jadda Wajada.',
          coverUrl: 'assets/images/Books/Book cover (1).png',
          rating: 4.8,
          publishedYear: 2009,
          isAvailable: true,
          borrowCount: 285,
          totalCopies: 3,
          availableCopies: 2,
          shelfLocation: 'Rak B-14, Lantai 2 (Fiksi Indonesia)',
        ),
        SampleModel(
          id: 13,
          title: 'Atomic Habits',
          author: 'James Clear',
          category: 'Self Help',
          isbn: '978-0-7352-1129-2',
          description:
              'Perubahan kecil yang memberikan hasil luar biasa dalam membangun kebiasaan baik dan mematahkan kebiasaan buruk.',
          coverUrl: 'assets/images/Books/Book cover Atomic habtis.png',
          rating: 4.8,
          publishedYear: 2018,
          isAvailable: true,
          borrowCount: 275,
          totalCopies: 5,
          availableCopies: 4,
          shelfLocation: 'Rak D-02, Lantai 2 (Pengembangan Diri)',
        ),
        SampleModel(
          id: 9,
          title: 'Art of Wars',
          author: 'Sun Tzu',
          category: 'Filosofi & Refleksi',
          isbn: '978-1-59030-225-5',
          description:
              'Risalah klasik tentang strategi, kepemimpinan, dan pengambilan keputusan bijak dalam menghadapi tantangan.',
          coverUrl: 'assets/images/Books/ARW.jpg',
          rating: 4.7,
          publishedYear: 2005,
          isAvailable: false,
          borrowCount: 195,
          totalCopies: 2,
          availableCopies: 0,
          shelfLocation: 'Rak C-04, Lantai 2 (Filosofi)',
        ),
      ];
}
