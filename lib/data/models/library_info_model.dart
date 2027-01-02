// Model informasi profil & kontak Open Library Telkom University
class LibraryInfo {
  final String name;
  final String subtitle;
  final String code;
  final String category;
  final String address;
  final String shortAddress;
  final String openingHours;
  final String phone;
  final String email;
  final List<String> facilities;
  final String about;
  final double latitude;
  final double longitude;
  final double radiusMeters;

  const LibraryInfo({
    required this.name,
    required this.subtitle,
    required this.code,
    required this.category,
    required this.address,
    required this.shortAddress,
    required this.openingHours,
    required this.phone,
    required this.email,
    required this.facilities,
    required this.about,
    required this.latitude,
    required this.longitude,
    required this.radiusMeters,
  });

  factory LibraryInfo.fromJson(Map<String, dynamic> json) {
    final facilitiesRaw = (json['facilities'] as List<dynamic>?) ?? const [];
    final facilities = facilitiesRaw
        .map((e) => e.toString().trim())
        .where((e) => e.isNotEmpty)
        .toList();

    return LibraryInfo(
      name: json['name'] as String,
      subtitle: json['subtitle'] as String,
      code: json['code'] as String,
      category: json['category'] as String,
      address: json['address'] as String,
      shortAddress: json['shortAddress'] as String? ?? json['address'] as String,
      openingHours: json['openingHours'] as String,
      phone: json['phone'] as String,
      email: json['email'] as String,
      facilities: facilities,
      about: json['about'] as String,
      latitude: (json['latitude'] as num).toDouble(),
      longitude: (json['longitude'] as num).toDouble(),
      radiusMeters:
          (json['radiusMeters'] as num).toDouble(),
    );
  }
}
