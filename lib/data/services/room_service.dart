import 'package:library_mobile/core/constants/api_endpoints.dart';
import 'package:library_mobile/core/network/api_client.dart';
import 'package:library_mobile/data/models/room_model.dart';

// Service API untuk daftar ruangan dan reservasi ruangan
class RoomService {
  RoomService({ApiClient? client}) : _client = client ?? ApiClient.instance;

  final ApiClient _client;

  static String formatDateOnly(DateTime date) {
    final y = date.year.toString().padLeft(4, '0');
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  Future<List<Room>> getRooms({DateTime? date}) async {
    final data = await _client.get(
      date == null ? ApiEndpoints.rooms : ApiEndpoints.roomAvailability,
      queryParameters: date != null ? {'date': formatDateOnly(date)} : null,
    ) as Map<String, dynamic>;

    final rawRooms = (data['rooms'] as List<dynamic>? ?? const [])
        .whereType<Map<String, dynamic>>()
        .toList();
    final rawSlots = (data['timeSlots'] as List<dynamic>? ?? const [])
        .whereType<Map<String, dynamic>>()
        .toList();

    return rawRooms
        .map((roomJson) => Room.fromApiJson(roomJson, rawSlots))
        .toList();
  }

  Future<List<RoomReservationItem>> getMyReservations({String? status}) async {
    final data = await _client.get(
      ApiEndpoints.reservations,
      queryParameters: status != null ? {'status': status} : null,
    ) as List<dynamic>;

    return data
        .whereType<Map<String, dynamic>>()
        .map(RoomReservationItem.fromJson)
        .toList();
  }

  Future<RoomReservationItem> createReservation({
    required int roomId,
    required int slotId,
    required DateTime date,
    required int people,
    required String purpose,
    String? note,
  }) async {
    final trimmedNote = note?.trim();
    final data = await _client.post(
      ApiEndpoints.reservations,
      body: {
        'roomId': roomId,
        'slotId': slotId,
        'date': formatDateOnly(date),
        'people': people,
        'purpose': purpose.trim(),
        if (trimmedNote != null && trimmedNote.isNotEmpty) 'note': trimmedNote,
      },
    ) as Map<String, dynamic>;

    return RoomReservationItem.fromJson(data);
  }

  Future<void> cancelReservation(int id) async {
    await _client.delete('${ApiEndpoints.reservations}/$id');
  }
}
