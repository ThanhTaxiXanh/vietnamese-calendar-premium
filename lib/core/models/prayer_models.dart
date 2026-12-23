/// A prayer article (bài văn khấn) with provenance metadata.
class PrayerArticle {
  final String id;
  final String title;
  final String category;
  final String region;
  final String occasion;

  /// Text of the prayer. Lines starting with '## ' are section headings.
  final String content;
  final String source;
  final String license;
  final String version;
  final List<String> tags;

  const PrayerArticle({
    required this.id,
    required this.title,
    required this.category,
    required this.region,
    required this.occasion,
    required this.content,
    required this.source,
    required this.license,
    this.version = '1.0',
    this.tags = const [],
  });

  factory PrayerArticle.fromJson(Map<String, dynamic> json) => PrayerArticle(
        id: json['id'] as String,
        title: json['title'] as String,
        category: json['category'] as String? ?? 'Khác',
        region: json['region'] as String? ?? 'Toàn quốc',
        occasion: json['occasion'] as String? ?? '',
        content: json['content'] as String,
        source: json['source'] as String? ?? '',
        license: json['license'] as String? ?? '',
        version: json['version'] as String? ?? '1.0',
        tags: (json['tags'] as List<dynamic>? ?? const [])
            .map((e) => e.toString())
            .toList(),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'category': category,
        'region': region,
        'occasion': occasion,
        'content': content,
        'source': source,
        'license': license,
        'version': version,
        'tags': tags,
      };

  Map<String, dynamic> toDbMap() => {
        'id': id,
        'title': title,
        'category': category,
        'region': region,
        'occasion': occasion,
        'content': content,
        'source': source,
        'license': license,
        'version': version,
        'tags': tags.join(','),
      };

  factory PrayerArticle.fromDbMap(Map<String, dynamic> map) => PrayerArticle(
        id: map['id'] as String,
        title: map['title'] as String,
        category: map['category'] as String? ?? '',
        region: map['region'] as String? ?? '',
        occasion: map['occasion'] as String? ?? '',
        content: map['content'] as String,
        source: map['source'] as String? ?? '',
        license: map['license'] as String? ?? '',
        version: map['version'] as String? ?? '1.0',
        tags: (map['tags'] as String? ?? '')
            .split(',')
            .where((e) => e.isNotEmpty)
            .toList(),
      );
}
