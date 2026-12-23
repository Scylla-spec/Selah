import 'package:flutter_test/flutter_test.dart';
import 'package:selah/features/devotionals/domain/devotional.dart';

void main() {
  test('DailyDevotional parses ordered questions and linked Scripture', () {
    final devotional = DailyDevotional.fromJson({
      'id': 'devotional-1',
      'title': 'Be still',
      'publication_date': '2026-12-15',
      'introduction': 'Pause and listen.',
      'devotional_questions': [
        {'question_text': 'Second question', 'display_order': 2},
        {'question_text': 'First question', 'display_order': 1},
      ],
      'devotional_scriptures': [
        {
          'is_primary': true,
          'scripture_passages': [
            {
              'id': 'verse-2',
              'translation_id': 'translation-1',
              'book_id': 'book-1',
              'chapter_number': 46,
              'verse_number': 2,
              'verse_text': 'Therefore we will not fear.',
              'bible_books': {'name': 'Psalms', 'book_order': 19},
              'bible_translations': {
                'name': 'Test Translation',
                'abbreviation': 'TST',
                'attribution_text': 'Test attribution',
              },
            },
          ],
        },
        {
          'is_primary': false,
          'scripture_passages': {
            'id': 'verse-1',
            'translation_id': 'translation-1',
            'book_id': 'book-1',
            'chapter_number': 46,
            'verse_number': 1,
            'verse_text': 'God is our refuge and strength.',
            'bible_books': {'name': 'Psalms', 'book_order': 19},
            'bible_translations': {
              'name': 'Test Translation',
              'abbreviation': 'TST',
              'attribution_text': 'Test attribution',
            },
          },
        },
      ],
    });

    expect(devotional.id, 'devotional-1');
    expect(devotional.questions, ['First question', 'Second question']);
    expect(devotional.reference, 'Psalms 46:1-2');
    expect(devotional.verses.map((verse) => verse.verseNumber), [1, 2]);
    expect(
      devotional.passageText,
      contains('1. God is our refuge and strength.'),
    );
    expect(devotional.attributionText, 'Test attribution');
  });

  test('DailyDevotional does not invent a Scripture reference', () {
    final devotional = DailyDevotional.fromJson({
      'id': 'devotional-2',
      'title': 'Reflection',
      'devotional_scriptures': [],
      'devotional_questions': [],
    });

    expect(devotional.reference, isEmpty);
    expect(devotional.questions, isEmpty);
  });
}
