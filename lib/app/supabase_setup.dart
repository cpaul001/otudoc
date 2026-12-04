import 'package:firebase_auth/firebase_auth.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Enables cloud services on builds configured for a Supabase project.
bool cloudStorageEnabled = false;

Future<void> initializeSupabaseIfConfigured() async {
  const url = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: 'https://dkqmwrdsanqnkbmkomhf.supabase.co',
  );
  const key = String.fromEnvironment(
    'SUPABASE_PUBLISHABLE_KEY',
    defaultValue: 'sb_publishable_ozMAZG7HjGU1vOVrHl_JzA_wv-8PcGo',
  );

  final uri = Uri.tryParse(url);
  if (uri == null ||
      uri.scheme != 'https' ||
      uri.host.isEmpty ||
      !key.startsWith('sb_publishable_')) {
    throw StateError(
      'Set SUPABASE_URL to the HTTPS project URL and '
      'SUPABASE_PUBLISHABLE_KEY to the project publishable key.',
    );
  }
  await Supabase.initialize(
    url: url,
    publishableKey: key,
    accessToken: () async => FirebaseAuth.instance.currentUser?.getIdToken(),
  );
  cloudStorageEnabled = true;
}
