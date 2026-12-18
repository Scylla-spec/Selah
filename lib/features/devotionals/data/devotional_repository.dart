import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/config/supabase_config.dart';
import '../domain/devotional.dart';

final devotionalRepositoryProvider = Provider<DevotionalRepository>((ref) {
  return DevotionalRepository();
});

class DevotionalRepository {
  Future<DailyDevotional> getTodaysDevotional() async {
    if (!SupabaseConfig.isConfigured) return _fallback;

    try {
      final today = DateTime.now().toIso8601String().substring(0, 10);
      final row = await Supabase.instance.client
          .from('devotionals')
          .select()
          .eq('publication_date', today)
          .eq('status', 'published')
          .maybeSingle();

      if (row == null) return _fallback;

      return DailyDevotional(
        title: row['title'] as String,
        reference: 'Daily Scripture',
        introduction: row['introduction'] as String? ?? '',
        biblicalContext: row['biblical_context'] as String? ?? '',
        explanation: row['explanation'] as String? ?? '',
        practicalApplication:
            row['practical_application'] as String? ?? '',
        prayerFocus: row['prayer_focus'] as String? ?? '',
        questions: const [
          'What invites your attention in this passage?',
          'What is one honest response you want to bring to God?',
        ],
      );
    } catch (_) {
      return _fallback;
    }
  }

  static const _fallback = DailyDevotional(
    title: 'Be still and know',
    reference: 'Psalm 46:10',
    introduction:
        'In a world that asks us to hurry, God invites us to pause, listen and remember His faithfulness.',
    biblicalContext:
        'Psalm 46 speaks of a God who remains present in uncertain circumstances.',
    explanation:
        'Stillness is not escape from responsibility. It is a deliberate posture of trust in God.',
    practicalApplication:
        'Choose one quiet moment today. Put aside distractions and bring a real concern to prayer.',
    prayerFocus:
        'Lord, help me receive this moment without rushing and respond with trust.',
    questions: [
      'Where do you feel an invitation to slow down?',
      'What can you entrust to God rather than carry alone?',
    ],
    isFallback: true,
  );
}
