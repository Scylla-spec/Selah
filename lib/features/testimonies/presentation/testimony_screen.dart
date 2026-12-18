import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/config/supabase_config.dart';
import '../../../core/data/record_sharing_repository.dart';
import '../../../core/storage/private_storage.dart';

class TestimonyScreen extends StatefulWidget {
  const TestimonyScreen({super.key});

  @override
  State<TestimonyScreen> createState() => _TestimonyScreenState();
}

class _TestimonyScreenState extends State<TestimonyScreen> {
  static const _cacheKey = 'selah.testimonies.cache';
  final _recordSharingRepository = RecordSharingRepository();
  List<Map<String, dynamic>> _items = [];
  List<Map<String, dynamic>> _prayerOptions = [];
  final Map<String, Set<String>> _linkedPrayerIds = {};
  bool _loading = true;
  String _query = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    var loadedFromServer = false;
    _items = [];
    _linkedPrayerIds.clear();
    _prayerOptions = [];
    if (SupabaseConfig.isConfigured) {
      try {
        final user = Supabase.instance.client.auth.currentUser;
        if (user != null) {
          final rows = await Supabase.instance.client
              .from('testimonies')
              .select()
              .order('experience_date', ascending: false);
          _items = (rows as List).cast<Map<String, dynamic>>();
          loadedFromServer = true;
          final ownedIds = _items
              .where((item) => item['owner_id'] == user.id)
              .map((item) => item['id'] as String)
              .toList();
          if (ownedIds.isNotEmpty) {
            try {
              final links = await Supabase.instance.client
                  .from('testimony_prayers')
                  .select('testimony_id,prayer_request_id')
                  .inFilter('testimony_id', ownedIds);
              for (final link in links as List) {
                final row = link as Map;
                (_linkedPrayerIds[row['testimony_id'] as String] ??= {}).add(
                  row['prayer_request_id'] as String,
                );
              }
            } catch (_) {}
          }
          try {
            final prayers = await Supabase.instance.client
                .from('prayer_requests')
                .select('id,title,status')
                .eq('owner_id', user.id)
                .neq('status', 'archived')
                .order('created_at', ascending: false);
            _prayerOptions = (prayers as List).cast<Map<String, dynamic>>();
          } catch (_) {}
          await _cacheOwnedItems(user.id);
        }
      } catch (_) {}
    }

