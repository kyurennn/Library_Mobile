import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:library_mobile/core/network/auth_session.dart';
import 'package:library_mobile/data/dummy/friend_dummy.dart';
import 'package:library_mobile/data/dummy/map_dummy.dart';
import 'package:library_mobile/data/models/friend_model.dart';
import 'package:library_mobile/data/models/map_model.dart';

enum VisibilityFilter { all, friends }

enum GpsTrackingState { off, locating, liveInLibrary, outsideRadius, simulated }

// Mengelola status berbagi lokasi, GPS live, geofence radius perpustakaan, dan privasi
class LocationViewModel extends ChangeNotifier {
  LocationViewModel._();

  static final LocationViewModel instance = LocationViewModel._();

  // Matikan pembacaan sensor perangkat saat pengujian widget agar deterministik
  @visibleForTesting
  static bool disableDeviceGps = false;

  MapZone? _myZone;
  LatLng? _liveGpsPoint;
  double? _distanceMeters;
  GpsTrackingState _gpsState = GpsTrackingState.off;
  bool _anonymous = false;
  VisibilityFilter _filter = VisibilityFilter.all;
  String? _owner;
  StreamSubscription<Position>? _positionSub;

  MapZone? get myZone => _myZone;
  LatLng? get liveGpsPoint => _liveGpsPoint;
  double? get distanceMeters => _distanceMeters;
  GpsTrackingState get gpsState => _gpsState;
  bool get isSharing => _myZone != null;
  bool get isAnonymous => _anonymous;
  VisibilityFilter get filter => _filter;

  bool get isOutsideRadius => _gpsState == GpsTrackingState.outsideRadius;

  // Titik yang tampil di peta: null saat berbagi mati atau berada di luar radius 50m
  LatLng? get activePoint {
    if (!isSharing || isOutsideRadius) return null;
    if (_gpsState == GpsTrackingState.liveInLibrary && _liveGpsPoint != null) {
      return _liveGpsPoint;
    }
    final zonePoint = _myZone?.point;
    if (zonePoint == null || !MapDummy.isWithinLibraryRadius(zonePoint)) {
      return null;
    }
    return zonePoint;
  }

  String get statusChipLabel {
    if (!isSharing) return 'GPS Nonaktif';
    switch (_gpsState) {
      case GpsTrackingState.liveInLibrary:
        final meters = _distanceMeters?.round() ?? 0;
        return 'GPS Live · ${meters}m dari pusat';
      case GpsTrackingState.outsideRadius:
        return 'Di luar radius 50m · Tersembunyi';
      case GpsTrackingState.locating:
        return 'Mencari sinyal GPS...';
      case GpsTrackingState.simulated:
        return 'GPS Aktif · Area Perpustakaan';
      case GpsTrackingState.off:
        return 'GPS Nonaktif';
    }
  }

  // Ganti akun mengembalikan berbagi lokasi ke posisi mati
  void syncAccount() {
    final current = AuthSession.instance.currentUser?.username;
    if (current == _owner) return;
    _clear();
    _owner = current;
  }

  void startSharing() {
    _myZone = _myZone ?? MapDummy.detectedZone;
    _gpsState = disableDeviceGps
        ? GpsTrackingState.simulated
        : GpsTrackingState.locating;
    notifyListeners();

    if (!disableDeviceGps) {
      unawaited(_startGpsTracking());
    }
  }

  void stopSharing() {
    _stopGpsStream();
    _myZone = null;
    _liveGpsPoint = null;
    _distanceMeters = null;
    _gpsState = GpsTrackingState.off;
    notifyListeners();
  }

  void checkIn(MapZone zone) {
    _myZone = zone;
    _liveGpsPoint = null;
    _distanceMeters = null;
    _gpsState = GpsTrackingState.simulated;
    notifyListeners();
  }

  void setAnonymous(bool value) {
    _anonymous = value;
    notifyListeners();
  }

  void setFilter(VisibilityFilter value) {
    _filter = value;
    notifyListeners();
  }

  Future<void> _startGpsTracking() async {
    _stopGpsStream();
    try {
      final enabled = await Geolocator.isLocationServiceEnabled();
      if (!enabled || !isSharing) {
        _fallbackToSimulated();
        return;
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (!isSharing) return;

      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        _fallbackToSimulated();
        return;
      }

      final initial = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 10),
        ),
      );
      if (!isSharing) return;
      _applyPosition(initial);

      _positionSub = Geolocator.getPositionStream(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          distanceFilter: 3,
        ),
      ).listen(
        _applyPosition,
        onError: (_) => _fallbackToSimulated(),
      );
    } catch (_) {
      _fallbackToSimulated();
    }
  }

  // Evaluasi koordinat GPS terhadap radius perpustakaan (juga dipakai pengujian)
  void applyCoordinates(double latitude, double longitude) {
    if (!isSharing) return;
    final meters = Geolocator.distanceBetween(
      latitude,
      longitude,
      MapDummy.libraryCenter.latitude,
      MapDummy.libraryCenter.longitude,
    );
    _distanceMeters = meters;

    // Jika di luar radius 50m, posisi tidak ditampilkan di peta
    if (meters <= MapDummy.libraryRadiusMeters) {
      final point = LatLng(latitude, longitude);
      _liveGpsPoint = point;
      _myZone = MapDummy.nearestZone(point);
      _gpsState = GpsTrackingState.liveInLibrary;
    } else {
      _liveGpsPoint = null;
      _gpsState = GpsTrackingState.outsideRadius;
    }
    notifyListeners();
  }

  void _applyPosition(Position pos) {
    applyCoordinates(pos.latitude, pos.longitude);
  }

  void _fallbackToSimulated() {
    if (!isSharing) return;
    _liveGpsPoint = null;
    _gpsState = GpsTrackingState.simulated;
    notifyListeners();
  }

  void _stopGpsStream() {
    _positionSub?.cancel();
    _positionSub = null;
  }

  // Daftar anggota yang sedang berbagi lokasi di area perpustakaan
  List<MapPerson> visiblePeople([String query = '']) {
    final sources = <FriendModel>[
      ...FriendDummy.friends,
      if (_filter == VisibilityFilter.all) ...[
        ...FriendDummy.requests,
        ...FriendDummy.directory,
      ],
    ];
    final q = query.trim().toLowerCase();

    return [
      for (final member in sources)
        if (member.isOnline && _isMemberInRadius(member.zone))
          _toPerson(member),
    ].where((p) {
      return q.isEmpty ||
          p.name.toLowerCase().contains(q) ||
          p.zone.toLowerCase().contains(q);
    }).toList();
  }

  bool _isMemberInRadius(String zoneName) {
    final zone = MapDummy.zoneByName(zoneName);
    if (zone == null) return false;
    return MapDummy.isWithinLibraryRadius(zone.point);
  }

  MapPerson _toPerson(FriendModel member) {
    final isFriend = member.status == FriendStatus.accepted;
    // Teman melihat nama asli; anggota lain bisa tampil anonim
    final anonymous =
        !isFriend && MapDummy.anonymousMemberIds.contains(member.id);

    return MapPerson(
      name: anonymous ? 'Anonim' : member.name,
      zone: member.zone,
      avatarAsset: anonymous ? null : member.avatarAsset,
      isFriend: isFriend,
    );
  }

  void _clear() {
    _stopGpsStream();
    _myZone = null;
    _liveGpsPoint = null;
    _distanceMeters = null;
    _gpsState = GpsTrackingState.off;
    _anonymous = false;
    _filter = VisibilityFilter.all;
  }

  @visibleForTesting
  void reset() {
    _clear();
    _owner = null;
    notifyListeners();
  }
}
