import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../app/theme.dart';
import '../../../core/config/supabase_config.dart';
import '../data/prayer_repository.dart';
import '../domain/prayer_request.dart';

final _prayerRepositoryProvider = Provider((ref) => PrayerRepository());
final _prayerQueryProvider = StateProvider((ref) => '');

class PrayerScreen extends ConsumerWidget {
  const PrayerScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final query = ref.watch(_prayerQueryProvider);
    final future = ref.watch(_prayerListProvider(query));
    final theme = Theme.of(context);
    final userId = SupabaseConfig.isConfigured
        ? Supabase.instance.client.auth.currentUser?.id
        : null;
    return SafeArea(
      child: future.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => const Center(child: Text('Could not load prayers')),
        data: (prayers) => ListView(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
          children: [
            Text('Prayer', style: theme.textTheme.headlineMedium),
            const SizedBox(height: 6),
            Text(
              'Keep what is on your heart close.',
              style: theme.textTheme.bodyLarge?.copyWith(
                color: SelahColors.slate,
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              onChanged: (value) =>
                  ref.read(_prayerQueryProvider.notifier).state = value,
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search),
                hintText: 'Search prayers',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: () => _showCreate(context, ref),
              icon: const Icon(Icons.add),
              label: const Text('Create private prayer'),
            ),
            const SizedBox(height: 16),
            if (prayers.isEmpty)
              const Card(
                child: Padding(
                  padding: EdgeInsets.all(20),
                  child: Text('No prayer requests yet'),
                ),
              ),
            ...prayers.map((prayer) {
              final isOwner =
                  prayer.ownerId == null || prayer.ownerId == userId;
              return Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              prayer.title,
                              style: theme.textTheme.titleMedium,
                            ),
                          ),
                          if (isOwner)
                            IconButton(
                              tooltip: prayer.visibility == 'shared'
                                  ? 'Shared with partner'
                                  : 'Private — tap to share',
                              onPressed: () => _changeVisibility(
                                context,
                                ref,
                                prayer,
                                query,
                              ),
                              icon: Icon(
                                prayer.visibility == 'shared'
                                    ? Icons.people_outline
                                    : Icons.lock_outline,
                              ),
                            )
                          else
                            const Icon(Icons.people_outline, size: 20),
                          if (isOwner)
                            PopupMenuButton<String>(
                              tooltip: 'Prayer options',
                              onSelected: (action) {
                                if (action == 'edit') {
                                  _showEdit(context, ref, prayer, query);
                                } else {
                                  _confirmDelete(context, ref, prayer, query);
                                }
                              },
                              itemBuilder: (context) => const [
                                PopupMenuItem(
                                  value: 'edit',
                                  child: ListTile(
                                    leading: Icon(Icons.edit_outlined),
                                    title: Text('Edit'),
                                    contentPadding: EdgeInsets.zero,
                                  ),
                                ),
                                PopupMenuItem(
                                  value: 'delete',
                                  child: ListTile(
                                    leading: Icon(Icons.delete_outline),
                                    title: Text('Delete'),
                                    contentPadding: EdgeInsets.zero,
                                  ),
                                ),
                              ],
                            ),
                        ],
                      ),
                      if (prayer.description.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Text(prayer.description),
                      ],
                      const SizedBox(height: 12),
                      DropdownButtonFormField<String>(
                        initialValue: prayer.status,
                        decoration: const InputDecoration(
                          labelText: 'Status',
                          isDense: true,
                          border: OutlineInputBorder(),
                        ),
                        items: const [
                          DropdownMenuItem(
                            value: 'ongoing',
                            child: Text('Ongoing'),
                          ),
                          DropdownMenuItem(
                            value: 'still_trusting',
                            child: Text('Still Trusting'),
                          ),
                          DropdownMenuItem(
                            value: 'answered',
                            child: Text('Answered'),
                          ),
                          DropdownMenuItem(
                            value: 'archived',
                            child: Text('Archived'),
                          ),
                        ],
                        onChanged: isOwner
                            ? (status) async {
                                if (status == null) return;
                                await ref
                                    .read(_prayerRepositoryProvider)
                                    .updateStatus(
                                      id: prayer.id,
                                      status: status,
                                    );
                                ref.invalidate(_prayerListProvider(query));
                              }
                            : null,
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

  Future<void> _changeVisibility(
    BuildContext context,
    WidgetRef ref,
    PrayerRequest prayer,
    String query,
  ) async {
    final shared = prayer.visibility != 'shared';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(
          shared ? 'Share this prayer?' : 'Make this prayer private?',
        ),
        content: Text(
          shared
              ? 'Your active partner will be able to read this prayer. You can make it private again at any time.'
              : 'Your partner will lose access to this prayer.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(shared ? 'Share prayer' : 'Make private'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;

    try {
      await ref
          .read(_prayerRepositoryProvider)
          .setVisibility(id: prayer.id, shared: shared);
      ref.invalidate(_prayerListProvider(query));
    } catch (error) {
      if (!context.mounted) return;
      final message = error is StateError
          ? error.message.toString()
          : 'Could not update prayer sharing. Please try again.';
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    }
  }

  Future<void> _showCreate(BuildContext context, WidgetRef ref) async {
    final title = TextEditingController();
    final description = TextEditingController();
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('New prayer'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: title,
              decoration: const InputDecoration(labelText: 'Title'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: description,
              maxLines: 4,
              decoration: const InputDecoration(labelText: 'Description'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () async {
              if (title.text.trim().isEmpty) return;
              await ref
                  .read(_prayerRepositoryProvider)
                  .create(
                    title: title.text.trim(),
                    description: description.text.trim(),
                  );
              if (dialogContext.mounted) Navigator.pop(dialogContext);
              ref.invalidate(
                _prayerListProvider(ref.read(_prayerQueryProvider)),
              );
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  Future<void> _showEdit(
    BuildContext context,
    WidgetRef ref,
    PrayerRequest prayer,
    String query,
  ) async {
    final title = TextEditingController(text: prayer.title);
    final description = TextEditingController(text: prayer.description);
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Edit prayer'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: title,
              decoration: const InputDecoration(labelText: 'Title'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: description,
              maxLines: 4,
              decoration: const InputDecoration(labelText: 'Description'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () async {
              if (title.text.trim().isEmpty) return;
              try {
                await ref
                    .read(_prayerRepositoryProvider)
                    .updateDetails(
                      id: prayer.id,
                      title: title.text.trim(),
                      description: description.text.trim(),
                    );
                if (!context.mounted || !dialogContext.mounted) return;
                Navigator.pop(dialogContext);
                ref.invalidate(_prayerListProvider(query));
              } catch (error) {
                if (!context.mounted) return;
                final message = error is StateError
                    ? error.message.toString()
                    : 'Could not edit prayer. Please try again.';
                ScaffoldMessenger.of(context)
                    .showSnackBar(SnackBar(content: Text(message)));
              }
            },
            child: const Text('Save changes'),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmDelete(
    BuildContext context,
    WidgetRef ref,
    PrayerRequest prayer,
    String query,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete this prayer?'),
        content: const Text('This prayer request will be permanently deleted.'),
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
    if (confirmed != true || !context.mounted) return;

    try {
      await ref.read(_prayerRepositoryProvider).delete(prayer.id);
      ref.invalidate(_prayerListProvider(query));
    } catch (error) {
      if (!context.mounted) return;
      final message = error is StateError
          ? error.message.toString()
          : 'Could not delete prayer. Please try again.';
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    }
  }
}

final _prayerListProvider = FutureProvider.family<List<PrayerRequest>, String>((
  ref,
  query,
) {
  return ref.watch(_prayerRepositoryProvider).list(query: query);
});
