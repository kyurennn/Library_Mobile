class EventItem {
  final int? id;
  final String month;
  final String day;
  final String category;
  final String title;
  final String locationAndTime;

  // Data untuk halaman detail
  final String? headline; // judul panjang di halaman detail
  final String? publishedDate; // contoh: "04 Nov 2026"
  final String? imageAsset;
  final String? imageUrl;
  final String? badge;
  final String? meta;
  final List<String> paragraphs;

  const EventItem({
    this.id,
    required this.month,
    required this.day,
    required this.category,
    required this.title,
    required this.locationAndTime,
    this.headline,
    this.publishedDate,
    this.imageAsset,
    this.imageUrl,
    this.badge,
    this.meta,
    this.paragraphs = const [],
  });

  factory EventItem.fromJson(Map<String, dynamic> json) {
    final dateLabel = (json['dateLabel'] as String?)?.trim() ?? '';
    final parsed = _parseDateBadge(dateLabel);
    final tag = ((json['tag'] as String?) ?? 'ACARA').trim().toUpperCase();
    final title = (json['title'] as String?)?.trim() ?? 'Acara Perpustakaan';
    final description = (json['description'] as String?)?.trim() ?? '';
    final meta = (json['meta'] as String?)?.trim();
    final badge = (json['badge'] as String?)?.trim();
    final footerText = (json['footerText'] as String?)?.trim();
    final imageUrl = (json['imageUrl'] as String?)?.trim();

    final summaryParts = <String>[
      if (dateLabel.isNotEmpty) dateLabel,
      if (badge != null && badge.isNotEmpty) badge,
      if (meta != null && meta.isNotEmpty) meta,
    ];

    final paragraphs = description
        .split(RegExp(r'\n\s*\n'))
        .map((p) => p.trim())
        .where((p) => p.isNotEmpty)
        .toList();

    if (footerText != null && footerText.isNotEmpty) {
      paragraphs.add(footerText);
    }

    return EventItem(
      id: (json['id'] as num?)?.toInt(),
      month: parsed.$1,
      day: parsed.$2,
      category: tag,
      title: title,
      locationAndTime: summaryParts.isEmpty
          ? 'Open Library Telkom University'
          : summaryParts.join(' • '),
      headline: title,
      publishedDate: dateLabel.isNotEmpty ? dateLabel : null,
      imageAsset: _assetForKey(json['imageKey'] as String?),
      imageUrl: (imageUrl != null && imageUrl.isNotEmpty) ? imageUrl : null,
      badge: badge,
      meta: meta,
      paragraphs: paragraphs,
    );
  }

  static (String, String) _parseDateBadge(String dateLabel) {
    final match = RegExp(r'(\d{1,2})\s+([A-Za-z]{3,})').firstMatch(dateLabel);
    if (match != null) {
      final day = match.group(1)!.padLeft(2, '0');
      final monthRaw = match.group(2)!.toUpperCase();
      final month = monthRaw.length > 3 ? monthRaw.substring(0, 3) : monthRaw;
      return (month, day);
    }
    return ('INFO', '--');
  }

  static String? _assetForKey(String? key) {
    if (key == null || key.trim().isEmpty) return null;
    switch (key.trim().toLowerCase()) {
      case 'news1':
        return 'assets/images/Events/muringkak.png';
      default:
        return null;
    }
  }
}
