import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../../app/supabase_setup.dart';
import 'message.dart';

/// Course chat storage. Screens only talk to this class.
///
/// With cloud services enabled, messages live in the Supabase `otu_messages`
/// table and every course member sees them, refreshed every few seconds.
/// Without cloud services (for example in widget tests) it falls back to an
/// in-memory list.
class MessageRepository {
  MessageRepository._();
  static final MessageRepository instance = MessageRepository._();

  /// Supabase Realtime did not accept the Firebase login token, so the chat
  /// refreshes on a timer instead. Set to false to try live updates.
  static const bool _usePolling = true;
  static const Duration _pollInterval = Duration(seconds: 3);

  SupabaseClient get _db => Supabase.instance.client;

  // Reports made in this session, so a reported bubble can be marked.
  final Set<String> _reported = {};

  // In-memory fallback used when cloud services are off.
  final Map<String, List<Message>> _local = {};
  final StreamController<void> _localChanges = StreamController.broadcast();
  int _nextLocalId = 0;

  bool isReported(String messageId) => _reported.contains(messageId);

  /// Messages for a course, oldest first, updated as they change.
  Stream<List<Message>> watch(String courseCode) {
    if (!cloudStorageEnabled) return _watchLocal(courseCode);
    return _usePolling ? _poll(courseCode) : _realtime(courseCode);
  }

  Stream<List<Message>> _realtime(String courseCode) => _db
      .from('otu_messages')
      .stream(primaryKey: ['id'])
      .eq('course', courseCode)
      .order('created_at', ascending: true)
      .map((rows) => rows.map(Message.fromRow).toList());

  Stream<List<Message>> _poll(String courseCode) async* {
    var first = true;
    while (true) {
      try {
        final rows = await _db
            .from('otu_messages')
            .select()
            .eq('course', courseCode)
            .order('created_at', ascending: true);
        yield rows.map(Message.fromRow).toList();
        first = false;
      } catch (_) {
        // Only the first load reports an error. Later failures keep showing
        // the last messages and try again on the next tick.
        if (first) rethrow;
      }
      await Future<void>.delayed(_pollInterval);
    }
  }

  Future<void> send(String courseCode, String text, String senderEmail) async {
    final body = text.trim();
    if (body.isEmpty) return;
    if (cloudStorageEnabled) {
      await _db.from('otu_messages').insert({'course': courseCode, 'body': body});
      return;
    }
    _local
        .putIfAbsent(courseCode, () => <Message>[])
        .add(Message(
          id: 'm${_nextLocalId++}',
          text: body,
          senderEmail: senderEmail,
        ));
    _localChanges.add(null);
  }

  Future<void> delete(String courseCode, String messageId) async {
    if (cloudStorageEnabled) {
      await _db.from('otu_messages').delete().eq('id', int.parse(messageId));
      return;
    }
    _local[courseCode]?.removeWhere((m) => m.id == messageId);
    _localChanges.add(null);
  }

  Future<void> report(String messageId) async {
    if (cloudStorageEnabled) {
      try {
        await _db
            .from('otu_message_reports')
            .insert({'message': int.parse(messageId)});
      } on PostgrestException catch (e) {
        if (e.code != '23505') rethrow; // Already reported by this user.
      }
    }
    _reported.add(messageId);
  }

  Stream<List<Message>> _watchLocal(String courseCode) async* {
    List<Message> snapshot() =>
        List.unmodifiable(_local[courseCode] ?? const <Message>[]);
    yield snapshot();
    await for (final _ in _localChanges.stream) {
      yield snapshot();
    }
  }
}