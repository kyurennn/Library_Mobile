import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:library_mobile/core/network/api_client.dart';
import 'package:library_mobile/core/network/auth_session.dart';
import 'package:library_mobile/data/dummy/map_dummy.dart';
import 'package:library_mobile/data/models/map_model.dart';
import 'package:library_mobile/data/models/user_model.dart';
import 'package:library_mobile/data/services/auth_service.dart';
import 'package:library_mobile/data/services/location_service.dart';
import 'package:library_mobile/features/user/map/view_models/location_view_model.dart';
import 'package:library_mobile/features/user/map/widgets/campus_map.dart';
import 'package:shared_preferences/shared_preferences.dart';

// GPS tiruan: [read] dijalankan setiap aplikasi meminta posisi pertama
class _FakeGps extends GeolocatorPlatform {
  _FakeGps(this.read);

  Future<Position> Function() read;
  final stream = StreamController<Position>.broadcast();

  @override
  Future<bool> isLocationServiceEnabled() async => true;

  @override
  Future<LocationPermission> checkPermission() async =>
      LocationPermission.whileInUse;

  @override
  Future<Position> getCurrentPosition({LocationSettings? locationSettings}) =>
      read();

  @override
  Stream<Position> getPositionStream({LocationSettings? locationSettings}) =>
      stream.stream;
}

