import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:library_mobile/app/config/routes.dart';
import 'package:library_mobile/core/network/api_client.dart';
import 'package:library_mobile/core/network/auth_session.dart';
import 'package:library_mobile/data/models/friend_model.dart';
import 'package:library_mobile/data/models/loan_model.dart';
import 'package:library_mobile/data/models/user_model.dart';
import 'package:library_mobile/data/repositories/book_repository.dart';
import 'package:library_mobile/data/repositories/member_library.dart';
import 'package:library_mobile/data/services/friend_service.dart';
import 'package:library_mobile/data/services/notification_service.dart';
import 'package:library_mobile/features/shared/catalog/view_models/catalog_view_model.dart';
import 'package:library_mobile/features/user/friends/views/friends_view.dart';
import 'package:library_mobile/features/user/home/views/home_view.dart';
import 'package:library_mobile/features/user/notifications/views/notifications_view.dart';
import 'package:library_mobile/features/user/profile/views/profile_page.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fixtures.dart';

class _StubRepository extends BookRepository {
  final books = testBooks();
  final List<LoanModel> loans;

  _StubRepository({this.loans = const []});

  @override
  Future<LibrarySnapshot> fetchLibrarySnapshot() async {
    return LibrarySnapshot(
      books: books,
      categories: const [],
      myLoans: loans,
      rules: testRules,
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
  // MemberLibrary memakai ApiClient.instance, jadi server tiruannya dipasang di sana
  late MockClientHandler server;
  setUpAll(() {
    http.runWithClient(
      () => ApiClient.instance,
      () => MockClient((request) => server(request)),
    );
  });

  tearDown(() => AuthSession.instance.clear());
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    server = (_) async => http.Response('[]', 200);
  });

  void signInMember() {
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
  }

  http.Response friendRequestInbox() => http.Response(
        jsonEncode([
          {
            'id': 1,
            'type': 'FRIEND_REQUEST',
            'title': 'Dina ingin berteman',
            'message': '#204 mengirim permintaan teman',
            'isRead': false,
            'createdAt': DateTime.now().toUtc().toIso8601String(),
          },
        ]),
        200,
      );

  testWidgets('FriendsView handles accept, search, add, and has no QR button', (
    tester,
  ) async {
    final vm = CatalogViewModel(repository: _StubRepository());
    await vm.ensureLoaded();
    signInMember();
    final friends = [
      {'id': 1, 'name': 'Budi Santoso'},
    ];
    final requests = [
      {'id': 2, 'name': 'Dina Kartika'},
      {'id': 3, 'name': 'Fajar Nugroho'},
    ];
    int? requestedId;
    server = (request) async {
      final path = request.url.path;
      Object body = [];
      if (path.endsWith('/accept')) {
        friends.add(requests.removeAt(0));
      } else if (path.endsWith('/friends/search')) {
        body = [
          {'id': 9, 'name': 'Nadia Putri', 'memberCode': '103022400305'},
        ];
      } else if (path.endsWith('/friends/requests')) {
        if (request.method == 'POST') {
          requestedId = (jsonDecode(request.body) as Map)['memberId'] as int;
        }
        body = requests;
      } else if (path.endsWith('/friends')) {
        body = friends;
      }
      return http.Response(jsonEncode(body), 200);
    };

    await tester.pumpWidget(_wrapApp(vm, const FriendsView()));
    await tester.pumpAndSettle();

    expect(find.text('Budi Santoso'), findsOneWidget);

    await tester.tap(find.text('Permintaan (2)'));
    await tester.pumpAndSettle();
    expect(find.text('Dina Kartika'), findsOneWidget);

    await tester.tap(find.text('Terima').first);
    await tester.pumpAndSettle();
    expect(find.text('Daftar (2)'), findsOneWidget);
    expect(find.text('Permintaan (1)'), findsOneWidget);

    await tester.tap(find.text('Tambah'));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.qr_code_scanner_rounded), findsNothing);

