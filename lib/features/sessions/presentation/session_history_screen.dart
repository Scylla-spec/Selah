import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../app/theme.dart';
import '../../../core/config/supabase_config.dart';
import '../data/session_repository.dart';

class SessionHistoryScreen extends StatefulWidget {
  const SessionHistoryScreen({super.key});

  @override
  State<SessionHistoryScreen> createState() => _SessionHistoryScreenState();
}

class _SessionHistoryScreenState extends State<SessionHistoryScreen> {
  final _repository = SessionRepository();
  List<Map<String, dynamic>> _sessions = [];
  bool _loading = true;
  String? _message;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _message = null;
    });

    final localSessions = await _repository.loadLocalHistory();
    final userId = SupabaseConfig.isConfigured
        ? Supabase.instance.client.auth.currentUser?.id
        : null;
    if (userId != null) {
      try {
        final rows = await Supabase.instance.client
            .from('devotional_sessions')
            .select(
              'id,session_type,session_date,completed_at,session_responses(prompt_key,content)',
            )
            .eq('owner_id', userId)
            .eq('status', 'completed')
            .order('session_date', ascending: false);
        final remoteSessions = (rows as List).map((value) {
          final row = Map<String, dynamic>.from(value as Map);
          final responseRows =
              (row['session_responses'] as List? ?? const <dynamic>[]);
          return <String, dynamic>{
            ...row,
            'responses': {
              for (final response in responseRows)
                (response as Map)['prompt_key'] as String:
                    response['content'] as String? ?? '',
            },
          };
        }).toList();
        _sessions = _mergeSessions(remoteSessions, localSessions);
      } catch (_) {
        _sessions = localSessions;
        _message = 'Showing saved history. Could not refresh from the server.';
      }
    } else {
      _sessions = localSessions;
      if (SupabaseConfig.isConfigured) {
        _message = 'Sign in to sync your reflection history.';
      }
    }

    _sessions.sort((a, b) {
      final aDate = a['session_date'] as String? ?? '';
      final bDate = b['session_date'] as String? ?? '';
      return bDate.compareTo(aDate);
    });
    if (mounted) setState(() => _loading = false);
  }

  List<Map<String, dynamic>> _mergeSessions(
    List<Map<String, dynamic>> remote,
    List<Map<String, dynamic>> local,
  ) {
    final sessions = [...remote];
    for (final cached in local) {
      final exists = sessions.any(
        (session) =>
            session['session_type'] == cached['session_type'] &&
            session['session_date'] == cached['session_date'],
      );
      if (!exists) sessions.add(cached);
    }
    return sessions;
  }

  String _formatDate(String value) {
    final date = DateTime.tryParse(value);
    if (date == null) return value;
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
    return '${months[date.month - 1]} ${date.day}, ${date.year}';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Reflection history')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
              children: [
                Text(
                  'Look back with grace.',
                  style: theme.textTheme.headlineMedium,
                ),
                const SizedBox(height: 6),
                Text(
                  'Your completed moments of prayer, reflection and gratitude.',
                  style: theme.textTheme.bodyLarge?.copyWith(
                    color: SelahColors.slate,
                  ),
                ),
                if (_message != null) ...[
                  const SizedBox(height: 12),
                  Text(
                    _message!,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: SelahColors.slate,
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                if (_sessions.isEmpty)
                  const Card(
                    child: Padding(
                      padding: EdgeInsets.all(20),
                      child: Text('Completed reflections will appear here.'),
                    ),
                  ),
                ..._sessions.map((session) {
                  final type = session['session_type'] as String? ?? 'morning';
                  final responses = Map<String, dynamic>.from(
                    session['responses'] as Map? ?? const {},
                  );
                  final isMorning = type == 'morning';
                  return Card(
                    margin: const EdgeInsets.only(bottom: 12),
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(
                                isMorning
                                    ? Icons.wb_sunny_outlined
                                    : Icons.nights_stay_outlined,
                                color: SelahColors.gold,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  isMorning
                                      ? 'Morning rhythm'
                                      : 'Evening reflection',
                                  style: theme.textTheme.titleMedium,
                                ),
                              ),
                              Text(
                                _formatDate(
                                  session['session_date'] as String? ?? '',
                                ),
                                style: theme.textTheme.bodySmall,
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          _ResponseSection(
                            label: 'Reflection',
                            content: responses['reflection'] as String? ?? '',
                          ),
                          _ResponseSection(
                            label: 'Prayer',
                            content: responses['prayer'] as String? ?? '',
                          ),
                          _ResponseSection(
                            label: 'Gratitude',
                            content: responses['gratitude'] as String? ?? '',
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

class _ResponseSection extends StatelessWidget {
  const _ResponseSection({required this.label, required this.content});

  final String label;
  final String content;

  @override
  Widget build(BuildContext context) {
    if (content.trim().isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: Theme.of(context).textTheme.labelLarge?.copyWith(
              color: SelahColors.slate,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 3),
          Text(content),
        ],
      ),
    );
  }
}