Position _inLibrary() => Position(
      latitude: -6.97144,
      longitude: 107.63201,
      timestamp: DateTime(2026, 12, 29),
      accuracy: 5,
      altitude: 0,
      altitudeAccuracy: 0,
      heading: 0,
      headingAccuracy: 0,
      speed: 0,
      speedAccuracy: 0,
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final location = LocationViewModel.instance;
  final requests = <String>[];
  Object? sentZone;
  Object? libraryJson;
  bool serverBroken = false;
  late ApiClient client;

  http.Response json(Object body) => http.Response(
        jsonEncode(body),
        200,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );

  // Server tiruan: di utara -6.9700 dianggap luar radius
  Future<http.Response> server(http.Request request) async {
    requests.add('${request.method} ${request.url.path.split('/api').last}');
    if (serverBroken) return json({'floors': 'rusak'});
    switch (request.url.path.split('/locations').last) {
      case '/zones':
        return json({
          'library': ?libraryJson,
          'floors': [
            {
              'zones': [
                {
                  'name': 'Zona Belajar Mandiri',
                  'latitude': -6.97144,
                  'longitude': 107.63172,
                  'floorLabel': 'Lantai 5',
                  'ambience': 'Hening',
                  'capacity': 12,
                },
              ],
            },
          ],
        });
      case '/map':
        return json([
          {
            'name': 'Anonim',
            'zone': 'Zona Belajar Mandiri',
            'isFriend': false,
            'latitude': -6.97144,
            'longitude': 107.63172,
          },
        ]);
      default:
        if (request.method == 'DELETE') return json({'sharing': false});
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        sentZone = body['zone'];
        final inside = (body['latitude'] as num) < -6.9710;
        return json({
          'insideRadius': inside,
          'distanceMeters': inside ? 3 : 300,
          'latitude': body['latitude'],
          'longitude': body['longitude'],
          'zone': 'Zona Belajar Mandiri',
        });
    }
  }

  void lifecycle(List<AppLifecycleState> states) => states.forEach(
        TestWidgetsFlutterBinding.instance.handleAppLifecycleStateChanged,
      );
  void leaveApp() => lifecycle([
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
        AppLifecycleState.paused,
      ]);
  void returnToApp() => lifecycle([
        AppLifecycleState.hidden,
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ]);

  // Antrean permintaan harus dibuat di dalam waktu tiruan milik testWidgets
  void restartInTestZone() => location
    ..reset()
    ..syncAccount();

  Future<void> idle() => Future<void>.delayed(const Duration(milliseconds: 20));

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    LocationViewModel.disableDeviceGps = true;
    client = ApiClient(client: MockClient(server));
    AuthSession.instance.setSession(
      accessToken: 'token',
      user: const UserModel(
        id: 1,
        name: 'Kane',
        username: 'kane',
        email: 'kane@t.id',
        role: 'MEMBER',
        isActive: true,
      ),
    );
    location.reset();
    location.syncAccount();
    location.service = LocationService(client: client);
    requests.clear();
    sentZone = null;
    libraryJson = null;
    serverBroken = false;
  });

  tearDown(() {
    location.reset();
    AuthSession.instance.clear();
    LocationViewModel.disableDeviceGps = false;
  });

  test('login online memuat zona dan anggota dari API, tanpa dummy', () async {
    expect(location.zones, isEmpty);
    expect(location.visiblePeople(), isEmpty);

    location.startLive();
    await idle();

    expect(location.zones.single.name, 'Zona Belajar Mandiri');
    expect(location.visiblePeople().single.name, 'Anonim');
    expect(requests, ['GET /locations/zones', 'GET /locations/map']);
  });

  test('data gedung dan radius mengikuti server', () async {
    expect(location.library.name, MapDummy.library.name);

    libraryJson = {
      'name': 'Oplib Baru',
      'address': 'Gedung Baru Lt. 1 · Jl. Baru',
      'latitude': -6.9700,
      'longitude': 107.6300,
      'radiusMeters': 80,
    };
    location.startLive();
    await idle();

    expect(location.library.name, 'Oplib Baru');
    expect(location.library.shortAddress, 'Gedung Baru Lt. 1');

    // Titik gedung lama kini berada di luar radius
    location.startSharing();
    location.applyCoordinates(-6.97144, 107.63201);
    expect(location.isOutsideRadius, isTrue);
    expect(location.statusChipLabel, 'Di luar radius 80m · Tersembunyi');

    // Keluar akun kembali ke data bawaan
    AuthSession.instance.clear();
    expect(location.library.name, MapDummy.library.name);
  });

  testWidgets('kamera peta pindah saat titik gedung dari server datang', (
    tester,
  ) async {
    CampusMap.debugDisableTiles = true;
    addTearDown(() => CampusMap.debugDisableTiles = false);
    final controller = MapController();
    Widget map(MapPlace library) => MaterialApp(
          home: Scaffold(
            body: CampusMap(
              library: library,
              people: const [],
              userPoint: null,
              userZone: null,
              userLabel: 'Lokasi Anda',
              gpsStatusLabel: 'GPS Nonaktif',
              controller: controller,
            ),
          ),
        );

    await tester.pumpWidget(map(MapDummy.library));
    await tester.pump();
    await tester.pumpWidget(
      map(
        const MapPlace(
          name: 'Oplib Baru',
          address: 'Gedung Baru · Jl. Baru',
          latitude: -6.9700,
          longitude: 107.6300,
          radiusMeters: 80,
        ),
      ),
    );
    await tester.pump();

    expect(controller.camera.center.latitude, closeTo(-6.9700, 0.0001));
    expect(find.text('Gedung Baru · Radius 80m'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  test('posisi hanya dikirim dari GPS asli dan dihapus saat dimatikan', () async {
    location.startSharing();
    expect(location.myZone, isNull);
    expect(location.activePoint, isNull);
    expect(location.checkIn(location.zoneByName('x') ?? _anyZone), isNotNull);

    location.applyCoordinates(-6.97144, 107.63201);
    await idle();
    expect(requests, contains('PUT /locations/me'));
    expect(location.activePoint, isNotNull);
    expect(location.myZone!.name, 'Zona Belajar Mandiri');

    requests.clear();
    location.stopSharing();
    await idle();
    expect(requests, ['DELETE /locations/me']);
    expect(location.activePoint, isNull);
  });

  test('di luar radius posisi disembunyikan', () async {
    location.startSharing();
    location.applyCoordinates(-6.9700, 107.63201);
    await idle();
    expect(location.isOutsideRadius, isTrue);
    expect(location.activePoint, isNull);
  });

  test('ganti username tidak mematikan berbagi lokasi', () async {
    location.startSharing();
    expect(location.isSharing, isTrue);

    AuthSession.instance.updateUser(
      const UserModel(
        id: 1,
        name: 'dapa',
        username: 'dapa',
        email: 'kane@t.id',
        role: 'MEMBER',
      ),
    );

    expect(location.isSharing, isTrue);
  });

  test('logout menghapus posisi dan status online sebelum sesi dibersihkan', () async {
    AuthService(client: client).logout();
    await idle();
    expect(requests, ['DELETE /locations/me', 'DELETE /presence']);
    expect(location.isSharing, isFalse);
  });

  test('jawaban server yang rusak tidak membuat peta berhenti diperbarui', () async {
    serverBroken = true;
    location.startLive();
    await idle();
    expect(location.errorMessage, isNotNull);

    serverBroken = false;
    location.setFilter(VisibilityFilter.all);
    await idle();
    expect(location.errorMessage, isNull);
    expect(location.visiblePeople(), hasLength(1));
  });

  test('kembali ke aplikasi tidak mengirim posisi yang lama', () async {
    location.startLive();
    location.startSharing();
    location.applyCoordinates(-6.97144, 107.63201);
    await idle();
    expect(location.activePoint, isNotNull);

    leaveApp();
    await idle();
    expect(requests.last, 'DELETE /locations/me');
    requests.clear();
    returnToApp();
    await idle();
    expect(requests, ['GET /locations/map']);
    expect(location.activePoint, isNull);
  });

  test('posisi tetap dikirim setelah peta ditutup', () async {
    location.startLive();
    location.startSharing();
    location.applyCoordinates(-6.97144, 107.63201);
    await idle();

    location.stopLive();
    requests.clear();
    // Pindah keluar radius langsung dikabarkan, tanpa memuat daftar anggota
    location.applyCoordinates(-6.9700, 107.63201);
    await idle();
    expect(requests, ['PUT /locations/me']);
    expect(location.isSharing, isTrue);
  });

  testWidgets('di halaman lain posisi dikirim berkala', (tester) async {
    restartInTestZone();
    location.startLive();
    location.startSharing();
    location.applyCoordinates(-6.97144, 107.63201);
    await tester.pump();
    expect(requests, contains('PUT /locations/me'));
    location.stopLive();
    requests.clear();

    await tester.pump(LocationViewModel.shareInterval);
    expect(requests, ['PUT /locations/me']);
    location.reset();
  });

  testWidgets('peta ditutup tanpa berbagi lokasi menghentikan pembaruan', (tester) async {
    restartInTestZone();
    location.startLive();
    await tester.pump();
    expect(requests, contains('GET /locations/map'));
    location.stopLive();
    requests.clear();

    await tester.pump(LocationViewModel.shareInterval * 2);
    expect(requests, isEmpty);
  });

  test('check-in manual lepas setelah anggota pindah zona', () async {
    location.startLive();
    await idle();
    location.startSharing();
    location.applyCoordinates(-6.97144, 107.63201);
    expect(location.checkIn(_anyZone), isNull);
    await idle();
    expect(sentZone, _anyZone.name);

    // Bergeser beberapa meter masih dianggap di tempat yang sama
    location.applyCoordinates(-6.97146, 107.63204);
    location.setAnonymous(false);
    await idle();
    expect(sentZone, _anyZone.name);

    location.applyCoordinates(-6.97150, 107.63215);
    location.setAnonymous(false);
    await idle();
    expect(sentZone, isNull);
  });

  group('GPS perangkat', () {
    final original = GeolocatorPlatform.instance;
    setUp(() => LocationViewModel.disableDeviceGps = false);
    tearDown(() => GeolocatorPlatform.instance = original);

    test('tidak ikut menyala kalau aplikasi ditinggalkan selagi mencari sinyal', () async {
      final signal = Completer<Position>();
      final gps = _FakeGps(() => signal.future);
      GeolocatorPlatform.instance = gps;

      location.startLive();
      location.startSharing();
      await idle();
      leaveApp();
      signal.complete(_inLibrary());
      await idle();

      expect(gps.stream.hasListener, isFalse);
      expect(requests, isNot(contains('PUT /locations/me')));
      returnToApp();
      await idle();
      expect(gps.stream.hasListener, isTrue);
    });

    testWidgets('dicoba lagi setelah gagal membaca posisi', (tester) async {
      final gps = _FakeGps(() async => throw TimeoutException('sinyal lemah'));
      GeolocatorPlatform.instance = gps;

      location.startSharing();
      await tester.pump();
      expect(location.gpsState, GpsTrackingState.unavailable);

      gps.read = () async => _inLibrary();
      await tester.pump(LocationViewModel.gpsRetryDelay);
      expect(location.gpsState, isNot(GpsTrackingState.unavailable));
      expect(gps.stream.hasListener, isTrue);
      location.reset();
    });

    testWidgets('tidak dinyalakan ulang kalau sudah pulih sendiri', (tester) async {
      var reads = 0;
      final gps = _FakeGps(() async {
        reads++;
        return _inLibrary();
      });
      GeolocatorPlatform.instance = gps;

      location.startSharing();
      await tester.pump();
      gps.stream.addError('sinyal hilang sebentar');
      await tester.pump();
      gps.stream.add(_inLibrary());
      await tester.pump(LocationViewModel.gpsRetryDelay * 2);

      expect(reads, 1);
      expect(gps.stream.hasListener, isTrue);
      location.reset();
    });

    test('tidak menimpa zona check-in di mode offline', () async {
      final gps = _FakeGps(() async => _inLibrary());
      GeolocatorPlatform.instance = gps;
      AuthSession.instance.startOffline();

      location.startSharing();
      await idle();
      expect(gps.stream.hasListener, isTrue);

      final zone = MapDummy.zones.last;
      expect(location.checkIn(zone), isNull);
      await idle();
      expect(gps.stream.hasListener, isFalse);
      expect(location.myZone, zone);
    });
  });
}

final _anyZone = MapDummy.zones.first;
