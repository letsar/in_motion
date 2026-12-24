import 'package:flutter/gestures.dart';
import 'package:in_motion/in_motion.dart';
import 'package:material_ui/material_ui.dart';

import '../widgets/demo_scaffold.dart';

/// Cards dragged from one column to another, even one without any card.
class BoardPage extends StatefulWidget {
  const BoardPage({super.key});

  @override
  State<BoardPage> createState() => _BoardPageState();
}

class _BoardPageState extends State<BoardPage> {
  static const List<String> _titles = ['To do', 'Doing', 'Done'];

  List<List<int>> _columns = _initialColumns();
  List<List<int>> _before = const [];

  static List<List<int>> _initialColumns() {
    return [
      [for (var id = 0; id < 14; id++) id],
      [],
      [14, 15],
    ];
  }

  void _reset() => setState(() => _columns = _initialColumns());

  void _remove(int id) {
    for (final column in _columns) {
      column.remove(id);
    }
  }

  void _onMove(int id, int targetId) {
    setState(() => MotionReorder.moveBetween(_columns, id, targetId));
  }

  void _onAppend(int id, int column) {
    setState(() {
      _remove(id);
      _columns[column].add(id);
    });
  }

  @override
  Widget build(BuildContext context) {
    return DemoScaffold(
      title: 'Board',
      hint: 'Hold a card, then drag it to another column, even an empty one.',
      onReset: _reset,
      body: MotionReorder<int>(
        onMove: _onMove,
        // Escape, or a gesture the system interrupts, brings this back.
        onDragStart: (id) => _before = [
          for (final column in _columns) [...column],
        ],
        onDragCancel: (id) => setState(() => _columns = _before),
        child: ListView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.all(12),
          children: [
            for (final (index, ids) in _columns.indexed)
              MotionDropZone<int>(
                onAppend: (id) => _onAppend(id, index),
                child: _BoardColumn(title: _titles[index], ids: ids),
              ),
          ],
        ),
      ),
    );
  }
}

class _BoardColumn extends StatelessWidget {
  const _BoardColumn({required this.title, required this.ids});

  final String title;
  final List<int> ids;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      width: 220,
      margin: const EdgeInsets.symmetric(horizontal: 6),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Text(
              '$title (${ids.length})',
              style: theme.textTheme.titleMedium,
            ),
          ),
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              itemCount: ids.length,
              // Without it, the cards that change index are built anew, and
              // jump to their place instead of travelling there.
              findChildIndexCallback: Motion.indexIn(ids),
              itemBuilder: (context, index) =>
                  _Card(id: ids[index], key: ValueKey(ids[index])),
            ),
          ),
        ],
      ),
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({super.key, required this.id});

  final int id;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Motion(
        borderRadius: BorderRadius.circular(16),
        child: MotionDragHandle(
          id: id,
          delay: kLongPressTimeout,
          child: DemoTile(id: id, width: double.infinity, height: 64),
        ),
      ),
    );
  }
}
