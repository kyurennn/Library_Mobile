import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:library_mobile/core/network/api_exception.dart';
import 'package:library_mobile/core/network/auth_session.dart';
import 'package:library_mobile/data/models/map_model.dart';
import 'package:library_mobile/data/services/location_service.dart';

enum VisibilityFilter { all, friends }

enum GpsTrackingState {
  off,
  locating,
  liveInLibrary,
  outsideRadius,
  unavailable,
}

// Mengelola status berbagi lokasi, GPS live, geofence radius perpustakaan, dan privasi
class LocationViewModel extends ChangeNotifier {
  LocationViewModel._() {
    AuthSession.instance.addListener(syncAccount);
  }

  static final LocationViewModel instance = LocationViewModel._();

  // Matikan pembacaan sensor perangkat saat pengujian widget agar deterministik
  @visibleForTesting
  static bool disableDeviceGps = false;

  // Jeda pembaruan posisi dan daftar anggota saat peta terbuka
  static const Duration refreshInterval = Duration(seconds: 4);

  // Jeda pengiriman posisi saat anggota sedang di halaman lain
  static const Duration shareInterval = Duration(seconds: 15);

  // Jeda sebelum GPS yang gagal dibaca dicoba lagi
  static const Duration gpsRetryDelay = Duration(seconds: 30);

  // Check-in manual lepas setelah anggota berpindah sejauh ini. Jarak dua zona
  // terdekat sekitar 17 meter.
  static const double checkInRangeMeters = 15;

  LocationService? _service;
  LocationService get service => _service ??= LocationService();
  @visibleForTesting
  set service(LocationService value) => _service = value;

  bool _sharing = false;
  LatLng? _devicePoint; // GPS asli terakhir
  LatLng? _serverPoint;
  String? _manualZone;
  LatLng? _manualPoint; // Posisi GPS saat check-in manual
  MapPlace? _serverLibrary;
  List<MapZone> _serverZones = const [];
  List<MapFloor> _serverFloors = const [];
  List<MapPerson> _serverPeople = const [];
  String? _errorMessage;
  Timer? _timer;
  bool _mapOpen = false;
  AppLifecycleListener? _lifecycle;
  Future<void> _queue = Future.value();
  int _pendingSyncs = 0;
  int _session = 0;

  // Peta hanya untuk anggota yang sudah login
  bool get isOnline {
    final auth = AuthSession.instance;
    return auth.isAuthenticated && auth.isMember;
  }

  // Kosong selama data gedung dari server belum termuat
  MapPlace? get library => _serverLibrary;
  List<MapZone> get zones => _serverZones;
  List<MapFloor> get floors => _serverFloors;
  String? get errorMessage => _errorMessage;

  MapZone? zoneByName(String name) {
    for (final zone in zones) {
      if (zone.name == name) return zone;
    }
    return null;
  }

  MapZone? _myZone;
  double? _distanceMeters;
  GpsTrackingState _gpsState = GpsTrackingState.off;
  bool _anonymous = false;
  VisibilityFilter _filter = VisibilityFilter.all;
  int? _owner;
  StreamSubscription<Position>? _positionSub;
  Timer? _gpsRetry;

  // Naik setiap GPS dinyalakan atau dimatikan, supaya proses menyalakan yang
  // tertinggal tidak menghidupkan GPS lagi
  int _gpsRun = 0;

  MapZone? get myZone => _myZone;
  double? get distanceMeters => _distanceMeters;
  GpsTrackingState get gpsState => _gpsState;
  bool get isSharing => _sharing;
  bool get isAnonymous => _anonymous;
  VisibilityFilter get filter => _filter;

  bool get isOutsideRadius => _gpsState == GpsTrackingState.outsideRadius;

  // Titik yang tampil di peta: null saat berbagi mati atau berada di luar radius
  LatLng? get activePoint {
    if (!isSharing || isOutsideRadius) return null;
    return _gpsState == GpsTrackingState.liveInLibrary ? _serverPoint : null;
  }

