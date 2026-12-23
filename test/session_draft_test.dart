import 'package:flutter_test/flutter_test.dart';
import 'package:selah/features/sessions/domain/session_draft.dart';

void main() {
  test('SessionDraft reads older drafts without devotional fields', () {
    final draft = SessionDraft.fromJson({
      'response': 'A reflection',
      'prayer': 'A prayer',
      'gratitude': 'A thank you',
      'updated_at': '2026-12-15T10:00:00Z',
    });

    expect(draft.devotionalId, isNull);
    expect(draft.devotionalReference, isNull);
    expect(draft.toJson().containsKey('devotional_id'), isFalse);
  });

  test('SessionDraft preserves devotional link through JSON', () {
    final draft = SessionDraft(
      response: 'A reflection',
      prayer: 'A prayer',
      gratitude: 'A thank you',
      updatedAt: '2026-12-15T10:00:00Z',
      devotionalId: 'devotional-1',
      devotionalReference: 'Psalms 46:10',
    );
    final restored = SessionDraft.fromJson(draft.toJson());

    expect(restored.devotionalId, 'devotional-1');
    expect(restored.devotionalReference, 'Psalms 46:10');
  });
}
