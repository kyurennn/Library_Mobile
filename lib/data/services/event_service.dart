import 'package:library_mobile/core/constants/api_endpoints.dart';
import 'package:library_mobile/core/network/api_client.dart';
import 'package:library_mobile/data/models/event_model.dart';

// Service API untuk daftar kabar & acara perpustakaan
class EventService {
  EventService({ApiClient? client}) : _client = client ?? ApiClient.instance;

  final ApiClient _client;

  Future<List<EventItem>> getEvents() async {
    final data = await _client.get(ApiEndpoints.events) as List<dynamic>;
    return data
        .whereType<Map<String, dynamic>>()
        .map(EventItem.fromJson)
        .toList();
  }

  Future<EventItem> getEventDetail(int id) async {
    final data =
        await _client.get(ApiEndpoints.eventDetail(id)) as Map<String, dynamic>;
    return EventItem.fromJson(data);
  }
}
