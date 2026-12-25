import 'package:flutter/foundation.dart';
import 'package:library_mobile/core/network/auth_session.dart';
import 'package:library_mobile/data/dummy/friend_dummy.dart';
import 'package:library_mobile/data/dummy/map_dummy.dart';
import 'package:library_mobile/data/models/friend_model.dart';
import 'package:library_mobile/data/models/map_model.dart';

enum VisibilityFilter { all, friends }

// Status berbagi lokasi (simulasi, disimpan di memori selama aplikasi berjalan)
class LocationViewModel extends ChangeNotifier {
  LocationViewModel._();

  static final LocationViewModel instance = LocationViewModel._();

  MapZone? _myZone;
  bool _anonymous = false;
  VisibilityFilter _filter = VisibilityFilter.all;
  String? _owner;

  // Posisi hanya ada selama berbagi lokasi aktif
  MapZone? get myZone => _myZone;
  bool get isSharing => _myZone != null;
  bool get isAnonymous => _anonymous;
  VisibilityFilter get filter => _filter;

  // Ganti akun = kembali ke pengaturan awal (berbagi lokasi mati)
  void syncAccount() {
    final current = AuthSession.instance.currentUser?.username;
    if (current == _owner) return;
    _clear();
    _owner = current;
  }

  void startSharing() => checkIn(_myZone ?? MapDummy.detectedZone);

  void stopSharing() {
    _myZone = null;
    notifyListeners();
  }

  void checkIn(MapZone zone) {
    _myZone = zone;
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

  // Anggota yang sedang berbagi lokasi di perpustakaan, sesuai filter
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
        if (member.isOnline && MapDummy.zoneByName(member.zone) != null)
          _toPerson(member),
    ].where((p) {
      return q.isEmpty ||
          p.name.toLowerCase().contains(q) ||
          p.zone.toLowerCase().contains(q);
    }).toList();
  }

  MapPerson _toPerson(FriendModel member) {
    final isFriend = member.status == FriendStatus.accepted;
    // Teman selalu melihat nama; anggota lain bisa memilih anonim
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
    _myZone = null;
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
