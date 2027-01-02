import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:library_mobile/app/config/theme.dart';
import 'package:library_mobile/core/network/api_client.dart';
import 'package:library_mobile/core/network/auth_session.dart';
import 'package:library_mobile/data/models/room_model.dart';
import 'package:library_mobile/data/models/user_model.dart';
import 'package:library_mobile/data/services/room_service.dart';
import 'package:library_mobile/features/user/reservation/views/reservation_view.dart';
import 'package:library_mobile/features/user/reservation/widgets/reservation_history_sheet.dart';

http.Response _json(Object body, [int status = 200]) => http.Response(
      jsonEncode(body),
      status,
      headers: const {'content-type': 'application/json; charset=utf-8'},
    );

void _signIn({String role = 'MEMBER'}) {
  AuthSession.instance.setSession(
    accessToken: 'token-member3',
    user: UserModel(
      id: 7,
      username: 'sul',
      name: 'Sul',
      email: 'sul@example.com',
      role: role,
      isActive: true,
    ),
  );
}

void main() {
  tearDown(AuthSession.instance.clear);

  test('canCancelAt mengikuti status PENDING/APPROVED dan waktu mulai sesi WIB', () {
    RoomReservationItem item({
      required String status,
      String date = '2027-01-15',
      String time = '10:00–12:00',
    }) =>
        RoomReservationItem(
          id: 9,
          roomId: 1,
          roomName: 'Ruang Diskusi 3A',
          slotId: 2,
          date: date,
          time: time,
          people: 4,
          purpose: 'Diskusi',
          status: status,
        );

    final beforeStart = DateTime(2027, 1, 15, 9, 59);
    final atStart = DateTime(2027, 1, 15, 10, 0);
    final nextDay = DateTime(2027, 1, 16, 8, 0);

    expect(item(status: 'PENDING').canCancelAt(beforeStart), isTrue);
    expect(item(status: 'APPROVED').canCancelAt(beforeStart), isTrue);
    expect(item(status: 'REJECTED').canCancelAt(beforeStart), isFalse);
    expect(item(status: 'PENDING').canCancelAt(atStart), isFalse);
    expect(item(status: 'APPROVED').canCancelAt(nextDay), isFalse);
    expect(
      item(status: 'PENDING', date: '2027-02-31').canCancelAt(beforeStart),
      isFalse,
    );
  });

  testWidgets(
    'Riwayat menampilkan tombol batalkan hanya untuk sesi mendatang dan memanggil DELETE /api/reservations/:id',
    (tester) async {
      _signIn();
      final deletedPaths = <String>[];
      var availabilityFetches = 0;
      final items = <Map<String, dynamic>>[
        {
          'id': 11,
          'roomId': 1,
          'room': 'Ruang Diskusi 3A',
          'slotId': 2,
          'date': '2027-01-15',
          'time': '10:00–12:00',
          'people': 4,
          'purpose': 'Kerja kelompok',
          'status': 'APPROVED',
        },
        {
          'id': 12,
          'roomId': 2,
          'room': 'Silent Box 1',
          'slotId': 1,
          'date': '2027-01-15',
          'time': '08:00–10:00',
          'people': 1,
          'purpose': 'Sesi sudah lewat',
          'status': 'PENDING',
        },
        {
          'id': 13,
          'roomId': 3,
          'room': 'Podcast Studio',
          'slotId': 3,
          'date': '2027-01-15',
          'time': '13:00–15:00',
          'people': 3,
          'purpose': 'Ditolak petugas',
          'status': 'REJECTED',
        },
      ];

      final client = MockClient((request) async {
        expect(request.headers['Authorization'], 'Bearer token-member3');
        if (request.url.path == '/api/rooms/availability') {
          availabilityFetches++;
          final booked = items.any((e) => e['id'] == 11) ? [2] : <int>[];
          return _json({
            'rooms': [
              {
                'id': 1,
                'code': 'diskusi-3a',
                'name': 'Ruang Diskusi 3A',
                'type': 'MEETING',
                'capacityMin': 2,
                'capacityMax': 6,
                'location': 'Lantai 5',
                'facilities': ['Wi-Fi'],
                'bookedSlotIds': booked,
              },
            ],
            'timeSlots': [
              {'id': 2, 'startTime': '10:00', 'endTime': '12:00'},
            ],
          });
        }
        if (request.url.path == '/api/reservations' &&
            request.method == 'GET') {
          return _json(items);
        }
        if (request.url.path == '/api/reservations/11' &&
            request.method == 'DELETE') {
          deletedPaths.add(request.url.path);
          items.removeWhere((e) => e['id'] == 11);
          return http.Response('', 204);
        }
        return _json({'message': 'Not found'}, 404);
      });

      final service = RoomService(client: ApiClient(client: client));
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: ReservationView(
            roomService: service,
            clock: () => DateTime(2027, 1, 15, 9, 0),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(availabilityFetches, 1);

      await tester.tap(find.text('Riwayat'));
      await tester.pumpAndSettle();

      // Hanya reservasi #11 (APPROVED & belum dimulai) yang punya tombol batalkan
      expect(find.text('Batalkan Reservasi'), findsOneWidget);

      await tester.tap(find.text('Batalkan Reservasi'));
      await tester.pumpAndSettle();
      expect(find.text('Batalkan reservasi?'), findsOneWidget);

      await tester.tap(find.text('Ya, batalkan'));
      await tester.pumpAndSettle();

      expect(deletedPaths, ['/api/reservations/11']);
      expect(find.text('Keperluan: Kerja kelompok'), findsNothing);
      expect(
        find.text('Reservasi Ruang Diskusi 3A berhasil dibatalkan.'),
        findsOneWidget,
      );
      // Ketersediaan ruangan dimuat ulang setelah pembatalan
      expect(availabilityFetches, 2);
    },
  );

  testWidgets(
    'Saat server menolak 409 karena status berubah, pesan tampil dan daftar dimuat ulang',
    (tester) async {
      _signIn();
      var getCount = 0;
      final client = MockClient((request) async {
        if (request.url.path == '/api/reservations' &&
            request.method == 'GET') {
          getCount++;
          return _json([
            {
              'id': 20,
              'roomId': 1,
              'room': 'Ruang Diskusi 3A',
              'slotId': 2,
              'date': '2027-01-15',
              'time': '10:00–12:00',
              'people': 4,
              'purpose': 'Rapat',
              'status': getCount == 1 ? 'PENDING' : 'REJECTED',
            },
          ]);
        }
        if (request.url.path == '/api/reservations/20' &&
            request.method == 'DELETE') {
          return _json(
            {'message': 'Reservasi telah berubah. Muat ulang riwayat.'},
            409,
          );
        }
        return _json({'message': 'Not found'}, 404);
      });

      final service = RoomService(client: ApiClient(client: client));
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: Builder(
            builder: (context) => Scaffold(
              body: ElevatedButton(
                onPressed: () => showReservationHistorySheet(
                  context,
                  roomService: service,
                  clock: () => DateTime(2027, 1, 15, 9, 0),
                ),
                child: const Text('Buka'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Buka'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Batalkan Reservasi'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ya, batalkan'));
      await tester.pumpAndSettle();

      expect(getCount, 2);
      expect(
        find.text('Reservasi telah berubah. Muat ulang riwayat.'),
        findsOneWidget,
      );
      expect(find.text('Ditolak'), findsOneWidget);
      expect(find.text('Batalkan Reservasi'), findsNothing);
    },
  );
}
