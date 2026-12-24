import 'package:in_motion/in_motion.dart';
import 'package:material_ui/material_ui.dart';

/// The size of the picture, in logical pixels.
const Size comparisonSize = Size(800, 466);

/// What both sides show at a given time.
typedef Arrangement = ({List<int> ids, int columns, int? large});

/// The same page twice, with and without `Motion`: the code shown is the one
/// that runs.
class Comparison extends StatelessWidget {
  const Comparison({super.key, required this.arrangement});

  final ValueNotifier<Arrangement> arrangement;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark(),
      home: Material(
        color: const Color(0xFF0E1020),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: ValueListenableBuilder(
            valueListenable: arrangement,
            builder: (context, value, _) => Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 20,
              children: [
                for (final isMoving in [false, true])
                  Expanded(
                    child: _Side(arrangement: value, isMoving: isMoving),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Side extends StatelessWidget {
  const _Side({required this.arrangement, required this.isMoving});

  final Arrangement arrangement;
  final bool isMoving;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          isMoving ? 'With in_motion' : 'Without',
          style: TextStyle(
            color: isMoving ? const Color(0xFF7EE0C6) : Colors.white54,
            fontSize: 20,
            fontWeight: FontWeight.w900,
          ),
        ),
        const SizedBox(height: 10),
        _Code(isMoving: isMoving),
        const SizedBox(height: 16),
        Expanded(
          child: _Tiles(arrangement: arrangement, isMoving: isMoving),
        ),
      ],
    );
  }
}

class _Code extends StatelessWidget {
  const _Code({required this.isMoving});

  static const _added = TextStyle(
    color: Color(0xFF7EE0C6),
    backgroundColor: Color(0x3326A17B),
  );

  final bool isMoving;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 152,
      alignment: Alignment.centerLeft,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        color: Colors.black38,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white12),
      ),
      child: Text.rich(
        TextSpan(
          style: const TextStyle(
            fontFamily: 'Mono',
            fontSize: 15,
            height: 1.4,
            color: Colors.white70,
          ),
          children: [
            const TextSpan(text: 'for (final id in ids)\n'),
            if (isMoving) ...const [
              TextSpan(text: '  '),
              TextSpan(text: 'Motion(', style: _added),
              TextSpan(text: '\n    key: ValueKey(id),\n    '),
              TextSpan(text: 'resize: MotionResize.reflow,', style: _added),
              TextSpan(text: '\n    '),
              TextSpan(text: 'child: ', style: _added),
              TextSpan(text: 'Tile(id),\n  '),
              TextSpan(text: ')', style: _added),
            ] else
              const TextSpan(
                text: '  Tile(\n    id,\n    key: ValueKey(id),\n  )',
              ),
          ],
        ),
      ),
    );
  }
}

class _Tiles extends StatelessWidget {
  const _Tiles({required this.arrangement, required this.isMoving});

  static const double _gap = 10;

  final Arrangement arrangement;
  final bool isMoving;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final (:ids, :columns, :large) = arrangement;
        final width = (constraints.maxWidth + _gap) / columns - _gap;

        return Wrap(
          spacing: _gap,
          runSpacing: _gap,
          children: [
            for (final id in ids)
              if (isMoving)
                Motion(
                  key: ValueKey(id),
                  resize: MotionResize.reflow,
                  child: _Tile(
                    id: id,
                    width: id == large ? width * 2 + _gap : width,
                  ),
                )
              else
                _Tile(
                  key: ValueKey(id),
                  id: id,
                  width: id == large ? width * 2 + _gap : width,
                ),
          ],
        );
      },
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({super.key, required this.id, required this.width});

  static const List<double> _hues = [348, 18, 36, 140, 176, 205, 232, 280];

  final int id;
  final double width;

  @override
  Widget build(BuildContext context) {
    return Container(
      // A hair less: rounding must not send the last one to the next line.
      width: width - 0.01,
      height: 66,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: HSLColor.fromAHSL(1, _hues[id], 0.75, 0.54).toColor(),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Text(
        '${id + 1}',
        style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900),
      ),
    );
  }
}
