
class MapFloor {
  final String tabLabel;
  final String zoneName;
  final String floorLabel;
  final String availability;
  final String ambience;

  const MapFloor({
    required this.tabLabel,
    required this.zoneName,
    required this.floorLabel,
    required this.availability,
    required this.ambience,
  });
}


class MapFriend {
  final String name;
  final String location;
  final String? avatarAsset;

  const MapFriend({
    required this.name,
    required this.location,
    this.avatarAsset,
  });
}

// Zona perpustakaan beserta posisinya di peta (pecahan lebar x dan tinggi y)
class MapZone {
  final String name;
  final double x;
  final double y;

  const MapZone({required this.name, required this.x, required this.y});
}

// Anggota yang tampil di peta
class MapPerson {
  final String name;
  final String zone;
  final String? avatarAsset;
  final bool isFriend;

  const MapPerson({
    required this.name,
    required this.zone,
    this.avatarAsset,
    required this.isFriend,
  });

  // Label pendek untuk pin dan daftar
  String get shortName => name.split(' ').first;
  String get shortZone => zone.split(' · ').first;
}
