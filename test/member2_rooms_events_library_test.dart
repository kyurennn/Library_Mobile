import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:library_mobile/app/config/theme.dart';
import 'package:library_mobile/core/network/api_client.dart';
import 'package:library_mobile/core/network/auth_session.dart';
import 'package:library_mobile/data/models/event_model.dart';
import 'package:library_mobile/data/models/user_model.dart';
import 'package:library_mobile/data/services/event_service.dart';
import 'package:library_mobile/data/services/library_service.dart';
import 'package:library_mobile/data/services/room_service.dart';
import 'package:library_mobile/features/user/events/views/event_detail_view.dart';
import 'package:library_mobile/features/user/events/views/events_view.dart';
import 'package:library_mobile/features/user/profile/views/library_location_detail_view.dart';
import 'package:library_mobile/features/user/reservation/views/reservation_view.dart';
import 'package:library_mobile/features/user/rooms/views/rooms_view.dart';

http.Response _jsonResponse(Object body, [int statusCode = 200]) {
  return http.Response(
    jsonEncode(body),
    statusCode,
    headers: const {'content-type': 'application/json; charset=utf-8'},
  );
}

void main() {
  const memberUser = UserModel(
    id: 8,
    username: 'Kane Fukukitaru',
    name: 'Kane Fukukitaru',
    email: 'kane@email.com',
    role: 'MEMBER',
    memberCode: 'LIB-2026-0142',
  );

  // Data ringkas yang diteruskan halaman daftar ke halaman detail
  const listEvent = EventItem(
    id: 7,
    month: 'NOV',
    day: '12',
    category: 'LOKAKARYA',
    title: 'Workshop Riset',
    locationAndTime: '12 NOV • 10:00 WIB',
    paragraphs: ['Isi lama.'],
  );

  void signInMember() {
    AuthSession.instance.setSession(
      accessToken: 'jwt-member-token',
      user: memberUser,
    );
  }

  tearDown(() => AuthSession.instance.clear());

  group('Services Member 2 (Rooms, Events, LibraryInfo)', () {
    test('RoomService memetakan ruangan, slot terisi, riwayat, dan POST reservasi', () async {
      signInMember();
      Map<String, dynamic>? postedBody;

      final mockClient = MockClient((request) async {
        expect(request.headers['authorization'], 'Bearer jwt-member-token');

        if (request.url.path.endsWith('/api/rooms/availability')) {
          expect(request.url.queryParameters['date'], '2027-01-15');
          return _jsonResponse({
            'date': '2027-01-15',
            'rooms': [
              {
                'id': 1,
                'code': 'meeting-a',
                'name': 'Ruangan Meeting A',
                'type': 'MEETING',
                'capacityMin': 4,
                'capacityMax': 8,
                'location': 'Lantai 3 · Sayap Barat',
                'facilities': ['Proyektor', 'Whiteboard'],
                'bookedSlotIds': [2],
              },
            ],
            'timeSlots': [
              {'id': 1, 'startTime': '08:00', 'endTime': '10:00', 'label': '08:00–10:00'},
              {'id': 2, 'startTime': '10:00', 'endTime': '12:00', 'label': '10:00–12:00'},
            ],
          });
        }

        if (request.url.path.endsWith('/api/reservations') &&
            request.method == 'POST') {
          postedBody = jsonDecode(request.body) as Map<String, dynamic>;
          return _jsonResponse({
            'id': 21,
            'roomId': 1,
            'room': 'Ruangan Meeting A',
            'slotId': 1,
            'date': '2027-01-15',
            'time': '08:00–10:00',
            'people': 5,
            'purpose': 'Diskusi kelompok',
            'note': 'Butuh proyektor',
            'status': 'PENDING',
          }, 201);
        }

        if (request.url.path.endsWith('/api/reservations') &&
            request.method == 'GET') {
          return _jsonResponse([
            {
              'id': 21,
              'roomId': 1,
              'room': 'Ruangan Meeting A',
              'slotId': 1,
              'date': '2027-01-15',
              'time': '08:00–10:00',
              'people': 5,
              'purpose': 'Diskusi kelompok',
              'status': 'APPROVED',
            },
          ]);
        }

        return http.Response('Not found', 404);
      });

      final service = RoomService(client: ApiClient(client: mockClient));
      final rooms = await service.getRooms(date: DateTime(2027, 1, 15));
      expect(rooms, hasLength(1));
      expect(rooms.first.apiId, 1);
      expect(rooms.first.sessions[0].isAvailable, isTrue);
      expect(rooms.first.sessions[1].isAvailable, isFalse);

      final created = await service.createReservation(
        roomId: 1,
        slotId: 1,
        date: DateTime(2027, 1, 15),
        people: 5,
        purpose: 'Diskusi kelompok',
        note: 'Butuh proyektor',
      );
      expect(postedBody, {
        'roomId': 1,
        'slotId': 1,
        'date': '2027-01-15',
        'people': 5,
        'purpose': 'Diskusi kelompok',
        'note': 'Butuh proyektor',
      });
      expect(created.id, 21);
      expect(created.statusLabel, 'Menunggu');

      final history = await service.getMyReservations();
      expect(history, hasLength(1));
      expect(history.first.statusLabel, 'Disetujui');
    });

    test('EventService & LibraryService memetakan respons JSON backend', () async {
      signInMember();
      final mockClient = MockClient((request) async {
        if (request.url.path.endsWith('/api/events')) {
          return _jsonResponse([
            {
              'id': 1,
              'tag': 'BEDAH SASTRA',
              'badge': 'Hybrid',
              'title': 'Menulis Nasional Cerpen',
              'description': 'Telaah kritis manuskrip sastra klasik.',
              'dateLabel': '24 OKT • 14:00 WIB',
              'meta': '18 Kuota Tersisa',
              'imageKey': 'news1',
            },
          ]);
        }
        if (request.url.path.endsWith('/api/library/info')) {
          return _jsonResponse({
            'name': 'Open Library Telkom University',
            'subtitle': 'Gedung Manterawu Lantai 5',
            'code': '3204122D00000002',
            'category': 'Perpustakaan Pusat',
            'address': 'Jl. Telekomunikasi No. 1, Bandung',
            'shortAddress': 'Gedung Manterawu Lt. 5',
            'openingHours': 'Senin – Jumat • 08.00 – 19.30 WIB',
            'phone': '+62 22 7566 456',
            'email': 'library@telkomuniversity.ac.id',
            'facilities': ['Ruang Baca', 'Wi-Fi'],
            'about': 'Perpustakaan pusat Telkom University.',
            'latitude': -6.97144,
            'longitude': 107.63201,
            'radiusMeters': 50,
          });
        }
        return http.Response('Not found', 404);
      });

      final api = ApiClient(client: mockClient);
      final events = await EventService(client: api).getEvents();
      expect(events, hasLength(1));
      expect(events.first.day, '24');
      expect(events.first.month, 'OKT');
      expect(events.first.category, 'BEDAH SASTRA');
      expect(events.first.paragraphs, ['Telaah kritis manuskrip sastra klasik.']);

      final info = await LibraryService(client: api).getLibraryInfo();
      expect(info.name, 'Open Library Telkom University');
      expect(info.radiusMeters, 50);
    });
  });

  group('Widget integrasi API Member 2', () {
    testWidgets('RoomsView & EventsView memuat data dari API saat online', (tester) async {
      signInMember();
      final mockClient = MockClient((request) async {
        if (request.url.path.endsWith('/api/rooms')) {
          return _jsonResponse({
            'rooms': [
              {
                'id': 3,
                'code': 'meeting-api',
                'name': 'Ruang Diskusi API Tel-U',
                'type': 'MEETING',
                'capacityMin': 3,
                'capacityMax': 6,
                'location': 'Gedung Manterawu Lt. 5',
                'facilities': ['Smart Board', 'Wi-Fi'],
                'bookedSlotIds': [],
              },
            ],
            'timeSlots': [
              {'id': 1, 'startTime': '09:00', 'endTime': '11:00'},
            ],
          });
        }
        if (request.url.path.endsWith('/api/events')) {
          return _jsonResponse([
            {
              'id': 7,
              'tag': 'LOKAKARYA',
              'title': 'Workshop Riset Open Library',
              'description': 'Pelatihan pencarian jurnal ilmiah.',
              'dateLabel': '12 NOV • 10:00 WIB',
              'meta': 'Gratis',
            },
          ]);
        }
        if (request.url.path.endsWith('/api/library/info')) {
          return _jsonResponse({
            'name': 'Open Library Tel-U API',
            'subtitle': 'Gedung Manterawu Lantai 5',
            'code': '3204122D00000002',
            'category': 'Perpustakaan Pusat',
            'address': 'Jl. Telekomunikasi No. 1',
            'shortAddress': 'Gedung Manterawu Lt. 5',
            'openingHours': '08.00 – 19.30 WIB',
            'phone': '+62 22 7566 456',
            'email': 'library@telkomuniversity.ac.id',
            'facilities': ['Ruang Baca'],
            'about': 'Info resmi dari backend.',
            'latitude': -6.97144,
            'longitude': 107.63201,
            'radiusMeters': 50,
          });
        }
        return _jsonResponse([]);
      });

      final api = ApiClient(client: mockClient);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: RoomsView(roomService: RoomService(client: api)),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Ruang Diskusi API Tel-U'), findsOneWidget);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: EventsView(eventService: EventService(client: api)),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Workshop Riset Open Library'), findsOneWidget);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: LibraryLocationDetailView(
            libraryService: LibraryService(client: api),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Open Library Tel-U API'), findsOneWidget);
    });

    testWidgets('EventDetailView memperbarui isi dari GET /events/:id', (tester) async {
      signInMember();
      final requestedPaths = <String>[];
      final mockClient = MockClient((request) async {
        requestedPaths.add(request.url.path);
        return _jsonResponse({
          'id': 7,
          'tag': 'LOKAKARYA',
          'title': 'Workshop Riset (Jadwal Baru)',
          'description': 'Paragraf pertama.\n\nParagraf kedua.',
          'dateLabel': '13 NOV • 10:00 WIB',
        });
      });

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: EventDetailView(
            event: listEvent,
            eventService: EventService(client: ApiClient(client: mockClient)),
          ),
        ),
      );
      expect(find.text('Workshop Riset'), findsOneWidget);

      await tester.pumpAndSettle();
      expect(requestedPaths, hasLength(1));
      expect(requestedPaths.single, endsWith('/api/events/7'));
      expect(find.text('Workshop Riset (Jadwal Baru)'), findsOneWidget);
      expect(find.text('13 NOV • 10:00 WIB'), findsOneWidget);
      expect(find.text('Paragraf kedua.'), findsOneWidget);
    });

    testWidgets('EventDetailView tetap menampilkan data lama saat API gagal lalu bisa coba lagi', (tester) async {
      signInMember();
      var calls = 0;
      final mockClient = MockClient((request) async {
        calls++;
        if (calls == 1) {
          return _jsonResponse({'message': 'Acara tidak ditemukan.'}, 404);
        }
        return _jsonResponse({
          'id': 7,
          'tag': 'LOKAKARYA',
          'title': 'Workshop Riset Terbaru',
          'description': 'Isi terbaru.',
          'dateLabel': '12 NOV • 10:00 WIB',
        });
      });

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: EventDetailView(
            event: listEvent,
            eventService: EventService(client: ApiClient(client: mockClient)),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Workshop Riset'), findsOneWidget);
      expect(find.text('Acara tidak ditemukan.'), findsOneWidget);

      await tester.tap(find.text('Coba Lagi'));
      await tester.pumpAndSettle();
      expect(calls, 2);
      expect(find.text('Workshop Riset Terbaru'), findsOneWidget);
      expect(find.text('Coba Lagi'), findsNothing);
    });

    testWidgets('ReservationView bisa ajukan sesi ke API dan membuka riwayat', (tester) async {
      tester.view.physicalSize = const Size(430, 932);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      signInMember();
      var createdCount = 0;

      final mockClient = MockClient((request) async {
        if (request.url.path.endsWith('/api/rooms/availability')) {
          return _jsonResponse({
            'rooms': [
              {
                'id': 1,
                'code': 'meeting-a',
                'name': 'Ruang Meeting Manterawu',
                'type': 'MEETING',
                'capacityMin': 2,
                'capacityMax': 6,
                'location': 'Lantai 5',
                'facilities': ['Proyektor'],
                'bookedSlotIds': [],
              },
            ],
            'timeSlots': [
              {'id': 1, 'startTime': '09:00', 'endTime': '11:00'},
            ],
          });
        }
        if (request.url.path.endsWith('/api/reservations') &&
            request.method == 'POST') {
          createdCount++;
          return _jsonResponse({
            'id': 99,
            'roomId': 1,
            'room': 'Ruang Meeting Manterawu',
            'slotId': 1,
            'date': '2026-12-27',
            'time': '09:00–11:00',
            'people': 2,
            'purpose': 'Belajar PPB',
            'status': 'PENDING',
          }, 201);
        }
        if (request.url.path.endsWith('/api/reservations') &&
            request.method == 'GET') {
          return _jsonResponse([
            {
              'id': 99,
              'roomId': 1,
              'room': 'Ruang Meeting Manterawu',
              'slotId': 1,
              'date': '2026-12-27',
              'time': '09:00–11:00',
              'people': 2,
              'purpose': 'Belajar PPB',
              'status': 'PENDING',
            },
          ]);
        }
        return http.Response('Not found', 404);
      });

      final roomService = RoomService(client: ApiClient(client: mockClient));
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: ReservationView(roomService: roomService),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Ruang Meeting Manterawu'), findsOneWidget);

      await tester.ensureVisible(find.text('Pilih Sesi'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Pilih Sesi'));
      await tester.pumpAndSettle();

      await tester.ensureVisible(
        find.widgetWithText(TextFormField, 'Keperluan Reservasi'),
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Keperluan Reservasi'),
        'Belajar PPB',
      );
      await tester.tap(find.text('Konfirmasi Sesi'));
      await tester.pumpAndSettle();

      expect(createdCount, 1);

      await tester.ensureVisible(find.text('Riwayat'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Riwayat'));
      await tester.pumpAndSettle();
      expect(find.text('Riwayat Reservasi Ruangan'), findsOneWidget);
      expect(find.text('Keperluan: Belajar PPB'), findsOneWidget);
    });
  });
}
