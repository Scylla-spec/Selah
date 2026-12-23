import 'dart:convert';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/config/supabase_config.dart';
import '../../../core/offline/sync_queue.dart';
import '../../../core/storage/private_storage.dart';
import '../domain/session_draft.dart';

class SessionRepository {
  static const _historyKey = 'selah.session.history';

  String _draftKey(String type, [String? sessionDate]) =>
      'selah.session.draft.${sessionDate ?? DateTime.now().toIso8601String().substring(0, 10)}.$type';

  Future<SessionDraft?> loadDraft(String type) async {
    final raw = await PrivateStorage.instance.read(_draftKey(type));
    if (raw == null) return null;
    return SessionDraft.fromJson(jsonDecode(raw) as Map<String, dynamic>);
  }

  Future<void> saveDraft({
    required String type,
    required String response,
    required String prayer,
    required String gratitude,
    String? sessionDate,
    String? devotionalId,
    String? devotionalReference,
  }) async {
    final date =
        sessionDate ?? DateTime.now().toIso8601String().substring(0, 10);
    await _saveDraftLocally(
      type: type,
      response: response,
      prayer: prayer,
      gratitude: gratitude,
      date: date,
      devotionalId: devotionalId,
      devotionalReference: devotionalReference,
    );
    await _enqueueSession(
      type: type,
      response: response,
      prayer: prayer,
      gratitude: gratitude,
      date: date,
      devotionalId: devotionalId,
    );
  }

  Future<void> _saveDraftLocally({
    required String type,
    required String response,
    required String prayer,
    required String gratitude,
    required String date,
    String? devotionalId,
    String? devotionalReference,
  }) async {
    final draft = SessionDraft(
      response: response,
      prayer: prayer,
      gratitude: gratitude,
      updatedAt: DateTime.now().toUtc().toIso8601String(),
      devotionalId: devotionalId,
      devotionalReference: devotionalReference,
    );
    await PrivateStorage.instance.write(
      _draftKey(type, date),
      jsonEncode(draft.toJson()),
    );
  }

  Future<void> _enqueueSession({
    required String type,
    required String response,
    required String prayer,
    required String gratitude,
    required String date,
    String? devotionalId,
    String? completedAt,
  }) async {
    if (!SupabaseConfig.isConfigured) return;
    final user = Supabase.instance.client.auth.currentUser;
    if (user == null) return;
    final queue = SyncQueue.instance;
    await queue.enqueueSessionBundle(
      ownerId: user.id,
      type: type,
      sessionDate: date,
      responses: {
        'reflection': response,
        'prayer': prayer,
        'gratitude': gratitude,
      },
      devotionalId: devotionalId,
      completedAt: completedAt,
    );
    await queue.flush();
  }

  Future<void> completeSession({
    required String type,
    required String response,
    required String prayer,
    required String gratitude,
    String? devotionalId,
    String? devotionalReference,
  }) async {
    final now = DateTime.now();
    final completedAt = now.toUtc().toIso8601String();
    final sessionDate = now.toIso8601String().substring(0, 10);
    await _saveDraftLocally(
      type: type,
      response: response,
      prayer: prayer,
      gratitude: gratitude,
      date: sessionDate,
      devotionalId: devotionalId,
      devotionalReference: devotionalReference,
    );
    await _enqueueSession(
      type: type,
      response: response,
      prayer: prayer,
      gratitude: gratitude,
      date: sessionDate,
      devotionalId: devotionalId,
      completedAt: completedAt,
    );

    await _saveLocalHistory({
      'session_type': type,
      'session_date': sessionDate,
      'completed_at': completedAt,
      'devotional_id': ?devotionalId,
      'devotional_reference': ?devotionalReference,
      'responses': {
        'reflection': response,
        'prayer': prayer,
        'gratitude': gratitude,
      },
    });
    await PrivateStorage.instance.delete(_draftKey(type, sessionDate));
  }

  Future<List<Map<String, dynamic>>> loadLocalHistory() async {
    final raw = await PrivateStorage.instance.read(_historyKey);
    if (raw == null) return const [];
    return (jsonDecode(raw) as List).cast<Map<String, dynamic>>().toList();
  }

  Future<void> _saveLocalHistory(Map<String, dynamic> session) async {
    final history = await loadLocalHistory();
    history.removeWhere(
      (item) =>
          item['session_type'] == session['session_type'] &&
          item['session_date'] == session['session_date'],
    );
    history.insert(0, session);
    await PrivateStorage.instance.write(_historyKey, jsonEncode(history));
  }
}
