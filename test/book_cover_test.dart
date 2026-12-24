import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:library_mobile/data/models/book_model.dart';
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
            'cover': {'key': entry.key, 'url': null},
          }),
      ],
    );
  }
}

void main() {
  test('Pinjaman tanpa detail katalog menggunakan sampul lokal', () {
    for (final entry in covers.entries) {
      final path = 'assets/images/Books/${entry.key}.jpg';
      final loan = LoanModel.fromJson({
        'book': {'title': entry.value, 'coverKey': entry.key},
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
      final asset = AssetImage('assets/images/Books/${entry.key}.jpg');
      final image = find.image(asset).last;
      expect(find.text(entry.value), findsWidgets);
      expect(tester.widget<Image>(image).fit, BoxFit.contain);
      await tester.runAsync(() => precacheImage(asset, tester.element(image)));
      await tester.pumpAndSettle();
      final raw = find.descendant(of: image, matching: find.byType(RawImage));
      expect(tester.widget<RawImage>(raw).image, isNotNull);
    }
  });
}
