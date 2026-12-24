import 'dart:math' as math;

import 'package:in_motion/in_motion.dart';
import 'package:material_ui/material_ui.dart';

import '../widgets/color_mix.dart';
import '../widgets/demo_scaffold.dart';
import '../widgets/slow_motion.dart';

/// Where a dot goes in a square from -1 to 1, and how big it is.
typedef _Place = ({double x, double y, double scale});

enum _Formation {
  grid('Grid', Icons.grid_view),
  sphere('Sphere', Icons.public),
  heart('Heart', Icons.favorite),
  galaxy('Galaxy', Icons.cyclone),
  flower('Flower', Icons.local_florist),
  wave('Wave', Icons.waves);

  const _Formation(this.label, this.icon);

  final String label;
  final IconData icon;

  _Formation get next => values[(index + 1) % values.length];

  _Place place(int index, int count) {
    final progress = index / count;

    switch (this) {
      case grid:
        final columns = math.sqrt(count).ceil();
        final rows = (count / columns).ceil();

        return (
          x: ((index % columns) + 0.5) / columns * 2 - 1,
          y: ((index ~/ columns) + 0.5) / rows * 2 - 1,
          scale: 1,
        );
      case sphere:
        // Points spread evenly on a ball, that is then tilted.
        final height = 1 - 2 * (index + 0.5) / count;
        final radius = math.sqrt(1 - height * height);
        final angle = index * _goldenAngle;
        final depth = math.sin(angle) * radius;
        const tilt = 0.45;

        return (
          x: math.cos(angle) * radius,
          y: height * math.cos(tilt) + depth * math.sin(tilt),
          scale:
              0.85 + 0.45 * (depth * math.cos(tilt) - height * math.sin(tilt)),
        );
      case heart:
        // Three outlines, one in the other.
        final (size, angle) = switch (progress) {
          < 0.5 => (1.0, progress / 0.5),
          < 0.82 => (0.66, (progress - 0.5) / 0.32),
          _ => (0.33, (progress - 0.82) / 0.18),
        };
        final turn = angle * 2 * math.pi;

        return (
          x: size * math.pow(math.sin(turn), 3).toDouble() * 0.95,
          y:
              -size *
              (13 * math.cos(turn) -
                  5 * math.cos(2 * turn) -
                  2 * math.cos(3 * turn) -
                  math.cos(4 * turn)) /
              17,
          scale: 1,
        );
      case galaxy:
        final arm = index % 3;
        final radius = 0.08 + 0.92 * progress;
        final angle = arm * 2 * math.pi / 3 + radius * 4.5;

        return (
          x: math.cos(angle) * radius,
          y: math.sin(angle) * radius,
          scale: 1.5 - radius,
        );
      case flower:
        final radius = math.sqrt(progress);
        final angle = index * _goldenAngle;

        return (
          x: math.cos(angle) * radius,
          y: math.sin(angle) * radius,
          scale: 0.6 + 0.6 * radius,
        );
      case wave:
        const rows = 5;
        final column = (index ~/ rows) / (count / rows - 1);
        final row = (index % rows) / (rows - 1) - 0.5;

        return (
          x: column * 2 - 1,
          y: math.sin(column * 2 * math.pi) * 0.45 + row * 0.8,
          scale: 0.9 + 0.4 * math.cos(column * 2 * math.pi),
        );
    }
  }

  static final double _goldenAngle = math.pi * (3 - math.sqrt(5));
}

/// Many dots that take one shape after another. The page only says where each
/// dot belongs: a shape can be changed before the last one is complete.
class FormationsPage extends StatefulWidget {
  const FormationsPage({super.key, this.initialCount = 100});

  final int initialCount;

  @override
  State<FormationsPage> createState() => _FormationsPageState();
}

class _FormationsPageState extends State<FormationsPage> {
  static const List<int> _counts = [100, 200, 400];

  _Formation _formation = _Formation.grid;
  late int _count = widget.initialCount;
  DemoTimer? _show;

