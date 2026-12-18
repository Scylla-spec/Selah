class SessionDraft {
  final String response;
  final String prayer;
  final String gratitude;
  final String updatedAt;

  const SessionDraft({
    required this.response,
    required this.prayer,
    required this.gratitude,
    required this.updatedAt,
  });

  factory SessionDraft.fromJson(Map<String, dynamic> json) {
    return SessionDraft(
      response: json['response'] as String? ?? '',
      prayer: json['prayer'] as String? ?? '',
      gratitude: json['gratitude'] as String? ?? '',
      updatedAt: json['updated_at'] as String? ?? '',
    );
  }

  Map<String, dynamic> toJson() => {
        'response': response,
        'prayer': prayer,
        'gratitude': gratitude,
        'updated_at': updatedAt,
      };
}