    if (!loadedFromServer) {
      final raw = await PrivateStorage.instance.read(_cacheKey);
      if (raw != null) {
        _items = (jsonDecode(raw) as List).cast<Map<String, dynamic>>();
        for (final item in _items) {
          final ids = item['linked_prayer_ids'] as List? ?? const [];
          _linkedPrayerIds[item['id'] as String] = ids
              .map((id) => id as String)
              .toSet();
        }
      }
    }
    if (mounted) setState(() => _loading = false);
  }

  List<Map<String, dynamic>> get _visibleItems {
    final needle = _query.trim().toLowerCase();
    if (needle.isEmpty) return _items;
    return _items.where((item) {
      final title = (item['title'] as String? ?? '').toLowerCase();
      final story = (item['story'] as String? ?? '').toLowerCase();
      return title.contains(needle) || story.contains(needle);
    }).toList();
  }

  Future<void> _create() async {
    final title = TextEditingController();
    final story = TextEditingController();
    final result = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('New testimony'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: title,
              decoration: const InputDecoration(labelText: 'Title'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: story,
              maxLines: 5,
              decoration: const InputDecoration(labelText: 'Your story'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (result != true || title.text.trim().isEmpty) return;

    if (SupabaseConfig.isConfigured) {
      final user = Supabase.instance.client.auth.currentUser;
      if (user != null) {
        final item = await Supabase.instance.client
            .from('testimonies')
            .insert({
              'owner_id': user.id,
              'title': title.text.trim(),
              'story': story.text.trim(),
              'experience_date': DateTime.now().toIso8601String().substring(
                0,
                10,
              ),
              'visibility': 'private',
            })
            .select()
            .single();
        _items.insert(0, item);
        await _cacheOwnedItems(user.id);
        if (mounted) setState(() {});
        return;
      }
    }

    _items.insert(0, {
      'id': DateTime.now().microsecondsSinceEpoch.toString(),
      'owner_id': null,
      'space_id': null,
      'title': title.text.trim(),
      'story': story.text.trim(),
      'experience_date': DateTime.now().toIso8601String().substring(0, 10),
      'visibility': 'private',
    });
    await PrivateStorage.instance.write(_cacheKey, jsonEncode(_items));
    if (mounted) setState(() {});
  }

  Future<void> _cacheOwnedItems(String userId) async {
    await PrivateStorage.instance.write(
      _cacheKey,
      jsonEncode(
        _items
            .where((item) => item['owner_id'] == userId)
            .map(
              (item) => {
                ...item,
                'linked_prayer_ids':
                    _linkedPrayerIds[item['id'] as String]?.toList() ??
                    item['linked_prayer_ids'] ??
                    const <String>[],
              },
            )
            .toList(),
      ),
    );
  }

  Future<void> _editPrayerLinks(Map<String, dynamic> testimony) async {
    final userId = SupabaseConfig.isConfigured
        ? Supabase.instance.client.auth.currentUser?.id
        : null;
    if (userId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Sign in to link prayers to a testimony.'),
        ),
      );
      return;
    }

    final testimonyId = testimony['id'] as String;
    final original = Set<String>.of(
      _linkedPrayerIds[testimonyId] ?? const <String>{},
    );
    final selected = Set<String>.of(original);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Link prayer requests'),
          content: SizedBox(
            width: 360,
            child: _prayerOptions.isEmpty
                ? const Text('Create a prayer request first.')
                : SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: _prayerOptions.map((prayer) {
                        final id = prayer['id'] as String;
                        return CheckboxListTile(
                          value: selected.contains(id),
                          title: Text(prayer['title'] as String? ?? ''),
                          subtitle: Text(
                            (prayer['status'] as String? ?? 'ongoing')
                                .replaceAll('_', ' '),
                          ),
                          controlAffinity: ListTileControlAffinity.leading,
                          contentPadding: EdgeInsets.zero,
                          onChanged: (value) => setDialogState(() {
                            if (value == true) {
                              selected.add(id);
                            } else {
                              selected.remove(id);
                            }
                          }),
                        );
                      }).toList(),
                    ),
                  ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: _prayerOptions.isEmpty
                  ? null
                  : () => Navigator.pop(dialogContext, true),
              child: const Text('Save links'),
            ),
          ],
        ),
      ),
    );
    if (confirmed != true || !mounted) return;

    try {
      final added = selected.difference(original).toList();
      final removed = original.difference(selected).toList();
      final client = Supabase.instance.client;
      if (added.isNotEmpty) {
        await client
            .from('testimony_prayers')
            .insert(
              added
                  .map(
                    (prayerId) => {
                      'testimony_id': testimonyId,
                      'prayer_request_id': prayerId,
                    },
                  )
                  .toList(),
            );
      }
      if (removed.isNotEmpty) {
        await client
            .from('testimony_prayers')
            .delete()
            .eq('testimony_id', testimonyId)
            .inFilter('prayer_request_id', removed);
      }
      _linkedPrayerIds[testimonyId] = selected;
      await _cacheOwnedItems(userId);
      if (mounted) setState(() {});
    } catch (error) {
      if (!mounted) return;
      final message = error is StateError
          ? error.message.toString()
          : 'Could not update linked prayers. Please try again.';
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    }
  }

  Future<void> _edit(Map<String, dynamic> item) async {
    final title = TextEditingController(text: item['title'] as String? ?? '');
    final story = TextEditingController(text: item['story'] as String? ?? '');
    final result = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Edit testimony'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: title,
              decoration: const InputDecoration(labelText: 'Title'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: story,
              maxLines: 5,
              decoration: const InputDecoration(labelText: 'Your story'),
            ),
          ],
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
    if (result != true || title.text.trim().isEmpty || !mounted) return;

    try {
      final userId = SupabaseConfig.isConfigured
          ? Supabase.instance.client.auth.currentUser?.id
          : null;
      if (SupabaseConfig.isConfigured && userId != null) {
        final updated = await Supabase.instance.client
            .from('testimonies')
            .update({'title': title.text.trim(), 'story': story.text.trim()})
            .eq('id', item['id'] as String)
            .eq('owner_id', userId)
            .select('id')
            .maybeSingle();
        if (updated == null) {
          throw StateError('Testimony not found or no longer editable.');
        }
      }

      final index = _items.indexWhere((value) => value['id'] == item['id']);
      if (index >= 0) {
        _items[index] = {
          ..._items[index],
          'title': title.text.trim(),
          'story': story.text.trim(),
        };
        if (userId != null) {
          await _cacheOwnedItems(userId);
        } else {
          await PrivateStorage.instance.write(_cacheKey, jsonEncode(_items));
        }
      }
      if (mounted) setState(() {});
    } catch (error) {
      if (!mounted) return;
      final message = error is StateError
          ? error.message.toString()
          : 'Could not edit testimony. Please try again.';
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    }
  }

  Future<void> _delete(Map<String, dynamic> item) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete this testimony?'),
        content: const Text('This testimony will be permanently deleted.'),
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
            .from('testimonies')
            .delete()
            .eq('id', item['id'] as String)
            .eq('owner_id', userId)
            .select('id')
            .maybeSingle();
        if (deleted == null) {
          throw StateError('Testimony not found or no longer editable.');
        }
      }
      _items.removeWhere((value) => value['id'] == item['id']);
      _linkedPrayerIds.remove(item['id'] as String);
      if (userId != null) {
        await _cacheOwnedItems(userId);
      } else {
        await PrivateStorage.instance.write(_cacheKey, jsonEncode(_items));
      }
      if (mounted) setState(() {});
    } catch (error) {
      if (!mounted) return;
      final message = error is StateError
          ? error.message.toString()
          : 'Could not delete testimony. Please try again.';
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    }
  }

  Future<void> _changeVisibility(Map<String, dynamic> item, bool shared) async {
    try {
      await _recordSharingRepository.setVisibility(
        table: 'testimonies',
        id: item['id'] as String,
        shared: shared,
      );
      await _load();
      if (mounted) setState(() {});
    } catch (error) {
      if (!mounted) return;
      final message = error is StateError
          ? error.message.toString()
          : 'Could not update testimony sharing. Please try again.';
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    }
  }

  Future<void> _confirmVisibility(Map<String, dynamic> item) async {
    final shared = item['visibility'] != 'shared';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(shared ? 'Share this testimony?' : 'Make it private?'),
        content: Text(
          shared
              ? 'Your active partner will be able to read this testimony. You can make it private again at any time.'
              : 'Your partner will lose access to this testimony.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(shared ? 'Share testimony' : 'Make private'),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) {
      await _changeVisibility(item, shared);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SafeArea(
      child: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
              children: [
                Text('Testimonies', style: theme.textTheme.headlineMedium),
                const SizedBox(height: 6),
                Text(
                  'Remember moments of faithfulness.',
                  style: theme.textTheme.bodyLarge?.copyWith(
                    color: const Color(0xFF4F5B57),
                  ),
                ),
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: _create,
                  icon: const Icon(Icons.add),
                  label: const Text('Record a testimony'),
                ),
                const SizedBox(height: 16),
                TextField(
                  onChanged: (value) => setState(() => _query = value),
                  decoration: const InputDecoration(
                    prefixIcon: Icon(Icons.search),
                    hintText: 'Search testimonies',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                if (_visibleItems.isEmpty)
                  const Card(
                    child: Padding(
                      padding: EdgeInsets.all(20),
                      child: Text('No matching testimonies'),
                    ),
                  ),
                ..._visibleItems.map((item) {
                  final userId = SupabaseConfig.isConfigured
                      ? Supabase.instance.client.auth.currentUser?.id
                      : null;
                  final isOwner =
                      item['owner_id'] == null || item['owner_id'] == userId;
                  final shared = item['visibility'] == 'shared';
                  final linkedPrayers = _prayerOptions
                      .where(
                        (prayer) =>
                            (_linkedPrayerIds[item['id'] as String] ?? {})
                                .contains(prayer['id']),
                      )
                      .map((prayer) => prayer['title'] as String? ?? '')
                      .where((title) => title.isNotEmpty)
                      .toList();
                  return Card(
                    child: ListTile(
                      contentPadding: const EdgeInsets.all(16),
                      leading: const Icon(Icons.auto_stories_outlined),
                      title: Text(item['title'] as String),
                      subtitle: Text(
                        [
                          item['story'] as String? ?? '',
                          if (linkedPrayers.isNotEmpty)
                            'Linked prayers: ${linkedPrayers.join(', ')}',
                        ].where((text) => text.isNotEmpty).join('\n'),
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          isOwner
                              ? IconButton(
                                  tooltip: shared
                                      ? 'Shared with partner'
                                      : 'Private — tap to share',
                                  onPressed: () => _confirmVisibility(item),
                                  icon: Icon(
                                    shared
                                        ? Icons.people_outline
                                        : Icons.lock_outline,
                                  ),
                                )
                              : const Icon(Icons.people_outline),
                          if (isOwner)
                            PopupMenuButton<String>(
                              tooltip: 'Testimony options',
                              onSelected: (action) {
                                if (action == 'edit') {
                                  _edit(item);
                                } else if (action == 'link') {
                                  _editPrayerLinks(item);
                                } else {
                                  _delete(item);
                                }
                              },
                              itemBuilder: (context) => const [
                                PopupMenuItem(
                                  value: 'edit',
                                  child: Text('Edit'),
                                ),
                                PopupMenuItem(
                                  value: 'link',
                                  child: Text('Link prayer requests'),
                                ),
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
    );
  }
}
