import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:in_motion/in_motion.dart';

import '../widgets/demo_scaffold.dart';

/// A grid whose number of columns changes: every tile gets a new row, a new
/// column and a new size at once.
class GridPage extends StatefulWidget {
  const GridPage({super.key});

  @override
  State<GridPage> createState() => _GridPageState();
}

class _GridPageState extends State<GridPage> {
  static const int _initialCount = 40;
  static const int _initialColumns = 3;

  final Random _random = Random();
  List<int> _items = [for (var id = 0; id < _initialCount; id++) id];
  int _columns = _initialColumns;

  void _reset() {
    setState(() {
      _items = [for (var id = 0; id < _initialCount; id++) id];
      _columns = _initialColumns;
    });
  }

  @override
  Widget build(BuildContext context) {
    return DemoScaffold(
      title: 'Grid',
      hint:
          'Change the number of columns or shuffle. Tiles travel and scale '
          'to their new size.',
      onReset: _reset,
      actions: [
        IconButton(
          tooltip: 'Fewer columns',
          icon: const Icon(Icons.remove),
          onPressed: _columns > 2 ? () => setState(() => _columns--) : null,
        ),
        IconButton(
          tooltip: 'More columns',
          icon: const Icon(Icons.add),
          onPressed: _columns < 6 ? () => setState(() => _columns++) : null,
        ),
        IconButton(
          tooltip: 'Shuffle',
          icon: const Icon(Icons.shuffle),
          onPressed: () => setState(() => _items.shuffle(_random)),
        ),
      ],
      body: LazyMotionPresence<int>(
        items: _items,
        idOf: (id) => id,
        builder: (context, delegate) {
          return GridView.custom(
            padding: const EdgeInsets.all(16),
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: _columns,
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
            ),
            childrenDelegate: delegate,
          );
        },
        itemBuilder: (context, id) {
          // Drawn at one size and scaled as a whole: its number and its
          // corners do not change as soon as it leaves for another size.
          return FittedBox(
            child: DemoTile(
              id: id,
              onTap: () => setState(() => _items.remove(id)),
            ),
          );
        },
      ),
    );
  }
}
