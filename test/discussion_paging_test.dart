import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:otudoc/features/discussion/discussion_view.dart';
import 'package:otudoc/features/discussion/message_repository.dart';

void main() {
  testWidgets('Deleting your chat message needs no second confirmation', (
    tester,
  ) async {
    const course = 'Message deletion';
    const email = 'student@ontariotechu.net';
    await MessageRepository.instance.send(course, 'Delete this message', email);
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: DiscussionView(courseCode: course, userEmail: email),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.longPress(find.text('Delete this message'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete message'));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.text('Delete this message'), findsNothing);
    expect(find.text('Message deleted'), findsOneWidget);
  });

  test('pages stay in their course and a deleted cursor still opens older messages', () async {
    final repository = MessageRepository.instance;
    for (var i = 0; i < 101; i++) {
      await repository.send('Paging', 'Message $i', 'student');
    }
    await repository.send('Another course', 'Other message', 'student');
    final latest = await repository.watch('Paging').first;
    expect(latest.length, 51);
    expect(latest.first.text, 'Message 100');
    final cursor = latest[49].id;
    await repository.delete('Paging', cursor);
    await repository.send('Paging', 'New arrival', 'student');
    final older = await repository.watch('Paging', beforeId: cursor).first;
    expect(older.first.text, 'Message 50');
    final last = await repository.watch('Paging', beforeId: older[49].id).first;
    expect(last.single.text, 'Message 0');
  });
}
