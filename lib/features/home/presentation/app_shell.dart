import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../app/theme.dart';
import '../../../core/config/supabase_config.dart';
import '../../../core/offline/sync_queue.dart';
import '../../devotionals/data/devotional_repository.dart';
import '../../scripture/presentation/scripture_screen.dart';
import '../../prayer/presentation/prayer_screen.dart';
import '../../testimonies/presentation/testimony_screen.dart';

class AppShell extends StatefulWidget {
  const AppShell({super.key});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  int _index = 0;

  final _destinations = const [
    _Destination(icon: Icons.home_outlined, label: 'Home'),
    _Destination(icon: Icons.menu_book_outlined, label: 'The Word'),
    _Destination(icon: Icons.favorite_outline, label: 'Prayer'),
    _Destination(icon: Icons.auto_stories_outlined, label: 'Testimonies'),
    _Destination(icon: Icons.person_outline, label: 'My Journey'),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: _index,
        children: const [
          HomeScreen(),
          ScriptureScreen(),
          PrayerScreen(),
          TestimonyScreen(),
          _JourneyScreen(),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (value) => setState(() => _index = value),
        destinations: _destinations
            .map(
              (item) => NavigationDestination(
                icon: Icon(item.icon),
                label: item.label,
              ),
            )
            .toList(),
      ),
    );
  }
}

class _Destination {
  final IconData icon;
  final String label;
  const _Destination({required this.icon, required this.label});
}

class _JourneyScreen extends StatelessWidget {
  const _JourneyScreen();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
        children: [
          Text('My Journey', style: theme.textTheme.headlineMedium),
          const SizedBox(height: 6),
          Text(
            'Reflections, gratitude and trusted partnership.',
            style: theme.textTheme.bodyLarge?.copyWith(
              color: SelahColors.slate,
            ),
          ),
          const SizedBox(height: 16),
          const _SyncStatusCard(),
          Card(
            child: ListTile(
              leading: const Icon(Icons.history),
              title: const Text('Reflection history'),
              subtitle: const Text(
                'Revisit completed morning and evening sessions',
              ),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => context.push('/app/history'),
            ),
          ),
          Card(
            child: ListTile(
              leading: const Icon(Icons.favorite_outline),
              title: const Text('Gratitude'),
              subtitle: const Text('Private entries from your day'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => context.push('/app/gratitude'),
            ),
          ),
          Card(
            child: ListTile(
              leading: const Icon(Icons.people_outline),
              title: const Text('Spiritual partnership'),
              subtitle: const Text('Invite or manage a trusted partner'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => context.push('/app/partnership'),
            ),
          ),
          Card(
            child: ListTile(
              leading: const Icon(Icons.settings_outlined),
              title: const Text('Reminders'),
              subtitle: const Text(
                'Morning and evening notification preferences',
              ),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => context.push('/app/notifications'),
            ),
          ),
          Card(
            child: ListTile(
              leading: const Icon(Icons.account_circle_outlined),
              title: const Text('Profile & settings'),
              subtitle: const Text('Account, timezone and preferences'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => context.push('/login'),
            ),
          ),
        ],
      ),
    );
  }
}

class _SyncStatusCard extends StatefulWidget {
  const _SyncStatusCard();

  @override
  State<_SyncStatusCard> createState() => _SyncStatusCardState();
}

class _SyncStatusCardState extends State<_SyncStatusCard> {
  bool _syncing = false;
  String? _error;

