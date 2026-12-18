class DailyDevotional {
  final String title;
  final String reference;
  final String introduction;
  final String biblicalContext;
  final String explanation;
  final String practicalApplication;
  final String prayerFocus;
  final List<String> questions;
  final bool isFallback;

  const DailyDevotional({
    required this.title,
    required this.reference,
    required this.introduction,
    required this.biblicalContext,
    required this.explanation,
    required this.practicalApplication,
    required this.prayerFocus,
    required this.questions,
    this.isFallback = false,
  });
}
