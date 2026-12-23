import '../../scripture/domain/bible_content.dart';

class DailyDevotional {
  final String? id;
  final String title;
  final String reference;
  final String introduction;
  final String biblicalContext;
  final String explanation;
  final String practicalApplication;
  final String prayerFocus;
  final List<String> questions;
  final List<ScriptureVerse> verses;
  final String? translationName;
  final String? translationAbbreviation;
  final String? attributionText;
  final String? publicationDate;
  final bool isFallback;

  const DailyDevotional({
    this.id,
    required this.title,
    required this.reference,
    required this.introduction,
    required this.biblicalContext,
    required this.explanation,
    required this.practicalApplication,
    required this.prayerFocus,
    required this.questions,
    this.verses = const [],
    this.translationName,
    this.translationAbbreviation,
    this.attributionText,
    this.publicationDate,
    this.isFallback = false,
  });

  factory DailyDevotional.fromJson(Map<String, dynamic> json) {
    final scriptureLinks = _asList(json['devotional_scriptures']);
    final verses = <ScriptureVerse>[];
    for (final linkValue in scriptureLinks) {
      final link = _asMap(linkValue);
      if (link == null) continue;
      final passage = _asMap(link['scripture_passages']);
      if (passage == null) continue;
      final book = _asMap(passage['bible_books']);
      final translation = _asMap(passage['bible_translations']);
      verses.add(
        ScriptureVerse.fromJson(
          passage,
          bookName: book?['name'] as String? ?? '',
          bookOrder: book?['book_order'] as int? ?? 0,
          translationName: translation?['name'] as String?,
          translationAbbreviation: translation?['abbreviation'] as String?,
          attributionText: translation?['attribution_text'] as String?,
        ),
      );
    }
    verses.sort((a, b) {
      final bookCompare = a.bookOrder.compareTo(b.bookOrder);
      if (bookCompare != 0) return bookCompare;
      final chapterCompare = a.chapterNumber.compareTo(b.chapterNumber);
      if (chapterCompare != 0) return chapterCompare;
      return a.verseNumber.compareTo(b.verseNumber);
    });

    final questionRows =
        _asList(
          json['devotional_questions'],
        ).map(_asMap).whereType<Map<String, dynamic>>().toList()..sort(
          (a, b) =>
              (a['display_order'] as int).compareTo(b['display_order'] as int),
        );

    return DailyDevotional(
      id: json['id'] as String?,
      title: json['title'] as String,
      reference: _formatReferences(verses),
      introduction: json['introduction'] as String? ?? '',
      biblicalContext: json['biblical_context'] as String? ?? '',
      explanation: json['explanation'] as String? ?? '',
      practicalApplication: json['practical_application'] as String? ?? '',
      prayerFocus: json['prayer_focus'] as String? ?? '',
      questions: questionRows
          .map((question) => question['question_text'] as String)
          .toList(),
      verses: verses,
      translationName: verses.isEmpty ? null : verses.first.translationName,
      translationAbbreviation: verses.isEmpty
          ? null
          : verses.first.translationAbbreviation,
      attributionText: verses.isEmpty ? null : verses.first.attributionText,
      publicationDate: json['publication_date'] as String?,
    );
  }

  String get passageText =>
      verses.map((verse) => '${verse.verseNumber}. ${verse.text}').join('\n');
}

List<dynamic> _asList(dynamic value) =>
    value is List ? value : const <dynamic>[];

Map<String, dynamic>? _asMap(dynamic value) {
  if (value is Map<String, dynamic>) return value;
  if (value is Map) return Map<String, dynamic>.from(value);
  if (value is List && value.isNotEmpty) return _asMap(value.first);
  return null;
}

String _formatReferences(List<ScriptureVerse> verses) {
  if (verses.isEmpty) return '';
  final references = <String>[];
  var index = 0;
  while (index < verses.length) {
    final first = verses[index];
    var lastVerse = first.verseNumber;
    var end = index + 1;
    while (end < verses.length &&
        verses[end].bookId == first.bookId &&
        verses[end].chapterNumber == first.chapterNumber &&
        verses[end].verseNumber == lastVerse + 1) {
      lastVerse = verses[end].verseNumber;
      end++;
    }
    final verseRange = first.verseNumber == lastVerse
        ? '${first.chapterNumber}:${first.verseNumber}'
        : '${first.chapterNumber}:${first.verseNumber}-$lastVerse';
    references.add('${first.bookName} $verseRange'.trim());
    index = end;
  }
  return references.join('; ');
}
