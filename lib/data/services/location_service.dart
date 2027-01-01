import 'package:library_mobile/core/constants/api_endpoints.dart';
import 'package:library_mobile/core/network/api_client.dart';
import 'package:library_mobile/data/models/map_model.dart';
import 'package:library_mobile/data/models/server_image_url.dart';

// Akses endpoint Live Map (/api/locations)
class LocationService {
  LocationService({ApiClient? client}) : _client = client ?? ApiClient.instance;

  final ApiClient _client;

  // Data gedung, serta daftar zona dan info lantai untuk tab dan kartu zona
  Future<({MapPlace? library, List<({MapZone zone, MapFloor floor})> zones})>
      getZones() async {
    final data = await _client.get(ApiEndpoints.locationZones)
        as Map<String, dynamic>;
    final library = data['library'] as Map<String, dynamic>?;
    return (
      library: library == null ? null : MapPlace.fromJson(library),
      zones: [
        for (final floor in data['floors'] as List<dynamic>)
          for (final raw in (floor as Map<String, dynamic>)['zones'] as List)
            _parseZone(raw as Map<String, dynamic>),
      ],
    );
  }

  ({MapZone zone, MapFloor floor}) _parseZone(Map<String, dynamic> json) {
    final name = json['name'] as String;
    return (
      zone: MapZone(
        name: name,
        latitude: (json['latitude'] as num).toDouble(),
        longitude: (json['longitude'] as num).toDouble(),
      ),
      floor: MapFloor(
        tabLabel: name.split(' · ').first,
        zoneName: name,
        floorLabel: json['floorLabel'] as String,
        availability: 'Kapasitas ${json['capacity']}',
        ambience: json['ambience'] as String,
      ),
    );
  }

  // Server yang memutuskan apakah posisi ada di dalam radius perpustakaan
  Future<Map<String, dynamic>> updateMyLocation({
    required double latitude,
    required double longitude,
    required bool isAnonymous,
    String? zone,
  }) async {
    return await _client.put(
      ApiEndpoints.myLocation,
      body: {
        'latitude': latitude,
        'longitude': longitude,
        'isAnonymous': isAnonymous,
        'zone': ?zone,
      },
    ) as Map<String, dynamic>;
  }

  Future<void> deleteMyLocation() async {
    await _client.delete(ApiEndpoints.myLocation);
  }

  Future<List<MapPerson>> getMap({required bool friendsOnly}) async {
    final data = await _client.get(
      ApiEndpoints.locationMap,
      queryParameters: {'filter': friendsOnly ? 'friends' : 'all'},
    ) as List<dynamic>;
    return [
      for (final raw in data.cast<Map<String, dynamic>>())
        MapPerson(
          name: raw['name'] as String,
          zone: raw['zone'] as String,
          isFriend: raw['isFriend'] as bool,
          avatarUrl: serverImageUrl(raw['avatarUrl']),
          latitude: (raw['latitude'] as num).toDouble(),
          longitude: (raw['longitude'] as num).toDouble(),
        ),
    ];
  }
}
