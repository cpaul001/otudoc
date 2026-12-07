import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../notification/local_notification_service.dart';

enum ReadingSize {
  device('Device default', 0),
  large('Large', 1.15),
  larger('Extra large', 1.30);

  const ReadingSize(this.label, this.minimumScale);
  final String label;
  final double minimumScale;
}

class ReadingPreferences extends ChangeNotifier {
  ReadingSize _size = ReadingSize.device;
  ReadingSize get value => _size;
  bool _dark = false;
  bool get dark => _dark;
  static const _key = 'reading_size';
  final _store = SharedPreferencesAsync();

  Future<void> restore() async {
    final saved = await _store.getString(_key);
    _dark = await _store.getBool('dark_mode') ?? false;
    _size = ReadingSize.values.firstWhere(
      (size) => size.name == saved,
      orElse: () => ReadingSize.device,
    );
  }

  Future<void> saveDark(bool enabled) async {
    await _store.setBool('dark_mode', enabled);
    _dark = enabled;
    notifyListeners();
  }

  Future<void> save(ReadingSize size) async {
    await _store.setString(_key, size.name);
    _size = size;
    notifyListeners();
  }
}

class ReadingScope extends InheritedNotifier<ReadingPreferences> {
  const ReadingScope({
    super.key,
    required ReadingPreferences preferences,
    required super.child,
  }) : super(notifier: preferences);

  static ReadingPreferences of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<ReadingScope>()!.notifier!;
}

class CourseDrawer extends StatelessWidget {
  const CourseDrawer({super.key});

  @override
  Widget build(BuildContext context) => Drawer(
    child: SafeArea(
      child: ListView(
        children: [
          Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              'OTUDOC',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
          ),
          ListTile(
            leading: const Icon(Icons.school_outlined),
            title: const Text('Courses'),
            selected: true,
            onTap: () => Navigator.pop(context),
          ),
          ListTile(
            leading: const Icon(Icons.settings_outlined),
            title: const Text('Settings'),
            onTap: () {
              final navigator = Navigator.of(context);
              navigator.pop();
              navigator.push(
                MaterialPageRoute<void>(builder: (_) => const SettingsScreen()),
              );
            },
          ),
        ],
      ),
    ),
  );
}

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});
  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _saving = false;
  Future<void> _save(Future<void> Function() write) async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      await write();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not save this setting. Please try again.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Settings')),
    body: SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Dark mode'),
            value: ReadingScope.of(context).dark,
            onChanged: _saving
                ? null
                : (enabled) =>
                      _save(() => ReadingScope.of(context).saveDark(enabled)),
          ),
          const Divider(),
          Text('Text size', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 8),
          const Text('Choose a minimum text size for all screens.'),
          RadioGroup<ReadingSize>(
            groupValue: ReadingScope.of(context).value,
            onChanged: (size) {
              if (size != null) {
                _save(() => ReadingScope.of(context).save(size));
              }
            },
            child: Column(
              children: [
                for (final size in ReadingSize.values)
                  RadioListTile<ReadingSize>(
                    value: size,
                    enabled: !_saving,
                    title: Text(size.label),
                  ),
              ],
            ),
          ),
          if (LocalNotificationService.instance.supportsSettings) ...[
            const Divider(),
            const _NotificationSettingsTile(),
          ],
        ],
      ),
    ),
  );
}

class _NotificationSettingsTile extends StatefulWidget {
  const _NotificationSettingsTile();

  @override
  State<_NotificationSettingsTile> createState() =>
      _NotificationSettingsTileState();
}

class _NotificationSettingsTileState extends State<_NotificationSettingsTile> {
  final _notifications = LocalNotificationService.instance;
  late Future<bool?> _uploadAlerts = _loadUploadAlerts();
  late final AppLifecycleListener _lifecycle;
  bool _saving = false;

  Future<bool?> _loadUploadAlerts() async {
    if (!await _notifications.areNotificationsEnabled()) return null;
    return _notifications.uploadAlertsEnabled();
  }

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(
      onResume: () {
        if (!_saving) {
          final alerts = _loadUploadAlerts();
          setState(() {
            _uploadAlerts = alerts;
          });
        }
      },
    );
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  Future<void> _openSettings() async {
    try {
      await _notifications.openSettings();
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not open Android notification settings.'),
        ),
      );
    }
  }

  Future<void> _saveUploadAlerts(bool enabled) async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      await _notifications.setUploadAlertsEnabled(enabled);
      if (!mounted) return;
      setState(() {
        _uploadAlerts = Future.value(enabled);
      });
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not save the upload alert setting.'),
        ),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<bool?>(
    future: _uploadAlerts,
    builder: (context, snapshot) {
      final enabled = snapshot.data;
      if (enabled != null) {
        return SwitchListTile(
          contentPadding: EdgeInsets.zero,
          secondary: const Icon(Icons.notifications_outlined),
          title: const Text('Upload alerts'),
          subtitle: const Text('Get a notification when your upload finishes.'),
          value: enabled,
          onChanged: _saving ? null : _saveUploadAlerts,
        );
      }
      return ListTile(
        contentPadding: EdgeInsets.zero,
        leading: const Icon(Icons.notifications_outlined),
        title: const Text('Enable notifications'),
        subtitle: const Text('Allow OTUDOC notifications in Android Settings.'),
        trailing: const Icon(Icons.open_in_new),
        onTap: snapshot.connectionState == ConnectionState.done
            ? _openSettings
            : null,
      );
    },
  );
}
