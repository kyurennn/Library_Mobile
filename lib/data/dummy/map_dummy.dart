import 'package:latlong2/latlong.dart';
import 'package:library_mobile/data/models/map_model.dart';

// Data lokasi Open Library Telkom University (Gedung Manterawu) dan zona di dalamnya
class MapDummy {
  MapDummy._();

  static const String libraryName = 'Open Library Telkom University';
  static const String libraryAddress =
      'Gedung Manterawu Lt. 5 · Jl. Telekomunikasi No. 1';

  // Titik pusat Gedung Manterawu (Open Library Telkom University, Bandung)
  static const LatLng libraryCenter = LatLng(-6.97144, 107.63201);

  // Radius geofence ketat di sekitar Gedung Manterawu (50 meter)
  static const double libraryRadiusMeters = 50.0;

  static bool isWithinLibraryRadius(LatLng point) {
    const distance = Distance();
    return distance.as(LengthUnit.Meter, point, libraryCenter) <=
        libraryRadiusMeters;
  }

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

  static const List<MapFriend> friends = [
    MapFriend(
      name: 'Budi',
      location: 'Meja B-12',
      avatarAsset: 'assets/images/profilePic/hota.jpg',
    ),
    MapFriend(
      name: 'Sarah',
      location: 'Rak Sastra',
      avatarAsset: 'assets/images/profilePic/LS.jpg',
    ),
    MapFriend(
      name: 'Rian',
      location: 'Multimedia',
      avatarAsset: 'assets/images/profilePic/UY.jpg',
    ),
  ];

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
