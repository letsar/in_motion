import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:in_motion/in_motion.dart';

import '../widgets/demo_scaffold.dart';

typedef _Message = ({int id, String sender, String subject, bool unread});

const List<String> _senders = ['Ada', 'Brice', 'Chloé', 'Dorian', 'Elsa'];
const List<String> _subjects = [
  'Lunch on Friday?',
  'Your invoice is ready',
  'Re: release notes',
  'Photos from the weekend',
  'Reminder: review due',
  'Welcome aboard',
];

/// A lazy list of 2,000 messages whose rows enter and leave: archive one,
/// receive one, or filter the whole list.
class InboxPage extends StatefulWidget {
  const InboxPage({super.key});

  @override
  State<InboxPage> createState() => _InboxPageState();
}

class _InboxPageState extends State<InboxPage> {
  static const int _initialCount = 2000;

  final ScrollController _controller = ScrollController();
  late List<_Message> _messages;
  int _nextId = 0;
  bool _unreadOnly = false;

  @override
  void initState() {
    super.initState();
    _reset();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  _Message _newMessage({bool? unread}) {
    final id = _nextId++;
    final random = Random(id);

    return (
      id: id,
      sender: _senders[random.nextInt(_senders.length)],
      subject: _subjects[random.nextInt(_subjects.length)],
      unread: unread ?? random.nextInt(3) == 0,
    );
  }

  void _reset() {
    setState(() {
      _nextId = 0;
      _unreadOnly = false;
      _messages = [for (var i = 0; i < _initialCount; i++) _newMessage()];
    });
  }

  /// Delivers a message at the top of what is on screen.
  void _receive() {
    setState(() {
      final visible = _visibleMessages;
      final offset = _controller.hasClients ? _controller.offset : 0.0;
      final firstVisible = (offset / 72).ceil();
      final index = firstVisible >= visible.length
          ? _messages.length
          : _messages.indexOf(visible[firstVisible]);
      _messages.insert(index, _newMessage(unread: true));
    });
  }

  List<_Message> get _visibleMessages {
    return _unreadOnly
        ? [
            for (final message in _messages)
              if (message.unread) message,
          ]
        : _messages;
  }

  @override
  Widget build(BuildContext context) {
    return DemoScaffold(
      title: 'Inbox (lazy presence)',
      hint:
          '2,000 rows built on demand. Tap a row to archive it, add one, '
          'or filter: rows fade in and out, the others close the gap.',
      onReset: _reset,
      actions: [
        IconButton(
          tooltip: _unreadOnly ? 'Show all' : 'Show unread only',
          isSelected: _unreadOnly,
          icon: const Icon(Icons.filter_list),
          onPressed: () => setState(() => _unreadOnly = !_unreadOnly),
        ),
        IconButton(
          tooltip: 'Receive a message',
          icon: const Icon(Icons.add),
          onPressed: _receive,
        ),
      ],
      body: LazyMotionPresence<_Message>(
        items: _visibleMessages,
        builder: (context, delegate) {
          return ListView.custom(
            controller: _controller,
            childrenDelegate: delegate,
          );
        },
        idOf: (message) => message.id,
        itemBuilder: (context, message) {
          return SizedBox(
            height: 72,
            // The mark of a tap fades away along with the row.
            child: Material(
              type: MaterialType.transparency,
              child: ListTile(
                leading: CircleAvatar(
                  backgroundColor: DemoTile.colorOf(message.id),
                  child: Text(message.sender[0]),
                ),
                title: Text(
                  message.sender,
                  style: TextStyle(
                    fontWeight: message.unread ? FontWeight.bold : null,
                  ),
                ),
                subtitle: Text('${message.subject} (#${message.id})'),
                trailing: message.unread
                    ? const Icon(Icons.circle, size: 10)
                    : null,
                onTap: () => setState(() => _messages.remove(message)),
              ),
            ),
          );
        },
      ),
    );
  }
}
