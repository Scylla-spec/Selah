import 'dart:convert';
import 'dart:math';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/config/supabase_config.dart';
import '../../../core/data/record_sharing_repository.dart';
import '../../../core/offline/sync_queue.dart';
import '../../../core/storage/private_storage.dart';
import '../domain/prayer_request.dart';

class PrayerRepository {
  static const _cacheKey = 'selah.prayers.cache';
  final _recordSharingRepository = RecordSharingRepository();

  Future<List<PrayerRequest>> list({String query = ''}) async {
    if (SupabaseConfig.isConfigured) {
      try {
        final client = Supabase.instance.client;
        final userId = client.auth.currentUser?.id;
        if (userId == null) {
          return await _readCache(query);
        }
        final rows = await client
            .from('prayer_requests')
            .select()
            .neq('status', 'archived')
            .order('updated_at', ascending: false);
        final items = (rows as List)
            .map((row) => PrayerRequest.fromJson(row))
            .toList();
        await _cache(items.where((item) => item.ownerId == userId).toList());
        return _filter(items, query);
      } catch (_) {}
    }
    return _readCache(query);
  }

  Future<List<PrayerRequest>> _readCache(String query) async {
    final raw = await PrivateStorage.instance.read(_cacheKey);
    if (raw == null) return const [];
    final items = (jsonDecode(raw) as List)
        .map((row) => PrayerRequest.fromJson(row as Map<String, dynamic>))
        .toList();
    return _filter(items, query);
  }

  Future<void> create({
    required String title,
    required String description,
  }) async {
    if (SupabaseConfig.isConfigured) {
      final user = Supabase.instance.client.auth.currentUser;
      if (user != null) {
        if (!await SyncQueue.hasConnection()) {
          final now = DateTime.now();
          final request = PrayerRequest(
            id: _newId(),
            ownerId: user.id,
            title: title,
            description: description,
            status: 'ongoing',
            visibility: 'private',
            createdAt: now,
          );
          final items = await _readCache('');
          items.insert(0, request);
          await _cache(items);
          await SyncQueue.instance.enqueueUpsert(
            table: 'prayer_requests',
            row: _toJson(request),
            onConflict: 'id',
          );
          await SyncQueue.instance.flush();
          return;
        }
        await Supabase.instance.client.from('prayer_requests').insert({
          'owner_id': user.id,
          'title': title,
          'description': description,
          'status': 'ongoing',
          'visibility': 'private',
        });
        return;
      }
    }
    final items = await list();
    items.insert(
      0,
      PrayerRequest(
        id: DateTime.now().microsecondsSinceEpoch.toString(),
        ownerId: SupabaseConfig.isConfigured
            ? Supabase.instance.client.auth.currentUser?.id
            : null,
        title: title,
        description: description,
        status: 'ongoing',
        visibility: 'private',
        createdAt: DateTime.now(),
      ),
    );
    await _cache(items);
  }

  Future<void> updateStatus({
    required String id,
    required String status,
  }) async {
    if (SupabaseConfig.isConfigured) {
      final client = Supabase.instance.client;
      final userId = client.auth.currentUser?.id;
      if (userId == null) {
        throw StateError('Sign in before updating a prayer.');
      }
      if (!await SyncQueue.hasConnection()) {
        final items = await _readCache('');
        final index = items.indexWhere((item) => item.id == id);
        if (index < 0) throw StateError('Prayer not found in offline cache.');
        final current = items[index];
        final updated = PrayerRequest(
          id: current.id,
          ownerId: current.ownerId,
          spaceId: current.spaceId,
          title: current.title,
          description: current.description,
          status: status,
          visibility: current.visibility,
          createdAt: current.createdAt,
          archivedAt: status == 'archived' ? DateTime.now() : null,
        );
        items[index] = updated;
        await _cache(items);
        await SyncQueue.instance.enqueueUpsert(
          table: 'prayer_requests',
          row: _toJson(updated),
          onConflict: 'id',
        );
        await SyncQueue.instance.flush();
        return;
      }
      await client
          .from('prayer_requests')
          .update({
            'status': status,
            'archived_at': status == 'archived'
                ? DateTime.now().toUtc().toIso8601String()
                : null,
          })
          .eq('id', id)
          .eq('owner_id', userId);
      return;
    }
    final items = await list();
    final index = items.indexWhere((item) => item.id == id);
    if (index >= 0) {
      items[index] = PrayerRequest(
        id: items[index].id,
        ownerId: items[index].ownerId,
        spaceId: items[index].spaceId,
        title: items[index].title,
        description: items[index].description,
        status: status,
        visibility: items[index].visibility,
        createdAt: items[index].createdAt,
        archivedAt: status == 'archived' ? DateTime.now() : null,
      );
      await _cache(items);
    }
  }

