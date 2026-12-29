// Model data ruangan, sesi reservasi, dan riwayat reservasi ruangan

enum SessionStatus { available, booked, passed }

class RoomSession {
  final int? slotId;
  final String start;
  final String end;
  final String label;
  final SessionStatus status;

  const RoomSession({
    this.slotId,
    required this.start,
    required this.end,
    required this.label,
    this.status = SessionStatus.available,
  });

  String get timeRange => '$start - $end';

  bool get isAvailable => status == SessionStatus.available;
  bool get isPassed => status == SessionStatus.passed;

  // Sama dengan aturan server: tepat pada jam mulai pun sesi sudah tidak bisa
  // dipesan. [now] adalah jam WIB.
  bool hasStarted(DateTime date, DateTime now) {
    final parts = start.split(':');
    final hour = int.tryParse(parts.first);
    final minute = parts.length > 1 ? int.tryParse(parts[1]) : 0;
    if (hour == null || minute == null) return false;
    return !now.isBefore(
      DateTime(date.year, date.month, date.day, hour, minute),
    );
  }

  RoomSession _asPassed() => RoomSession(
        slotId: slotId,
        start: start,
        end: end,
        label: label,
        status: SessionStatus.passed,
      );

  static String inferLabel(String startTime) {
    final hour = int.tryParse(startTime.split(':').first) ?? 9;
    if (hour < 11) return 'Sesi Pagi';
    if (hour < 14) return 'Sesi Siang';
    return 'Sesi Sore';
  }
}

class Room {
  final String id;
  final int? apiId;
  final String name;
  final String category;
  final String location;
  final String imageAsset;
  final List<String> facilities;
  final int minCapacity;
  final int maxCapacity;
  final int sessionHours;
  final int maxQuotaHours;
  final List<RoomSession> sessions;

  // Indeks sesi bawaan (dipakai di data contoh offline)
  final int? preselectedIndex;

  const Room({
    required this.id,
    this.apiId,
    required this.name,
    required this.category,
    required this.location,
    required this.imageAsset,
    required this.facilities,
    required this.minCapacity,
    required this.maxCapacity,
    required this.sessionHours,
    required this.maxQuotaHours,
    required this.sessions,
    this.preselectedIndex,
  });

  int get availableCount => sessions.where((s) => s.isAvailable).length;

  // Ruangan untuk tanggal [date], dengan sesi yang sudah dimulai ditandai lewat
  Room onDate(DateTime date, DateTime now) {
    if (!sessions.any((s) => s.hasStarted(date, now))) return this;
    return Room(
      id: id,
      apiId: apiId,
      name: name,
      category: category,
      location: location,
      imageAsset: imageAsset,
      facilities: facilities,
      minCapacity: minCapacity,
      maxCapacity: maxCapacity,
      sessionHours: sessionHours,
      maxQuotaHours: maxQuotaHours,
      sessions: [
        for (final s in sessions) s.hasStarted(date, now) ? s._asPassed() : s,
      ],
      preselectedIndex: preselectedIndex,
    );
  }

  String get capacityText => minCapacity == maxCapacity
      ? '$minCapacity Orang'
      : '$minCapacity - $maxCapacity Orang';

