import 'package:supabase_flutter/supabase_flutter.dart';

class AuthRepository {
  SupabaseClient get _client => Supabase.instance.client;
  GoTrueClient get auth => _client.auth;

  Session? get currentSession => auth.currentSession;

  Stream<AuthState> authStateChanges() => auth.onAuthStateChange;

  Future<void> signIn({
    required String email,
    required String password,
  }) {
    return auth.signInWithPassword(email: email, password: password).then((_) {});
  }

  Future<void> signUp({
    required String email,
    required String password,
  }) {
    return auth.signUp(email: email, password: password).then((_) {});
  }

  Future<void> resetPassword(String email) {
    return auth.resetPasswordForEmail(email);
  }

  Future<void> signOut() => auth.signOut();

  Future<void> saveOnboarding({
    required String displayName,
    required String timezone,
    required String bibleTranslationId,
    required bool morningEnabled,
    required bool eveningEnabled,
  }) async {
    final user = auth.currentUser;
    if (user == null) {
      throw const AuthException('You must be signed in.');
    }

    await _client.from('profiles').upsert({
      'id': user.id,
      'display_name': displayName.trim(),
      'timezone': timezone,
      'bible_translation_id':
          bibleTranslationId.isEmpty ? null : bibleTranslationId,
      'onboarding_completed': true,
    });

    await _client.from('user_preferences').upsert({
      'user_id': user.id,
      'morning_reminder_enabled': morningEnabled,
      'evening_reminder_enabled': eveningEnabled,
    });
  }
}
