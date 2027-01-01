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
  final String? avatarUrl;

  const MapFriend({
    required this.name,
    required this.location,
    this.avatarAsset,
    this.avatarUrl,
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

// Gedung perpustakaan: pusat peta dan batas radius berbagi lokasi
class MapPlace {
  final String name;
  final String address;
  final double latitude;
  final double longitude;
  final double radiusMeters;

  const MapPlace({
    required this.name,
    required this.address,
    required this.latitude,
    required this.longitude,
    required this.radiusMeters,
  });

  factory MapPlace.fromJson(Map<String, dynamic> json) {
    return MapPlace(
      name: json['name'] as String,
      address: json['address'] as String,
      latitude: (json['latitude'] as num).toDouble(),
      longitude: (json['longitude'] as num).toDouble(),
      radiusMeters: (json['radiusMeters'] as num).toDouble(),
    );
  }

  LatLng get center => LatLng(latitude, longitude);
  String get shortAddress => address.split(' · ').first;
  String get radiusLabel => '${radiusMeters.round()}m';

  bool contains(LatLng point) =>
      const Distance().as(LengthUnit.Meter, point, center) <= radiusMeters;
}

class MapPerson {
  final String name;
  final String zone;
  final String? avatarAsset;
  final String? avatarUrl;
  final bool isFriend;
  // Koordinat dari server; kosong pada data dummy (dipakai posisi zonanya)
  final double? latitude;
  final double? longitude;

  const MapPerson({
    required this.name,
    required this.zone,
    this.avatarAsset,
    this.avatarUrl,
    required this.isFriend,
    this.latitude,
    this.longitude,
  });

  String get shortName => name.split(' ').first;
  String get shortZone => zone.split(' · ').first;

  MapFriend toMapFriend() => MapFriend(
        name: name,
        location: zone,
        avatarAsset: avatarAsset,
        avatarUrl: avatarUrl,
      );
}
