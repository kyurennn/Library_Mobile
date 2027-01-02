import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:library_mobile/app/config/routes.dart';
import 'package:library_mobile/core/network/api_client.dart';
import 'package:library_mobile/core/network/auth_session.dart';
import 'package:library_mobile/data/services/location_service.dart';
import 'package:library_mobile/features/user/map/view_models/location_view_model.dart';
import 'package:library_mobile/features/user/map/views/map_view.dart';
import 'package:library_mobile/features/user/map/widgets/campus_map.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fixtures.dart';

const _library = {
  'name': 'Perpustakaan Tes',
  'address': 'Gedung Tes · Jl. Tes',
  'latitude': -6.97144,
  'longitude': 107.63201,
  'radiusMeters': 50,
};

Map<String, Object> _zone(String name, double latitude, double longitude) => {
      'name': name,
      'latitude': latitude,
      'longitude': longitude,
      'floorLabel': 'Lantai 5',
      'ambience': 'Hening',
      'capacity': 12,
    };

final _zones = [
  _zone('Zona Belajar Mandiri', -6.97144, 107.63172),
  _zone('Rak Sastra · Lantai 1', -6.97126, 107.63222),
  _zone('Ruang Diskusi · Lantai 2', -6.97124, 107.63174),
];

Map<String, Object> _person(String name, {bool friend = false}) => {
      'name': name,
      'zone': 'Zona Belajar Mandiri',
      'isFriend': friend,
      'latitude': -6.97144,
      'longitude': 107.63172,
    };

