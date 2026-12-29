import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:library_mobile/app/config/routes.dart';
import 'package:library_mobile/app/config/theme.dart';
import 'package:library_mobile/core/network/auth_session.dart';
import 'package:library_mobile/features/shared/catalog/view_models/catalog_view_model.dart';
import 'package:library_mobile/features/shared/catalog/views/catalog_view.dart';
import 'package:library_mobile/features/shared/catalog/widgets/return_book_sheet.dart';
import 'package:library_mobile/features/user/friends/views/friends_view.dart';
import 'package:library_mobile/features/user/notifications/views/notifications_view.dart';
import 'package:library_mobile/features/user/profile/views/borrowing_list_page.dart';
import 'package:library_mobile/features/user/profile/views/fine_page.dart';
import 'package:library_mobile/features/user/profile/widgets/member_card_tile.dart';
import 'package:provider/provider.dart';

// Isi yang meluber otomatis menggagalkan tes, jadi halamannya cukup dibuka
void main() {
  tearDown(() => AuthSession.instance.clear());

  Future<void> open(
    WidgetTester tester,
    Widget page, {
    Size size = const Size(360, 740),
    double textScale = 1,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    AuthSession.instance.startOffline();
    await tester.pumpWidget(
      ChangeNotifierProvider<CatalogViewModel>(
        create: (_) => CatalogViewModel()..enterOfflineMode(),
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          home: page,
          onGenerateRoute: AppRoutes.onGenerateRoute,
          builder: (context, child) => MediaQuery.withClampedTextScaling(
            minScaleFactor: textScale,
            maxScaleFactor: textScale,
            child: child!,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  final pages = <String, Widget Function()>{
    'Jelajahi': () => const CatalogView(),
    'Notifikasi': () => const NotificationsView(),
    'Teman': () => const FriendsView(),
    'Daftar Peminjaman': () => const BorrowingListPage(),
    'Denda': () => const FinePage(),
  };
  for (final MapEntry(key: name, value: build) in pages.entries) {
    testWidgets('$name muat saat teks HP dibesarkan', (tester) async {
      await open(tester, build(), textScale: 2);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('Tombol urutan di Jelajahi ada di sisi kanan', (tester) async {
    await open(tester, const CatalogView(), size: const Size(600, 800));
    final sortButton = find.byType(PopupMenuButton<String>);
    expect(tester.getRect(sortButton).right, 600 - 16);
  });

  testWidgets('QR kartu anggota muat saat HP dimiringkan', (tester) async {
    await open(
      tester,
      const Scaffold(body: SingleChildScrollView(child: MemberCardTile())),
      size: const Size(740, 360),
    );
    await tester.tap(find.byType(MemberCardTile));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Tutup'));
    await tester.tap(find.text('Tutup'));
    await tester.pumpAndSettle();
    expect(find.text('Tutup'), findsNothing);
  });

  testWidgets('Sheet pengembalian bisa dipakai dengan teks besar', (tester) async {
    await open(
      tester,
      Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () => showReturnBookSheet(context),
            child: const Text('Buka'),
          ),
        ),
      ),
      textScale: 2,
    );
    await tester.tap(find.text('Buka'));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Kembalikan').last);
    await tester.tap(find.text('Kembalikan').last);
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);
  });
}
