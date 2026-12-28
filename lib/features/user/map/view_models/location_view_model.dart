import 'package:library_mobile/data/dummy/map_dummy.dart';
import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:library_mobile/core/network/auth_session.dart';
import 'package:library_mobile/data/repositories/member_library.dart';
import 'package:library_mobile/features/user/map/view_models/library_layout.dart';
import 'package:library_mobile/data/models/friend_model.dart';
import 'package:library_mobile/data/models/map_model.dart';

enum VisibilityFilter { all, friends }

enum GpsTrackingState { off, locating, liveInLibrary, outsideRadius, simulated, manual }

// Mengelola status berbagi lokasi, GPS live, geofence radius perpustakaan, dan privasi
class LocationViewModel extends ChangeNotifier {
  LocationViewModel._() {
    AuthSession.instance.addListener(syncAccount);
  }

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
  int _gpsVersion = 0;

  MapZone? get myZone => _myZone;
  LatLng? get liveGpsPoint => _liveGpsPoint;
  double? get distanceMeters => _distanceMeters;
  GpsTrackingState get gpsState => _gpsState;
  bool get isSharing => _gpsState != GpsTrackingState.off;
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
    if (zonePoint == null || !LibraryLayout.isWithinLibraryRadius(zonePoint)) {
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
      case GpsTrackingState.manual:
        return 'Check-in manual';
      case GpsTrackingState.simulated:
        return 'GPS Aktif · Area Perpustakaan';
      case GpsTrackingState.off:
        return 'GPS Nonaktif';
    }
  }

  // Ganti akun mengembalikan berbagi lokasi ke posisi mati
  void syncAccount() {
    final current = AuthSession.instance.isOffline ? 'offline' : AuthSession.instance.accessToken;
    if (current == _owner) return;
    _clear();
    _owner = current;
  }

  void startSharing() {
    if (!LibraryLayout.ready) return;
    final simulate = disableDeviceGps && LibraryLayout.offline;
    _myZone = simulate ? MapDummy.detectedZone : null;
    _gpsState = simulate ? GpsTrackingState.simulated : GpsTrackingState.locating;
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
    _stopGpsStream();
    _myZone = zone;
    _liveGpsPoint = null;
    _distanceMeters = null;
    _gpsState = GpsTrackingState.manual;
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
    final version = _gpsVersion;
    try {
      final enabled = await Geolocator.isLocationServiceEnabled();
      if (version != _gpsVersion) return;
      if (!enabled || !isSharing) {
        _onGpsUnavailable(version);
        return;
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (version != _gpsVersion || !isSharing) return;

      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        _onGpsUnavailable(version);
        return;
      }

      final initial = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 10),
        ),
      );
      if (version != _gpsVersion || !isSharing) return;
      _applyPosition(initial);

      _positionSub = Geolocator.getPositionStream(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          distanceFilter: 3,
        ),
      ).listen(
        _applyPosition,
        onError: (_) => _onGpsUnavailable(version),
      );
    } catch (_) {
      _onGpsUnavailable(version);
    }
  }

  // Evaluasi koordinat GPS terhadap radius perpustakaan (juga dipakai pengujian)
  void applyCoordinates(double latitude, double longitude) {
    if (!isSharing) return;
    final meters = Geolocator.distanceBetween(
      latitude,
      longitude,
      LibraryLayout.libraryCenter.latitude,
      LibraryLayout.libraryCenter.longitude,
    );
    _distanceMeters = meters;

    // Jika di luar radius 50m, posisi tidak ditampilkan di peta
    if (meters <= LibraryLayout.libraryRadiusMeters) {
      final point = LatLng(latitude, longitude);
      _liveGpsPoint = point;
      _myZone = LibraryLayout.nearestZone(point);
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

  void _onGpsUnavailable(int version) {
    if (version != _gpsVersion || !isSharing) return;
    if (!LibraryLayout.offline) {
      stopSharing();
      return;
    }
    _myZone = MapDummy.detectedZone;
    _liveGpsPoint = null;
    _gpsState = GpsTrackingState.simulated;
    notifyListeners();
  }

  void _stopGpsStream() {
    _gpsVersion++;
    _positionSub?.cancel();
    _positionSub = null;
  }

  // Daftar anggota yang sedang berbagi lokasi di area perpustakaan
  List<MapPerson> visiblePeople([String query = '']) {
    final sources = <FriendModel>[
      ...MemberLibrary.instance.friends,
      if (_filter == VisibilityFilter.all) ...[
        ...MemberLibrary.instance.requests,
        ...MemberLibrary.instance.directory,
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
    final zone = LibraryLayout.zoneByName(zoneName);
    if (zone == null) return false;
    return LibraryLayout.isWithinLibraryRadius(zone.point);
  }

  MapPerson _toPerson(FriendModel member) {
    final isFriend = member.status == FriendStatus.accepted;
    // Teman melihat nama asli; anggota lain bisa tampil anonim
    final anonymous =
        LibraryLayout.offline && !isFriend && MapDummy.anonymousMemberIds.contains(member.id);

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
