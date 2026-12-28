import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:library_mobile/core/network/api_client.dart';
import 'package:library_mobile/core/network/auth_session.dart';
import 'package:library_mobile/data/dummy/map_dummy.dart';
import 'package:library_mobile/data/models/user_model.dart';
import 'package:library_mobile/data/services/auth_service.dart';
import 'package:library_mobile/data/services/location_service.dart';
import 'package:library_mobile/features/user/map/view_models/location_view_model.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final location = LocationViewModel.instance;
  final requests = <String>[];
  late ApiClient client;

  http.Response json(Object body) => http.Response(
        jsonEncode(body),
        200,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );

  // Server tiruan: di utara -6.9700 dianggap luar radius
  Future<http.Response> server(http.Request request) async {
    requests.add('${request.method} ${request.url.path.split('/api').last}');
    switch (request.url.path.split('/locations').last) {
      case '/zones':
        return json({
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

  test('logout menghapus posisi sebelum sesi dibersihkan', () async {
    AuthService(client: client).logout();
    await idle();
    expect(requests, ['DELETE /locations/me']);
    expect(location.isSharing, isFalse);
  });
}

final _anyZone = MapDummy.zones.first;
