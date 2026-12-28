import 'package:latlong2/latlong.dart';
import 'package:library_mobile/data/dummy/map_dummy.dart';
import 'package:library_mobile/data/models/map_model.dart';
import 'package:library_mobile/data/repositories/member_library.dart';

// Denah online berasal dari /library/info. Data kursi contoh hanya ada di mode offline.
abstract final class LibraryLayout {
  static MemberLibrary get _library => MemberLibrary.instance;
  static bool get offline => _library.offline;
  static bool get ready =>
      _library.info != null && zones.isNotEmpty && floors.isNotEmpty;

  static String get libraryName => _library.info!.name;
  static String get libraryAddress =>
      offline ? MapDummy.libraryAddress : _library.info!.shortAddress;
  static LatLng get libraryCenter =>
      LatLng(_library.info!.latitude, _library.info!.longitude);
  static double get libraryRadiusMeters => _library.info!.radiusMeters;
  static List<MapZone> get zones =>
      offline ? MapDummy.zones : _library.info?.zones ?? const [];
  static List<MapFloor> get floors => offline
      ? MapDummy.floors
      : [
          for (final zone in zones)
            if (zone.tab != null)
              MapFloor(
                tabLabel: zone.tab!,
                zoneName: zone.name,
                floorLabel: _library.info!.category,
                availability: '',
                ambience: _library.info!.openingHours,
              ),
        ];
  static bool isWithinLibraryRadius(LatLng point) =>
      ready &&
      const Distance().as(LengthUnit.Meter, point, libraryCenter) <=
          libraryRadiusMeters;

  static MapZone? zoneByName(String name) =>
      zones.where((z) => z.name == name).firstOrNull;

  static MapZone nearestZone(LatLng point) {
    const distance = Distance();
    return zones.reduce(
      (a, b) => distance(point, a.point) <= distance(point, b.point) ? a : b,
    );
  }
}
