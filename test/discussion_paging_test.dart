import 'package:flutter_test/flutter_test.dart';
import 'package:otudoc/features/discussion/message_repository.dart';

void main() {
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
