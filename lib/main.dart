import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app/app.dart';
import 'firebase_options.dart';
import 'features/courses/resource_store.dart';
import 'features/courses/supabase_resource_store.dart';
import 'features/settings/settings_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  const supabaseUrl = String.fromEnvironment('SUPABASE_URL');
  const supabaseKey = String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY');
  if (supabaseUrl.isNotEmpty || supabaseKey.isNotEmpty) {
    if (supabaseUrl.isEmpty || supabaseKey.isEmpty) {
      throw StateError('Set both SUPABASE_URL and SUPABASE_PUBLISHABLE_KEY.');
    }
    final supabase = await Supabase.initialize(
      url: supabaseUrl,
      publishableKey: supabaseKey,
      debug: false,
      accessToken: () async => FirebaseAuth.instance.currentUser?.getIdToken(),
    );
    ResourceStore.cloud = SupabaseResourceStore(supabase.client);
  }
  final preferences = ReadingPreferences();
  try {
    await preferences.restore();
  } catch (_) {
    // The app can still open at the device text size if storage is unavailable.
  }
  runApp(OtuDocApp(preferences: preferences));
}
