import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:otudoc/app/app.dart';
import 'package:otudoc/app/main_navigation.dart';
import 'package:otudoc/features/settings/settings_screen.dart';

void main() {
  testWidgets(
    'Switching sections preserves the course and hides navigation on Settings and Upload',
    (tester) async {
      final previous = SharedPreferencesAsyncPlatform.instance;
      SharedPreferencesAsyncPlatform.instance =
          InMemorySharedPreferencesAsync.empty();
      addTearDown(() => SharedPreferencesAsyncPlatform.instance = previous);
      await tester.pumpWidget(
        OtuDocApp(
          preferences: ReadingPreferences(),
          home: const MainNavigation(
            userEmail: 'student@ontariotechu.net',
            userDisplayName: 'Test Student',
          ),
        ),
      );
      Future<void> tap(Finder target) async {
        await tester.ensureVisible(target);
        await tester.tap(target);
        await tester.pumpAndSettle();
      }

      Finder tab(String name) => find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text(name),
      );
      await tap(find.text('Open course').first);
      expect(find.byType(NavigationBar), findsNothing);
      expect(find.text('Saved'), findsOneWidget);
      await tap(find.text('Discussion'));
      await tap(find.text('Saved'));
      expect(find.byTooltip('Refresh saved resources'), findsOneWidget);
      await tap(tab('Account'));
      expect(find.text('Test Student'), findsOneWidget);
      await tap(find.text('Settings'));
      expect(find.byType(NavigationBar), findsNothing);
      await tester.pageBack();
      await tester.pumpAndSettle();
      await tap(tab('Courses'));
      expect(find.text('Shared course chat'), findsOneWidget);
      await tap(find.text('Resources'));
      await tap(find.text('Upload resource'));
      expect(find.byType(NavigationBar), findsNothing);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text('Course hub'), findsOneWidget);
      await tap(find.text('Courses'));
      await tester.pumpAndSettle();
      expect(find.byType(DrawerController), findsOneWidget);
    },
  );
}
