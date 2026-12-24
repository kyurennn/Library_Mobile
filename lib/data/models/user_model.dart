// Model akun pengguna yang sesuai dengan respons toUserView() di backend NestJS
class UserModel {
  final int id;
  final String username;
  final String name;
  final String email;
  final String role; // MEMBER | STAFF | ADMIN
  final bool isActive;
  final String? memberCode;
  final String? staffCode;
  final String? shift;
  final String? shiftTime;
  final String? avatarUrl;
  final DateTime? joinedAt;

  const UserModel({
    required this.id,
    required this.username,
    required this.name,
    required this.email,
    required this.role,
    this.isActive = true,
    this.memberCode,
    this.staffCode,
    this.shift,
    this.shiftTime,
    this.avatarUrl,
    this.joinedAt,
  });

  factory UserModel.fromJson(Map<String, dynamic> json) {
    return UserModel(
      id: (json['id'] as num?)?.toInt() ?? 0,
      username: json['username'] as String? ?? '',
      name: json['name'] as String? ?? '',
      email: json['email'] as String? ?? '',
      role: json['role'] as String? ?? 'MEMBER',
      isActive: json['isActive'] as bool? ?? true,
      memberCode: json['memberCode'] as String?,
      staffCode: json['staffCode'] as String?,
      shift: json['shift'] as String?,
      shiftTime: json['shiftTime'] as String?,
      avatarUrl: json['avatarUrl'] as String?,
      joinedAt: json['joinedAt'] is String
          ? DateTime.tryParse(json['joinedAt'] as String)
          : null,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'username': username,
        'name': name,
        'email': email,
        'role': role,
        'isActive': isActive,
        'memberCode': memberCode,
        'staffCode': staffCode,
        'shift': shift,
        'shiftTime': shiftTime,
        'avatarUrl': avatarUrl,
        'joinedAt': joinedAt?.toIso8601String(),
      };
}