  String get statusChipLabel {
    if (!isSharing) return 'GPS Nonaktif';
    switch (_gpsState) {
      case GpsTrackingState.liveInLibrary:
        final meters = _distanceMeters?.round() ?? 0;
        return 'GPS Live · ${meters}m dari pusat';
      case GpsTrackingState.outsideRadius:
        return 'Di luar radius ${library?.radiusLabel ?? ''} · Tersembunyi';
      case GpsTrackingState.locating:
        return 'Mencari sinyal GPS...';
      case GpsTrackingState.unavailable:
        return 'GPS tidak tersedia · Tidak dibagikan';
      case GpsTrackingState.off:
        return 'GPS Nonaktif';
    }
  }

  // Ganti akun mengembalikan berbagi lokasi ke posisi mati
  void syncAccount() {
    final current = AuthSession.instance.currentUser?.id;
    if (current == _owner) return;
    _clear();
    _owner = current;
    notifyListeners();
  }

  // Dipanggil saat halaman peta dibuka
  void startLive() {
    _mapOpen = true;
    _lifecycle ??= AppLifecycleListener(
      onPause: _pause,
      onResume: () => _resume(askPermission: false),
    );
    _resume();
  }

  // Dipanggil saat halaman peta ditutup. Kalau anggota sedang berbagi lokasi,
  // posisinya tetap dikirim supaya teman masih bisa melihatnya.
  void stopLive() {
    _mapOpen = false;
    if (isOnline && _sharing) {
      _startTimer();
    } else {
      _pause();
    }
  }

