import 'package:latlong2/latlong.dart';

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

// Zona di area Open Library Telkom University beserta koordinat GPS-nya
class MapZone {
  final String name;
  final double latitude;
  final double longitude;

  const MapZone({
    required this.name,
    required this.latitude,
    required this.longitude,
  });

  LatLng get point => LatLng(latitude, longitude);
}

class MapPerson {
  final String name;
  final String zone;
  final String? avatarAsset;
  final bool isFriend;
  // Koordinat dari server; kosong pada data dummy (dipakai posisi zonanya)
  final double? latitude;
  final double? longitude;

  const MapPerson({
    required this.name,
    required this.zone,
    this.avatarAsset,
    required this.isFriend,
    this.latitude,
    this.longitude,
  });

  String get shortName => name.split(' ').first;
  String get shortZone => zone.split(' · ').first;
}
