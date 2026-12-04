import 'package:flutter/foundation.dart';

import 'message.dart';

/// Holds course chat messages. Screens only talk to this class, so replacing
/// the in-memory list with Cloud Firestore later only changes this file.
class MessageRepository extends ChangeNotifier {
  MessageRepository._();
  static final MessageRepository instance = MessageRepository._();

  final Map<String, List<Message>> _byCourse = {};
  final Set<String> _reportedIds = {};
  int _nextId = 0;

  List<Message> messagesFor(String courseCode) {
    return List.unmodifiable(_byCourse[courseCode] ?? const <Message>[]);
  }

  bool isReported(String messageId) => _reportedIds.contains(messageId);

  void send(String courseCode, String text, String senderEmail) {
    final list = _byCourse.putIfAbsent(courseCode, () => <Message>[]);
    list.add(Message(
      id: 'm${_nextId++}',
      text: text,
      senderEmail: senderEmail,
    ));
    notifyListeners();
  }

  void delete(String courseCode, String messageId) {
    _byCourse[courseCode]?.removeWhere((m) => m.id == messageId);
    notifyListeners();
  }

  void report(String messageId) {
    _reportedIds.add(messageId);
    notifyListeners();
  }
}
