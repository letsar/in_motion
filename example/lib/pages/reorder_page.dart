import 'package:material_ui/material_ui.dart';
import 'package:in_motion/in_motion.dart';

import '../widgets/demo_scaffold.dart';

enum _Layout { tiles, list }

/// Items dragged to another place: tiles of different widths held anywhere,
/// or the rows of a list held by their grip.
class ReorderPage extends StatefulWidget {
  const ReorderPage({super.key});

  @override
  State<ReorderPage> createState() => _ReorderPageState();
}

class _ReorderPageState extends State<ReorderPage> {
  static const int _count = 8;

  List<int> _ids = [for (var id = 0; id < _count; id++) id];
  _Layout _layout = _Layout.tiles;

  void _reset() {
    setState(() => _ids = [for (var id = 0; id < _count; id++) id]);
  }

  void _onMove(int id, int targetId) {
    setState(() => MotionReorder.move(_ids, id, targetId));
  }

  @override
  Widget build(BuildContext context) {
    return DemoScaffold(
      title: 'Reorder',
      hint: 'Drag a tile, or a row by its grip, and throw it.',
      onReset: _reset,
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: SegmentedButton<_Layout>(
              segments: [
                for (final layout in _Layout.values)
                  ButtonSegment(value: layout, label: Text(layout.name)),
              ],
              selected: {_layout},
              onSelectionChanged: (selection) {
                setState(() => _layout = selection.first);
              },
            ),
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: MotionReorder<int>(
                onMove: _onMove,
                child: Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: [
                    for (final id in _ids)
                      Motion(
                        key: ValueKey(id),
                        spec: const MotionSpec.spring(bounce: 0.15),
                        // Its number keeps its size on the way.
                        resize: MotionResize.reflow,
                        child: switch (_layout) {
                          _Layout.tiles => MotionDragHandle(
                            id: id,
                            child: DemoTile(
                              id: id,
                              width: 72.0 + (id % 3) * 48,
                            ),
                          ),
                          _Layout.list => _Row(id: id),
                        },
                      ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({required this.id});

  final int id;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: 56,
      child: Stack(
        alignment: Alignment.centerRight,
        children: [
          Positioned.fill(child: DemoTile(id: id, width: null, height: null)),
          MotionDragHandle(
            id: id,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: 1),
                duration: const Duration(milliseconds: 250),
                builder: (context, opacity, _) => Icon(
                  Icons.drag_handle,
                  color: Colors.white.withValues(alpha: opacity),
                  semanticLabel: 'Reorder row $id',
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
