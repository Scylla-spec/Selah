import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme.dart';
import '../data/devotional_repository.dart';

class DevotionalScreen extends ConsumerWidget {
  const DevotionalScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final future = ref.watch(_devotionalProvider);
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Back',
          onPressed: () => context.pop(),
          icon: const Icon(Icons.arrow_back),
        ),
        title: const Text('Today’s devotional'),
      ),
      body: future.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => const Center(
          child: Text('The devotional could not be loaded.'),
        ),
        data: (devotional) => ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
          children: [
            if (devotional.isFallback)
              Container(
                margin: const EdgeInsets.only(bottom: 16),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: SelahColors.gold.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Text(
                  'Daily content is unavailable, so Selah is showing a fallback.',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
            Text(devotional.title,
                style: theme.textTheme.headlineLarge),
            const SizedBox(height: 8),
            Text(
              devotional.reference,
              style: theme.textTheme.titleMedium?.copyWith(
                color: SelahColors.forest,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 24),
            _Section(title: 'Introduction', text: devotional.introduction),
            _Section(title: 'Biblical context', text: devotional.biblicalContext),
            _Section(title: 'Reflection', text: devotional.explanation),
            Text('Reflection questions',
                style: theme.textTheme.titleLarge),
            const SizedBox(height: 8),
            ...devotional.questions.map(
              (question) => Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(Icons.edit_outlined,
                          size: 20, color: SelahColors.gold),
                      const SizedBox(width: 12),
                      Expanded(child: Text(question)),
                    ],
                  ),
                ),
              ),
            ),
            _Section(
              title: 'Practical application',
              text: devotional.practicalApplication,
            ),
            _Section(title: 'Prayer focus', text: devotional.prayerFocus),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: () => context.pop(),
              child: const Text('Save for later'),
            ),
          ],
        ),
      ),
    );
  }
}

final _devotionalProvider = FutureProvider((ref) {
  return ref.watch(devotionalRepositoryProvider).getTodaysDevotional();
});

class _Section extends StatelessWidget {
  final String title;
  final String text;

  const _Section({required this.title, required this.text});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: theme.textTheme.titleLarge),
          const SizedBox(height: 8),
          Text(text, style: theme.textTheme.bodyLarge),
        ],
      ),
    );
  }
}
