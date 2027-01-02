import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:library_mobile/data/models/book_model.dart';
import 'package:library_mobile/data/models/event_model.dart';
import 'package:library_mobile/data/models/room_model.dart';
import 'package:library_mobile/data/models/borrowing_model.dart';
import 'package:library_mobile/data/models/loan_model.dart';
import 'package:library_mobile/data/repositories/book_repository.dart';
import 'package:library_mobile/features/shared/catalog/view_models/catalog_view_model.dart';
import 'package:library_mobile/features/shared/catalog/views/catalog_view.dart';
import 'package:provider/provider.dart';

const covers = {
  'ARW': 'Art of Wars',
  'DTL': 'Di Tanah Lada',
  'MRI': 'Mirai',
  'surrounded': 'Surrounded by idiots',
};

class _CoverRepository extends BookRepository {
  @override
  Future<LibrarySnapshot> fetchLibrarySnapshot() async {
    return LibrarySnapshot(
      categories: const [],
      myLoans: const [],
      books: [
        for (final (index, entry) in covers.entries.indexed)
          BookModel.fromJson({
            'id': index + 1,
            'title': entry.value,
            'cover': {
              'key': entry.key,
              'url': 'https://media.example/${entry.key}.jpg',
            },
          }),
      ],
    );
  }
}

void main() {
  test('Kategori dan gambar ruangan serta acara berasal dari server', () {
    const url = 'https://media.example/foto.png';
    final room = Room.fromApiJson({
      'name': 'Podcast',
      'category': 'Belajar',
      'imageUrl': url,
    }, []);
    expect(room.category, 'Belajar');
    expect(room.imageUrl, url);
    expect(room.imageAsset, isNull);
    expect(EventItem.fromJson({'imageKey': 'news1'}).imageAsset, isNull);
    expect(EventItem.fromJson({'imageUrl': url}).imageUrl, url);
    expect(BookModel.fromJson({'coverUrl': url}).resolvedCover, url);
  });
  test('Pinjaman tanpa detail katalog menggunakan URL dari server', () {
    for (final entry in covers.entries) {
      final path = 'https://media.example/${entry.key}.jpg';
      final loan = LoanModel.fromJson({
        'book': {'title': entry.value, 'coverKey': entry.key, 'coverUrl': path},
        'borrowedAt': '2026-12-24',
        'dueAt': '2026-12-31',
      });
      expect(BorrowingItem.fromLoan(loan, null).coverAsset, path);
    }
  });

  testWidgets('Katalog memuat empat sampul utuh pada layar ponsel', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(382, 820));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      ChangeNotifierProvider(
        create: (_) => CatalogViewModel(repository: _CoverRepository()),
        child: const MaterialApp(home: CatalogView()),
      ),
    );
    await tester.pumpAndSettle();
    for (final entry in covers.entries) {
      final asset = NetworkImage('https://media.example/${entry.key}.jpg');
      final image = find.image(asset).last;
      expect(find.text(entry.value), findsWidgets);
      expect(tester.widget<Image>(image).fit, BoxFit.contain);
    }
  });
}
