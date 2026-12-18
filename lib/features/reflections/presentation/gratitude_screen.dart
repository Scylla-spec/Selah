import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/config/supabase_config.dart';
import '../../../core/data/record_sharing_repository.dart';
import '../../../core/storage/private_storage.dart';

class GratitudeScreen extends StatefulWidget {
  const GratitudeScreen({super.key});

  @override
  State<GratitudeScreen> createState() => _GratitudeScreenState();
}

class _GratitudeScreenState extends State<GratitudeScreen> {
  static const _cacheKey = 'selah.gratitude.cache';
  final _controller = TextEditingController();
  final _recordSharingRepository = RecordSharingRepository();
  List<Map<String, dynamic>> _entries = [];
  String _query = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    var loadedFromServer = false;
    _entries = [];
    if (SupabaseConfig.isConfigured) {
      try {
        final user = Supabase.instance.client.auth.currentUser;
        if (user != null) {
          final rows = await Supabase.instance.client
              .from('gratitude_entries')
              .select()
              .order('created_at', ascending: false);
          _entries = (rows as List).cast<Map<String, dynamic>>();
          loadedFromServer = true;
          await _cacheOwnedEntries(user.id);
        }
      } catch (_) {}
    }
    if (!loadedFromServer) {
      final raw = await PrivateStorage.instance.read(_cacheKey);
      if (raw != null) {
        final cached = jsonDecode(raw) as List;
        _entries = cached.map((entry) {
          if (entry is String) {
            return <String, dynamic>{
              'id': DateTime.now().microsecondsSinceEpoch.toString(),
              'owner_id': null,
              'space_id': null,
              'entry': entry,
              'visibility': 'private',
            };
          }
          return Map<String, dynamic>.from(entry as Map);
        }).toList();
      }
    }
    if (mounted) setState(() {});
  }

  List<Map<String, dynamic>> get _visibleEntries {
    final needle = _query.trim().toLowerCase();
    if (needle.isEmpty) return _entries;
    return _entries
        .where(
          (entry) =>
              (entry['entry'] as String? ?? '').toLowerCase().contains(needle),
        )
        .toList();
  }

  Future<void> _save() async {
    final value = _controller.text.trim();
    if (value.isEmpty) return;

    if (SupabaseConfig.isConfigured) {
      final user = Supabase.instance.client.auth.currentUser;
      if (user != null) {
        final entry = await Supabase.instance.client
            .from('gratitude_entries')
            .insert({
              'owner_id': user.id,
              'entry': value,
              'visibility': 'private',
            })
            .select()
            .single();
        _entries.insert(0, entry);
        await _cacheOwnedEntries(user.id);
        _controller.clear();
        setState(() {});
        return;
      }
    }
    _entries.insert(0, {
      'id': DateTime.now().microsecondsSinceEpoch.toString(),
      'owner_id': null,
      'space_id': null,
      'entry': value,
      'visibility': 'private',
    });
    await PrivateStorage.instance.write(_cacheKey, jsonEncode(_entries));
    _controller.clear();
    setState(() {});
  }

  Future<void> _cacheOwnedEntries(String userId) async {
    await PrivateStorage.instance.write(
      _cacheKey,
      jsonEncode(
        _entries.where((entry) => entry['owner_id'] == userId).toList(),
      ),
    );
  }

  Future<void> _edit(Map<String, dynamic> entry) async {
    final controller = TextEditingController(
      text: entry['entry'] as String? ?? '',
    );
    final result = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Edit gratitude'),
        content: TextField(
          controller: controller,
          maxLines: 5,
          decoration: const InputDecoration(labelText: 'Your entry'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Save changes'),
          ),
        ],
      ),
    );
    final value = controller.text.trim();
    if (result != true || value.isEmpty || !mounted) return;

    try {
      final userId = SupabaseConfig.isConfigured
          ? Supabase.instance.client.auth.currentUser?.id
          : null;
      if (SupabaseConfig.isConfigured && userId != null) {
        final updated = await Supabase.instance.client
            .from('gratitude_entries')
            .update({'entry': value})
            .eq('id', entry['id'] as String)
            .eq('owner_id', userId)
            .select('id')
            .maybeSingle();
        if (updated == null) {
          throw StateError('Entry not found or no longer editable.');
        }
      }

      final index = _entries.indexWhere((item) => item['id'] == entry['id']);
      if (index >= 0) {
        _entries[index] = {..._entries[index], 'entry': value};
        if (userId != null) {
          await _cacheOwnedEntries(userId);
        } else {
          await PrivateStorage.instance.write(_cacheKey, jsonEncode(_entries));
        }
      }
      if (mounted) setState(() {});
    } catch (error) {
      if (!mounted) return;
      final message = error is StateError
          ? error.message.toString()
          : 'Could not edit entry. Please try again.';
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    }
  }

  Future<void> _delete(Map<String, dynamic> entry) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete this entry?'),
        content: const Text(
          'This gratitude entry will be permanently deleted.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    try {
      final userId = SupabaseConfig.isConfigured
          ? Supabase.instance.client.auth.currentUser?.id
          : null;
      if (SupabaseConfig.isConfigured && userId != null) {
        final deleted = await Supabase.instance.client
            .from('gratitude_entries')
            .delete()
            .eq('id', entry['id'] as String)
            .eq('owner_id', userId)
            .select('id')
            .maybeSingle();
        if (deleted == null) {
          throw StateError('Entry not found or no longer editable.');
        }
      }
      _entries.removeWhere((item) => item['id'] == entry['id']);
      if (userId != null) {
        await _cacheOwnedEntries(userId);
      } else {
        await PrivateStorage.instance.write(_cacheKey, jsonEncode(_entries));
      }
      if (mounted) setState(() {});
    } catch (error) {
      if (!mounted) return;
      final message = error is StateError
          ? error.message.toString()
          : 'Could not delete entry. Please try again.';
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    }
  }

  Future<void> _confirmVisibility(Map<String, dynamic> entry) async {
    final shared = entry['visibility'] != 'shared';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(shared ? 'Share this entry?' : 'Make it private?'),
        content: Text(
          shared
              ? 'Your active partner will be able to read this gratitude entry. You can make it private again at any time.'
              : 'Your partner will lose access to this entry.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(shared ? 'Share entry' : 'Make private'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    try {
      await _recordSharingRepository.setVisibility(
        table: 'gratitude_entries',
        id: entry['id'] as String,
        shared: shared,
      );
      await _load();
    } catch (error) {
      if (!mounted) return;
      final message = error is StateError
          ? error.message.toString()
          : 'Could not update gratitude sharing. Please try again.';
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
          children: [
            Text('Gratitude', style: theme.textTheme.headlineMedium),
            const SizedBox(height: 16),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    TextField(
                      controller: _controller,
                      maxLines: 4,
                      decoration: const InputDecoration(
                        hintText: 'For what are you thankful today?',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 12),
                    FilledButton(
                      onPressed: _save,
                      child: const Text('Save gratitude'),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              onChanged: (value) => setState(() => _query = value),
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search),
                hintText: 'Search gratitude',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            if (_visibleEntries.isEmpty)
              const Card(
                child: Padding(
                  padding: EdgeInsets.all(20),
                  child: Text('No matching gratitude entries'),
                ),
              ),
            ..._visibleEntries.map((entry) {
              final userId = SupabaseConfig.isConfigured
                  ? Supabase.instance.client.auth.currentUser?.id
                  : null;
              final isOwner =
                  entry['owner_id'] == null || entry['owner_id'] == userId;
              final shared = entry['visibility'] == 'shared';
              return Card(
                child: ListTile(
                  leading: const Icon(Icons.favorite_outline),
                  title: Text(entry['entry'] as String),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      isOwner
                          ? IconButton(
                              tooltip: shared
                                  ? 'Shared with partner'
                                  : 'Private — tap to share',
                              onPressed: () => _confirmVisibility(entry),
                              icon: Icon(
                                shared
                                    ? Icons.people_outline
                                    : Icons.lock_outline,
                              ),
                            )
                          : const Icon(Icons.people_outline),
                      if (isOwner)
                        PopupMenuButton<String>(
                          tooltip: 'Gratitude options',
                          onSelected: (action) =>
                              action == 'edit' ? _edit(entry) : _delete(entry),
                          itemBuilder: (context) => const [
                            PopupMenuItem(value: 'edit', child: Text('Edit')),
                            PopupMenuItem(
                              value: 'delete',
                              child: Text('Delete'),
                            ),
                          ],
                        ),
                    ],
                  ),
                ),
              );
            }),
          ],
        ),
      ),
    );
  }
}
