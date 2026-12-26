import 'package:flutter/foundation.dart';
import 'package:library_mobile/data/models/friend_model.dart';

// Data dummy bersama untuk FriendsView, ProfilePage, NotificationsView, dan peta.
class FriendDummy {
  FriendDummy._();

  static final ValueNotifier<int> changes = ValueNotifier<int>(0);
  static final List<FriendModel> _all = _build();

  static List<FriendModel> _build() {
    final now = DateTime.now();
    return [
      FriendModel(
        id: 'f1',
        name: 'Budi Santoso',
        memberCode: '#103022400101',
        zone: 'Meja B-12 · Lantai 2',
        isOnline: true,
        avatarAsset: 'assets/images/profilePic/hota.jpg',
        status: FriendStatus.accepted,
      ),
      FriendModel(
        id: 'f2',
        name: 'Sarah Wijaya',
        memberCode: '#103022400118',
        zone: 'Rak Sastra · Lantai 1',
        isOnline: true,
        avatarAsset: 'assets/images/profilePic/LS.jpg',
        status: FriendStatus.accepted,
      ),
      FriendModel(
        id: 'f3',
        name: 'Rian Pratama',
        memberCode: '#103022400125',
        zone: 'Multimedia · Lantai 2',
        isOnline: true,
        avatarAsset: 'assets/images/profilePic/UY.jpg',
        status: FriendStatus.accepted,
      ),
      FriendModel(
        id: 'r1',
        name: 'Dina Kartika',
        memberCode: '#103022400204',
        zone: 'Lobi Utama · Lantai 1',
        isOnline: true,
        requestedAt: now,
        status: FriendStatus.incoming,
      ),
      FriendModel(
        id: 'r2',
        name: 'Fajar Nugroho',
        memberCode: '#103022400219',
        zone: 'Ruang Diskusi · Lantai 2',
        isOnline: false,
        requestedAt: now.subtract(const Duration(days: 2)),
        status: FriendStatus.incoming,
      ),
      FriendModel(
        id: 'd1',
        name: 'Nadia Putri',
        memberCode: '#103022400305',
        zone: 'Zona Belajar Mandiri',
        isOnline: true,
        status: FriendStatus.directory,
      ),
      FriendModel(
        id: 'd2',
        name: 'Agus Setiawan',
        memberCode: '#103022400312',
        zone: 'Luar Perpustakaan',
        isOnline: false,
        status: FriendStatus.directory,
      ),
      FriendModel(
        id: 'd3',
        name: 'Siti Rahma',
        memberCode: '#103022400328',
        zone: 'Pusat Layanan Sirkulasi',
        isOnline: true,
        status: FriendStatus.directory,
      ),
    ];
  }

  static List<FriendModel> get friends =>
      _all.where((f) => f.status == FriendStatus.accepted).toList();

  static List<FriendModel> get requests =>
      _all.where((f) => f.status == FriendStatus.incoming).toList();

  static List<FriendModel> get directory =>
      _all.where((f) => f.status == FriendStatus.directory).toList();

  static void acceptRequest(String id) {
    final item = _findById(id);
    if (item == null || item.status != FriendStatus.incoming) return;
    item.status = FriendStatus.accepted;
    changes.value++;
  }

  static void rejectRequest(String id) {
    final item = _findById(id);
    if (item == null || item.status != FriendStatus.incoming) return;
    item.status = FriendStatus.directory;
    changes.value++;
  }

  static void removeFriend(String id) {
    final item = _findById(id);
    if (item == null || item.status != FriendStatus.accepted) return;
    item.status = FriendStatus.directory;
    changes.value++;
  }

  // Kembalikan pesan hasil agar UI bisa menampilkan konfirmasi langsung.
  static String addByQuery(String rawInput) {
    final query = rawInput.trim().toLowerCase();
    if (query.isEmpty) return 'Masukkan nama atau ID kartu anggota.';

    final normalized = query.replaceFirst('#', '');
    for (final item in _all) {
      final code = item.memberCode.toLowerCase().replaceFirst('#', '');
      final matchesCode = code == normalized;
      final matchesName = item.name.toLowerCase() == query;
      if (matchesCode || matchesName) {
        if (item.status == FriendStatus.accepted) {
          return '${item.name} sudah ada di daftar teman.';
        }
        item.status = FriendStatus.accepted;
        changes.value++;
        return '${item.name} ditambahkan ke daftar teman.';
      }
    }
    return 'Anggota dengan kode "$rawInput" tidak ditemukan.';
  }

  static void addFromDirectory(String id) {
    final item = _findById(id);
    if (item == null || item.status != FriendStatus.directory) return;
    item.status = FriendStatus.accepted;
    changes.value++;
  }

  static List<FriendModel> searchDirectory(String query) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return directory;
    return directory.where((f) {
      return f.name.toLowerCase().contains(q) ||
          f.memberCode.toLowerCase().contains(q);
    }).toList();
  }

  static FriendModel? _findById(String id) {
    for (final item in _all) {
      if (item.id == id) return item;
    }
    return null;
  }

  // Dipakai pengujian agar setiap test mulai dari state awal yang bersih.
  @visibleForTesting
  static void reset() {
    _all
      ..clear()
      ..addAll(_build());
    changes.value++;
  }
}
