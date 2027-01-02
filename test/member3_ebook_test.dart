import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:library_mobile/app/config/theme.dart';
import 'package:library_mobile/core/network/api_exception.dart';
import 'package:library_mobile/core/network/auth_session.dart';
import 'package:library_mobile/data/models/book_model.dart';
import 'package:library_mobile/data/models/loan_model.dart';
import 'package:library_mobile/data/models/user_model.dart';
import 'package:library_mobile/data/repositories/book_repository.dart';
import 'package:library_mobile/data/services/ebook_service.dart';
import 'package:library_mobile/features/shared/catalog/view_models/catalog_view_model.dart';
import 'package:library_mobile/features/shared/detail/views/detail_view.dart';
import 'package:library_mobile/features/user/ebook/ebook_progress_store.dart';
import 'package:library_mobile/features/user/ebook/views/ebook_reader_view.dart';
import 'package:pdfx/pdfx.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fixtures.dart';

// PNG transparan 1x1 yang valid agar ImageProvider PdfView lulus di widget test.
final Uint8List _oneByOnePng = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNkYAAAAAYAAjCB0C8AAAAASUVORK5CYII=',
);

class _FakePdfPageImage extends PdfPageImage {
  const _FakePdfPageImage({
    required super.id,
    required super.pageNumber,
    required super.bytes,
  }) : super(
          width: 1,
          height: 1,
          format: PdfPageImageFormat.png,
          quality: 100,
        );

  @override
  bool operator ==(Object other) =>
      other is _FakePdfPageImage &&
      other.id == id &&
      other.pageNumber == pageNumber;

  @override
  int get hashCode => Object.hash(id, pageNumber);
}

class _FakePdfPage extends PdfPage {
  _FakePdfPage({
    required super.document,
    required super.pageNumber,
  }) : super(
          id: 'page-$pageNumber',
          width: 100,
          height: 140,
          autoCloseAndroid: false,
        );

  @override
  Future<void> close() async {
    isClosed = true;
  }

  @override
  Future<PdfPageTexture> createTexture() {
    throw UnimplementedError();
  }

