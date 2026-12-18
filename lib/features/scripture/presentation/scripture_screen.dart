import 'package:material_ui/material_ui.dart';

import '../../../app/theme.dart';

class ScriptureScreen extends StatelessWidget {
  const ScriptureScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('The Word')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
        children: [
          TextField(
            decoration: InputDecoration(
              hintText: 'Search books',
              prefixIcon: const Icon(Icons.search),
              filled: true,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide.none,
              ),
            ),
          ),
          const SizedBox(height: 20),
          Text('Old Testament', style: theme.textTheme.titleLarge),
          const SizedBox(height: 8),
          const _BookCard(name: 'Genesis', chapters: 50),
          const _BookCard(name: 'Psalms', chapters: 150),
          const _BookCard(name: 'Isaiah', chapters: 66),
          const SizedBox(height: 16),
          Text('New Testament', style: theme.textTheme.titleLarge),
          const SizedBox(height: 8),
          const _BookCard(name: 'Matthew', chapters: 28),
          const _BookCard(name: 'John', chapters: 21),
          const _BookCard(name: 'Romans', chapters: 16),
          const SizedBox(height: 20),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: SelahColors.gold.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Text(
              'A licensed Bible translation will appear here once its provider and attribution are configured.',
            ),
          ),
        ],
      ),
    );
  }
}

class _BookCard extends StatelessWidget {
  final String name;
  final int chapters;

  const _BookCard({required this.name, required this.chapters});

  @override
  Widget build(BuildContext context) {
    return Card(
      child: ListTile(
        title: Text(name),
        subtitle: Text('$chapters chapters'),
        trailing: const Icon(Icons.chevron_right),
        onTap: () {},
      ),
    );
  }
}
