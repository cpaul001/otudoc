import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:otudoc/features/courses/courses_screen.dart';
import 'package:otudoc/features/courses/shared_resource_store.dart';

void main() {
  test('a retry reuses the object key and a new upload gets its own key', () {
    final start = DateTime.utc(2026, 12, 6);
    String key(DateTime startedAt) => uploadObjectKey(
      author: 'student',
      draft: Resource(
        courseCode: 'CSCI 3101U',
        title: 'Notes',
        type: ResourceType.notes,
        semester: 'Fall',
        materialDate: start,
        uploaderEmail: 'student@ontariotechu.net',
        currentUserId: 'student',
        uploadedAt: startedAt,
      ),
      details: const {'title': 'Notes'},
      bytes: Uint8List.fromList('%PDF-'.codeUnits),
      extension: 'pdf',
    );
    expect(key(start), key(start));
    expect(key(start.add(const Duration(seconds: 1))), isNot(key(start)));
  });
}