  Future<void> _syncNow() async {
    setState(() {
      _syncing = true;
      _error = null;
    });
    try {
      await SyncQueue.instance.flush();
    } on Object {
      if (mounted) {
        setState(() => _error = 'Could not check sync status. Please retry.');
      }
    } finally {
      if (mounted) setState(() => _syncing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<SyncReport>(
      valueListenable: SyncQueue.instance.status,
      builder: (context, report, _) {
        final subtitle =
            _error ??
            (report.failedCount > 0
                ? 'Some changes remain saved on this device and will be retried.'
                : report.requiresSignIn
                ? 'Sign in to sync your saved changes.'
                : report.isOffline
                ? '${report.pendingCount} change(s) waiting for a connection.'
                : report.pendingCount > 0
                ? '${report.pendingCount} change(s) waiting to sync.'
                : 'All saved changes are synced.');
        return Card(
          child: ListTile(
            leading: Icon(
              report.pendingCount > 0
                  ? Icons.cloud_upload_outlined
                  : Icons.cloud_done_outlined,
            ),
            title: const Text('Offline sync'),
            subtitle: Text(subtitle),
            trailing: report.pendingCount > 0 || report.failedCount > 0
                ? TextButton(
                    onPressed: _syncing ? null : _syncNow,
                    child: Text(_syncing ? 'Syncing' : 'Sync now'),
                  )
                : null,
          ),
        );
      },
    );
  }
}

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  String? _displayName() {
    if (!SupabaseConfig.isConfigured) return null;
    final metadata = Supabase.instance.client.auth.currentUser?.userMetadata;
    final name =
        metadata?['display_name'] ??
        metadata?['full_name'] ??
        metadata?['name'];
    if (name is! String || name.trim().isEmpty) return null;
    return name.trim().split(' ').first;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final dailyState = ref.watch(dailyDevotionalProvider);
    final daily = dailyState.asData?.value;
    final now = DateTime.now();
    const weekdays = [
      'Monday',
      'Tuesday',
      'Wednesday',
      'Thursday',
      'Friday',
      'Saturday',
      'Sunday',
    ];
    const months = [
      'January',
      'February',
      'March',
      'April',
      'May',
      'June',
      'July',
      'August',
      'September',
      'October',
      'November',
      'December',
    ];
    final greeting = now.hour < 12
        ? 'Good morning'
        : now.hour < 17
        ? 'Good afternoon'
        : 'Good evening';
    final name = _displayName();
    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${weekdays[now.weekday - 1].toUpperCase()}  ·  ${months[now.month - 1].toUpperCase()} ${now.day}',
                      style: theme.textTheme.labelLarge?.copyWith(
                        color: SelahColors.slate,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.1,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      name == null ? greeting : '$greeting, $name',
                      style: theme.textTheme.headlineMedium,
                    ),
                  ],
                ),
              ),
              CircleAvatar(
                radius: 22,
                backgroundColor: SelahColors.gold.withValues(alpha: 0.25),
                child: const Icon(Icons.person_outline),
              ),
            ],
          ),
          const SizedBox(height: 20),
          if (daily != null)
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [Color(0xFFF4EBD8), Color(0xFFE7D5B2)],
                ),
                borderRadius: BorderRadius.circular(26),
                border: Border.all(color: Colors.white.withValues(alpha: 0.22)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.wb_twilight_rounded,
                        color: SelahColors.forest,
                        size: 19,
                      ),
                      const SizedBox(width: 9),
                      Text(
                        'A QUIET MOMENT',
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: SelahColors.forest.withValues(alpha: 0.78),
                          letterSpacing: 1.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Text(
                    daily.title,
                    style: theme.textTheme.headlineLarge?.copyWith(
                      color: SelahColors.forest,
                      fontSize: 32,
                      height: 1.06,
                    ),
                  ),
                  if (daily.reference.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 11,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: SelahColors.forest.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        daily.reference.toUpperCase(),
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: SelahColors.forest,
                          letterSpacing: 1.15,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  Text(
                    daily.introduction,
                    style: theme.textTheme.bodyLarge?.copyWith(
                      color: const Color(0xFF34483D),
                      height: 1.5,
                    ),
                  ),
                  const SizedBox(height: 16),
                  FilledButton.icon(
                    onPressed: () =>
                        context.push('/app/sessions/morning', extra: daily),
                    icon: const Icon(Icons.arrow_forward_rounded, size: 18),
                    label: const Text('Begin your morning'),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(46),
                      backgroundColor: SelahColors.forest,
                      foregroundColor: Colors.white,
                    ),
                  ),
                  TextButton.icon(
                    onPressed: () => context.push('/app/devotional'),
                    icon: const Icon(Icons.menu_book_outlined),
                    label: const Text('Read today’s devotional'),
                  ),
                ],
              ),
            )
          else if (dailyState.hasError)
            Card(
              child: ListTile(
                title: const Text('Today’s reflection could not be loaded.'),
                trailing: IconButton(
                  tooltip: 'Retry',
                  onPressed: () => ref.invalidate(dailyDevotionalProvider),
                  icon: const Icon(Icons.refresh),
                ),
              ),
            )
          else
            const Card(
              child: ListTile(
                title: Text('Loading today’s reflection...'),
                trailing: CircularProgressIndicator(),
              ),
            ),
          const SizedBox(height: 18),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Make space for today',
                      style: theme.textTheme.titleLarge,
                    ),
                    const SizedBox(height: 3),
                    Text(
                      'A small pause can change the pace of everything.',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.spa_outlined, color: SelahColors.gold, size: 22),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _RhythmCard(
                  icon: Icons.wb_sunny_outlined,
                  title: 'Morning',
                  subtitle: 'Read, reflect & pray',
                  onTap: () =>
                      context.push('/app/sessions/morning', extra: daily),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _RhythmCard(
                  icon: Icons.nights_stay_outlined,
                  title: 'Evening',
                  subtitle: 'Give thanks & let go',
                  onTap: () =>
                      context.push('/app/sessions/evening', extra: daily),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _RhythmCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _RhythmCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(15),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: SelahColors.gold.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Icon(icon, color: SelahColors.gold, size: 21),
              ),
              const SizedBox(height: 13),
              Text(title, style: theme.textTheme.titleMedium),
              const SizedBox(height: 4),
              Text(subtitle, style: theme.textTheme.bodySmall),
            ],
          ),
        ),
      ),
    );
  }
}
