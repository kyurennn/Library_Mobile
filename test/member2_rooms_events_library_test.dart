import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:library_mobile/app/config/theme.dart';
import 'package:library_mobile/core/network/api_client.dart';
import 'package:library_mobile/core/network/auth_session.dart';
import 'package:library_mobile/data/models/event_model.dart';
import 'package:library_mobile/data/models/room_model.dart';
import 'package:library_mobile/data/models/user_model.dart';
import 'package:library_mobile/data/services/event_service.dart';
import 'package:library_mobile/data/services/library_service.dart';
import 'package:library_mobile/data/services/room_service.dart';
import 'package:library_mobile/features/user/events/views/event_detail_view.dart';
import 'package:library_mobile/features/user/events/views/events_view.dart';
import 'package:library_mobile/features/user/profile/views/library_location_detail_view.dart';
import 'package:library_mobile/features/user/reservation/views/reservation_view.dart';
import 'package:library_mobile/features/user/reservation/widgets/date_strip.dart';
import 'package:library_mobile/features/user/reservation/widgets/session_sheet.dart';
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

  group('Sesi ruangan yang sudah lewat', () {
    const slots = [
      {'id': 1, 'startTime': '08:00', 'endTime': '10:00'},
      {'id': 2, 'startTime': '10:00', 'endTime': '12:00'},
      {'id': 3, 'startTime': '13:00', 'endTime': '15:00'},
      {'id': 4, 'startTime': '15:00', 'endTime': '17:00'},
    ];

    Map<String, dynamic> roomJson({List<int> booked = const []}) => {
          'id': 1,
          'code': 'meeting-a',
          'name': 'Ruang Meeting Manterawu',
          'type': 'MEETING',
          'capacityMin': 2,
          'capacityMax': 6,
          'location': 'Lantai 5',
          'facilities': ['Proyektor'],
          'bookedSlotIds': booked,
        };

    // Buka halaman reservasi dengan jam WIB [clock]; hasilnya daftar body POST.
    // [bookedOn] mengatur sesi yang sudah terisi pada suatu tanggal.
    Future<List<Map<String, dynamic>>> openReservationView(
      WidgetTester tester,
      DateTime Function() clock, {
      FutureOr<List<int>> Function(String date)? bookedOn,
    }) async {
      tester.view.physicalSize = const Size(430, 1400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      signInMember();
      final posted = <Map<String, dynamic>>[];
      final mockClient = MockClient((request) async {
        if (request.url.path.endsWith('/api/rooms/availability')) {
          final date = request.url.queryParameters['date']!;
          return _jsonResponse({
            'rooms': [roomJson(booked: await bookedOn?.call(date) ?? [])],
            'timeSlots': slots,
          });
        }
        if (request.url.path.endsWith('/api/reservations') &&
            request.method == 'POST') {
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          posted.add(body);
          return _jsonResponse({...body, 'id': 1, 'status': 'PENDING'}, 201);
        }
        if (request.url.path.endsWith('/api/reservations')) {
          return _jsonResponse([
            for (final body in posted) {...body, 'id': 1, 'status': 'PENDING'},
          ]);
        }
        return http.Response('Not found', 404);
      });

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: ReservationView(
            roomService: RoomService(client: ApiClient(client: mockClient)),
            clock: clock,
          ),
        ),
      );
      await tester.pumpAndSettle();
      return posted;
    }

    Finder inSheet(Finder finder) =>
        find.descendant(of: find.byType(SessionSheet), matching: finder);

    test('Room.onDate menandai sesi yang sudah dimulai seperti aturan server', () {
      final room = Room.fromApiJson(roomJson(booked: [2, 4]), slots);
      List<SessionStatus> statusAt(DateTime date, DateTime now) =>
          room.onDate(date, now).sessions.map((s) => s.status).toList();

      const free = SessionStatus.available;
      const booked = SessionStatus.booked;
      const passed = SessionStatus.passed;
      final today = DateTime(2026, 12, 29);

      expect(statusAt(today, DateTime(2026, 12, 29, 7, 59)),
          [free, booked, free, booked]);
      expect(statusAt(today, DateTime(2026, 12, 29, 12, 59)),
          [passed, passed, free, booked]);
      // Tepat pada jam mulai pun server sudah menolak
      expect(statusAt(today, DateTime(2026, 12, 29, 13)),
          [passed, passed, passed, booked]);
      // Tanggal lain tidak terpengaruh jam sekarang
      expect(statusAt(DateTime(2026, 12, 30), DateTime(2026, 12, 29, 23, 59)),
          [free, booked, free, booked]);
    });

    test('Jam reservasi memakai WIB, termasuk saat tanggalnya sudah berganti', () {
      expect(
        ReservationDates.toWib(DateTime.utc(2026, 12, 31, 17, 30)),
        DateTime(2027, 1, 1, 0, 30),
      );
      expect(
        ReservationDates.upcoming(from: DateTime(2026, 12, 30, 23), count: 3),
        [DateTime(2026, 12, 30), DateTime(2026, 12, 31), DateTime(2027)],
      );
    });

    testWidgets('Hanya sesi yang belum mulai yang bisa dipesan hari ini', (tester) async {
      final posted = await openReservationView(
        tester,
        () => DateTime(2026, 12, 29, 13, 11),
      );

      // Kartu menampilkan sisa sesi yang benar, bukan hanya sesi pagi
      expect(find.text('1 Slot Tersisa'), findsOneWidget);
      expect(find.text('15:00 - 17:00'), findsOneWidget);
      expect(find.text('08:00 - 10:00'), findsNothing);

      await tester.tap(find.text('Pilih Sesi'));
      await tester.pumpAndSettle();
      expect(inSheet(find.textContaining('Sudah Lewat')), findsNWidgets(3));
      expect(inSheet(find.text('Sesi Sore · Terpilih')), findsOneWidget);

      // Sesi yang sudah lewat tidak bisa dipilih
      await tester.tap(inSheet(find.text('13:00 - 15:00')));
      await tester.pumpAndSettle();
      expect(inSheet(find.text('Sesi Sore · Terpilih')), findsOneWidget);

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Keperluan Reservasi'),
        'Belajar PPB',
      );
      await tester.tap(find.text('Konfirmasi Sesi'));
      await tester.pumpAndSettle();
      expect(posted.single['slotId'], 4);
      expect(posted.single['date'], '2026-12-29');
    });

    testWidgets('Sesi yang mulai selagi halaman terbuka ikut ditandai lewat', (tester) async {
      var now = DateTime(2026, 12, 29, 14, 59);
      await openReservationView(tester, () => now);
      expect(find.text('1 Slot Tersisa'), findsOneWidget);

      now = DateTime(2026, 12, 29, 15);
      await tester.tap(find.text('Pilih Sesi'));
      await tester.pumpAndSettle();
      expect(inSheet(find.textContaining('Sudah Lewat')), findsNWidgets(4));
    });

    testWidgets('Setelah sesi terakhir mulai, hanya hari berikutnya yang bisa dipesan', (tester) async {
      await openReservationView(tester, () => DateTime(2026, 12, 29, 17, 5));
      expect(find.text('Sesi Berakhir'), findsOneWidget);
      expect(find.text('Penuh'), findsNothing);

      await tester.tap(find.text('Pilih Sesi'));
      await tester.pumpAndSettle();
      final confirm = tester.widget<ElevatedButton>(
        find.widgetWithText(ElevatedButton, 'Konfirmasi Sesi'),
      );
      expect(confirm.onPressed, isNull);
      await tester.tap(find.text('Batal'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Besok'));
      await tester.pumpAndSettle();
      expect(find.text('Sesi Berakhir'), findsNothing);
      expect(find.text('Tersedia'), findsOneWidget);
      expect(find.text('08:00 - 10:00'), findsOneWidget);
    });

    testWidgets('Jadwal tanggal sebelumnya yang telat datang tidak ikut tampil', (tester) async {
      final lateAnswer = Completer<List<int>>();
      await openReservationView(
        tester,
        () => DateTime(2026, 12, 29, 7),
        bookedOn: (date) =>
            date == '2026-12-30' ? lateAnswer.future : <int>[],
      );

      // Pindah ke tanggal 31 sebelum jadwal tanggal 30 selesai dimuat
      await tester.tap(find.text('30'));
      await tester.pump();
      await tester.tap(find.text('31'));
      await tester.pumpAndSettle();
      expect(find.text('Tersedia'), findsOneWidget);

      lateAnswer.complete([1, 2, 3, 4]);
      await tester.pumpAndSettle();
      expect(find.text('Penuh'), findsNothing);
      expect(find.text('Tersedia'), findsOneWidget);
    });

    testWidgets('Sesi yang masih menunggu persetujuan tidak bisa diajukan lagi', (tester) async {
      final posted = await openReservationView(
        tester,
        () => DateTime(2026, 12, 29, 7),
      );

      for (var i = 0; i < 2; i++) {
        await tester.tap(find.text('Pilih Sesi'));
        await tester.pumpAndSettle();
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Keperluan Reservasi'),
          'Belajar PPB',
        );
        await tester.tap(find.text('Konfirmasi Sesi'));
        await tester.pumpAndSettle();
      }

      expect(posted, hasLength(1));
      expect(
        inSheet(find.text('Sesi ini sudah kamu ajukan. Cek statusnya di Riwayat.')),
        findsOneWidget,
      );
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
            if (createdCount > 0)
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
          home: ReservationView(
            roomService: roomService,
            clock: () => DateTime(2026, 12, 27, 8),
          ),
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
