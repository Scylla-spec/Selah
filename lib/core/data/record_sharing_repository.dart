import 'package:supabase_flutter/supabase_flutter.dart';

import '../config/supabase_config.dart';

class RecordSharingRepository {
  Future<String?> activePartnershipSpaceId() async {
    if (!SupabaseConfig.isConfigured) return null;

    final client = Supabase.instance.client;
    final userId = client.auth.currentUser?.id;
    if (userId == null) return null;

    final memberships = await client
        .from('space_members')
        .select('space_id')
        .eq('user_id', userId)
        .eq('status', 'active');
    final spaceIds = (memberships as List)
        .map((row) => row['space_id'] as String)
        .toList();
    if (spaceIds.isEmpty) return null;

    final spaces = await client
        .from('spiritual_spaces')
        .select('id')
        .eq('space_type', 'partnership')
        .inFilter('id', spaceIds)
        .limit(1);
    if ((spaces as List).isEmpty) return null;
    return spaces.first['id'] as String;
  }

  Future<void> setVisibility({
    required String table,
    required String id,
    required bool shared,
  }) async {
    if (!SupabaseConfig.isConfigured) {
      throw StateError('Sharing requires an active Supabase partnership.');
    }

    final client = Supabase.instance.client;
    final userId = client.auth.currentUser?.id;
    if (userId == null) {
      throw StateError('Sign in before changing sharing.');
    }

    final spaceId = shared ? await activePartnershipSpaceId() : null;
    if (shared && spaceId == null) {
      throw StateError('Create or accept a partnership before sharing.');
    }

    final updated = await client
        .from(table)
        .update({
          'visibility': shared ? 'shared' : 'private',
          'space_id': spaceId,
        })
        .eq('id', id)
        .eq('owner_id', userId)
        .select('id')
        .maybeSingle();
    if (updated == null) {
      throw StateError('Record not found or no longer editable.');
    }
  }
}
