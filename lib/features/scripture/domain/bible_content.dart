class BibleTranslation {
  final String id;
  final String name;
  final String abbreviation;
  final String languageCode;
  final String licenceName;
  final String? licenceUrl;
  final String? attributionText;

  const BibleTranslation({
    required this.id,
    required this.name,
    required this.abbreviation,
    required this.languageCode,
    required this.licenceName,
    this.licenceUrl,
    this.attributionText,
  });

  factory BibleTranslation.fromJson(Map<String, dynamic> json) {
    return BibleTranslation(
      id: json['id'] as String,
      name: json['name'] as String,
      abbreviation: json['abbreviation'] as String,
      languageCode: json['language_code'] as String? ?? 'en',
      licenceName: json['licence_name'] as String,
      licenceUrl: json['licence_url'] as String?,
      attributionText: json['attribution_text'] as String?,
    );
  }
}

class BibleBook {
  final String id;
  final String translationId;
  final String name;
  final int bookOrder;
  final String testament;
  final int chapterCount;

  const BibleBook({
    required this.id,
    required this.translationId,
    required this.name,
    required this.bookOrder,
    required this.testament,
    required this.chapterCount,
  });

  factory BibleBook.fromJson(Map<String, dynamic> json) {
    return BibleBook(
      id: json['id'] as String,
      translationId: json['translation_id'] as String,
      name: json['name'] as String,
      bookOrder: json['book_order'] as int,
      testament: json['testament'] as String,
      chapterCount: json['chapter_count'] as int,
    );
  }
}

class ScriptureVerse {
  final String id;
  final String translationId;
  final String bookId;
  final String bookName;
  final int bookOrder;
  final int chapterNumber;
  final int verseNumber;
  final String text;
  final String? translationName;
  final String? translationAbbreviation;
  final String? attributionText;

  const ScriptureVerse({
    required this.id,
    required this.translationId,
    required this.bookId,
    required this.bookName,
    required this.bookOrder,
    required this.chapterNumber,
    required this.verseNumber,
    required this.text,
    this.translationName,
    this.translationAbbreviation,
    this.attributionText,
  });

  factory ScriptureVerse.fromJson(
    Map<String, dynamic> json, {
    BibleBook? book,
    BibleTranslation? translation,
    String? bookName,
    int? bookOrder,
    String? translationName,
    String? translationAbbreviation,
    String? attributionText,
  }) {
    return ScriptureVerse(
      id: json['id'] as String,
      translationId: json['translation_id'] as String,
      bookId: json['book_id'] as String,
      bookName: bookName ?? book?.name ?? '',
      bookOrder: bookOrder ?? book?.bookOrder ?? 0,
      chapterNumber: json['chapter_number'] as int,
      verseNumber: json['verse_number'] as int,
      text: json['verse_text'] as String,
      translationName: translationName ?? translation?.name,
      translationAbbreviation:
          translationAbbreviation ?? translation?.abbreviation,
      attributionText: attributionText ?? translation?.attributionText,
    );
  }

  String get reference => '$bookName $chapterNumber:$verseNumber';
}

class ScriptureSearchResult {
  final BibleBook book;
  final ScriptureVerse verse;

  const ScriptureSearchResult({required this.book, required this.verse});
}
