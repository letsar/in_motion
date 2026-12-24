import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:in_motion/in_motion.dart';

import '../widgets/demo_scaffold.dart';

/// A long `ListView.builder`: only the visible rows exist, and they still
/// travel when the data changes, whatever the scroll offset.
class LazyListPage extends StatefulWidget {
  const LazyListPage({super.key});

  @override
  State<LazyListPage> createState() => _LazyListPageState();
}

class _LazyListPageState extends State<LazyListPage> {
  static const int _initialCount = 500;

  final Random _random = Random();
  final ScrollController _controller = ScrollController();
  List<int> _items = [for (var id = 0; id < _initialCount; id++) id];
  int _nextId = _initialCount;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _reset() {
    setState(() {
      _items = [for (var id = 0; id < _initialCount; id++) id];
      _nextId = _initialCount;
    });
  }

  /// The index of the first row on screen, to insert where the user looks.
  int get _firstVisibleIndex {
    if (!_controller.hasClients) {
      return 0;
    }

    return (_controller.offset / 64).ceil().clamp(0, _items.length);
  }

  /// Shuffles a window of rows around the visible ones.
  void _shuffleVisible() {
    setState(() {
      final start = _firstVisibleIndex;
      final end = min(start + 8, _items.length);
      final window = _items.sublist(start, end)..shuffle(_random);
      _items.replaceRange(start, end, window);
    });
  }

  @override
  Widget build(BuildContext context) {
    return DemoScaffold(
      title: 'Lazy list',
      hint:
          '500 rows built on demand. Scroll anywhere, then shuffle the '
          'visible rows, insert one, or tap a row to remove it.',
      onReset: _reset,
      actions: [
        IconButton(
          tooltip: 'Shuffle visible rows',
          icon: const Icon(Icons.shuffle),
          onPressed: _shuffleVisible,
        ),
        IconButton(
          tooltip: 'Insert at the top of the screen',
          icon: const Icon(Icons.add),
          onPressed: () {
            setState(() => _items.insert(_firstVisibleIndex, _nextId++));
          },
        ),
      ],
      body: LazyMotionPresence<int>(
        items: _items,
        idOf: (id) => id,
        builder: (context, delegate) {
          return ListView.custom(
            controller: _controller,
            childrenDelegate: delegate,
          );
        },
        itemBuilder: (context, id) {
          return SizedBox(
            height: 64,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: DemoTile(
                id: id,
                width: null,
                height: null,
                label: 'Row $id',
                onTap: () => setState(() => _items.remove(id)),
              ),
            ),
          );
        },
      ),
    );
  }
}
