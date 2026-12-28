import 'package:library_mobile/core/network/auth_session.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:library_mobile/app/config/routes.dart';
import 'package:library_mobile/data/dummy/friend_dummy.dart';
import 'package:library_mobile/data/models/book_model.dart';
import 'package:library_mobile/data/models/book_reservation.dart';
import 'package:library_mobile/data/models/loan_model.dart';
import 'package:library_mobile/data/models/sample_model.dart';
import 'package:library_mobile/data/repositories/book_repository.dart';
import 'package:library_mobile/features/shared/catalog/view_models/catalog_view_model.dart';
import 'package:library_mobile/features/user/friends/views/friends_view.dart';
import 'package:library_mobile/features/user/home/views/home_view.dart';
import 'package:library_mobile/features/user/notifications/views/notifications_view.dart';
import 'package:library_mobile/features/user/profile/views/profile_page.dart';
import 'package:provider/provider.dart';

class _StubRepository extends BookRepository {
  final books = SampleModel.sampleList.map(BookModel.fromSampleModel).toList();
  final List<LoanModel> loans;
  final List<BookReservation> reservations;

  _StubRepository({this.loans = const [], this.reservations = const []});

  @override
  Future<LibrarySnapshot> fetchLibrarySnapshot() async {
    return LibrarySnapshot(
      books: books,
      categories: const [],
      myLoans: loans,
      reservations: reservations,
    );
  }
}

Widget _wrapApp(CatalogViewModel vm, Widget home) {
  return ChangeNotifierProvider<CatalogViewModel>.value(
    value: vm,
    child: MaterialApp(home: home, onGenerateRoute: AppRoutes.onGenerateRoute),
  );
}

void main() {
  tearDown(() => AuthSession.instance.clear());
  setUp(() {
    FriendDummy.reset();
    NotificationsView.resetReadState();
  });

  testWidgets('FriendsView handles accept, remove, search, and QR add', (
    tester,
  ) async {
    final vm = CatalogViewModel(repository: _StubRepository());
    await vm.ensureLoaded();
    AuthSession.instance.startOffline();

    await tester.pumpWidget(_wrapApp(vm, const FriendsView()));
    await tester.pumpAndSettle();

    expect(find.text('Budi Santoso'), findsOneWidget);

    await tester.tap(find.text('Permintaan (2)'));
    await tester.pumpAndSettle();
    expect(find.text('Dina Kartika'), findsOneWidget);

    await tester.tap(find.text('Terima').first);
    await tester.pumpAndSettle();
    expect(find.text('Daftar (4)'), findsOneWidget);

    await tester.tap(find.text('Tambah'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '#103022400305');
    await tester.pumpAndSettle();
    expect(find.text('Nadia Putri'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.qr_code_scanner_rounded));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, '#103022400312');
    await tester.tap(find.text('Tambahkan'));
    await tester.pumpAndSettle();
    expect(find.text('Daftar (5)'), findsOneWidget);
  });

  testWidgets('NotificationsView integrates loans, reservations, and requests', (
    tester,
  ) async {
    final now = DateTime.now();
    final sampleBook = BookModel.fromSampleModel(SampleModel.sampleList.first);
    final repo = _StubRepository(
      loans: [
        LoanModel.fromJson({
          'id': 11,
          'bookId': sampleBook.id,
          'borrowedAt': now.subtract(const Duration(days: 6)).toIso8601String(),
          'dueAt': now.add(const Duration(days: 1)).toIso8601String(),
          'status': 'ACTIVE',
          'renewalCount': 0,
        }),
      ],
      reservations: [
        BookReservation(
          id: 22,
          position: 1,
          memberId: 1,
          createdAt: now,
          book: sampleBook,
        ),
      ],
    );
    final vm = CatalogViewModel(repository: repo);
    await vm.ensureLoaded();
    AuthSession.instance.startOffline();

    await tester.pumpWidget(_wrapApp(vm, const NotificationsView()));
    await tester.pumpAndSettle();

    expect(find.text('Notifikasi'), findsOneWidget);
    expect(find.text('JATUH TEMPO'), findsOneWidget);
    expect(find.text('RESERVASI'), findsOneWidget);
    expect(find.text('PERMINTAAN TEMAN'), findsWidgets);
    expect(find.text('Hari Ini'), findsOneWidget);
    expect(find.text('4 belum dibaca'), findsOneWidget);

    await tester.tap(find.text('Dina Kartika ingin berteman'));
    await tester.pumpAndSettle();
    expect(find.byType(FriendsView), findsOneWidget);
  });

  testWidgets('HomeView bell opens NotificationsView', (tester) async {
    final vm = CatalogViewModel(repository: _StubRepository());
    await vm.ensureLoaded();
    AuthSession.instance.startOffline();

    await tester.pumpWidget(_wrapApp(vm, const HomeView()));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Notifikasi'));
    await tester.pumpAndSettle();
    expect(find.byType(NotificationsView), findsOneWidget);
  });

  testWidgets('ProfilePage Teman menu opens FriendsView', (tester) async {
    final vm = CatalogViewModel(repository: _StubRepository());
    await vm.ensureLoaded();
    AuthSession.instance.startOffline();

    await tester.pumpWidget(_wrapApp(vm, const ProfilePage()));
    await tester.pumpAndSettle();

    final temanFinder = find.text('Teman');
    await tester.ensureVisible(temanFinder);
    await tester.tap(temanFinder);
    await tester.pumpAndSettle();
    expect(find.byType(FriendsView), findsOneWidget);
  });
}
