import 'dart:math';

import 'package:flutter/services.dart';
import 'package:in_motion/in_motion.dart';
import 'package:material_ui/material_ui.dart';

import '../widgets/demo_scaffold.dart';
import '../widgets/slow_motion.dart';

typedef _Cell = Point<int>;

class _GameTile {
  _GameTile(this.id, this.value, this.cell);

  final int id;
  int value;
  _Cell cell;

  /// The tile it slides under, to become one with it.
  _GameTile? mergedInto;
}

/// The game of 2048. Its rules only change the cells of the tiles: sliding is
/// up to `Motion`, even when a move comes before the last one is over.
class GamePage extends StatefulWidget {
  const GamePage({super.key});

  @override
  State<GamePage> createState() => _GamePageState();
}

class _GamePageState extends State<GamePage> {
  static const int _side = 4;
  static const Duration _slide = Duration(milliseconds: 130);

  Random _random = Random(1);
  List<_GameTile> _tiles = [];
  int _nextId = 0;
  int _score = 0;

  /// Ends the current move once its tiles are in place.
  DemoTimer? _landing;

  /// The way the finger has gone since the last move, null once it made one.
  Offset? _dragged;

  @override
  void initState() {
    super.initState();
    _start();
  }

  @override
  void dispose() {
    _landing?.cancel();
    super.dispose();
  }

  void _start() {
    _landing?.cancel();
    _landing = null;
    _random = Random(1);
    _tiles = [];
    _score = 0;
    _spawn();
    _spawn();
  }

  void _spawn() {
    final taken = {for (final tile in _tiles) tile.cell};
    final free = [
      for (var y = 0; y < _side; y++)
        for (var x = 0; x < _side; x++)
          if (!taken.contains(_Cell(x, y))) _Cell(x, y),
    ];

    if (free.isNotEmpty) {
      _tiles.add(
        _GameTile(
          _nextId++,
          _random.nextInt(10) == 0 ? 4 : 2,
          free[_random.nextInt(free.length)],
        ),
      );
    }
  }

  /// Merges the tiles that slid onto each other, and brings a new one.
  void _land() {
    if (_landing == null) {
      return;
    }

    _landing?.cancel();
    _landing = null;

    for (final tile in _tiles) {
      final into = tile.mergedInto;

      if (into != null) {
        into.value *= 2;
        _score += into.value;
      }
    }

    _tiles.removeWhere((tile) => tile.mergedInto != null);
    _spawn();
  }

  void _move(_Cell way) {
    setState(() {
      _land();
      var moved = false;
      final ordered = [..._tiles]
        ..sort((a, b) {
          // The closest to the edge they slide to come first.
          return (b.cell.x * way.x + b.cell.y * way.y).compareTo(
            a.cell.x * way.x + a.cell.y * way.y,
          );
        });
      final placed = <_Cell, _GameTile>{};
      final merged = <_GameTile>{};

      for (final tile in ordered) {
        var cell = tile.cell;

        while (true) {
          final next = cell + way;
          final other = placed[next];

          if (next.x < 0 || next.x >= _side || next.y < 0 || next.y >= _side) {
            break;
          }

          if (other != null) {
            if (other.value == tile.value && merged.add(other)) {
              tile.mergedInto = other;
              cell = next;
            }

            break;
          }

          cell = next;
        }

        moved |= cell != tile.cell;
        tile.cell = cell;

        if (tile.mergedInto == null) {
          placed[cell] = tile;
        }
      }

      if (moved) {
        _landing = DemoTimer(_slide, () => setState(_land));
      }
    });
  }

  void _onPanUpdate(DragUpdateDetails details) {
    final dragged = _dragged;

    if (dragged == null) {
      return;
    }

    final total = dragged + details.delta;

    if (total.distance < 24) {
      _dragged = total;
      return;
    }

    _dragged = null;
    _move(
      total.dx.abs() > total.dy.abs()
          ? _Cell(total.dx.sign.toInt(), 0)
          : _Cell(0, total.dy.sign.toInt()),
    );
  }

