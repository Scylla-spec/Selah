class PrayerRequest {
  final String id;
  final String? ownerId;
  final String? spaceId;
  final String title;
  final String description;
  final String status;
  final String visibility;
  final DateTime createdAt;
  final DateTime? archivedAt;

  const PrayerRequest({
    required this.id,
    this.ownerId,
    this.spaceId,
    required this.title,
    required this.description,
    required this.status,
    required this.visibility,
    required this.createdAt,
    this.archivedAt,
  });

  factory PrayerRequest.fromJson(Map<String, dynamic> json) {
    return PrayerRequest(
      id: json['id'] as String,
      ownerId: json['owner_id'] as String?,
      spaceId: json['space_id'] as String?,
      title: json['title'] as String? ?? '',
      description: json['description'] as String? ?? '',
      status: json['status'] as String? ?? 'ongoing',
      visibility: json['visibility'] as String? ?? 'private',
      createdAt:
          DateTime.tryParse(json['created_at'] as String? ?? '') ??
          DateTime.now(),
      archivedAt: DateTime.tryParse(json['archived_at'] as String? ?? ''),
    );
  }
}
