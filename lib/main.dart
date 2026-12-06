import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

import 'app/app.dart';
import 'app/supabase_setup.dart';
import 'firebase_options.dart';
import 'features/settings/settings_screen.dart';
import 'features/notification/local_notification_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await LocalNotificationService.instance.initialize();

  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  await initializeSupabaseIfConfigured();
  final preferences = ReadingPreferences();
  try {
    await preferences.restore();
  } catch (_) {
    // The app can still open at the device text size if storage is unavailable.
  }
  runApp(OtuDocApp(preferences: preferences));
}
