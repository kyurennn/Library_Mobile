import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:library_mobile/app/config/routes.dart';
import 'package:library_mobile/core/network/api_client.dart';
import 'package:library_mobile/core/network/auth_session.dart';
import 'package:library_mobile/data/dummy/friend_dummy.dart';
import 'package:library_mobile/data/models/book_model.dart';
import 'package:library_mobile/data/models/book_reservation.dart';
import 'package:library_mobile/data/models/friend_model.dart';
import 'package:library_mobile/data/models/loan_model.dart';
import 'package:library_mobile/data/models/sample_model.dart';
import 'package:library_mobile/data/models/user_model.dart';
import 'package:library_mobile/data/repositories/book_repository.dart';
import 'package:library_mobile/data/services/friend_service.dart';
import 'package:library_mobile/data/services/notification_service.dart';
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

  testWidgets('FriendsView handles accept, search, add, and has no QR button', (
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
    expect(find.byIcon(Icons.qr_code_scanner_rounded), findsNothing);

    await tester.enterText(find.byType(TextField), '#103022400305');
    await tester.pumpAndSettle();
    expect(find.text('Nadia Putri'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.person_add_alt_1));
    await tester.pumpAndSettle();
    expect(find.text('Daftar (5)'), findsOneWidget);
  });

  testWidgets('NotificationsView inbox integrates items and mark all read', (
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

    await tester.tap(find.text('Tandai semua'));
    await tester.pumpAndSettle();
    expect(find.text('Semua sudah dibaca'), findsOneWidget);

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

  test('FriendService matches Member 4 API contract', () async {
    AuthSession.instance.setSession(
      accessToken: 'tok-m4',
      user: const UserModel(
        id: 4,
        username: 'rayka',
        name: 'Rayka',
        email: 'rayka@example.org',
        role: 'MEMBER',
      ),
    );
    final calls = <String>[];
    final api = ApiClient(
      client: MockClient((req) async {
        expect(req.headers['Authorization'], 'Bearer tok-m4');
        calls.add('${req.method} ${req.url.path}${req.url.hasQuery ? '?${req.url.query}' : ''}');
        if (req.method == 'GET' && req.url.path == '/api/friends') {
          return http.Response(
            jsonEncode([
              {'id': 2, 'name': 'Budi', 'memberCode': '#101'},
            ]),
            200,
          );
        }
        if (req.method == 'GET' && req.url.path == '/api/friends/requests') {
          return http.Response(
            jsonEncode([
              {
                'id': 9,
                'requester': {'id': 3, 'name': 'Dina', 'memberCode': '#204'},
                'createdAt': '2026-12-28T09:00:00.000Z',
              },
            ]),
            200,
          );
        }
        if (req.method == 'GET' && req.url.path == '/api/friends/search') {
          return http.Response(
            jsonEncode([
              {'id': 5, 'name': 'Nadia', 'memberCode': '#305'},
            ]),
            200,
          );
        }
        if (req.method == 'POST' && req.url.path == '/api/friends/requests') {
          expect(jsonDecode(req.body), {'memberId': 5});
          return http.Response('{}', 201);
        }
        return http.Response('', 204);
      }),
    );

    final service = FriendService(client: api);
    final friends = await service.getFriends();
    final requests = await service.getRequests();
    final search = await service.search('nadia');
    await service.sendRequest(5);
    await service.acceptRequest('9');
    await service.declineRequest('9');
    await service.removeFriend('2');

    expect(friends.single.status, FriendStatus.accepted);
    expect(requests.single.status, FriendStatus.incoming);
    expect(requests.single.name, 'Dina');
    expect(search.single.name, 'Nadia');
    expect(calls, [
      'GET /api/friends',
      'GET /api/friends/requests',
      'GET /api/friends/search?q=nadia',
      'POST /api/friends/requests',
      'PATCH /api/friends/requests/9/accept',
      'PATCH /api/friends/requests/9/decline',
      'DELETE /api/friends/2',
    ]);
  });

  test('NotificationService matches Member 4 inbox API contract', () async {
    AuthSession.instance.setSession(
      accessToken: 'tok-m4',
      user: const UserModel(
        id: 4,
        username: 'rayka',
        name: 'Rayka',
        email: 'rayka@example.org',
        role: 'MEMBER',
      ),
    );
    final calls = <String>[];
    final api = ApiClient(
      client: MockClient((req) async {
        expect(req.headers['Authorization'], 'Bearer tok-m4');
        calls.add('${req.method} ${req.url.path}');
        if (req.method == 'GET' && req.url.path == '/api/notifications') {
          return http.Response(
            jsonEncode([
              {
                'id': 1,
                'type': 'FRIEND_REQUEST',
                'title': 'Dina ingin berteman',
                'message': '#204 mengirim permintaan teman',
                'isRead': false,
                'createdAt': '2026-12-28T09:00:00.000Z',
              },
            ]),
            200,
          );
        }
        return http.Response('', 204);
      }),
    );

    final service = NotificationService(client: api);
    final items = await service.getNotifications();
    await service.markAsRead('1');
    await service.markAllAsRead();

    expect(items.single.title, 'Dina ingin berteman');
    expect(items.single.isRead, isFalse);
    expect(calls, [
      'GET /api/notifications',
      'PATCH /api/notifications/1/read',
      'PATCH /api/notifications/read-all',
    ]);
  });
}