  @override
  Future<PdfPageImage?> render({
    required double width,
    required double height,
    PdfPageImageFormat format = PdfPageImageFormat.jpeg,
    String? backgroundColor,
    Rect? cropRect,
    int quality = 100,
    bool forPrint = false,
    bool removeTempFile = true,
  }) async {
    return _FakePdfPageImage(
      id: id,
      pageNumber: pageNumber,
      bytes: _oneByOnePng,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is _FakePdfPage &&
      other.document == document &&
      other.pageNumber == pageNumber;

  @override
  int get hashCode => Object.hash(document, pageNumber);
}

class _FakePdfDocument extends PdfDocument {
  _FakePdfDocument({
    required super.pagesCount,
    super.id = 'fake-doc',
  }) : super(sourceName: 'memory');

  bool closeCalled = false;

  @override
  Future<void> close() async {
    isClosed = true;
    closeCalled = true;
  }

  @override
  Future<PdfPage> getPage(int pageNumber, {bool autoCloseAndroid = false}) async {
    return _FakePdfPage(document: this, pageNumber: pageNumber);
  }
}

class _FakeCatalogRepo extends BookRepository {
  _FakeCatalogRepo(this.books);

  final List<BookModel> books;

  @override
  Future<LibrarySnapshot> fetchLibrarySnapshot() async => LibrarySnapshot(
        books: books,
        categories: const [CategoryModel(id: 1, name: 'Filsafat')],
        myLoans: const <LoanModel>[],
        rules: testRules,
      );

  @override
  Future<BookModel> fetchBookDetail(int bookId) async =>
      books.firstWhere((b) => b.id == bookId);
}

void _signIn({int id = 7}) {
  AuthSession.instance.setSession(
    accessToken: 'token-ebook',
    user: UserModel(
      id: id,
      username: 'sul',
      name: 'Sul',
      email: 'sul@example.com',
      role: 'MEMBER',
      isActive: true,
    ),
  );
}

BookModel _ebookSample({
  int id = 5,
  bool hasEbook = true,
  int availableCopies = 0,
}) =>
    BookModel(
      id: id,
      title: 'The Art of War',
      hasEbook: hasEbook,
      author: 'Sun Tzu',
      categoryId: 1,
      categoryName: 'Filsafat',
      publishYear: 1910,
      shelf: 'Rak B-02',
      totalCopies: 2,
      activeLoans: 2 - availableCopies,
      availableCopies: availableCopies,
      status: availableCopies > 0 ? 'AVAILABLE' : 'UNAVAILABLE',
    );

Future<void> _settlePdf(WidgetTester tester) async {
  // PdfPageImageProvider memakai ImmutableBuffer/decode asinkron di luar fakeAsync.
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 50)),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 350));
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  tearDown(AuthSession.instance.clear);

  test('BookModel.fromJson membaca hasEbook dan default false', () {
    final withEbook = BookModel.fromJson({
      'id': 5,
      'title': 'The Art of War',
      'hasEbook': true,
    });
    final withoutEbook = BookModel.fromJson({
      'id': 6,
      'title': 'Buku Fisik',
    });

    expect(withEbook.hasEbook, isTrue);
    expect(withoutEbook.hasEbook, isFalse);
  });

  test('EbookService mengambil PDF dengan Bearer token dan menolak konten bukan PDF', () async {
    _signIn();
    final pdfBytes = Uint8List.fromList(utf8.encode('%PDF-1.7 test'));
    final client = MockClient((req) async {
      expect(req.method, 'GET');
      expect(req.headers['Authorization'], 'Bearer token-ebook');
      expect(req.headers['Accept'], 'application/pdf');
      if (req.url.path == '/api/books/5/ebook') {
        return http.Response.bytes(
          pdfBytes,
          200,
          headers: const {'content-type': 'application/pdf'},
        );
      }
      if (req.url.path == '/api/books/6/ebook') {
        return http.Response('<html>bukan pdf</html>', 200);
      }
      return http.Response(
        jsonEncode({'message': 'E-book belum tersedia.'}),
        404,
      );
    });

    final service = EbookService(client: client);
    expect(await service.fetchPdf(5), pdfBytes);
    await expectLater(
      service.fetchPdf(6),
      throwsA(isA<ApiException>()),
    );
    await expectLater(
      service.fetchPdf(99),
      throwsA(
        isA<ApiException>().having((e) => e.message, 'message', 'E-book belum tersedia.'),
      ),
    );
  });

  test('EbookProgressStore menyimpan halaman terakhir terpisah per buku dan pengguna', () async {
    const store = EbookProgressStore();
    expect(await store.loadPage(bookId: 5, userId: 7), 1);

    await store.savePage(bookId: 5, page: 4, userId: 7);
    await store.savePage(bookId: 5, page: 9, userId: 8);
    await store.savePage(bookId: 10, page: 2, userId: 7);

    expect(await store.loadPage(bookId: 5, userId: 7), 4);
    expect(await store.loadPage(bookId: 5, userId: 8), 9);
    expect(await store.loadPage(bookId: 10, userId: 7), 2);
  });

  testWidgets(
    'EbookReaderView memulihkan halaman terakhir, pindah halaman, menyimpan posisi, dan tanpa tombol unduh',
    (tester) async {
      _signIn(id: 7);
      const store = EbookProgressStore();
      await store.savePage(bookId: 5, page: 3, userId: 7);

      final fakeDoc = _FakePdfDocument(pagesCount: 5);
      final client = MockClient((req) async {
        expect(req.url.path, '/api/books/5/ebook');
        return http.Response.bytes(
          Uint8List.fromList(utf8.encode('%PDF-1.7')),
          200,
        );
      });

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: EbookReaderView(
            book: _ebookSample(),
            ebookService: EbookService(client: client),
            progressStore: store,
            openDocument: (_) async => fakeDoc,
          ),
        ),
      );
      await _settlePdf(tester);

      // Memulihkan halaman terakhir yang tersimpan (3 dari 5)
      expect(find.text('3 / 5'), findsOneWidget);
      expect(find.text('Halaman 3 dari 5'), findsOneWidget);

      // Tidak ada fitur unduh (hanya baca)
      expect(find.textContaining('Download'), findsNothing);
      expect(find.textContaining('Unduh'), findsNothing);
      expect(find.byIcon(Icons.download), findsNothing);
      expect(find.byIcon(Icons.download_rounded), findsNothing);

      // Pindah ke halaman berikutnya
      await tester.tap(find.byTooltip('Halaman berikutnya'));
      await _settlePdf(tester);
      expect(find.text('Halaman 4 dari 5'), findsOneWidget);
      expect(await store.loadPage(bookId: 5, userId: 7), 4);

      // Pindah ke halaman sebelumnya
      await tester.tap(find.byTooltip('Halaman sebelumnya'));
      await _settlePdf(tester);
      expect(find.text('Halaman 3 dari 5'), findsOneWidget);
      expect(await store.loadPage(bookId: 5, userId: 7), 3);

      // Lompat langsung ke halaman 5 lewat dialog
      await tester.tap(find.text('Halaman 3 dari 5'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
      await tester.enterText(find.byType(TextField), '5');
      await tester.tap(find.text('Buka'));
      await _settlePdf(tester);
      expect(find.text('Halaman 5 dari 5'), findsOneWidget);
      expect(await store.loadPage(bookId: 5, userId: 7), 5);

      // Tutup halaman: dokumen dibersihkan
      await tester.pumpWidget(const SizedBox.shrink());
      expect(fakeDoc.closeCalled, isTrue);
    },
  );

  testWidgets(
    'EbookReaderView menampilkan error dan bisa coba lagi lalu menyesuaikan halaman tersimpan yang melebihi batas',
    (tester) async {
      _signIn(id: 7);
      const store = EbookProgressStore();
      await store.savePage(bookId: 5, page: 99, userId: 7);

      var attempts = 0;
      final client = MockClient((req) async {
        attempts++;
        if (attempts == 1) {
          return http.Response(
            jsonEncode({'message': 'Server PDF belum merespons.'}),
            504,
          );
        }
        return http.Response.bytes(
          Uint8List.fromList(utf8.encode('%PDF-1.7')),
          200,
        );
      });

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: EbookReaderView(
            book: _ebookSample(),
            ebookService: EbookService(client: client),
            progressStore: store,
            openDocument: (_) async => _FakePdfDocument(pagesCount: 4),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Server PDF belum merespons.'), findsOneWidget);
      await tester.tap(find.text('Coba Lagi'));
      await _settlePdf(tester);

      expect(attempts, 2);
      expect(find.text('Halaman 4 dari 4'), findsOneWidget);
      expect(await store.loadPage(bookId: 5, userId: 7), 4);
    },
  );

  testWidgets(
    'DetailView menampilkan tombol Baca E-book walau stok 0, tanpa tombol unduh, dan membuka reader',
    (tester) async {
      _signIn();
      final ebookBook = _ebookSample(id: 5, hasEbook: true, availableCopies: 0);
      final physicalOnly = _ebookSample(id: 6, hasEbook: false, availableCopies: 2);
      final vm = CatalogViewModel(
        repository: _FakeCatalogRepo([ebookBook, physicalOnly]),
      );
      addTearDown(vm.dispose);
      await vm.refresh();

      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: vm,
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            home: DetailView(
              bookModel: ebookBook,
              ebookReaderBuilder: (book) => Scaffold(
                body: Center(child: Text('Reader:${book.title}')),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Baca E-book'), findsOneWidget);
      expect(find.textContaining('Download'), findsNothing);
      expect(find.textContaining('Unduh'), findsNothing);

      await tester.ensureVisible(find.text('Baca E-book'));
      await tester.tap(find.text('Baca E-book'));
      await tester.pumpAndSettle();
      expect(find.text('Reader:The Art of War'), findsOneWidget);

      // Buku tanpa e-book tidak menampilkan tombol Baca E-book
      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: vm,
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            home: DetailView(bookModel: physicalOnly),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Baca E-book'), findsNothing);
    },
  );
}