void main() {
  final location = LocationViewModel.instance;
  late List<Map<String, Object>> people;
  late bool serverDown;

  http.Response json(Object body) => http.Response(
        jsonEncode(body),
        200,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );

  Future<http.Response> server(http.Request request) async {
    if (serverDown) return http.Response('{"message":"Server sibuk"}', 500);
    final path = request.url.path;
    if (path.endsWith('/locations/zones')) {
      return json({
        'library': _library,
        'floors': [
          {'zones': _zones},
        ],
      });
    }
    if (path.endsWith('/locations/map')) return json(people);
    if (path.endsWith('/friends/requests')) {
      return json([
        for (final (id, name) in ['Dina Kartika', 'Fajar'].indexed)
          {'id': id + 1, 'name': name, 'status': 'incoming'},
      ]);
    }
    if (!path.endsWith('/locations/me')) return json([]);
    if (request.method == 'DELETE') return json({'sharing': false});

    final body = jsonDecode(request.body) as Map<String, dynamic>;
    final latitude = (body['latitude'] as num).toDouble();
    final longitude = (body['longitude'] as num).toDouble();
    final meters = Geolocator.distanceBetween(
      latitude,
      longitude,
      _library['latitude']! as double,
      _library['longitude']! as double,
    );
    return json({
      'insideRadius': meters <= 50,
      'distanceMeters': meters.round(),
      'latitude': latitude,
      'longitude': longitude,
      'zone': body['zone'] ?? 'Zona Belajar Mandiri',
    });
  }

  // Halaman Teman memakai ApiClient.instance
  setUpAll(() {
    http.runWithClient(() => ApiClient.instance, () => MockClient(server));
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    serverDown = false;
    people = [
      _person('Raka', friend: true),
      _person('Sarah', friend: true),
      _person('Anonim'),
    ];
    CampusMap.debugDisableTiles = true;
    LocationViewModel.disableDeviceGps = true;
    signIn();
  });

  tearDown(() {
    location.reset();
    AuthSession.instance.clear();
    CampusMap.debugDisableTiles = false;
    LocationViewModel.disableDeviceGps = false;
  });

  // Animasi denyut marker tidak berhenti otomatis, jadi gunakan pump bertahap
  Future<void> settle(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
  }

  Future<void> openMap(WidgetTester tester) async {
    tester.view.physicalSize = const Size(420, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    // Antrean permintaan harus dibuat di dalam waktu tiruan milik testWidgets
    location
      ..reset()
      ..service = LocationService(client: ApiClient(client: MockClient(server)));
    await tester.pumpWidget(
      const MaterialApp(
        onGenerateRoute: AppRoutes.onGenerateRoute,
        home: MapView(),
      ),
    );
    await settle(tester);
  }

  // Timer peta harus berhenti sebelum tes selesai
  Future<void> closeMap(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    location.reset();
  }

  Future<void> shareInside(WidgetTester tester) async {
    location.startSharing();
    location.applyCoordinates(-6.97144, 107.63201);
    await settle(tester);
  }

  testWidgets('peta berpusat di gedung dari server dan berbagi lokasi awalnya mati', (
    tester,
  ) async {
    await openMap(tester);

    expect(find.text('Perpustakaan Tes'), findsOneWidget);
    expect(find.text('Gedung Tes · Jl. Tes'), findsOneWidget);

    final mapWidget = tester.widget<FlutterMap>(find.byType(FlutterMap));
    expect(mapWidget.options.initialCenter.latitude, closeTo(-6.97144, 0.0001));
    expect(mapWidget.options.initialCenter.longitude, closeTo(107.63201, 0.0001));

    expect(location.isSharing, isFalse);
    expect(find.text('Lokasi Anda'), findsNothing);
    expect(find.text('GPS Nonaktif'), findsOneWidget);

    await tester.tap(find.byType(Switch));
    await settle(tester);
    expect(find.textContaining('Perpustakaan Tes (radius 50m)'), findsOneWidget);
    await tester.tap(find.text('Batal'));
    await settle(tester);
    expect(location.isSharing, isFalse);

    await tester.tap(find.byType(Switch));
    await settle(tester);
    await tester.tap(find.text('Setuju'));
    await settle(tester);
    expect(location.isSharing, isTrue);
    expect(find.text('Lokasi Anda'), findsNothing);

    location.applyCoordinates(-6.97144, 107.63201);
    await settle(tester);
    expect(find.text('Lokasi Anda'), findsOneWidget);
    expect(find.text('GPS Live · 0m dari pusat'), findsOneWidget);

    await tester.tap(find.byType(Switch));
    await settle(tester);
    expect(location.myZone, isNull);
    expect(find.text('Lokasi Anda'), findsNothing);
    await closeMap(tester);
  });

  testWidgets('peta menunggu data gedung dari server, lalu muncul sendiri', (
    tester,
  ) async {
    serverDown = true;
    await openMap(tester);
    expect(find.byType(FlutterMap), findsNothing);
    expect(find.text('Server sibuk'), findsOneWidget);
    expect(
      find.text('Peta belum bisa dimuat. Dicoba lagi otomatis.'),
      findsOneWidget,
    );

    // Persetujuan menyebut radius, jadi belum bisa diminta tanpa datanya
    await tester.tap(find.byType(Switch));
    await settle(tester);
    expect(find.text('Bagikan lokasimu?'), findsNothing);
    expect(location.isSharing, isFalse);

    serverDown = false;
    await tester.pump(LocationViewModel.refreshInterval);
    await settle(tester);
    expect(find.byType(FlutterMap), findsOneWidget);
    expect(find.text('Server sibuk'), findsNothing);
    await closeMap(tester);
  });

  testWidgets('pengguna di luar radius 50m tidak ditampilkan di peta', (
    tester,
  ) async {
    await openMap(tester);
    await shareInside(tester);
    expect(find.text('Lokasi Anda'), findsOneWidget);

    // Pindahkan GPS sekitar ~300m di luar radius gedung
    location.applyCoordinates(-6.97420, 107.63050);
    await settle(tester);

    expect(location.isOutsideRadius, isTrue);
    expect(location.activePoint, isNull);
    expect(find.text('Lokasi Anda'), findsNothing);
    expect(find.text('Di luar radius 50m · Tersembunyi'), findsOneWidget);

    // Masuk kembali ke dalam radius 50m -> marker muncul lagi
    location.applyCoordinates(-6.97146, 107.63200);
    await settle(tester);

    expect(location.isOutsideRadius, isFalse);
    expect(location.activePoint, isNotNull);
    expect(find.text('Lokasi Anda'), findsOneWidget);
    await closeMap(tester);
  });

  testWidgets('tampil anonim dan check-in zona manual', (tester) async {
    await openMap(tester);
    await shareInside(tester);

    await tester.tap(find.text('Anonim').first);
    await settle(tester);
    expect(find.text('Anda (Anonim)'), findsOneWidget);

    await tester.tap(find.text('Check-in Zona'));
    await settle(tester);
    await tester.tap(find.text('Ruang Diskusi · Lantai 2'));
    await settle(tester);
    expect(location.myZone!.name, 'Ruang Diskusi · Lantai 2');
    await closeMap(tester);
  });

  testWidgets('filter teman, pencarian, zoom peta live, navigasi rute, dan tombol tambah', (
    tester,
  ) async {
    await openMap(tester);
    expect(find.text('Anggota di Perpustakaan (3)'), findsOneWidget);

    await tester.tap(find.text('Teman'));
    await settle(tester);
    expect(find.text('Teman di Perpustakaan (2)'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'sarah');
    await settle(tester);
    expect(find.text('Teman di Perpustakaan (1)'), findsOneWidget);

    // Anggota yang pergi hilang pada pembaruan berikutnya
    people.removeWhere((person) => person['name'] == 'Sarah');
    await tester.pump(LocationViewModel.refreshInterval);
    await settle(tester);
    expect(find.text('Teman di Perpustakaan (0)'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'rak');
    await settle(tester);
    expect(find.byKey(const ValueKey('zone-highlight')), findsOneWidget);

    final mapWidget = tester.widget<FlutterMap>(find.byType(FlutterMap));
    final controller = mapWidget.mapController!;
    final beforeZoom = controller.camera.zoom;

    await tester.tap(find.byTooltip('Perbesar'));
    await settle(tester);
    expect(controller.camera.zoom, greaterThan(beforeZoom));

    await tester.tap(find.byTooltip('Perkecil'));
    await settle(tester);
    expect(controller.camera.zoom, closeTo(beforeZoom, 0.01));

    await tester.tap(find.text('Mulai Navigasi Rute'));
    await settle(tester);
    expect(find.text('Hentikan Navigasi'), findsOneWidget);

    await tester.tap(find.text('Tambah'));
    await settle(tester);
    expect(find.text('Permintaan (2)'), findsOneWidget);
    await closeMap(tester);
  });
}
