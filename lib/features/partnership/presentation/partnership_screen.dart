import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../app/theme.dart';
import '../../../core/config/supabase_config.dart';

class PartnershipScreen extends StatefulWidget {
  const PartnershipScreen({super.key});

  @override
  State<PartnershipScreen> createState() => _PartnershipScreenState();
}

class _PartnershipScreenState extends State<PartnershipScreen> {
  final _emailController = TextEditingController();
  String? _message;
  bool _busy = false;
  List<Map<String, dynamic>> _invitations = [];
  List<Map<String, dynamic>> _activeSpaces = [];

  @override
  void dispose() {
    _emailController.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _loadInvitations();
  }

  Future<void> _loadInvitations() async {
    if (!SupabaseConfig.isConfigured) return;
    try {
      final userId = Supabase.instance.client.auth.currentUser?.id;
      if (userId == null) return;
      final rows = await Supabase.instance.client
          .from('space_invitations')
          .select()
          .eq('status', 'pending')
          .order('created_at', ascending: false);
      final memberships = await Supabase.instance.client
          .from('space_members')
          .select('space_id')
          .eq('user_id', userId)
          .eq('status', 'active');
      final spaceIds =
          (memberships as List).map((row) => row['space_id'] as String).toList();
      final spaces = spaceIds.isEmpty
          ? <Map<String, dynamic>>[]
          : (await Supabase.instance.client
                  .from('spiritual_spaces')
                  .select('id,name')
                  .inFilter('id', spaceIds))
              .cast<Map<String, dynamic>>();
      if (!mounted) return;
      setState(() {
        _invitations = (rows as List).cast<Map<String, dynamic>>();
        _activeSpaces = spaces;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _message = 'Could not load partnership invitations.';
      });
    }
  }

  Future<void> _sendInvitation() async {
    final email = _emailController.text.trim();
    if (email.isEmpty) {
      setState(() => _message = 'Enter your partner’s email.');
      return;
    }
    if (!SupabaseConfig.isConfigured) {
      setState(() => _message =
          'Connect a Supabase project before sending a live invitation.');
      return;
    }

    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      await Supabase.instance.client.rpc(
        'create_partnership_invitation',
        params: {'recipient_email': email},
      );
      if (!mounted) return;
      setState(() {
        _emailController.clear();
        _message =
            'Invitation created. Your partner can accept in Selah using this email address.';
      });
      await _loadInvitations();
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _message =
            'We could not create the invitation. A partner may already be active.';
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _acceptInvitation(String id) async {
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      await Supabase.instance.client.rpc(
        'accept_partnership_invitation',
        params: {'invitation_id': id},
      );
      if (!mounted) return;
      setState(() => _message = 'Partnership accepted.');
      await _loadInvitations();
    } catch (_) {
      if (!mounted) return;
      setState(() => _message =
          'This invitation is no longer valid or belongs to another account.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _revokeInvitation(String id) async {
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      await Supabase.instance.client.rpc(
        'revoke_partnership_invitation',
        params: {'invitation_id': id},
      );
      if (!mounted) return;
      setState(() => _message = 'Invitation revoked.');
      await _loadInvitations();
    } catch (_) {
      if (!mounted) return;
      setState(() => _message = 'Could not revoke that invitation.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _leave(String spaceId) async {
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      await Supabase.instance.client.rpc(
        'leave_partnership',
        params: {'target_space_id': spaceId},
      );
      if (!mounted) return;
      setState(() => _message = 'You left the partnership.');
      await _loadInvitations();
    } catch (_) {
      if (!mounted) return;
      setState(() => _message = 'Could not leave the partnership.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Spiritual partnership')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
        children: [
          Text(
            'Share selected moments with someone you trust.',
            style: theme.textTheme.headlineMedium,
          ),
          const SizedBox(height: 8),
          Text(
            'Your personal journals remain private unless you deliberately share a record.',
            style: theme.textTheme.bodyLarge?.copyWith(
              color: SelahColors.slate,
            ),
          ),
          const SizedBox(height: 24),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  TextField(
                    controller: _emailController,
                    keyboardType: TextInputType.emailAddress,
                    decoration: const InputDecoration(
                      labelText: 'Partner email',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  FilledButton(
                    onPressed: _busy ? null : _sendInvitation,
                    child: const Text('Send invitation'),
                  ),
                ],
              ),
            ),
          ),
          if (_message != null) ...[
            const SizedBox(height: 12),
            Text(_message!, style: theme.textTheme.bodyMedium),
          ],
          const SizedBox(height: 16),
          if (_activeSpaces.isEmpty && _invitations.isEmpty)
            const Card(
              child: ListTile(
                leading: Icon(Icons.lock_outline),
                title: Text('No active partnership'),
                subtitle: Text('Nothing is shared automatically'),
              ),
            ),
          ..._invitations.map((invitation) {
            final id = invitation['id'] as String;
            final email = invitation['recipient_email'] as String? ?? '';
            final isSender = invitation['invited_by'] ==
                Supabase.instance.client.auth.currentUser?.id;
            return Card(
              child: ListTile(
                leading: const Icon(Icons.mail_outline),
                title: Text(
                    isSender ? 'Invitation sent' : 'Partnership invitation'),
                subtitle: Text(email),
                trailing: TextButton(
                  onPressed: _busy
                      ? null
                      : () => isSender
                          ? _revokeInvitation(id)
                          : _acceptInvitation(id),
                  child: Text(isSender ? 'Revoke' : 'Accept'),
                ),
              ),
            );
          }),
          ..._activeSpaces.map((space) => Card(
                child: ListTile(
                  leading: const Icon(Icons.people_outline),
                  title: Text(space['name'] as String? ?? 'Partnership'),
                  subtitle: const Text('Private by default'),
                  trailing: TextButton(
                    onPressed: _busy
                        ? null
                        : () => _leave(space['id'] as String),
                    child: const Text('Leave'),
                  ),
                ),
              )),
        ],
      ),
    );
  }
}
