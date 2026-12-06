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

  static const pageSize = 50;
  static const Duration _pollInterval = Duration(seconds: 3);

  SupabaseClient get _db => Supabase.instance.client;

  // Reports made in this session, so a reported bubble can be marked.
  final Set<String> _reported = {};

  // In-memory fallback used when cloud services are off.
  final Map<String, List<Message>> _local = {};
  final StreamController<void> _localChanges = StreamController.broadcast();
  int _nextLocalId = 0;

  bool isReported(String messageId) => _reported.contains(messageId);

  // Newest first. The extra row tells the view whether another page exists.
  Stream<List<Message>> watch(String courseCode, {String? beforeId}) async* {
    if (!cloudStorageEnabled) {
      yield* _watchLocal(courseCode, beforeId);
      return;
    }
    var first = true;
    while (true) {
      try {
        var query = _db.from('otu_messages').select().eq('course', courseCode);
        if (beforeId != null) query = query.lt('id', int.parse(beforeId));
        final rows = await query
            .order('id', ascending: false)
            .limit(pageSize + 1);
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
      await _db.from('otu_messages').insert({
        'course': courseCode,
        'body': body,
      });
      return;
    }
    _local
        .putIfAbsent(courseCode, () => <Message>[])
        .add(
          Message(
            id: 'm${_nextLocalId++}',
            text: body,
            senderEmail: senderEmail,
          ),
        );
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
        await _db.from('otu_message_reports').insert({
          'message': int.parse(messageId),
        });
      } on PostgrestException catch (e) {
        if (e.code != '23505') rethrow; // Already reported by this user.
      }
    }
    _reported.add(messageId);
  }

  Stream<List<Message>> _watchLocal(
    String courseCode,
    String? beforeId,
  ) async* {
    final boundary = beforeId == null ? null : int.parse(beforeId.substring(1));
    List<Message> snapshot() {
      final cutoff = DateTime.now().subtract(const Duration(days: 20));
      final messages = _local[courseCode] ?? const <Message>[];
      return messages.reversed
          .where(
            (message) =>
                message.sentAt.isAfter(cutoff) &&
                (boundary == null ||
                    int.parse(message.id.substring(1)) < boundary),
          )
          .take(pageSize + 1)
          .toList();
    }

    yield snapshot();
    await for (final _ in _localChanges.stream) {
      yield snapshot();
    }
  }
}
