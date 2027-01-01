import 'package:flutter/foundation.dart';
import 'package:library_mobile/core/constants/api_endpoints.dart';
import 'package:library_mobile/core/network/api_client.dart';
import 'package:library_mobile/core/network/auth_session.dart';
import 'package:library_mobile/data/dummy/friend_dummy.dart';
import 'package:library_mobile/data/models/book_model.dart';
import 'package:library_mobile/data/models/friend_model.dart';
import 'package:library_mobile/data/models/library_info_model.dart';
import 'package:library_mobile/data/models/notification_model.dart';
import 'package:library_mobile/data/models/sample_model.dart';
import 'package:library_mobile/data/services/friend_service.dart';
import 'package:library_mobile/data/services/library_service.dart';
import 'package:library_mobile/data/services/notification_service.dart';

// Satu cache per sesi untuk tab Tersimpan, Teman, Profil, Peta dan Notifikasi.
// Nomor permintaan mencegah respons dari sesi atau pencarian lama menimpa data.
class MemberLibrary extends ValueNotifier<int> {
  MemberLibrary._() : super(0) {
    _session.addListener(_sessionChanged);
    _sessionChanged();
  }

  static final instance = MemberLibrary._();
  final _session = AuthSession.instance;
  final _api = ApiClient.instance;
  late final _friendService = FriendService(client: _api);
  late final _notificationService = NotificationService(client: _api);
  String? _token;
  bool _offline = false;
  int _savedVersion = 0,
      _friendsVersion = 0,
      _notificationsVersion = 0,
      _infoVersion = 0;
  List<BookModel> _saved = [];
  List<FriendModel> _contacts = [];
  List<NotificationModel> _notifications = [];
  final _updating = <int>{};

  // Sudah dibaca di HP ini. Jawaban server yang berangkat lebih dulu bisa
  // datang belakangan dan masih menganggapnya belum dibaca.
  final _readNotifications = <String>{};
  bool savedLoaded = false;
  bool friendsLoaded = false;
  bool notificationsLoaded = false;
  String? savedError, friendsError, notificationsError, infoError;
  LibraryInfo? info;

  List<BookModel> get saved => List.unmodifiable(_saved);
  List<NotificationModel> get notifications =>
      List.unmodifiable(_notifications);
  int get unreadNotificationCount =>
      _notifications.where((n) => !n.isRead).length;
  bool contains(int id) => _saved.any((b) => b.id == id);
  bool updating(int id) => _updating.contains(id);
  bool get offline => _offline;
  bool get _online => _session.isMember && _session.isAuthenticated;

  List<FriendModel> get friends => _offline
      ? FriendDummy.friends
      : _contacts.where((f) => f.status == FriendStatus.accepted).toList();
  List<FriendModel> get requests => _offline
      ? FriendDummy.requests
      : _contacts.where((f) => f.status == FriendStatus.incoming).toList();
  List<FriendModel> get directory =>
      _offline ? FriendDummy.directory : const [];

  void _changed() => value++;

  void _sessionChanged() {
    if (_token == _session.accessToken && _offline == _session.isOffline) {
      return;
    }
    if (_offline) FriendDummy.changes.removeListener(_changed);
    _token = _session.accessToken;
    _offline = _session.isOffline;
    _savedVersion++;
    _friendsVersion++;
    _notificationsVersion++;
    _infoVersion++;
    _loadingSaved = null;
    _contacts = [];
    _notifications = [];
    _updating.clear();
    _readNotifications.clear();
    notificationsLoaded = friendsLoaded = savedLoaded = _offline;
    notificationsError = friendsError = savedError = infoError = null;
    info = _offline ? LibraryInfo.fallback : null;
    _saved = [];
    if (_offline) {
      FriendDummy.changes.addListener(_changed);
      _saved = [
        for (final sample in SampleModel.sampleList.take(4))
          BookModel.fromSampleModel(sample).copyWith(id: -sample.id),
      ];
    }
    _changed();
  }

  Future<void> loadInfo() async {
    if (!_online) return;
    final version = ++_infoVersion;
    try {
      final data = await LibraryService(client: _api).getLibraryInfo();
      if (version != _infoVersion) return;
      info = data;
      infoError = null;
    } catch (_) {
      if (version != _infoVersion) return;
      infoError = 'Informasi perpustakaan gagal dimuat.';
    }
    _changed();
  }

  Future<void>? _loadingSaved;

  Future<void> loadSaved() {
    return _loadingSaved ??= _fetchSaved().whenComplete(() {
      _loadingSaved = null;
    });
  }

