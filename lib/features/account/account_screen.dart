import 'package:flutter/material.dart';

import '../auth/auth_service.dart';
import '../settings/settings_screen.dart';

class AccountScreen extends StatelessWidget {
  const AccountScreen({
    super.key,
    required this.userEmail,
    required this.onMyUploads,
    this.userDisplayName,
  });
  final String userEmail;
  final VoidCallback onMyUploads;
  final String? userDisplayName;

  @override
  Widget build(BuildContext context) {
    final name = userDisplayName?.trim() ?? '';
    return Scaffold(
      appBar: AppBar(title: const Text('Account')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: ListTile(
              leading: const Icon(Icons.person_outline),
              title: Text(name.isEmpty ? userEmail : name),
              subtitle: name.isEmpty ? null : Text(userEmail),
            ),
          ),
          ListTile(
            leading: const Icon(Icons.upload_file_outlined),
            title: const Text('My uploads'),
            onTap: onMyUploads,
          ),
          ListTile(
            leading: const Icon(Icons.settings_outlined),
            title: const Text('Settings'),
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute<void>(builder: (_) => const SettingsScreen()),
            ),
          ),
          ListTile(
            leading: const Icon(Icons.logout),
            title: const Text('Sign out'),
            onTap: () async {
              try {
                await AuthService().signOut();
              } catch (_) {
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Could not sign out. Try again.'),
                    ),
                  );
                }
              }
            },
          ),
        ],
      ),
    );
  }
}
