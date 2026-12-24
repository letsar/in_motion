import 'dart:math' as math;

import 'package:in_motion/in_motion.dart';
import 'package:material_ui/material_ui.dart';

import '../widgets/color_mix.dart';
import '../widgets/demo_scaffold.dart';
import '../widgets/slow_motion.dart';

/// A video call whose participants share the room there is, however many they
/// are, and whoever is put forward.
class CallPage extends StatefulWidget {
  const CallPage({super.key});

  @override
  State<CallPage> createState() => _CallPageState();
}

class _CallPageState extends State<CallPage> {
  static const int _max = 12;

  List<int> _people = [0, 1, 2];
  int _nextId = 3;
  int? _forward;
  int? _speaker;
  final math.Random _random = math.Random(1);
  late final DemoTimer _talk;

  @override
  void initState() {
    super.initState();
    _talk = DemoTimer.periodic(const Duration(milliseconds: 1500), (_) {
      if (_people.isNotEmpty) {
        setState(() => _speaker = _people[_random.nextInt(_people.length)]);
      }
    });
  }

  @override
  void dispose() {
    _talk.cancel();
    super.dispose();
  }

  void _join() => setState(() => _people = [..._people, _nextId++]);

  void _leave(int id) {
    setState(() {
      _people = [..._people]..remove(id);

      if (_forward == id) {
        _forward = null;
      }
    });
  }

  void _toggle(int id) {
    setState(() => _forward = _forward == id ? null : id);
  }

  @override
  Widget build(BuildContext context) {
    return DemoScaffold(
      title: 'Video call',
      hint: 'Tap someone to put them forward. Let people in and out.',
      onReset: () => setState(() {
        _people = [0, 1, 2];
        _nextId = 3;
        _forward = null;
      }),
      body: ColoredBox(
        color: const Color(0xFF15171C),
        child: SafeArea(
          top: false,
          child: Column(
            children: [
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(8),
                  child: _Room(
                    people: _people,
                    forward: _forward,
                    speaker: _speaker,
                    onTap: _toggle,
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  spacing: 20,
                  children: [
                    IconButton.filled(
                      tooltip: 'Let someone in',
                      icon: const Icon(Icons.person_add),
                      onPressed: _people.length < _max ? _join : null,
                    ),
                    IconButton.filled(
                      tooltip: 'Let someone out',
                      style: IconButton.styleFrom(
                        backgroundColor: Colors.redAccent,
                      ),
                      icon: const Icon(Icons.call_end),
                      onPressed: _people.isEmpty
                          ? null
                          : () => _leave(
                              _people[_random.nextInt(_people.length)],
                            ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Room extends StatelessWidget {
  const _Room({
    required this.people,
    required this.forward,
    required this.speaker,
    required this.onTap,
  });

  static const double _gap = 8;

  final List<int> people;
  final int? forward;
  final int? speaker;
  final ValueChanged<int> onTap;

  /// Shares [room] between [count] people, in the number of columns that makes
  /// the smallest side of each as long as can be. The last row is filled.
  static List<Rect> _share(Rect room, int count) {
    var best = 1;
    var longest = 0.0;

    for (var columns = 1; columns <= count; columns++) {
      final rows = (count / columns).ceil();
      final side = math.min(room.width / columns, room.height / rows);

      if (side > longest) {
        longest = side;
        best = columns;
      }
    }

    final rows = (count / best).ceil();
    final height = room.height / rows;

    return [
      for (var index = 0; index < count; index++)
        () {
          final row = index ~/ best;
          final inRow = math.min(best, count - row * best);
          final width = room.width / inRow;

          return Rect.fromLTWH(
            room.left + index % best * width,
            room.top + row * height,
            width,
            height,
          );
        }(),
    ];
  }

  /// The place of each of the [people], in their order.
  List<Rect> _places(Size size) {
    final room = Offset.zero & size;
    final forward = this.forward;

    if (forward == null || people.length < 2) {
      return _share(room, people.length);
    }

    final others = [
      for (final id in people)
        if (id != forward) id,
    ];
    // One row of the others, or two when they are many.
    final rows = others.length > 5 ? 2 : 1;
    final strip = math.min(size.height * 0.4, rows * 100.0);
    final columns = (others.length / rows).ceil();
    final width = math.min(size.width / columns, 120.0);

    Rect inStrip(int index) {
      return Rect.fromLTWH(
        index % columns * width,
        size.height - strip + index ~/ columns * strip / rows,
        width,
        strip / rows,
      );
    }

    return [
      for (final id in people)
        id == forward
            ? Rect.fromLTWH(0, 0, size.width, size.height - strip)
            : inStrip(others.indexOf(id)),
    ];
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final places = _places(constraints.biggest);

        return MotionPresence(
          builder: (context, children) => Stack(
            fit: StackFit.expand,
            children: [
              for (final (index, child) in children.indexed)
                Positioned.fromRect(
                  key: ValueKey(people[index]),
                  rect: places[index].deflate(_gap / 2),
                  child: child,
                ),
            ],
          ),
          children: [
            for (final id in people)
              Motion(
                key: ValueKey(id),
                resize: MotionResize.reflow,
                borderRadius: BorderRadius.circular(16),
                child: GestureDetector(
                  onTap: () => onTap(id),
                  child: _Video(id: id, speaking: id == speaker),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _Video extends StatelessWidget {
  const _Video({required this.id, required this.speaking});

  static const List<(String, String)> _faces = [
    ('🦊', 'Ada'),
    ('🐧', 'Linus'),
    ('🦉', 'Grace'),
    ('🐻', 'Alan'),
    ('🐱', 'Joan'),
    ('🐸', 'Ken'),
    ('🐼', 'Mary'),
    ('🦁', 'Dennis'),
    ('🐨', 'Edsger'),
    ('🐯', 'Hedy'),
    ('🐰', 'Radia'),
    ('🐮', 'Tim'),
  ];

  final int id;
  final bool speaking;

  @override
  Widget build(BuildContext context) {
    final (emoji, name) = _faces[id % _faces.length];
    final color = DemoTile.colorOf(id * 5 + 4);

    return AnimatedContainer(
      duration: const Duration(milliseconds: 250),
      foregroundDecoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          width: 3,
          color: speaking ? Colors.greenAccent : Colors.transparent,
        ),
      ),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [color.mix(Colors.black, 0.25), color.mix(Colors.black, 0.6)],
        ),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          FractionallySizedBox(
            widthFactor: 0.5,
            heightFactor: 0.5,
            child: FittedBox(child: Text(emoji)),
          ),
          Positioned(
            left: 10,
            right: 10,
            bottom: 8,
            child: Text(
              name,
              maxLines: 1,
              style: const TextStyle(color: Colors.white, fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }
}
