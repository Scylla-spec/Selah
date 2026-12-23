class SessionDraft {
  final String response;
  final String prayer;
  final String gratitude;
  final String updatedAt;
  final String? devotionalId;
  final String? devotionalReference;

  const SessionDraft({
    required this.response,
    required this.prayer,
    required this.gratitude,
    required this.updatedAt,
    this.devotionalId,
    this.devotionalReference,
  });

  factory SessionDraft.fromJson(Map<String, dynamic> json) {
    return SessionDraft(
      response: json['response'] as String? ?? '',
      prayer: json['prayer'] as String? ?? '',
      gratitude: json['gratitude'] as String? ?? '',
      updatedAt: json['updated_at'] as String? ?? '',
      devotionalId: json['devotional_id'] as String?,
      devotionalReference: json['devotional_reference'] as String?,
    );
  }

  Map<String, dynamic> toJson() => {
    'response': response,
    'prayer': prayer,
    'gratitude': gratitude,
    'updated_at': updatedAt,
    if (devotionalId != null) 'devotional_id': devotionalId,
    if (devotionalReference != null)
      'devotional_reference': devotionalReference,
  };
}
