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

  // Data cadangan hanya dipakai untuk mode offline atau saat endpoint belum ter-deploy
  static const LibraryInfo fallback = LibraryInfo(
    name: 'Open Library Telkom University',
    subtitle: 'Gedung Manterawu Lantai 5',
    code: '3204122D00000002',
    category: 'Perpustakaan Pusat',
    address:
        'Jl. Telekomunikasi No. 1, Terusan Buah Batu, Bandung 40257 Indonesia',
    shortAddress:
        'Gedung Manterawu Lt. 5, Jl. Telekomunikasi No. 1, Bandung 40257',
    openingHours: 'Senin – Jumat • 08.00 – 19.30 WIB',
    phone: '+62 22 7566 456',
    email: 'library@telkomuniversity.ac.id',
    facilities: ['Ruang Baca', 'Wi-Fi', 'Ruang Diskusi', 'E-Katalog'],
    about:
        'Perpustakaan pusat Telkom University di Gedung Manterawu Lantai 5 dengan koleksi cetak, digital, ruang baca, dan ruang diskusi untuk sivitas akademika.',
    latitude: -6.97144,
    longitude: 107.63201,
    radiusMeters: 50,
  );

  factory LibraryInfo.fromJson(Map<String, dynamic> json) {
    final facilitiesRaw = (json['facilities'] as List<dynamic>?) ?? const [];
    final facilities = facilitiesRaw
        .map((e) => e.toString().trim())
        .where((e) => e.isNotEmpty)
        .toList();

    return LibraryInfo(
      name: (json['name'] as String?) ?? fallback.name,
      subtitle: (json['subtitle'] as String?) ?? fallback.subtitle,
      code: (json['code'] as String?) ?? fallback.code,
      category: (json['category'] as String?) ?? fallback.category,
      address: (json['address'] as String?) ?? fallback.address,
      shortAddress: (json['shortAddress'] as String?) ??
          (json['address'] as String?) ??
          fallback.shortAddress,
      openingHours: (json['openingHours'] as String?) ?? fallback.openingHours,
      phone: (json['phone'] as String?) ?? fallback.phone,
      email: (json['email'] as String?) ?? fallback.email,
      facilities: facilities.isEmpty ? fallback.facilities : facilities,
      about: (json['about'] as String?) ?? fallback.about,
      latitude: (json['latitude'] as num?)?.toDouble() ?? fallback.latitude,
      longitude: (json['longitude'] as num?)?.toDouble() ?? fallback.longitude,
      radiusMeters:
          (json['radiusMeters'] as num?)?.toDouble() ?? fallback.radiusMeters,
    );
  }
}
