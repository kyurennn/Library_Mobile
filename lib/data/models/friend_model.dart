import 'package:library_mobile/data/models/map_model.dart';
import 'package:library_mobile/data/models/server_image_url.dart';

enum FriendStatus { accepted, incoming, directory }

class FriendModel {
  final String id;
  final String name;
  final String memberCode;
  final String zone; // Kosong bila lokasinya tidak dikirim server
  final bool isOnline;
  final String? avatarAsset;
  final String? avatarUrl;
  final DateTime? requestedAt;
  FriendStatus status;

  FriendModel({
    required this.id,
    required this.name,
    required this.memberCode,
    required this.zone,
    this.isOnline = false,
    this.avatarAsset,
    this.avatarUrl,
    this.requestedAt,
    required this.status,
  });

  factory FriendModel.fromJson(
    Map<String, dynamic> json, {
    FriendStatus defaultStatus = FriendStatus.directory,
  }) {
    final profile = json['requester'] is Map<String, dynamic>
        ? json['requester'] as Map<String, dynamic>
        : json['friend'] is Map<String, dynamic>
        ? json['friend'] as Map<String, dynamic>
        : json;
    final rawStatus = (json['status'] as String?)?.toLowerCase();
    return FriendModel(
      id: (json['id'] ?? '').toString(),
      name: (profile['name'] ?? profile['username'] ?? '') as String,
      memberCode: profile['memberCode'] as String? ?? '',
      zone: profile['zone'] as String? ?? '',
      isOnline: profile['isOnline'] as bool? ?? false,
      avatarUrl: serverImageUrl(profile['avatarUrl']),
      requestedAt: DateTime.tryParse(
        (json['requestedAt'] ?? json['createdAt']) as String? ?? '',
      )?.toLocal(),
      status: switch (rawStatus) {
        'accepted' => FriendStatus.accepted,
        'incoming' || 'pending' => FriendStatus.incoming,
        'directory' => FriendStatus.directory,
        _ => defaultStatus,
      },
    );
  }

  // Adapter agar widget FriendAvatar yang sudah ada di fitur peta bisa dipakai ulang.
  MapFriend toMapFriend() {
    return MapFriend(
      name: name,
      location: zone,
      avatarAsset: avatarAsset,
      avatarUrl: avatarUrl,
    );
  }
}
