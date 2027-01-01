import 'package:latlong2/latlong.dart';
import 'package:library_mobile/data/models/map_model.dart';

// Data lokasi Open Library Telkom University (Gedung Manterawu) dan zona di dalamnya
class MapDummy {
  MapDummy._();

  // Cadangan saat offline atau sebelum data gedung dari server datang
  static const MapPlace library = MapPlace(
    name: 'Open Library Telkom University',
    address: 'Gedung Manterawu Lt. 5 · Jl. Telekomunikasi No. 1',
    latitude: -6.97144,
    longitude: 107.63201,
    radiusMeters: 50,
  );

  static const List<MapFloor> floors = [
    MapFloor(
      tabLabel: 'Pusat',
      zoneName: 'Pusat Layanan Sirkulasi',
      floorLabel: 'Lantai 5',
      availability: 'Tersisa 3 Loket',
      ambience: 'Suasana Ramai · Area Layanan',
    ),
    MapFloor(
      tabLabel: 'Lobi Utama',
      zoneName: 'Lobi Utama · Lantai 1',
      floorLabel: 'Lantai 5',
      availability: 'Tersisa 8 Kursi',
      ambience: 'Suasana Ramah · Diskusi Ringan',
    ),
    MapFloor(
      tabLabel: 'Zona Belajar',
      zoneName: 'Zona Belajar Mandiri',
      floorLabel: 'Lantai 5',
      availability: 'Tersisa 12 Meja',
      ambience: 'Suasana Sangat Hening · Akustik Redam',
    ),
  ];

  static const int defaultFloorIndex = 2;

  // Koordinat tiap zona berada tepat di dalam radius 50m Gedung Manterawu (Oplib Tel-U)
  static const List<MapZone> zones = [
    MapZone(
      name: 'Pusat Layanan Sirkulasi',
      latitude: -6.97156,
      longitude: 107.63192,
    ),
    MapZone(
      name: 'Lobi Utama · Lantai 1',
      latitude: -6.97168,
      longitude: 107.63218,
    ),
    MapZone(
      name: 'Rak Sastra · Lantai 1',
      latitude: -6.97126,
      longitude: 107.63222,
    ),
    MapZone(
      name: 'Zona Belajar Mandiri',
      latitude: -6.97144,
      longitude: 107.63172,
    ),
    MapZone(
      name: 'Meja B-12 · Lantai 2',
      latitude: -6.97118,
      longitude: 107.63188,
    ),
    MapZone(
      name: 'Multimedia · Lantai 2',
      latitude: -6.97154,
      longitude: 107.63232,
    ),
    MapZone(
      name: 'Ruang Diskusi · Lantai 2',
      latitude: -6.97124,
      longitude: 107.63174,
    ),
  ];

  static MapZone get detectedZone => zones[3];

  static const Set<String> anonymousMemberIds = {'d3'};

  static MapZone? zoneByName(String name) {
    for (final zone in zones) {
      if (zone.name == name) return zone;
    }
    return null;
  }

  // Pilih zona terdekat dari titik GPS saat berada di dalam radius perpustakaan
  static MapZone nearestZone(LatLng point) {
    const distance = Distance();
    var closest = zones.first;
    var bestMeters = double.infinity;
    for (final zone in zones) {
      final meters = distance.as(LengthUnit.Meter, point, zone.point);
      if (meters < bestMeters) {
        bestMeters = meters;
        closest = zone;
      }
    }
    return closest;
  }
}
