import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme.dart';
import '../../../core/config/supabase_config.dart';
import 'auth_providers.dart';

class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  final _nameController = TextEditingController();
  String _timezone = 'UTC';
  bool _morningReminder = true;
  bool _eveningReminder = false;
  bool _isSaving = false;
  String? _error;

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_nameController.text.trim().isEmpty) {
      setState(() => _error = 'What should Selah call you?');
      return;
    }

    setState(() {
      _isSaving = true;
      _error = null;
    });

    if (SupabaseConfig.isConfigured) {
      try {
        await ref.read(authRepositoryProvider).saveOnboarding(
              displayName: _nameController.text,
              timezone: _timezone,
              bibleTranslationId: '',
              morningEnabled: _morningReminder,
              eveningEnabled: _eveningReminder,
            );
      } catch (_) {
        if (!mounted) return;
        setState(() {
          _error = 'We could not save your preferences. Please try again.';
          _isSaving = false;
        });
        return;
      }
    }

    if (!mounted) return;
    context.go('/app');
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Back',
          onPressed: () => context.go('/login'),
          icon: const Icon(Icons.arrow_back),
        ),
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Make this space yours',
                      style: theme.textTheme.headlineMedium),
                  const SizedBox(height: 8),
                  Text(
                    'Only use what helps. You can change these preferences later.',
                    style: theme.textTheme.bodyLarge?.copyWith(
                      color: SelahColors.slate,
                    ),
                  ),
                  const SizedBox(height: 28),
                  TextField(
                    controller: _nameController,
                    textCapitalization: TextCapitalization.words,
                    decoration: const InputDecoration(
                      labelText: 'Display name',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 20),
                  DropdownButtonFormField<String>(
                    initialValue: _timezone,
                    decoration: const InputDecoration(
                      labelText: 'Timezone',
                      border: OutlineInputBorder(),
                    ),
                    items: const [
                      DropdownMenuItem(value: 'UTC', child: Text('UTC')),
                      DropdownMenuItem(
                        value: 'Africa/Johannesburg',
                        child: Text('South Africa'),
                      ),
                      DropdownMenuItem(
                        value: 'America/New_York',
                        child: Text('New York'),
                      ),
                      DropdownMenuItem(
                        value: 'Europe/London',
                        child: Text('London'),
                      ),
                    ],
                    onChanged: (value) {
                      if (value != null) setState(() => _timezone = value);
                    },
                  ),
                  const SizedBox(height: 16),
                  Card(
                    child: Column(
                      children: [
                        SwitchListTile(
                          value: _morningReminder,
                          onChanged: (value) =>
                              setState(() => _morningReminder = value),
                          title: const Text('Morning reminder'),
                          subtitle: const Text('A gentle start to the day'),
                        ),
                        const Divider(height: 1),
                        SwitchListTile(
                          value: _eveningReminder,
                          onChanged: (value) =>
                              setState(() => _eveningReminder = value),
                          title: const Text('Evening reminder'),
                          subtitle: const Text('A quiet moment to reflect'),
                        ),
                      ],
                    ),
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 12),
                    Text(
                      _error!,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.error,
                      ),
                    ),
                  ],
                  const SizedBox(height: 20),
                  FilledButton(
                    onPressed: _isSaving ? null : _save,
                    child: const Text('Continue to Selah'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
