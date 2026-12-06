import 'package:flutter/material.dart';

import 'message.dart';
import 'message_repository.dart';

/// The "Discussion" tab of the course hub: a shared course chat.
class DiscussionView extends StatefulWidget {
  const DiscussionView({
    super.key,
    required this.courseCode,
    required this.userEmail,
  });

  final String courseCode;
  final String userEmail;

  @override
  State<DiscussionView> createState() => _DiscussionViewState();
}

class _DiscussionViewState extends State<DiscussionView> {
  final _repo = MessageRepository.instance;
  final _controller = TextEditingController();
  final _scroll = ScrollController(keepScrollOffset: false);
  late Stream<List<Message>> _messages;
  final _boundaries = <String?>[null];
  bool _sending = false;

  @override
  void initState() {
    super.initState();
    _messages = _repo.watch(widget.courseCode);
  }

  @override
  void didUpdateWidget(DiscussionView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.courseCode != widget.courseCode) {
      _boundaries.removeRange(1, _boundaries.length);
      _messages = _repo.watch(widget.courseCode);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _snack(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  void _retry() {
    setState(() {
      _messages = _repo.watch(widget.courseCode, beforeId: _boundaries.last);
    });
  }

  Future<void> _send() async {
    final text = _controller.text.trim();
    if (text.isEmpty || _sending) return;
    setState(() => _sending = true);
    try {
      await _repo.send(widget.courseCode, text, widget.userEmail);
      if (!mounted) return;
      _controller.clear();
      if (_boundaries.length > 1) {
        _boundaries.removeRange(1, _boundaries.length);
        _retry();
      } else if (_scroll.hasClients) {
        _scroll.jumpTo(0);
      }
    } catch (_) {
      if (!mounted) return;
      _snack(
        'Could not send your message. Check your connection and try again.',
      );
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  void _changePage({String? olderThan}) {
    if (olderThan == null) {
      _boundaries.removeLast();
    } else {
      _boundaries.add(olderThan);
    }
    _retry();
  }

  void _showActions(Message message) {
    final mine = message.isFrom(widget.userEmail);
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (mine)
              ListTile(
                leading: const Icon(Icons.delete_outline),
                title: const Text('Delete message'),
                onTap: () {
                  Navigator.of(sheetContext).pop();
                  _confirmDelete(message);
                },
              )
            else
              ListTile(
                leading: const Icon(Icons.flag_outlined),
                title: const Text('Report message'),
                onTap: () {
                  Navigator.of(sheetContext).pop();
                  _confirmReport(message);
                },
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _confirmDelete(Message message) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete message?'),
        content: const Text('This removes your message from the course chat.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await _repo.delete(widget.courseCode, message.id);
      if (!mounted) return;
      _snack('Message deleted');
    } catch (_) {
      if (!mounted) return;
      _snack('Could not delete the message. Try again.');
    }
  }

  Future<void> _confirmReport(Message message) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Report message?'),
        content: const Text(
          'Report this message as inappropriate or as sharing material '
          'that should not be distributed?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Report'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await _repo.report(message.id);
      if (!mounted) return;
      setState(() {});
      _snack('Message reported. Thanks for helping keep the chat safe.');
    } catch (_) {
      if (!mounted) return;
      _snack('Could not report the message. Try again.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
          child: Text(
            'Shared course chat. Long-press a message to delete or report it',
            key: const ValueKey('discussion-header'),
            style: theme.textTheme.bodySmall,
          ),
        ),
        Expanded(
          child: StreamBuilder<List<Message>>(
            key: ValueKey((widget.courseCode, _boundaries.last)),
            stream: _messages,
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Could not load messages.',
                        style: theme.textTheme.bodyMedium,
                      ),
                      TextButton(
                        onPressed: _retry,
                        child: const Text('Try again'),
                      ),
                    ],
                  ),
                );
              }
              if (!snapshot.hasData) {
                return const Center(child: CircularProgressIndicator());
              }
              final messages = snapshot.data!;
              final older = messages.length > MessageRepository.pageSize;
              final visible = messages
                  .take(MessageRepository.pageSize)
                  .toList();
              if (messages.isEmpty && _boundaries.length == 1) {
                return Center(
                  child: Padding(
                    padding: const EdgeInsets.all(32),
                    child: Text(
                      'No messages yet.\nStart the conversation!',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodyMedium,
                    ),
                  ),
                );
              }
              return ListView.builder(
                key: ValueKey(_boundaries.last),
                reverse: true,
                controller: _scroll,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                itemCount:
                    visible.length +
                    (older ? 1 : 0) +
                    (_boundaries.length > 1 ? 1 : 0),
                itemBuilder: (context, i) {
                  if (_boundaries.length > 1) {
                    if (i == 0) {
                      return TextButton(
                        onPressed: () => _changePage(),
                        child: const Text('Newer messages'),
                      );
                    }
                    i--;
                  }
                  if (i == visible.length) {
                    return TextButton(
                      onPressed: () => _changePage(olderThan: visible.last.id),
                      child: const Text('Load older messages'),
                    );
                  }
                  final m = visible[i];
                  return _MessageBubble(
                    message: m,
                    isMine: m.isFrom(widget.userEmail),
                    reported: _repo.isReported(m.id),
                    onLongPress: () => _showActions(m),
                  );
                },
              );
            },
          ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _controller,
                    maxLength: 500,
                    minLines: 1,
                    maxLines: 4,
                    textInputAction: TextInputAction.send,
                    onSubmitted: (_) => _send(),
                    decoration: const InputDecoration(
                      hintText: 'Write a message',
                      counterText: '',
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                // Disabled while the box is empty, so blank messages can't be sent.
                ListenableBuilder(
                  listenable: _controller,
                  builder: (context, _) => FilledButton(
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(72, 52),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    onPressed: _controller.text.trim().isEmpty || _sending
                        ? null
                        : _send,
                    child: const Text('Send'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _MessageBubble extends StatelessWidget {
  const _MessageBubble({
    required this.message,
    required this.isMine,
    required this.reported,
    required this.onLongPress,
  });

  final Message message;
  final bool isMine;
  final bool reported;
  final VoidCallback onLongPress;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final name = isMine ? 'You' : message.senderName;

    return Align(
      alignment: isMine ? Alignment.centerRight : Alignment.centerLeft,
      child: GestureDetector(
        onLongPress: onLongPress,
        child: Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.all(12),
          constraints: BoxConstraints(
            maxWidth: MediaQuery.of(context).size.width * 0.78,
          ),
          decoration: BoxDecoration(
            color: isMine
                ? scheme.primary.withValues(alpha: 0.12)
                : scheme.surface,
            border: Border.all(color: scheme.outline),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text.rich(
                TextSpan(
                  children: [
                    TextSpan(text: name, style: theme.textTheme.labelMedium),
                    TextSpan(
                      text: '  ${formatTime(message.sentAt)}',
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 4),
              Text(message.text, style: theme.textTheme.bodyLarge),
              if (reported)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text('Reported', style: theme.textTheme.bodySmall),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
