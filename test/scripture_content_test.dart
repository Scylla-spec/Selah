import 'package:flutter_test/flutter_test.dart';
import 'package:selah/features/scripture/domain/bible_content.dart';
import 'package:selah/features/scripture/domain/scripture_reference.dart';

void main() {
  test('Bible content models retain translation and verse attribution', () {
    final translation = BibleTranslation.fromJson({
      'id': 'translation-1',
      'name': 'Test Translation',
      'abbreviation': 'TST',
      'language_code': 'en',
      'licence_name': 'Public domain',
      'licence_url': 'https://example.test/license',
      'attribution_text': 'Test attribution',
    });
    final book = BibleBook.fromJson({
      'id': 'book-1',
      'translation_id': 'translation-1',
      'name': 'Psalms',
      'book_order': 19,
      'testament': 'Old Testament',
      'chapter_count': 150,
    });
    final verse = ScriptureVerse.fromJson(
      {
        'id': 'verse-1',
        'translation_id': 'translation-1',
        'book_id': 'book-1',
        'chapter_number': 46,
        'verse_number': 10,
        'verse_text': 'Be still, and know that I am God.',
      },
      book: book,
      translation: translation,
    );

    expect(translation.licenceName, 'Public domain');
    expect(book.chapterCount, 150);
    expect(verse.reference, 'Psalms 46:10');
    expect(verse.attributionText, 'Test attribution');
  });

  test('Scripture references parse book, chapter, and optional verse', () {
    final verseReference = ScriptureReference.tryParse(' 1 John 3:16 ');
    expect(verseReference?.bookName, '1 John');
    expect(verseReference?.chapterNumber, 3);
    expect(verseReference?.verseNumber, 16);

    final chapterReference = ScriptureReference.tryParse('Psalm 23');
    expect(chapterReference?.bookName, 'Psalm');
    expect(chapterReference?.chapterNumber, 23);
    expect(chapterReference?.verseNumber, isNull);
    expect(ScriptureReference.tryParse('John 0:16'), isNull);
    expect(ScriptureReference.tryParse('love one another'), isNull);
  });
}
