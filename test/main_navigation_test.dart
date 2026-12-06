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

      final bar = find.byKey(const ValueKey('section-navigation'));
      Finder tab(String name) =>
          find.descendant(of: bar, matching: find.text(name));
      await tap(tab('Courses'));
      final fullHeight = tester.getSize(bar).height;
      final open = find.text('Open course').first;
      await tester.ensureVisible(open);
      await tester.tap(open);
      await tester.pump();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 120));
      final midHeight = tester.getSize(bar).height;
      await tester.pumpAndSettle();
      expect(midHeight, lessThan(fullHeight));
      expect(midHeight, greaterThan(tester.getSize(bar).height));
      expect(find.text('Saved'), findsOneWidget);
      await tap(find.text('Discussion'));
      await tap(find.text('Saved'));
      expect(find.byTooltip('Refresh saved resources'), findsOneWidget);
      await tap(tab('Account'));
      expect(find.text('Test Student'), findsOneWidget);
      await tap(find.text('My uploads'));
      expect(find.byTooltip('Refresh uploads'), findsOneWidget);
      expect(bar, findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text('Test Student'), findsOneWidget);
      await tap(find.text('Settings'));
      expect(bar, findsNothing);
      await tester.pageBack();
      await tester.pumpAndSettle();
      await tap(tab('Courses'));
      expect(find.byKey(const ValueKey('discussion-header')), findsOneWidget);
      await tap(find.text('Resources'));
      await tap(find.text('Upload resource'));
      expect(bar, findsNothing);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text('Course hub'), findsOneWidget);
      await tap(find.text('Courses'));
      await tester.pumpAndSettle();
      expect(find.byType(DrawerController), findsOneWidget);
    },
  );
}
