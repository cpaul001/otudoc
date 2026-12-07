import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';

class LocalNotificationService {
  LocalNotificationService._();
  static final LocalNotificationService instance = LocalNotificationService._();

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  static const String _channelId = 'resource_uploads';
  static const String _channelName = 'Resource Uploads';

  static const _permissionRequested = 'uploadNotificationPermissionRequested';
  static const _uploadAlerts = 'uploadAlertsEnabled';
  static const _settings = MethodChannel('otudoc/notification_settings');
  late final Future<void> _initialization = _initialize();
  bool _requestInProgress = false;

  AndroidFlutterLocalNotificationsPlugin? get _android => _plugin
      .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >();

  bool get supportsSettings =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  Future<bool> areNotificationsEnabled() async =>
      supportsSettings && await _android?.areNotificationsEnabled() == true;

  Future<void> openSettings() => _settings.invokeMethod<void>('open');

  Future<bool> uploadAlertsEnabled() async =>
      await SharedPreferencesAsync().getBool(_uploadAlerts) ?? true;

  Future<void> setUploadAlertsEnabled(bool enabled) =>
      SharedPreferencesAsync().setBool(_uploadAlerts, enabled);

  Future<void> _initialize() async {
    await _plugin.initialize(
      const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      ),
    );
  }

  Future<void> requestPermissionOnce() async {
    if (!supportsSettings || _requestInProgress) return;
    _requestInProgress = true;
    try {
      final android = _android;
      if (android == null) return;
      final preferences = SharedPreferencesAsync();
      if (await preferences.getBool(_permissionRequested) == true) return;
      await android.requestNotificationsPermission();
      await preferences.setBool(_permissionRequested, true);
    } catch (error) {
      debugPrint('Could not request notification permission: $error');
    } finally {
      _requestInProgress = false;
    }
  }

  Future<void> showUploadComplete({
    required String courseCode,
    required String fileName,
  }) async {
    if (!await areNotificationsEnabled() || !await uploadAlertsEnabled()) {
      return;
    }
    await _initialization;

    const androidDetails = AndroidNotificationDetails(
      _channelId,
      _channelName,
      channelDescription: 'Alerts when a course resource finishes uploading',
      importance: Importance.high,
      priority: Priority.high,
    );

    const details = NotificationDetails(android: androidDetails);

    final notificationId = DateTime.now().millisecondsSinceEpoch.remainder(
      100000,
    );

    await _plugin.show(
      notificationId,
      '$courseCode • Upload Complete',
      fileName,
      details,
    );
  }
}
