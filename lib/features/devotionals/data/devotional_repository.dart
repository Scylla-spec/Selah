import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/config/supabase_config.dart';
import '../domain/devotional.dart';

final devotionalRepositoryProvider = Provider<DevotionalRepository>((ref) {
  return DevotionalRepository();
});

final dailyDevotionalProvider = FutureProvider<DailyDevotional>((ref) {
  return ref.watch(devotionalRepositoryProvider).getTodaysDevotional();
});

class DevotionalRepository {
  Future<DailyDevotional> getTodaysDevotional() async {
    if (!SupabaseConfig.isConfigured) return _fallback;

    final today = DateTime.now().toIso8601String().substring(0, 10);
    final row = await Supabase.instance.client
        .from('devotionals')
        .select(
          'id,title,publication_date,introduction,biblical_context,explanation,'
          'practical_application,prayer_focus,'
          'devotional_questions(question_text,display_order),'
          'devotional_scriptures(is_primary,scripture_passages('
          'id,translation_id,book_id,chapter_number,verse_number,verse_text,'
          'bible_books(name,book_order),'
          'bible_translations(name,abbreviation,attribution_text)))',
        )
        .eq('publication_date', today)
        .eq('status', 'published')
        .maybeSingle();

    if (row == null) return _fallback;
    return DailyDevotional.fromJson(Map<String, dynamic>.from(row));
  }

  static const _fallback = DailyDevotional(
    title: 'Be still and know',
    reference: 'Psalm 46:10',
    introduction: 'In a world that asks us to hurry, God invites us to pause, listen and remember His faithfulness.',
    biblicalContext: 'Psalm 46 speaks of a God who remains present in uncertain circumstances.',
    explanation: 'Stillness is not escape from responsibility. It is a deliberate posture of trust in God.',
    practicalApplication: 'Choose one quiet moment today. Put aside distractions and bring a real concern to prayer.',
    prayerFocus: 'Lord, help me receive this moment without rushing and respond with trust.',
    questions: [
      'Where do you feel an invitation to slow down?',
      'What can you entrust to God rather than carry alone?',
    ],
    isFallback: true,
  );
}
