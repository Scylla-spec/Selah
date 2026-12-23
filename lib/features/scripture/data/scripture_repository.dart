import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/config/supabase_config.dart';
import '../domain/bible_content.dart';

final scriptureRepositoryProvider = Provider<ScriptureRepository>((ref) {
  return ScriptureRepository();
});

class ScriptureRepository {
  Future<List<BibleTranslation>> listActiveTranslations() async {
    if (!SupabaseConfig.isConfigured) return const [];
    final rows = await Supabase.instance.client
        .from('bible_translations')
        .select(
          'id,name,abbreviation,language_code,licence_name,licence_url,attribution_text',
        )
        .eq('is_active', true)
        .order('name');
    return (rows as List)
        .map(
          (row) =>
              BibleTranslation.fromJson(Map<String, dynamic>.from(row as Map)),
        )
        .toList();
  }

  Future<List<BibleBook>> listBooks(String translationId) async {
    final rows = await Supabase.instance.client
        .from('bible_books')
        .select('id,translation_id,name,book_order,testament,chapter_count')
        .eq('translation_id', translationId)
        .order('book_order');
    return (rows as List)
        .map((row) => BibleBook.fromJson(Map<String, dynamic>.from(row as Map)))
        .toList();
  }

  Future<List<ScriptureVerse>> getChapter({
    required BibleTranslation translation,
    required BibleBook book,
    required int chapterNumber,
  }) async {
    final rows = await Supabase.instance.client
        .from('scripture_passages')
        .select(
          'id,translation_id,book_id,chapter_number,verse_number,verse_text',
        )
        .eq('translation_id', translation.id)
        .eq('book_id', book.id)
        .eq('chapter_number', chapterNumber)
        .order('verse_number', ascending: true);
    return (rows as List)
        .map(
          (row) => ScriptureVerse.fromJson(
            Map<String, dynamic>.from(row as Map),
            book: book,
            translation: translation,
          ),
        )
        .toList();
  }

  Future<List<ScriptureSearchResult>> searchPassages({
    required BibleTranslation translation,
    required List<BibleBook> books,
    required String query,
  }) async {
    final rows = await Supabase.instance.client
        .from('scripture_passages')
        .select(
          'id,translation_id,book_id,chapter_number,verse_number,verse_text',
        )
        .eq('translation_id', translation.id)
        .ilike('verse_text', '%$query%')
        .order('book_id')
        .order('chapter_number')
        .order('verse_number')
        .limit(30);
    final booksById = {for (final book in books) book.id: book};
    return (rows as List).map((row) {
      final data = Map<String, dynamic>.from(row as Map);
      final book = booksById[data['book_id'] as String];
      if (book == null) {
        throw FormatException(
          'Search returned a passage for an unknown Bible book.',
        );
      }
      final verse = ScriptureVerse.fromJson(
        data,
        book: book,
        translation: translation,
      );
      return ScriptureSearchResult(book: book, verse: verse);
    }).toList();
  }

  Future<Set<String>> listBookmarkedPassageIds(List<String> passageIds) async {
    if (!SupabaseConfig.isConfigured || passageIds.isEmpty) return const {};
    final userId = Supabase.instance.client.auth.currentUser?.id;
    if (userId == null) return const {};

    final rows = await Supabase.instance.client
        .from('bookmarks')
        .select('passage_id')
        .eq('user_id', userId)
        .inFilter('passage_id', passageIds);
    return (rows as List)
        .map((row) => (row as Map)['passage_id'] as String)
        .toSet();
  }

  Future<void> setBookmarked({
    required String passageId,
    required bool bookmarked,
  }) async {
    if (!SupabaseConfig.isConfigured) {
      throw StateError('Sign in to save Scripture bookmarks.');
    }
    final userId = Supabase.instance.client.auth.currentUser?.id;
    if (userId == null) {
      throw StateError('Sign in to save Scripture bookmarks.');
    }
    final client = Supabase.instance.client;

    if (bookmarked) {
      await client.from('bookmarks').upsert({
        'user_id': userId,
        'passage_id': passageId,
      }, onConflict: 'user_id,passage_id');
    } else {
      await client
          .from('bookmarks')
          .delete()
          .eq('user_id', userId)
          .eq('passage_id', passageId);
    }
  }
}