  @override
  Widget build(BuildContext context) {
    return DemoScaffold(
      title: '2048',
      hint: 'Swipe, or use the arrow keys. Equal tiles add up.',
      onReset: () => setState(_start),
      body: CallbackShortcuts(
        bindings: {
          const SingleActivator(LogicalKeyboardKey.arrowLeft): () =>
              _move(const _Cell(-1, 0)),
          const SingleActivator(LogicalKeyboardKey.arrowRight): () =>
              _move(const _Cell(1, 0)),
          const SingleActivator(LogicalKeyboardKey.arrowUp): () =>
              _move(const _Cell(0, -1)),
          const SingleActivator(LogicalKeyboardKey.arrowDown): () =>
              _move(const _Cell(0, 1)),
        },
        child: Focus(
          autofocus: true,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onPanStart: (_) => _dragged = Offset.zero,
            onPanUpdate: _onPanUpdate,
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Score $_score',
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                    const SizedBox(height: 16),
                    Flexible(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 420),
                        child: AspectRatio(
                          aspectRatio: 1,
                          child: _GameBoard(
                            side: _side,
                            slide: _slide,
                            tiles: _tiles,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _GameBoard extends StatelessWidget {
  const _GameBoard({
    required this.side,
    required this.slide,
    required this.tiles,
  });

  static const double _gap = 10;

  final int side;
  final Duration slide;
  final List<_GameTile> tiles;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    // Those that merge go below the others.
    final ordered = [
      ...tiles.where((tile) => tile.mergedInto != null),
      ...tiles.where((tile) => tile.mergedInto == null),
    ];

    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(20),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final step = (constraints.maxWidth - _gap) / side;

          Rect placeOf(_Cell cell) => Rect.fromLTWH(
            _gap + cell.x * step,
            _gap + cell.y * step,
            step - _gap,
            step - _gap,
          );

          return Stack(
            children: [
              for (var index = 0; index < side * side; index++)
                Positioned.fromRect(
                  rect: placeOf(_Cell(index % side, index ~/ side)),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: colors.surface.withValues(alpha: 0.6),
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              for (final tile in ordered)
                Positioned.fromRect(
                  key: ValueKey(tile.id),
                  rect: placeOf(tile.cell),
                  child: Motion(
                    spec: MotionSpec.curve(
                      duration: slide,
                      curve: Curves.easeOut,
                    ),
                    child: _TileFace(value: tile.value),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

/// Grows out of nothing at first, then pops each time its value changes.
class _TileFace extends StatefulWidget {
  const _TileFace({required this.value});

  final int value;

  @override
  State<_TileFace> createState() => _TileFaceState();
}

class _TileFaceState extends State<_TileFace>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 180),
  )..forward();

  late Animation<double> _scale = _controller.drive(
    Tween(begin: 0.0, end: 1.0).chain(CurveTween(curve: Curves.easeOutBack)),
  );

  @override
  void didUpdateWidget(_TileFace oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (oldWidget.value != widget.value) {
      _scale = _controller.drive(
        TweenSequence([
          TweenSequenceItem(
            tween: Tween(
              begin: 1.0,
              end: 1.2,
            ).chain(CurveTween(curve: Curves.easeOut)),
            weight: 40,
          ),
          TweenSequenceItem(
            tween: Tween(
              begin: 1.2,
              end: 1.0,
            ).chain(CurveTween(curve: Curves.easeInOut)),
            weight: 60,
          ),
        ]),
      );
      _controller.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // From yellow to red, then purple.
    final rank = log(widget.value) / ln2;
    final hue = (50 - (rank - 1) * 14) % 360;

    return ScaleTransition(
      scale: _scale,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 90),
        decoration: BoxDecoration(
          color: HSLColor.fromAHSL(1, hue, 0.85, 0.6).toColor(),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              '${widget.value}',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 34,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
