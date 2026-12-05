import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:otudoc/features/courses/courses_screen.dart';
import 'package:otudoc/features/courses/shared_resource_store.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'Save checks the bookmark when the write response reports an error',
    () async {
      final previousOverrides = HttpOverrides.current;
      HttpOverrides.global = null;
      addTearDown(() => HttpOverrides.global = previousOverrides);
      SharedPreferences.setMockInitialValues({});
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(() => server.close(force: true));
      var writeCommitted = true;
      server.listen((request) async {
        await request.drain<void>();
        final response = request.response;
        response.headers.contentType = ContentType.json;
        if (request.method == 'POST') {
          response.statusCode = HttpStatus.badRequest;
          response.write(
            '{"message":"Write response unavailable","code":"400"}',
          );
        } else {
          response.write(writeCommitted ? '[{"resource":1}]' : '[]');
        }
        await response.close();
      });

      final supabase = await Supabase.initialize(
        url: 'http://127.0.0.1:${server.port}',
        publishableKey: 'test-key',
        accessToken: () async => 'test-token',
      );
      addTearDown(supabase.dispose);

      final resource = Resource(
        id: 1,
        courseCode: 'CSCI 3101U',
        title: 'Sample',
        type: ResourceType.notes,
        semester: 'Fall 2026',
        materialDate: DateTime(2026, 12, 1),
        uploaderEmail: 'demo@ontariotechu.net',
        currentUserId: 'demo@ontariotechu.net',
      );
      final store = SharedResourceStore.instance;
      await store.setSaved(resource, true);

      writeCommitted = false;
      await expectLater(
        store.setSaved(resource, true),
        throwsA(isA<PostgrestException>()),
      );
    },
  );
}
