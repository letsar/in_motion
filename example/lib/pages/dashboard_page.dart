import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:in_motion/in_motion.dart';
import 'package:material_ui/material_ui.dart';

import '../widgets/demo_scaffold.dart';

/// How many cells of the grid a tile takes.
enum _Span {
  small(1, 1),
  wide(2, 1),
  large(2, 2);

  const _Span(this.columns, this.rows);

  final int columns;
  final int rows;

  _Span get next => values[(index + 1) % values.length];
}

typedef _Widget = ({int id, String title, String value, _Span span});

const List<_Widget> _initial = [
  (id: 0, title: 'Revenue', value: '€12.4k', span: _Span.large),
  (id: 1, title: 'Orders', value: '318', span: _Span.small),
  (id: 2, title: 'Refunds', value: '7', span: _Span.small),
  (id: 3, title: 'Visitors', value: '5,204', span: _Span.wide),
  (id: 4, title: 'Rating', value: '4.8', span: _Span.small),
  (id: 5, title: 'Stock', value: '92%', span: _Span.small),
  (id: 6, title: 'Traffic', value: '1.9M', span: _Span.wide),
  (id: 7, title: 'Errors', value: '0.2%', span: _Span.small),
  (id: 8, title: 'Latency', value: '48ms', span: _Span.small),
];

/// Tiles of several sizes, packed in a grid, that can be moved and resized.
/// The page only works out where they go: every tile finds its way there, and
/// its content is laid out anew at every size on the way.
class DashboardPage extends StatefulWidget {
  const DashboardPage({super.key});

  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  List<_Widget> _tiles = [..._initial];

  void _onMove(int id, int targetId) {
    setState(() {
      final from = _tiles.indexWhere((tile) => tile.id == id);
      final to = _tiles.indexWhere((tile) => tile.id == targetId);
      _tiles.insert(to, _tiles.removeAt(from));
    });
  }

  void _resize(_Widget tile) {
    setState(() {
      _tiles[_tiles.indexOf(tile)] = (
        id: tile.id,
        title: tile.title,
        value: tile.value,
        span: tile.span.next,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    return DemoScaffold(
      title: 'Dashboard',
      hint: 'Hold a tile to move it. Tap it to change its size.',
      onReset: () => setState(() => _tiles = [..._initial]),
      body: MotionReorder<int>(
        onMove: _onMove,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(12),
          child: _PackedGrid(
            spans: [for (final tile in _tiles) tile.span],
            children: [
              for (final tile in _tiles)
                Motion(
                  key: ValueKey(tile.id),
                  resize: MotionResize.reflow,
                  borderRadius: BorderRadius.circular(20),
                  child: MotionDragHandle(
                    id: tile.id,
                    delay: kLongPressTimeout,
                    child: GestureDetector(
                      onTap: () => _resize(tile),
                      child: _Tile(tile: tile),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Puts each child in the first place it fits in, row after row.
class _PackedGrid extends StatelessWidget {
  const _PackedGrid({required this.spans, required this.children});

  static const double _gap = 12;

  final List<_Span> spans;
  final List<Widget> children;

  static (List<math.Point<int>>, int) _pack(List<_Span> spans, int columns) {
    final taken = <math.Point<int>>{};
    final places = <math.Point<int>>[];
    var rows = 0;

    for (final span in spans) {
      for (var cell = 0; ; cell++) {
        final place = math.Point(cell % columns, cell ~/ columns);
        final cells = [
          for (var x = 0; x < span.columns; x++)
            for (var y = 0; y < span.rows; y++) place + math.Point(x, y),
        ];

        if (cells.every((cell) => cell.x < columns && !taken.contains(cell))) {
          taken.addAll(cells);
          places.add(place);
          rows = math.max(rows, place.y + span.rows);
          break;
        }
      }
    }

    return (places, rows);
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = math.max(2, constraints.maxWidth ~/ 160);
        final step = (constraints.maxWidth + _gap) / columns;
        final (places, rows) = _pack(spans, columns);

        return SizedBox(
          height: rows * step - _gap,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              for (final (index, child) in children.indexed)
                Positioned(
                  key: child.key,
                  left: places[index].x * step,
                  top: places[index].y * step,
                  width: spans[index].columns * step - _gap,
                  height: spans[index].rows * step - _gap,
                  child: child,
                ),
            ],
          ),
        );
      },
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({required this.tile});

  final _Widget tile;

  @override
  Widget build(BuildContext context) {
    final color = DemoTile.colorOf(tile.id * 2 + 3);

    return DecoratedBox(
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Stack(
        children: [
          Positioned.fill(
            top: 72,
            child: CustomPaint(painter: _ChartPainter(tile.id)),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  tile.title,
                  maxLines: 1,
                  style: const TextStyle(color: Colors.white70),
                ),
                Text(
                  tile.value,
                  maxLines: 1,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 24,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Bars, as many as there is room for.
class _ChartPainter extends CustomPainter {
  const _ChartPainter(this.id);

  static const double _step = 14;

  final int id;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = Colors.white.withValues(alpha: 0.35);
    final bottom = size.height - 16;

    for (var bar = 0; 16 + bar * _step + 8 <= size.width - 12; bar++) {
      final level = 0.55 + 0.4 * math.sin(bar * 0.9 + id * 1.7);
      final left = 16 + bar * _step;
      canvas.drawRRect(
        RRect.fromLTRBR(
          left,
          bottom - math.max(4, bottom * level),
          left + 8,
          bottom,
          const Radius.circular(4),
        ),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_ChartPainter oldDelegate) => oldDelegate.id != id;
}