  factory Room.fromApiJson(
    Map<String, dynamic> json,
    List<Map<String, dynamic>> timeSlotsJson,
  ) {
    final rawId = (json['id'] as num?)?.toInt();
    final code = (json['code'] as String?) ?? 'room-${rawId ?? 0}';
    final name = (json['name'] as String?) ?? 'Ruangan';
    final type = ((json['type'] as String?) ?? '').toUpperCase();
    final bookedIds = ((json['bookedSlotIds'] as List<dynamic>?) ?? const [])
        .map((e) => (e as num).toInt())
        .toSet();

    final sessions = timeSlotsJson.map((slot) {
      final slotId = (slot['id'] as num?)?.toInt();
      final start = (slot['startTime'] as String?) ?? '08:00';
      final end = (slot['endTime'] as String?) ?? '10:00';
      final isBooked = slotId != null && bookedIds.contains(slotId);
      return RoomSession(
        slotId: slotId,
        start: start,
        end: end,
        label: RoomSession.inferLabel(start),
        status: isBooked ? SessionStatus.booked : SessionStatus.available,
      );
    }).toList();

    final facilities = ((json['facilities'] as List<dynamic>?) ?? const [])
        .map((e) => e.toString())
        .where((e) => e.trim().isNotEmpty)
        .toList();

    final minCap = (json['capacityMin'] as num?)?.toInt() ?? 1;
    final maxCap = (json['capacityMax'] as num?)?.toInt() ?? minCap;

    return Room(
      id: code,
      apiId: rawId,
      name: name,
      category: _categoryFromType(type, name),
      location: (json['location'] as String?)?.trim().isNotEmpty == true
          ? (json['location'] as String).trim()
          : 'Open Library Telkom University',
      imageAsset: _imageAssetForRoom(type, name),
      facilities: facilities,
      minCapacity: minCap,
      maxCapacity: maxCap,
      sessionHours: _sessionHoursFromSlots(sessions),
      maxQuotaHours: 2,
      sessions: sessions,
    );
  }

  static String _categoryFromType(String type, String name) {
    final lower = name.toLowerCase();
    if (lower.contains('podcast')) return 'Podcast Studio';
    if (type == 'PRIVATE' || lower.contains('private') || lower.contains('silent')) {
      return 'Ruang Pribadi';
    }
    return 'Ruang Diskusi';
  }

  static String _imageAssetForRoom(String type, String name) {
    final lower = name.toLowerCase();
    if (lower.contains('podcast')) return 'assets/images/Rooms/Podcast.png';
    if (type == 'PRIVATE' || lower.contains('private') || lower.contains('silent')) {
      return 'assets/images/Rooms/SilentBox.jpg';
    }
    return 'assets/images/Rooms/Ruang3A.png';
  }

  static int _sessionHoursFromSlots(List<RoomSession> sessions) {
    if (sessions.isEmpty) return 2;
    final startH = int.tryParse(sessions.first.start.split(':').first) ?? 8;
    final endH = int.tryParse(sessions.first.end.split(':').first) ?? 10;
    final diff = endH - startH;
    return diff > 0 ? diff : 2;
  }
}

class RoomReservationItem {
  final int id;
  final int roomId;
  final String roomName;
  final int slotId;
  final String date;
  final String time;
  final int people;
  final String purpose;
  final String? note;
  final String status; // PENDING | APPROVED | REJECTED
  final DateTime? submittedAt;

  const RoomReservationItem({
    required this.id,
    required this.roomId,
    required this.roomName,
    required this.slotId,
    required this.date,
    required this.time,
    required this.people,
    required this.purpose,
    this.note,
    required this.status,
    this.submittedAt,
  });

  factory RoomReservationItem.fromJson(Map<String, dynamic> json) {
    return RoomReservationItem(
      id: (json['id'] as num?)?.toInt() ?? 0,
      roomId: (json['roomId'] as num?)?.toInt() ?? 0,
      roomName: (json['room'] as String?) ?? 'Ruangan',
      slotId: (json['slotId'] as num?)?.toInt() ?? 0,
      date: (json['date'] as String?) ?? '-',
      time: (json['time'] as String?) ?? '-',
      people: (json['people'] as num?)?.toInt() ?? 1,
      purpose: (json['purpose'] as String?) ?? '-',
      note: json['note'] as String?,
      status: ((json['status'] as String?) ?? 'PENDING').toUpperCase(),
      submittedAt: json['submittedAt'] is String
          ? DateTime.tryParse(json['submittedAt'] as String)
          : null,
    );
  }

  String get statusLabel => switch (status) {
        'APPROVED' => 'Disetujui',
        'REJECTED' => 'Ditolak',
        _ => 'Menunggu',
      };
}
