import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/notifications/notification_service.dart';

class NotificationSettingsScreen extends StatefulWidget {
  const NotificationSettingsScreen({super.key});

  @override
  State<NotificationSettingsScreen> createState() =>
      _NotificationSettingsScreenState();
}

class _NotificationSettingsScreenState
    extends State<NotificationSettingsScreen> {
  bool _enabled = true;
  bool _morning = true;
  bool _evening = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    await NotificationService.instance.initialize();
    final preferences = await SharedPreferences.getInstance();
    setState(() {
      _enabled = preferences.getBool('selah.notifications.enabled') ?? true;
      _morning = preferences.getBool('selah.notifications.morning') ?? true;
      _evening = preferences.getBool('selah.notifications.evening') ?? false;
    });
  }

  Future<void> _save() async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.setBool('selah.notifications.enabled', _enabled);
    await preferences.setBool('selah.notifications.morning', _morning);
    await preferences.setBool('selah.notifications.evening', _evening);

    if (_enabled && _morning) {
      await NotificationService.instance.scheduleReminder(
        id: 1001,
        title: 'A quiet morning',
        body: 'Pause and spend a moment with Scripture.',
        hour: 7,
        minute: 0,
      );
    } else {
      await NotificationService.instance.cancel(1001);
    }
    if (_enabled && _evening) {
      await NotificationService.instance.scheduleReminder(
        id: 1002,
        title: 'Your evening rhythm',
        body: 'Take a moment to reflect and remember.',
        hour: 20,
        minute: 0,
      );
    } else {
      await NotificationService.instance.cancel(1002);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Reminders')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          SwitchListTile(
            value: _enabled,
            onChanged: (value) => setState(() => _enabled = value),
            title: const Text('Notifications'),
            subtitle: const Text('Enable gentle local reminders'),
          ),
          const Divider(),
          SwitchListTile(
            value: _morning,
            onChanged: _enabled
                ? (value) => setState(() => _morning = value)
                : null,
            title: const Text('Morning reminder'),
          ),
          SwitchListTile(
            value: _evening,
            onChanged: _enabled
                ? (value) => setState(() => _evening = value)
                : null,
            title: const Text('Evening reminder'),
          ),
          const SizedBox(height: 20),
          FilledButton(
            onPressed: _save,
            child: const Text('Save preferences'),
          ),
        ],
      ),
    );
  }
}