    await tester.enterText(find.byType(TextField), '#103022400305');
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
    expect(find.text('Nadia Putri'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.person_add_alt_1));
    await tester.pumpAndSettle();
    expect(requestedId, 9);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
  });

  Map<String, dynamic> row(int id, String type, String key, String title) => {
        'id': id,
        'type': type,
        'key': key,
        'title': title,
        'message': 'Pesan $id',
        'isRead': false,
        'createdAt': DateTime.now().toUtc().toIso8601String(),
      };

  testWidgets('Semua pengingat tampil dari server dan bisa ditandai dibaca', (
    tester,
  ) async {
    signInMember();
    final requests = <String>[];
    server = (request) async {
      requests.add('${request.method} ${request.url.path}');
      if (request.method != 'GET') return http.Response('', 204);
      if (request.url.path != '/api/notifications') {
        return http.Response('[]', 200);
      }
      return http.Response(
        jsonEncode([
          row(1, 'LOAN_DUE', 'loan-due:1:2027-01-05', 'Laskar Pelangi'),
          row(2, 'RESERVATION', 'book-ready:2', 'Bumi Manusia'),
          row(3, 'RESERVATION', 'room-approved:3', 'Reservasi disetujui'),
          row(4, 'FRIEND_REQUEST', 'friend-request:4', 'Dina ingin berteman'),
        ]),
        200,
      );
    };
    final vm = CatalogViewModel(repository: _StubRepository());
    await vm.ensureLoaded();
    tester.view.physicalSize = const Size(430, 1600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_wrapApp(vm, const NotificationsView()));
    await tester.pumpAndSettle();

    for (final label in [
      'JATUH TEMPO',
      'RESERVASI',
      'RUANGAN',
      'PERMINTAAN TEMAN',
      'Hari Ini',
      '4 belum dibaca',
    ]) {
      expect(find.text(label), findsOneWidget, reason: label);
    }

    // Kabar ruangan membuka riwayat reservasi ruangan, bukan antrean buku
    await tester.tap(find.text('Reservasi disetujui'));
    await tester.pumpAndSettle();
    expect(requests, contains('PATCH /api/notifications/3/read'));
    expect(requests, contains('GET /api/reservations'));
    Navigator.of(tester.element(find.byType(BottomSheet))).pop();
    await tester.pumpAndSettle();
    expect(find.text('3 belum dibaca'), findsOneWidget);

    await tester.tap(find.text('Tandai semua'));
    await tester.pumpAndSettle();
    expect(find.text('Semua sudah dibaca'), findsOneWidget);
    expect(requests, contains('PATCH /api/notifications/read-all'));

    await tester.tap(find.text('Dina ingin berteman'));
    await tester.pumpAndSettle();
    expect(find.byType(FriendsView), findsOneWidget);
  });

  testWidgets('HP tidak membuat pengingat sendiri dari data pinjaman', (
    tester,
  ) async {
    final book = testBooks().first;
    signInMember();
    final vm = CatalogViewModel(
      repository: _StubRepository(
        loans: [
          LoanModel.fromJson({
            'id': 1,
            'bookId': book.id,
            'borrowedAt': '2026-12-01',
            'dueAt': DateTime.now().toIso8601String(),
            'status': 'ACTIVE',
          }),
        ],
      ),
    );
    await vm.ensureLoaded();
    await tester.pumpWidget(_wrapApp(vm, const NotificationsView()));
    await tester.pumpAndSettle();
    expect(find.text('Belum ada pesan inbox'), findsOneWidget);
  });

  testWidgets('Inbox yang gagal dimuat bisa dicoba lagi', (tester) async {
    signInMember();
    server = (_) async => http.Response('{"message":"Server sibuk"}', 500);
    final vm = CatalogViewModel(repository: _StubRepository());
    await tester.pumpWidget(_wrapApp(vm, const NotificationsView()));
    await tester.pumpAndSettle();
    expect(find.text('Inbox notifikasi gagal dimuat.'), findsOneWidget);

    server = (_) async => friendRequestInbox();
    await tester.tap(find.text('Coba lagi'));
    await tester.pumpAndSettle();
    expect(find.text('Inbox notifikasi gagal dimuat.'), findsNothing);
    expect(find.text('PERMINTAAN TEMAN'), findsOneWidget);
  });

  test('Notifikasi terbaca tidak dikembalikan oleh jawaban server yang telat', () async {
    signInMember();
    final library = MemberLibrary.instance;
    server = (_) async => friendRequestInbox();
    await library.loadNotifications();
    expect(library.unreadNotificationCount, 1);

    final lateAnswer = Completer<http.Response>();
    server = (request) async =>
        request.method == 'GET' ? lateAnswer.future : http.Response('', 204);
    final reload = library.loadNotifications();
    await library.markNotificationRead('1');
    lateAnswer.complete(friendRequestInbox());
    await reload;
    expect(library.unreadNotificationCount, 0);
  });

  testWidgets('HomeView bell opens NotificationsView', (tester) async {
    final vm = CatalogViewModel(repository: _StubRepository());
    await vm.ensureLoaded();
    signInMember();

    await tester.pumpWidget(_wrapApp(vm, const HomeView()));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Notifikasi'));
    await tester.pumpAndSettle();
    expect(find.byType(NotificationsView), findsOneWidget);
  });

  testWidgets('ProfilePage Teman menu opens FriendsView', (tester) async {
    final vm = CatalogViewModel(repository: _StubRepository());
    await vm.ensureLoaded();
    signInMember();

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
