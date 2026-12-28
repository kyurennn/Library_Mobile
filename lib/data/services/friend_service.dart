import 'package:library_mobile/core/constants/api_endpoints.dart';
import 'package:library_mobile/core/network/api_client.dart';
import 'package:library_mobile/data/models/friend_model.dart';

class FriendService {
  FriendService({ApiClient? client}) : _client = client ?? ApiClient.instance;

  final ApiClient _client;

  Future<List<FriendModel>> getFriends() async {
    final data = await _client.get(ApiEndpoints.friends) as List<dynamic>;
    return data
        .whereType<Map<String, dynamic>>()
        .map(
          (row) => FriendModel.fromJson(
            row,
            defaultStatus: FriendStatus.accepted,
          ),
        )
        .toList();
  }

  Future<List<FriendModel>> getRequests() async {
    final data =
        await _client.get(ApiEndpoints.friendRequests) as List<dynamic>;
    return data
        .whereType<Map<String, dynamic>>()
        .map(
          (row) => FriendModel.fromJson(
            row,
            defaultStatus: FriendStatus.incoming,
          ),
        )
        .toList();
  }

  Future<List<FriendModel>> search(String query) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) return const [];
    final data = await _client.get(
      ApiEndpoints.friendSearch,
      queryParameters: {'q': trimmed},
    ) as List<dynamic>;
    return data
        .whereType<Map<String, dynamic>>()
        .map(FriendModel.fromJson)
        .toList();
  }

  Future<void> sendRequest(int memberId) async {
    await _client.post(
      ApiEndpoints.friendRequests,
      body: {'memberId': memberId},
    );
  }

  Future<void> acceptRequest(String id) async {
    await _client.patch(ApiEndpoints.acceptFriendRequest(id));
  }

  Future<void> declineRequest(String id) async {
    await _client.patch(ApiEndpoints.declineFriendRequest(id));
  }

  Future<void> removeFriend(String id) async {
    await _client.delete(ApiEndpoints.removeFriend(id));
  }
}
