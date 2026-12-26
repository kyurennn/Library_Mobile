import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:library_mobile/data/models/user_model.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Sesi autentikasi aktif. Disimpan di memori dan di perangkat (shared_preferences)
// supaya pengguna tidak perlu login ulang setiap aplikasi dibuka.
class AuthSession extends ChangeNotifier {
  AuthSession._();

  static final AuthSession instance = AuthSession._();

  static const String _tokenKey = 'auth_access_token';
  static const String _userKey = 'auth_user';

  String? _accessToken;
  UserModel? _currentUser;
  bool _offline = false;
  bool _expired = false;

  String? get accessToken => _accessToken;
  UserModel? get currentUser => _currentUser;
  bool get isAuthenticated => _accessToken != null && _accessToken!.isNotEmpty;

  // Pengguna memakai mode offline tanpa akun
  bool get isOffline => _offline;

  // Akun anggota (tampilan user). STAFF/ADMIN memakai tampilan pegawai.
  bool get isMember => (_currentUser?.role ?? 'MEMBER') == 'MEMBER';

  // Pulihkan sesi dari perangkat. Dipanggil sekali di main() sebelum runApp.
  Future<void> restore() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString(_tokenKey);
      final userJson = prefs.getString(_userKey);
      if (token == null || token.isEmpty || userJson == null) return;
      _currentUser = UserModel.fromJson(
        jsonDecode(userJson) as Map<String, dynamic>,
      );
      _accessToken = token;
    } catch (_) {
      // Data sesi rusak atau penyimpanan tidak tersedia: anggap belum login
      _accessToken = null;
      _currentUser = null;
    }
  }

  void setSession({required String accessToken, required UserModel user}) {
    _accessToken = accessToken;
    _currentUser = user;
    _offline = false;
    _expired = false;
    unawaited(_save());
    notifyListeners();
  }

  void updateUser(UserModel user) {
    _currentUser = user;
    unawaited(_save());
    notifyListeners();
  }

  // Masuk mode offline tanpa akun; peran bisa dipilih untuk coba tampilan anggota/petugas
  void startOffline({String role = 'MEMBER'}) {
    _clearState();
    _offline = true;
    if (role != 'MEMBER') {
      _currentUser = UserModel(
        id: 0,
        name: role == 'ADMIN' ? 'Agnes Tachyon' : 'Wisadel',
        username: role == 'ADMIN' ? 'Agnes Tachyon' : 'wisadel',
        email: role == 'ADMIN'
            ? 'admin@athenaeum.id'
            : 'staff@athenaeum.id',
        role: role,
        staffCode: role == 'ADMIN' ? 'ADM-001' : 'STF-001',
        isActive: true,
      );
    }
    notifyListeners();
  }

  // Keluar atas permintaan pengguna
  void clear() {
    _clearState();
    notifyListeners();
  }

  // Sesi ditolak server (401): bersihkan dan beri tahu pendengar
  void expire() {
    _clearState();
    _expired = true;
    notifyListeners();
  }

  // True satu kali setelah sesi berakhir; dipakai App untuk membuka halaman login
  bool takeExpired() {
    final value = _expired;
    _expired = false;
    return value;
  }

  void _clearState() {
    _accessToken = null;
    _currentUser = null;
    _offline = false;
    _expired = false;
    unawaited(_save());
  }

  Future<void> _save() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = _accessToken;
      final user = _currentUser;
      if (token == null || user == null) {
        await prefs.remove(_tokenKey);
        await prefs.remove(_userKey);
        return;
      }
      await prefs.setString(_tokenKey, token);
      await prefs.setString(_userKey, jsonEncode(user.toJson()));
    } catch (_) {
      // Gagal menyimpan tidak boleh mengganggu alur login
    }
  }
}