  @override
  void initState() {
    super.initState();
    _play();
  }

  @override
  void dispose() {
    _show?.cancel();
    super.dispose();
  }

  void _play() {
    _show = DemoTimer.periodic(const Duration(milliseconds: 1800), (_) {
      setState(() => _formation = _formation.next);
    });
  }

  void _pause() {
    _show?.cancel();
    _show = null;
  }

  void _togglePlay() => setState(_show == null ? _play : _pause);

  void _choose(_Formation formation) {
    setState(() {
      _pause();
      _formation = formation;
    });
  }

  @override
  Widget build(BuildContext context) {
    return DemoScaffold(
      title: 'Formations',
      hint:
          'Choose shapes as quickly as you like: '
          'the dots change course on their way.',
      onReset: () => setState(() {
        _formation = _Formation.grid;
        _count = widget.initialCount;
      }),
      actions: [
        TextButton(
          onPressed: () => setState(() {
            _count = _counts[(_counts.indexOf(_count) + 1) % _counts.length];
          }),
          child: Text('$_count dots'),
        ),
        IconButton(
          tooltip: _show == null ? 'Play' : 'Pause',
          icon: Icon(_show == null ? Icons.play_arrow : Icons.pause),
          onPressed: _togglePlay,
        ),
      ],
      body: ColoredBox(
        color: const Color(0xFF16272F),
        child: SafeArea(
          top: false,
          child: Column(
            children: [
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: _Dots(formation: _formation, count: _count),
                ),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  for (final formation in _Formation.values)
                    IconButton(
                      tooltip: formation.label,
                      icon: Icon(formation.icon),
                      color: formation == _formation
                          ? Colors.white
                          : Colors.white38,
                      onPressed: () => _choose(formation),
                    ),
                ],
              ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
  }
}

class _Dots extends StatelessWidget {
  const _Dots({required this.formation, required this.count});

  final _Formation formation;
  final int count;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final center = constraints.biggest.center(Offset.zero);
        final reach = constraints.biggest.shortestSide / 2;
        final size = reach * 1.15 / math.sqrt(count);
        final dots = [
          for (var id = 0; id < count; id++)
            (id: id, place: formation.place(id, count)),
        ];
        // The biggest ones are the closest.
        dots.sort((a, b) {
          final order = a.place.scale.compareTo(b.place.scale);

          return order == 0 ? a.id.compareTo(b.id) : order;
        });

        return Stack(
          clipBehavior: Clip.none,
          children: [
            for (final (:id, :place) in dots)
              Positioned.fromRect(
                key: ValueKey(id),
                rect: Rect.fromCircle(
                  center: center + Offset(place.x, place.y) * reach,
                  radius: size * place.scale / 2,
                ),
                child: Motion(
                  // Some are quicker than others: they do not move as a block.
                  spec: MotionSpec.spring(
                    duration: Duration(milliseconds: 500 + id * 7 % 11 * 50),
                    bounce: 0.2,
                  ),
                  child: _Dot(progress: id / count),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _Dot extends StatelessWidget {
  const _Dot({required this.progress});

  /// There and back: the last dot has nearly the colour of the first one.
  static const _colors = [
    ...[Color(0xFF2A9D8F), Color(0xFFE9C46A), Color(0xFFF4A261)],
    ...[Color(0xFFE76F51), Color(0xFFF4A261), Color(0xFFE9C46A)],
  ];

  /// The place of the dot among all of them, from 0 to 1.
  final double progress;

  @override
  Widget build(BuildContext context) {
    final position = progress * _colors.length;
    final index = position.floor();
    final color = _colors[index % _colors.length].mix(
      _colors[(index + 1) % _colors.length],
      position - index,
    );

    return DecoratedBox(
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(
          center: const Alignment(-0.4, -0.4),
          colors: [color.mix(Colors.white, 0.45), color],
        ),
      ),
    );
  }
}
