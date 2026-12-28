import 'package:library_mobile/core/constants/api_endpoints.dart';
import 'package:library_mobile/core/network/api_client.dart';
import 'package:library_mobile/data/models/notification_model.dart';

class NotificationService {
  NotificationService({ApiClient? client})
    : _client = client ?? ApiClient.instance;

  final ApiClient _client;

  Future<List<NotificationModel>> getNotifications() async {
    final data = await _client.get(ApiEndpoints.notifications) as List<dynamic>;
    return data
        .whereType<Map<String, dynamic>>()
        .map(NotificationModel.fromJson)
        .toList();
  }

  Future<void> markAsRead(String id) async {
    await _client.patch(ApiEndpoints.readNotification(id));
  }

  Future<void> markAllAsRead() async {
    await _client.patch(ApiEndpoints.readAllNotifications);
  }
}
