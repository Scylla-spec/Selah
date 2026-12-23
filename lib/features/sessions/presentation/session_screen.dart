import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme.dart';
import '../../../core/offline/sync_queue.dart';
import '../../devotionals/domain/devotional.dart';
import '../data/session_repository.dart';

class SessionScreen extends StatefulWidget {
  final String sessionType;
  final DailyDevotional? devotional;

  const SessionScreen({super.key, required this.sessionType, this.devotional});

  @override
  State<SessionScreen> createState() => _SessionScreenState();
}

class _SessionScreenState extends State<SessionScreen> {
  final _repository = SessionRepository();
  final _responseController = TextEditingController();
  final _prayerController = TextEditingController();
  final _gratitudeController = TextEditingController();
  bool _loaded = false;
  bool _saving = false;
  String? _message;
  String? _devotionalId;
  String? _devotionalReference;

  String get _title =>
      widget.sessionType == 'evening' ? 'Evening reflection' : 'Morning rhythm';

  @override
  void initState() {
    super.initState();
    _devotionalId = widget.devotional?.id;
    _devotionalReference = widget.devotional?.reference;
    _loadDraft();
  }

  Future<void> _loadDraft() async {
    final draft = await _repository.loadDraft(widget.sessionType);
    if (!mounted) return;
    if (draft != null) {
      _responseController.text = draft.response;
      _prayerController.text = draft.prayer;
      _gratitudeController.text = draft.gratitude;
      _devotionalId ??= draft.devotionalId;
      _devotionalReference ??= draft.devotionalReference;
    }
    setState(() => _loaded = true);
  }

  Future<void> _save({required bool complete}) async {
    setState(() {
      _saving = true;
      _message = null;
    });
    try {
      if (complete) {
        await _repository.completeSession(
          type: widget.sessionType,
          response: _responseController.text,
          prayer: _prayerController.text,
          gratitude: _gratitudeController.text,
          devotionalId: _devotionalId,
          devotionalReference: _devotionalReference,
        );
        if (!mounted) return;
        final pending = await SyncQueue.instance.pendingCount();
        if (!mounted) return;
        setState(
          () => _message = pending == 0
              ? 'Session completed.'
              : 'Session completed on this device. It will sync when online.',
        );
      } else {
        await _repository.saveDraft(
          type: widget.sessionType,
          response: _responseController.text,
          prayer: _prayerController.text,
          gratitude: _gratitudeController.text,
          devotionalId: _devotionalId,
          devotionalReference: _devotionalReference,
        );
        if (!mounted) return;
        final pending = await SyncQueue.instance.pendingCount();
        if (!mounted) return;
        setState(
          () => _message = pending == 0
              ? 'Saved locally.'
              : 'Saved on this device. It will sync when online.',
        );
      }
    } catch (_) {
      if (!mounted) return;
      setState(() => _message = 'Could not save. Please try again.');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  void dispose() {
    _responseController.dispose();
    _prayerController.dispose();
    _gratitudeController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Back',
          onPressed: () => context.pop(),
          icon: const Icon(Icons.arrow_back),
        ),
        title: Text(_title),
      ),
      body: !_loaded
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
              children: [
                Text(
                  widget.sessionType == 'evening'
                      ? 'Pause and look back on the day.'
                      : 'Pause and receive the Word.',
                  style: theme.textTheme.headlineMedium,
                ),
                const SizedBox(height: 8),
                if (_devotionalReference != null)
                  Text(
                    _devotionalReference!,
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: SelahColors.forest,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                if (widget.devotional?.passageText.isNotEmpty == true) ...[
                  const SizedBox(height: 8),
                  Text(
                    widget.devotional!.passageText,
                    style: theme.textTheme.bodyLarge?.copyWith(height: 1.6),
                  ),
                  if (widget.devotional?.attributionText != null) ...[
                    const SizedBox(height: 4),
                    Text(
                      widget.devotional!.attributionText!,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: SelahColors.slate,
                      ),
                    ),
                  ],
                ],
                const SizedBox(height: 24),
                _PromptField(
                  controller: _responseController,
                  label: 'What invites your attention?',
                  hint: 'A word, question or feeling...',
                ),
                const SizedBox(height: 16),
                _PromptField(
                  controller: _prayerController,
                  label: 'A prayer intention',
                  hint: 'Bring one honest thought to God',
                ),
                const SizedBox(height: 16),
                _PromptField(
                  controller: _gratitudeController,
                  label: 'Gratitude',
                  hint: 'What are you thankful for?',
                ),
                if (_message != null) ...[
                  const SizedBox(height: 12),
                  Text(
                    _message!,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: SelahColors.slate,
                    ),
                  ),
                ],
                const SizedBox(height: 20),
                OutlinedButton(
                  onPressed: _saving ? null : () => _save(complete: false),
                  child: const Text('Save draft'),
                ),
                const SizedBox(height: 10),
                FilledButton(
                  onPressed: _saving ? null : () => _save(complete: true),
                  child: const Text('Complete session'),
                ),
              ],
            ),
    );
  }
}

class _PromptField extends StatelessWidget {
  final TextEditingController controller;
  final String label;
  final String hint;

  const _PromptField({
    required this.controller,
    required this.label,
    required this.hint,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            TextField(
              controller: controller,
              minLines: 3,
              maxLines: 6,
              decoration: InputDecoration(
                hintText: hint,
                border: const OutlineInputBorder(),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
