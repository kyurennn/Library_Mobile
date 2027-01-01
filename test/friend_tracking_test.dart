import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:library_mobile/core/network/api_client.dart';
import 'package:library_mobile/data/models/friend_model.dart';
import 'package:library_mobile/data/services/friend_service.dart';
import 'package:library_mobile/data/services/location_service.dart';
import 'package:library_mobile/core/network/auth_session.dart';
import 'package:library_mobile/data/models/user_model.dart';
import 'package:library_mobile/features/user/map/widgets/friend_avatar.dart';

void main() {
  setUp(() => AuthSession.instance.setSession(
        accessToken: 'token',
        user: const UserModel(
          id: 1,
          name: 'Acul',
          username: 'acul',
          email: 'acul@t.id',
          role: 'MEMBER',
        ),
      ));
  tearDown(AuthSession.instance.clear);

  ApiClient clientFor(Object body) => ApiClient(
        client: MockClient((_) async => http.Response(
              jsonEncode(body),
              200,
              headers: {'content-type': 'application/json; charset=utf-8'},
            )),
      );

  test('status online, zona, dan foto teman dibaca dari server', () async {
    final friends = await FriendService(
      client: clientFor([
        {
          'id': 10,
          'name': 'Jaki',
          'memberCode': 'LIB-002',
          'status': 'accepted',
          'avatarUrl': 'https://img.test/jaki.jpg',
          'isOnline': true,
          'zone': 'Zona Belajar Mandiri',
        },
        {
          'id': 11,
          'name': 'Rasul',
          'memberCode': 'LIB-003',
          'status': 'accepted',
          'avatarUrl': null,
          'isOnline': false,
          'zone': null,
        },
      ]),
    ).getFriends();

    final [jaki, rasul] = friends;
    expect(jaki.status, FriendStatus.accepted);
    expect(jaki.isOnline, isTrue);
    expect(jaki.zone, 'Zona Belajar Mandiri');
    expect(jaki.toMapFriend().avatarUrl, 'https://img.test/jaki.jpg');
    expect(rasul.isOnline, isFalse);
    expect(rasul.zone, isEmpty);
    expect(rasul.avatarUrl, isNull);
  });

  test('foto teman ikut terbaca di peta, anggota anonim tanpa foto', () async {
    Map<String, Object?> row(String name, bool friend, String? avatar) => {
          'name': name,
          'zone': 'Lobi',
          'isFriend': friend,
          'latitude': -6.97144,
          'longitude': 107.63201,
          'avatarUrl': avatar,
        };
    final people = await LocationService(
      client: clientFor([
        row('Jaki', true, 'https://img.test/jaki.jpg'),
        row('Anonim', false, null),
      ]),
    ).getMap(friendsOnly: false);

    expect(people.first.toMapFriend().avatarUrl, 'https://img.test/jaki.jpg');
    expect(people.last.toMapFriend().avatarUrl, isNull);
  });

  testWidgets('foto yang gagal dimuat diganti inisial nama', (tester) async {
    final friend = FriendModel(
      id: '1',
      name: 'Jaki',
      memberCode: '',
      zone: '',
      avatarUrl: 'https://img.test/hilang.jpg',
      status: FriendStatus.accepted,
    );
    await tester.pumpWidget(
      MaterialApp(home: FriendAvatar(friend: friend.toMapFriend())),
    );
    await tester.pumpAndSettle();
    expect(find.text('J'), findsOneWidget);
  });
}
