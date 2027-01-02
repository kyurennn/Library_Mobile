class NotificationModel {
  final String id;
  final String type;
  final String title;
  final String message;
  final bool isRead;

  // Penanda dari server, mis. "loan-due:12:2027-01-05" atau "room-approved:3"
  final String key;
  final DateTime createdAt;

  const NotificationModel({
    required this.id,
    required this.type,
    required this.title,
    required this.message,
    required this.isRead,
    required this.createdAt,
    this.key = '',
  });

  factory NotificationModel.fromJson(Map<String, dynamic> json) {
    return NotificationModel(
      id: (json['id'] ?? '').toString(),
      type: ((json['type'] ?? json['category'] ?? 'INFO') as String)
          .toUpperCase(),
      key: (json['key'] ?? '') as String,
      title: (json['title'] ?? '') as String,
      message: (json['message'] ?? json['body'] ?? '') as String,
      isRead: json['isRead'] as bool? ?? (json['readAt'] != null),
      createdAt:
          DateTime.tryParse(json['createdAt'] as String? ?? '')?.toLocal() ??
          DateTime.now(),
    );
  }

  NotificationModel copyWith({bool? isRead}) => NotificationModel(
    id: id,
    type: type,
    title: title,
    message: message,
    isRead: isRead ?? this.isRead,
    createdAt: createdAt,
    key: key,
  );
}