  Future<void> _fetchSaved() async {
    if (!_online) return;
    final version = ++_savedVersion;
    try {
      final data = await _api.get('${ApiEndpoints.savedBooks}/mine') as List;
      if (version != _savedVersion) return;
      _saved = data
          .cast<Map<String, dynamic>>()
          .map(BookModel.fromJson)
          .toList();
      savedLoaded = true;
      savedError = null;
    } catch (_) {
      if (version != _savedVersion) return;
      savedError = 'Buku tersimpan gagal dimuat.';
    }
    _changed();
  }

  Future<void> setSaved(BookModel book, bool save) async {
    final id = book.id;
    final token = _token;
    if (!_updating.add(id)) return;
    _changed();
    try {
      if (!_offline) {
        if (save) {
          await _api.post(ApiEndpoints.savedBooks, body: {'bookId': id});
        } else {
          await _api.delete('${ApiEndpoints.savedBooks}/$id');
        }
        if (_token != token) return;
      }
      _savedVersion++;
      _saved.removeWhere((b) => b.id == id);
      if (save) _saved.insert(0, book);
      if (!savedLoaded || savedError != null) await _fetchSaved();
    } finally {
      if (token == _token) {
        _updating.remove(id);
        _changed();
      }
    }
  }

  // silent dipakai penyegaran berkala: kalau gagal, daftar lama tetap tampil
  Future<void> loadFriends({bool silent = false}) async {
    if (!_online) return;
    final version = ++_friendsVersion;
    try {
      final results = await Future.wait([
        _friendService.getFriends(),
        _friendService.getRequests(),
      ]);
      if (version != _friendsVersion) return;
      _contacts = [...results[0], ...results[1]];
      friendsError = null;
      friendsLoaded = true;
    } catch (_) {
      if (version != _friendsVersion) return;
      if (silent && friendsLoaded) return;
      friendsError = 'Daftar teman gagal dimuat.';
    }
    _changed();
  }

  Future<List<FriendModel>> search(String query) async {
    if (_offline) return FriendDummy.searchDirectory(query);
    if (query.trim().length < 2) return [];
    final token = _token;
    final results = await _friendService.search(query);
    if (token != _token) return [];
    return results;
  }

  Future<String> add(FriendModel member) async {
    if (_offline) {
      FriendDummy.addFromDirectory(member.id);
      return '${member.name} ditambahkan ke daftar teman.';
    }
    await _friendService.sendRequest(int.parse(member.id));
    await loadFriends();
    return 'Permintaan dikirim ke ${member.name}.';
  }

  Future<String> accept(FriendModel member) async {
    if (_offline) {
      FriendDummy.acceptRequest(member.id);
    } else {
      await _friendService.acceptRequest(member.id);
      await loadFriends();
    }
    return '${member.name} sekarang berteman denganmu.';
  }

  Future<String> remove(FriendModel member) async {
    final incoming = member.status == FriendStatus.incoming;
    if (_offline) {
      if (incoming) {
        FriendDummy.rejectRequest(member.id);
      } else {
        FriendDummy.removeFriend(member.id);
      }
    } else {
      if (incoming) {
        await _friendService.declineRequest(member.id);
      } else {
        await _friendService.removeFriend(member.id);
      }
      await loadFriends();
    }
    return incoming
        ? 'Permintaan dari ${member.name} ditolak.'
        : '${member.name} dihapus dari daftar teman.';
  }

  Future<void> loadNotifications() async {
    if (!_online) return;
    final version = ++_notificationsVersion;
    try {
      final items = await _notificationService.getNotifications();
      if (version != _notificationsVersion) return;
      _notifications = [
        for (final n in items)
          _readNotifications.contains(n.id) ? n.copyWith(isRead: true) : n,
      ];
      notificationsError = null;
      notificationsLoaded = true;
    } catch (_) {
      if (version != _notificationsVersion) return;
      notificationsError = 'Inbox notifikasi gagal dimuat.';
    }
    _changed();
  }

  Future<void> markNotificationRead(String id) => _markRead(
    {for (final n in _notifications) if (n.id == id && !n.isRead) n.id},
    () => _notificationService.markAsRead(id),
  );

  Future<void> markAllNotificationsRead() => _markRead(
    {for (final n in _notifications) if (!n.isRead) n.id},
    _notificationService.markAllAsRead,
  );

  // Langsung ditandai di layar, lalu dikembalikan kalau server menolak
  Future<void> _markRead(
    Set<String> ids,
    Future<void> Function() send,
  ) async {
    if (!_online || ids.isEmpty) return;
    final token = _token;
    _readNotifications.addAll(ids);
    _setRead(ids, true);
    try {
      await send();
    } catch (_) {
      if (token != _token) return;
      _readNotifications.removeAll(ids);
      _setRead(ids, false);
    }
  }

  void _setRead(Set<String> ids, bool isRead) {
    _notifications = [
      for (final n in _notifications)
        ids.contains(n.id) ? n.copyWith(isRead: isRead) : n,
    ];
    _changed();
  }
}
