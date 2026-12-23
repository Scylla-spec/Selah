import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme.dart';
import '../data/devotional_repository.dart';

class DevotionalScreen extends ConsumerWidget {
  const DevotionalScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final future = ref.watch(dailyDevotionalProvider);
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
        error: (_, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('The devotional could not be loaded.'),
                const SizedBox(height: 12),
                OutlinedButton(
                  onPressed: () => ref.invalidate(dailyDevotionalProvider),
                  child: const Text('Retry'),
                ),
              ],
            ),
          ),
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
            Text(devotional.title, style: theme.textTheme.headlineLarge),
            if (devotional.reference.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                devotional.reference,
                style: theme.textTheme.titleMedium?.copyWith(
                  color: SelahColors.forest,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
            if (devotional.verses.isNotEmpty) ...[
              const SizedBox(height: 20),
              _Section(title: 'Scripture', text: devotional.passageText),
              if (devotional.attributionText != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 24),
                  child: Text(
                    devotional.attributionText!,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: SelahColors.slate,
                    ),
                  ),
                ),
            ],
            const SizedBox(height: 24),
            _Section(title: 'Introduction', text: devotional.introduction),
            _Section(
              title: 'Biblical context',
              text: devotional.biblicalContext,
            ),
            _Section(title: 'Reflection', text: devotional.explanation),
            if (devotional.questions.isNotEmpty) ...[
              Text('Reflection questions', style: theme.textTheme.titleLarge),
              const SizedBox(height: 8),
            ],
            ...devotional.questions.map(
              (question) => Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(
                        Icons.edit_outlined,
                        size: 20,
                        color: SelahColors.gold,
                      ),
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
              onPressed: () =>
                  context.push('/app/sessions/morning', extra: devotional),
              child: const Text('Begin a reflection session'),
            ),
            if (devotional.verses.isNotEmpty) ...[
              const SizedBox(height: 8),
              OutlinedButton(
                onPressed: () {
                  final verse = devotional.verses.first;
                  context.push(
                    '/app/scripture?translation=${Uri.encodeComponent(verse.translationId)}'
                    '&book=${Uri.encodeComponent(verse.bookId)}'
                    '&chapter=${verse.chapterNumber}',
                  );
                },
                child: const Text('Open in Scripture reader'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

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