  Future<void> updateDetails({
    required String id,
    required String title,
    required String description,
  }) async {
    if (SupabaseConfig.isConfigured) {
      final client = Supabase.instance.client;
      final userId = client.auth.currentUser?.id;
      if (userId == null) {
        throw StateError('Sign in before editing a prayer.');
      }
      if (!await SyncQueue.hasConnection()) {
        final items = await _readCache('');
        final index = items.indexWhere((item) => item.id == id);
        if (index < 0) throw StateError('Prayer not found in offline cache.');
        final current = items[index];
        final updated = PrayerRequest(
          id: current.id,
          ownerId: current.ownerId,
          spaceId: current.spaceId,
          title: title,
          description: description,
          status: current.status,
          visibility: current.visibility,
          createdAt: current.createdAt,
          archivedAt: current.archivedAt,
        );
        items[index] = updated;
        await _cache(items);
        await SyncQueue.instance.enqueueUpsert(
          table: 'prayer_requests',
          row: _toJson(updated),
          onConflict: 'id',
        );
        await SyncQueue.instance.flush();
        return;
      }
      final updated = await client
          .from('prayer_requests')
          .update({'title': title, 'description': description})
          .eq('id', id)
          .eq('owner_id', userId)
          .select('id')
          .maybeSingle();
      if (updated == null) {
        throw StateError('Prayer not found or no longer editable.');
      }
      return;
    }

    final items = await list();
    final index = items.indexWhere((item) => item.id == id);
    if (index < 0) throw StateError('Prayer not found.');
    final current = items[index];
    items[index] = PrayerRequest(
      id: current.id,
      ownerId: current.ownerId,
      spaceId: current.spaceId,
      title: title,
      description: description,
      status: current.status,
      visibility: current.visibility,
      createdAt: current.createdAt,
      archivedAt: current.archivedAt,
    );
    await _cache(items);
  }

  Future<void> delete(String id) async {
    if (SupabaseConfig.isConfigured) {
      final client = Supabase.instance.client;
      final userId = client.auth.currentUser?.id;
      if (userId == null) {
        throw StateError('Sign in before deleting a prayer.');
      }
      if (!await SyncQueue.hasConnection()) {
        final items = await _readCache('');
        final index = items.indexWhere((item) => item.id == id);
        if (index < 0) throw StateError('Prayer not found in offline cache.');
        await SyncQueue.instance.enqueueDelete(
          table: 'prayer_requests',
          id: id,
          ownerId: userId,
        );
        items.removeAt(index);
        await _cache(items);
        await SyncQueue.instance.flush();
        return;
      }
      final deleted = await client
          .from('prayer_requests')
          .delete()
          .eq('id', id)
          .eq('owner_id', userId)
          .select('id')
          .maybeSingle();
      if (deleted == null) {
        throw StateError('Prayer not found or no longer editable.');
      }
      return;
    }

    final items = await list();
    final exists = items.any((item) => item.id == id);
    if (!exists) throw StateError('Prayer not found.');
    items.removeWhere((item) => item.id == id);
    await _cache(items);
  }

  Future<void> setVisibility({required String id, required bool shared}) async {
    if (SupabaseConfig.isConfigured) {
      await _recordSharingRepository.setVisibility(
        table: 'prayer_requests',
        id: id,
        shared: shared,
      );
      return;
    }

    if (shared) {
      throw StateError('Sharing requires an active Supabase partnership.');
    }

    final items = await list();
    final index = items.indexWhere((item) => item.id == id);
    if (index < 0) {
      throw StateError('Prayer not found.');
    }
    items[index] = PrayerRequest(
      id: items[index].id,
      ownerId: items[index].ownerId,
      title: items[index].title,
      description: items[index].description,
      status: items[index].status,
      visibility: 'private',
      createdAt: items[index].createdAt,
      archivedAt: items[index].archivedAt,
    );
    await _cache(items);
  }

  Future<String?> activePartnershipSpaceId() async {
    return _recordSharingRepository.activePartnershipSpaceId();
  }

  Future<void> _cache(List<PrayerRequest> items) async {
    await PrivateStorage.instance.write(
      _cacheKey,
      jsonEncode(items.map(_toJson).toList()),
    );
  }

  Map<String, dynamic> _toJson(PrayerRequest item) => {
    'id': item.id,
    'owner_id': item.ownerId,
    'space_id': item.spaceId,
    'title': item.title,
    'description': item.description,
    'status': item.status,
    'visibility': item.visibility,
    'created_at': item.createdAt.toIso8601String(),
    'archived_at': item.archivedAt?.toIso8601String(),
  };

  String _newId() {
    final bytes = List<int>.generate(16, (_) => Random.secure().nextInt(256));
    bytes[6] = (bytes[6] & 0x0f) | 0x40;
    bytes[8] = (bytes[8] & 0x3f) | 0x80;
    final hex = bytes
        .map((byte) => byte.toRadixString(16).padLeft(2, '0'))
        .join();
    return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-'
        '${hex.substring(12, 16)}-${hex.substring(16, 20)}-'
        '${hex.substring(20)}';
  }

  List<PrayerRequest> _filter(List<PrayerRequest> items, String query) {
    if (query.trim().isEmpty) return items;
    final needle = query.trim().toLowerCase();
    return items
        .where(
          (item) =>
              item.title.toLowerCase().contains(needle) ||
              item.description.toLowerCase().contains(needle),
        )
        .toList();
  }
}
