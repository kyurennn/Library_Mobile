import 'dart:async';

import 'package:library_mobile/core/constants/api_endpoints.dart';
import 'package:library_mobile/core/network/api_client.dart';
import 'package:library_mobile/core/network/auth_session.dart';

// Memberi tahu server bahwa anggota sedang memakai aplikasi, supaya teman
// melihatnya online. Server menganggap offline setelah 60 detik tanpa kabar.
class PresenceService {
  PresenceService({ApiClient? client}) : _client = client ?? ApiClient.instance;

  static const Duration interval = Duration(seconds: 30);

  final ApiClient _client;
  final AuthSession _session = AuthSession.instance;
  Timer? _timer;
  Future<void> _queue = Future.value();
  int _pending = 0;

  // Hanya anggota yang login; petugas dan mode offline tidak punya status
  bool get _hasPresence => _session.isAuthenticated && _session.isMember;

  void start() {
    if (_timer != null || !_hasPresence) return;
    _enqueue(goOnline);
    _timer = Timer.periodic(interval, (_) {
      // Lewati putaran ini kalau permintaan sebelumnya belum selesai
      if (_pending == 0) _enqueue(goOnline);
    });
  }

  // Aplikasi ditinggalkan: teman langsung melihat status offline
  void pause() {
    if (_timer == null) return;
    stop();
    _enqueue(goOffline);
  }

  void stop() {
    _timer?.cancel();
    _timer = null;
  }

  Future<void> goOnline() async => _client.put(ApiEndpoints.presence);

  Future<void> goOffline() async => _client.delete(ApiEndpoints.presence);

  // Diantrekan supaya DELETE tidak didahului PUT yang tertinggal
  void _enqueue(Future<void> Function() send) {
    final token = _session.accessToken;
    _pending++;
    _queue = _queue.then((_) async {
      try {
        // Akun bisa sudah berganti selagi menunggu giliran
        if (token != null && token == _session.accessToken) await send();
      } catch (_) {
        // Status online tidak penting sampai perlu pesan; dicoba lagi nanti
      } finally {
        _pending--;
      }
    });
  }
}
