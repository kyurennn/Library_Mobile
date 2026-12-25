import 'package:library_mobile/data/models/map_model.dart';

// Data dummy peta interaktif (sementara, sebelum terhubung ke sistem lokasi)
class MapDummy {
  MapDummy._();

  static const List<MapFloor> floors = [
    MapFloor(
      tabLabel: 'Pusat',
      zoneName: 'Pusat Layanan Sirkulasi',
      floorLabel: 'Lantai 1',
      availability: 'Tersisa 3 Loket',
      ambience: 'Suasana Ramai · Area Layanan',
    ),
    MapFloor(
      tabLabel: 'Lantai 1 · Lobi',
      zoneName: 'Lobi Utama',
      floorLabel: 'Lantai 1',
      availability: 'Tersisa 8 Kursi',
      ambience: 'Suasana Ramah · Diskusi Ringan',
    ),
    MapFloor(
      tabLabel: 'Lantai 2 · Belajar',
      zoneName: 'Zona Belajar Mandiri',
      floorLabel: 'Lantai 2',
      availability: 'Tersisa 12 Meja',
      ambience: 'Suasana Sangat Hening · Akustik Redam',
    ),
  ];

  // Indeks lantai yang aktif saat halaman dibuka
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

  // Nama zona harus sama dengan zona anggota di FriendDummy
  static const List<MapZone> zones = [
    MapZone(name: 'Pusat Layanan Sirkulasi', x: 0.62, y: 0.60),
    MapZone(name: 'Lobi Utama · Lantai 1', x: 0.82, y: 0.72),
    MapZone(name: 'Rak Sastra · Lantai 1', x: 0.66, y: 0.17),
    MapZone(name: 'Zona Belajar Mandiri', x: 0.24, y: 0.52),
    MapZone(name: 'Meja B-12 · Lantai 2', x: 0.38, y: 0.28),
    MapZone(name: 'Multimedia · Lantai 2', x: 0.86, y: 0.40),
    MapZone(name: 'Ruang Diskusi · Lantai 2', x: 0.15, y: 0.22),
  ];

  // Simulasi posisi yang terbaca BLE Beacon saat berbagi lokasi dinyalakan
  static MapZone get detectedZone => zones[3];

  // Anggota (bukan teman) yang memilih tampil anonim
  static const Set<String> anonymousMemberIds = {'d3'};

  static MapZone? zoneByName(String name) {
    for (final zone in zones) {
      if (zone.name == name) return zone;
    }
    return null;
  }
}