  void _startTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(
      _mapOpen ? refreshInterval : shareInterval,
      (_) => _requestSync(),
    );
  }

  void _resume({bool askPermission = true}) {
    if (!_mapOpen && !_sharing) return;
    if (_sharing && !disableDeviceGps && _positionSub == null) {
      unawaited(_startGpsTracking(askPermission: askPermission));
    }
    if (!isOnline) return;
    _startTimer();
    _requestSync();
  }

  // Aplikasi ditinggalkan: berhenti membaca GPS dan hapus posisi di server
  void _pause() {
    _timer?.cancel();
    _timer = null;
    _stopGpsStream();
    if (!isOnline || !_sharing) return;
    _deleteFromServer();
    // Anggota bisa sudah pindah saat kembali, jadi titik lama dibuang
    _devicePoint = null;
    _serverPoint = null;
    _myZone = null;
    _distanceMeters = null;
    _gpsState = GpsTrackingState.locating;
  }

  // Lewati putaran ini kalau permintaan sebelumnya belum selesai
  void _requestSync() {
    if (_pendingSyncs > 0) return;
    _enqueueSync();
  }

  // Semua permintaan diantrekan supaya DELETE tidak didahului PUT yang tertinggal
  void _enqueueSync() {
    final session = _session;
    _pendingSyncs++;
    _queue = _queue.then((_) => _sync(session)).whenComplete(() {
      if (session == _session) _pendingSyncs--;
    });
  }

  Future<void> _sync(int session) async {
    if (session != _session || !isOnline) return;
    try {
      if (_serverLibrary == null || _serverZones.isEmpty) {
        final result = await service.getZones();
        if (session != _session) return;
        _serverLibrary = result.library;
        _serverZones = [for (final item in result.zones) item.zone];
        _serverFloors = [for (final item in result.zones) item.floor];
      }

      final point = _devicePoint;
      if (_sharing && point != null) {
        final result = await service.updateMyLocation(
          latitude: point.latitude,
          longitude: point.longitude,
          isAnonymous: _anonymous,
          zone: _manualZone,
        );
        if (session != _session) return;
        // Aplikasi bisa ditinggalkan selagi jawaban ini ditunggu
        if (_sharing && _devicePoint != null) _applyServerResult(result);
      }

      if (_mapOpen) {
        final people = await service.getMap(
          friendsOnly: _filter == VisibilityFilter.friends,
        );
        if (session != _session) return;
        _serverPeople = people;
      }
      _errorMessage = null;
    } catch (error) {
      // Semua kesalahan berhenti di sini, kalau lolos antreannya ikut macet
      if (session != _session) return;
      _errorMessage = error is! ApiException
          ? 'Data peta dari server tidak terbaca.'
          : error.statusCode == 404
          ? 'Fitur peta belum aktif di server.'
          : error.message;
    }
    notifyListeners();
  }

  void _applyServerResult(Map<String, dynamic> result) {
    _distanceMeters = (result['distanceMeters'] as num).toDouble();
    if (result['insideRadius'] != true) {
      _serverPoint = null;
      _myZone = null;
      _gpsState = GpsTrackingState.outsideRadius;
      return;
    }
    _serverPoint = LatLng(
      (result['latitude'] as num).toDouble(),
      (result['longitude'] as num).toDouble(),
    );
    _myZone = zoneByName(result['zone'] as String);
    _gpsState = GpsTrackingState.liveInLibrary;
  }

  // Hasilnya false bila server belum menghapus posisinya
  Future<bool> _deleteFromServer() {
    final session = _session;
    final deleted = _queue.then((_) async {
      if (session != _session || !isOnline) return true;
      try {
        await service.deleteMyLocation();
        return true;
      } catch (error) {
        if (session != _session) return true;
        // Posisi tetap kedaluwarsa otomatis di server setelah 5 menit
        _errorMessage = error is ApiException
            ? error.message
            : 'Posisi belum terhapus di server.';
        notifyListeners();
        return false;
      }
    });
    _queue = deleted;
    return deleted;
  }

  void startSharing() {
    _sharing = true;
    _gpsState = GpsTrackingState.locating;
    notifyListeners();

    if (!disableDeviceGps) {
      unawaited(_startGpsTracking());
    }
  }

  // Hasilnya false bila posisi terakhir masih tersimpan di server
  Future<bool> stopSharing() {
    _stopGpsStream();
    _sharing = false;
    _devicePoint = null;
    _serverPoint = null;
    _clearCheckIn();
    _myZone = null;
    _distanceMeters = null;
    _gpsState = GpsTrackingState.off;
    notifyListeners();
    return _deleteFromServer();
  }

  void _clearCheckIn() {
    _manualZone = null;
    _manualPoint = null;
  }

  // Selisih yang masih dalam batas akurasi GPS belum dihitung pindah
  bool _leftCheckIn(LatLng point, double accuracy) {
    final start = _manualPoint;
    if (start == null) return false;
    final meters = Geolocator.distanceBetween(
      start.latitude,
      start.longitude,
      point.latitude,
      point.longitude,
    );
    return meters > math.max(checkInRangeMeters, accuracy);
  }

  // Mengembalikan pesan kesalahan bila check-in ditolak
  String? checkIn(MapZone zone) {
    if (_devicePoint == null) return 'Posisi GPS belum terbaca.';
    if (isOutsideRadius) {
      return 'Check-in hanya bisa dalam radius ${library?.radiusLabel ?? ''}.';
    }
    _manualZone = zone.name;
    _manualPoint = _devicePoint;
    _enqueueSync();
    return null;
  }

  void setAnonymous(bool value) {
    _anonymous = value;
    notifyListeners();
    _enqueueSync();
  }

  void setFilter(VisibilityFilter value) {
    _filter = value;
    notifyListeners();
    _enqueueSync();
  }

  Future<void> _startGpsTracking({bool askPermission = true}) async {
    _stopGpsStream();
    final run = _gpsRun;
    // Aplikasi bisa ditinggalkan atau berbagi dimatikan di sela setiap await
    bool cancelled() => run != _gpsRun;

    try {
      final enabled = await Geolocator.isLocationServiceEnabled();
      if (cancelled()) return;
      if (!enabled) {
        _gpsUnavailable();
        return;
      }

      var permission = await Geolocator.checkPermission();
      if (cancelled()) return;
      if (permission == LocationPermission.denied && askPermission) {
        permission = await Geolocator.requestPermission();
        if (cancelled()) return;
      }

      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        _gpsUnavailable();
        return;
      }

      final initial = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 10),
        ),
      );
      if (cancelled()) return;
      _applyPosition(initial);

      _positionSub = Geolocator.getPositionStream(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          distanceFilter: 3,
        ),
      ).listen(
        _applyPosition,
        onError: (_) => _gpsUnavailable(),
      );
    } catch (_) {
      if (!cancelled()) _gpsUnavailable();
    }
  }

  // Evaluasi koordinat GPS terhadap radius perpustakaan (juga dipakai pengujian)
  void applyCoordinates(
    double latitude,
    double longitude, {
    double accuracy = 0,
  }) {
    if (!isSharing) return;
    final first = _devicePoint == null;
    final point = LatLng(latitude, longitude);
    _devicePoint = point;
    final place = library;
    if (place == null) {
      // Radiusnya belum diketahui. Server yang menilai begitu posisi terkirim.
      _gpsState = GpsTrackingState.locating;
      notifyListeners();
      if (first) _enqueueSync();
      return;
    }

    final meters = Geolocator.distanceBetween(
      latitude,
      longitude,
      place.latitude,
      place.longitude,
    );
    _distanceMeters = meters;
    // Di luar radius, posisi tidak ditampilkan di peta
    final inside = meters <= place.radiusMeters;
    if (!inside || _leftCheckIn(point, accuracy)) _clearCheckIn();
    final moved = inside != (_gpsState == GpsTrackingState.liveInLibrary);
    if (!inside) {
      _serverPoint = null;
      _myZone = null;
      _gpsState = GpsTrackingState.outsideRadius;
    } else if (_gpsState != GpsTrackingState.liveInLibrary) {
      _gpsState = GpsTrackingState.locating;
    }
    notifyListeners();
    // Kirim segera saat pertama terbaca atau saat keluar/masuk radius
    if (first || moved) _enqueueSync();
  }

  void _applyPosition(Position pos) {
    // Posisinya sudah terbaca lagi, jadi GPS tidak perlu dinyalakan ulang
    _gpsRetry?.cancel();
    applyCoordinates(pos.latitude, pos.longitude, accuracy: pos.accuracy);
  }

  void _gpsUnavailable() {
    if (!isSharing) return;
    final stillFailing = _gpsState == GpsTrackingState.unavailable;
    _devicePoint = null;
    _serverPoint = null;
    _myZone = null;
    _gpsState = GpsTrackingState.unavailable;
    if (!stillFailing) _deleteFromServer();
    // GPS atau izinnya bisa dinyalakan belakangan selagi aplikasi masih terbuka
    _gpsRetry?.cancel();
    _gpsRetry = Timer(
      gpsRetryDelay,
      () => _startGpsTracking(askPermission: false),
    );
    notifyListeners();
  }

  void _stopGpsStream() {
    _gpsRun++;
    _gpsRetry?.cancel();
    _gpsRetry = null;
    _positionSub?.cancel();
    _positionSub = null;
  }

  // Daftar anggota yang sedang berbagi lokasi di area perpustakaan
  List<MapPerson> visiblePeople([String query = '']) {
    final q = query.trim().toLowerCase();
    bool matches(MapPerson p) =>
        q.isEmpty ||
        p.name.toLowerCase().contains(q) ||
        p.zone.toLowerCase().contains(q);

    return _serverPeople
        .where((p) => _filter == VisibilityFilter.all || p.isFriend)
        .where(matches)
        .toList();
  }

  void _clear() {
    _stopGpsStream();
    _timer?.cancel();
    _timer = null;
    _mapOpen = false;
    _session++;
    _pendingSyncs = 0;
    _queue = Future.value();
    _sharing = false;
    _devicePoint = null;
    _serverPoint = null;
    _clearCheckIn();
    _serverLibrary = null;
    _serverZones = const [];
    _serverFloors = const [];
    _serverPeople = const [];
    _errorMessage = null;
    _myZone = null;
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
