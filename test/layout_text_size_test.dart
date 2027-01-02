import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:library_mobile/app/config/routes.dart';
import 'package:library_mobile/app/config/theme.dart';
import 'package:library_mobile/core/network/api_client.dart';
import 'package:library_mobile/core/network/auth_session.dart';
import 'package:library_mobile/data/models/loan_model.dart';
import 'package:library_mobile/data/repositories/book_repository.dart';
import 'package:library_mobile/features/shared/catalog/view_models/catalog_view_model.dart';
import 'package:library_mobile/features/shared/catalog/views/catalog_view.dart';
import 'package:library_mobile/features/shared/catalog/widgets/return_book_sheet.dart';
import 'package:library_mobile/features/user/friends/views/friends_view.dart';
import 'package:library_mobile/features/user/notifications/views/notifications_view.dart';
import 'package:library_mobile/features/user/profile/views/borrowing_list_page.dart';
import 'package:library_mobile/features/user/profile/views/fine_page.dart';
import 'package:library_mobile/features/user/profile/widgets/member_card_tile.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fixtures.dart';

class _Repository extends BookRepository {
  LoanModel _loan(int id, int lateDays, {bool returned = false}) =>
      LoanModel.fromJson({
        'id': id,
        'bookId': id,
        'memberId': 4,
        'borrowedAt': '2026-01-01',
        'durationDays': 7,
        'dueAt': '2026-01-08',
        'returnedAt': returned ? '2026-01-10' : null,
        'status': returned ? 'RETURNED' : 'ACTIVE',
        'lateDays': lateDays,
        'fineAmount': returned ? lateDays * 1000 : 0,
        'fineEstimate': returned ? 0 : lateDays * 1000,
      });

  @override
  Future<LibrarySnapshot> fetchLibrarySnapshot() async => LibrarySnapshot(
        books: testBooks(),
        categories: const [],
        myLoans: [_loan(1, 5), _loan(2, 2, returned: true)],
        rules: testRules,
      );
}

Future<http.Response> _server(http.Request request) async {
  final path = request.url.path;
  Object body = [];
  if (path.endsWith('/friends/requests')) {
    body = [
      {'id': 2, 'name': 'Dina Kartika Maharani', 'status': 'incoming'},
    ];
  } else if (path.endsWith('/friends')) {
    body = [
      {
        'id': 1,
        'name': 'Budi Santoso Wijayakusuma',
        'memberCode': '103022400101',
        'zone': 'Ruang Diskusi · Lantai 2',
        'isOnline': true,
      },
    ];
  } else if (path.endsWith('/notifications')) {
    body = [
      for (final (id, type) in ['DUE_SOON', 'RESERVATION', 'FRIEND'].indexed)
        {
          'id': id + 1,
          'type': type,
          'title': 'Buku Laskar Pelangi harus segera dikembalikan',
          'message': 'Kembalikan ke petugas sebelum jatuh tempo.',
          'isRead': false,
          'createdAt': DateTime.now().toUtc().toIso8601String(),
        },
    ];
  }
  return http.Response(
    jsonEncode(body),
    200,
    headers: {'content-type': 'application/json; charset=utf-8'},
  );
}

// Isi yang meluber otomatis menggagalkan tes, jadi halamannya cukup dibuka
void main() {
  setUpAll(() {
    http.runWithClient(() => ApiClient.instance, () => MockClient(_server));
  });
  setUp(() => SharedPreferences.setMockInitialValues({}));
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
    signIn();
    final vm = CatalogViewModel(repository: _Repository());
    addTearDown(vm.dispose);
    await vm.refresh();
    await tester.pumpWidget(
      ChangeNotifierProvider<CatalogViewModel>.value(
        value: vm,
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
