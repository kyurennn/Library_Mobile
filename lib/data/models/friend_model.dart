import 'package:library_mobile/data/models/map_model.dart';

enum FriendStatus { accepted, incoming, directory }

class FriendModel {
  final String id;
  final String name;
  final String memberCode;
  final String zone;
  final bool isOnline;
  final String? avatarAsset;
  final DateTime? requestedAt;
  FriendStatus status;

  FriendModel({
    required this.id,
    required this.name,
    required this.memberCode,
    required this.zone,
    this.isOnline = false,
    this.avatarAsset,
    this.requestedAt,
    required this.status,
  });

  // Adapter agar widget FriendAvatar yang sudah ada di fitur peta bisa dipakai ulang.
  MapFriend toMapFriend() {
    return MapFriend(
      name: name,
      location: zone,
      avatarAsset: avatarAsset,
    );
  }
}
