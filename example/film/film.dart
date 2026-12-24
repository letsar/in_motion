import 'package:in_motion/in_motion.dart';
import 'package:material_ui/material_ui.dart';

import 'palette.dart';

/// The size of the film, in logical pixels.
const Size filmSize = Size(480, 600);

/// Where the board is: the caption is below it.
const Rect _board = Rect.fromLTRB(12, 12, 468, 486);

typedef _Card = ({String letter, String title, String note, IconData icon});

const List<_Card> _cards = [
  (letter: 'i', title: 'Melody', note: '3:42', icon: Icons.music_note),
  (letter: 'n', title: 'Portrait', note: '12 shots', icon: Icons.photo_camera),
  (letter: '_', title: 'Palette', note: '8 colours', icon: Icons.palette),
  (letter: 'm', title: 'Journey', note: '2 tickets', icon: Icons.flight),
  (letter: 'o', title: 'Coffee', note: 'Still hot', icon: Icons.coffee),
  (letter: 't', title: 'Night', note: 'Clear sky', icon: Icons.dark_mode),
  (letter: 'i', title: 'Favourite', note: 'Forever', icon: Icons.favorite),
  (letter: 'o', title: 'Ocean', note: '21°', icon: Icons.sailing),
  (letter: 'n', title: 'Forest', note: '7 km', icon: Icons.forest),
];

/// How the cards are laid out.
enum FilmStage { pile, grid, list, shop, logo }

/// The finger shown on the film: where it is, and whether it touches.
typedef Finger = ({Offset position, bool isDown, bool isVisible});

/// One set of cards, that goes through everything `in_motion` does. Each card
/// is the same `Motion` from the first image to the last.
class Film extends StatelessWidget {
  const Film({
    super.key,
    required this.stage,
    required this.caption,
    required this.finger,
    required this.scene,
  });

  final ValueNotifier<FilmStage> stage;
  final ValueNotifier<String> caption;
  final ValueNotifier<Finger> finger;
  final GlobalKey<FilmSceneState> scene;

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Stack(
        fit: StackFit.expand,
        children: [
          MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: ThemeData.dark(),
            home: FilmScene(key: scene, stage: stage),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 34,
            child: ValueListenableBuilder(
              valueListenable: caption,
              builder: (context, text, _) => _Caption(text: text),
            ),
          ),
          ValueListenableBuilder(
            valueListenable: finger,
            builder: (context, finger, _) => _FingerMark(finger: finger),
          ),
        ],
      ),
    );
  }
}

class FilmScene extends StatefulWidget {
  const FilmScene({super.key, required this.stage});

  final ValueNotifier<FilmStage> stage;

  @override
  State<FilmScene> createState() => FilmSceneState();
}

class FilmSceneState extends State<FilmScene> {
  List<int> order = [for (var id = 0; id < _cards.length; id++) id];
  final List<int> _bag = [];

  void arrange(List<int> ids) => setState(() => order = ids);

  void emptyBag() => setState(() {
    order = [for (var id = 0; id < _cards.length; id++) id];
    _bag.clear();
  });

  void _onTap(int id) {
    switch (widget.stage.value) {
      case FilmStage.grid:
        Navigator.of(context).push(
          PageRouteBuilder<void>(
            transitionDuration: const Duration(milliseconds: 550),
            reverseTransitionDuration: const Duration(milliseconds: 450),
            pageBuilder: (context, _, _) => _CardPage(id: id),
            transitionsBuilder: (context, animation, _, child) =>
                FadeTransition(opacity: animation, child: child),
          ),
        );
      case FilmStage.shop:
        setState(() {
          order = [...order]..remove(id);
          _bag.add(id);
        });
      case FilmStage.pile || FilmStage.list || FilmStage.logo:
    }
  }

  /// The place of each card, from the lowest to the topmost.
  Map<int, Rect> _places(FilmStage stage) {
    const middle = 240.0;

    return {
      for (final (index, id) in order.indexed)
        id: switch (stage) {
          FilmStage.pile => Rect.fromCenter(
            center: Offset(middle, 256 - index * 3),
            width: 130,
            height: 130,
          ),
          FilmStage.grid => Rect.fromLTWH(
            31 + index % 3 * 144,
            44 + index ~/ 3 * 144,
            130,
            130,
          ),
          FilmStage.list => Rect.fromLTWH(50, 40 + index * 49, 380, 43),
          FilmStage.shop => Rect.fromLTWH(
            66 + index % 3 * 120,
            30 + index ~/ 3 * 120,
            108,
            108,
          ),
          FilmStage.logo => Rect.fromLTWH(26 + id * 48, 190, 44, 66),
        },
      for (final (index, id) in _bag.indexed)
        id: Rect.fromLTWH(78 + index * 5, 410 - index * 2, 52, 52),
    };
  }

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Palette.night,
      child: MotionReorder<int>(
        onMove: (id, target) =>
            setState(() => MotionReorder.move(order, id, target)),
        child: ValueListenableBuilder(
          valueListenable: widget.stage,
          builder: (context, stage, _) => Stack(
            fit: StackFit.expand,
            children: [
              Positioned.fromRect(
                rect: _board,
                child: const DecoratedBox(decoration: Palette.board),
              ),
              Positioned(
                left: 66,
                top: 400,
                width: 348,
                height: 72,
                child: AnimatedOpacity(
                  duration: const Duration(milliseconds: 300),
                  opacity: stage == FilmStage.shop ? 1 : 0,
                  child: _Bag(count: _bag.length),
                ),
              ),
              for (final MapEntry(key: id, value: place) in _places(
                stage,
              ).entries)
                Positioned.fromRect(
                  key: ValueKey(id),
                  rect: place,
                  child: Motion(
                    tag: 'card-$id',
                    resize: MotionResize.reflow,
                    borderRadius: BorderRadius.circular(_radiusOf(stage)),
                    path: stage == FilmStage.shop && _bag.contains(id)
                        ? const MotionPath.arc(bend: -0.25)
                        : null,
                    spec: MotionSpec.spring(
                      // One after the other, rather than as a block.
                      duration: Duration(milliseconds: 480 + id * 35),
                      bounce: 0.18,
                    ),
                    child: MotionDragHandle(
                      id: id,
                      child: GestureDetector(
                        onTap: () => _onTap(id),
                        child: _CardFace(
                          id: id,
                          radius: _radiusOf(stage),
                          isRow: stage == FilmStage.list,
                          isLetter: stage == FilmStage.logo,
                        ),
                      ),
                    ),
                  ),
                ),
              Positioned(
                left: 0,
                right: 0,
                top: 300,
                child: AnimatedOpacity(
                  duration: const Duration(milliseconds: 500),
                  opacity: stage == FilmStage.logo ? 1 : 0,
                  child: const _Code(),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  static double _radiusOf(FilmStage stage) {
    return switch (stage) {
      FilmStage.pile || FilmStage.grid => 14,
      FilmStage.shop => 12,
      FilmStage.list || FilmStage.logo => 10,
    };
  }
}

/// What a card shows, whatever its size: an icon, a row or a letter.
class _CardFace extends StatelessWidget {
  const _CardFace({
    required this.id,
    this.radius = 0,
    this.isRow = false,
    this.isLetter = false,
  });

  static const _duration = Duration(milliseconds: 350);

  final int id;
  final double radius;
  final bool isRow;
  final bool isLetter;

  static const _colors = [
    ...[Palette.teal, Palette.orange, Palette.yellow],
    ...[Palette.blue, Palette.red, Palette.blue],
    ...[Palette.red, Palette.teal, Palette.orange],
  ];

  @override
  Widget build(BuildContext context) {
    final card = _cards[id];
    final color = _colors[id];
    // White cannot be read on the light ones.
    final ink = switch (color) {
      Palette.yellow || Palette.orange => Palette.night,
      _ => Colors.white,
    };

    return AnimatedContainer(
      duration: _duration,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        color: color,
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final side = constraints.biggest.shortestSide;

          return Stack(
            fit: StackFit.expand,
            children: [
              AnimatedOpacity(
                duration: _duration,
                opacity: isLetter ? 0 : 1,
                child: AnimatedAlign(
                  duration: _duration,
                  curve: Curves.easeInOut,
                  alignment: isRow
                      ? const Alignment(-0.93, 0)
                      : Alignment.center,
                  child: Icon(
                    card.icon,
                    color: Colors.white,
                    size: side * (isRow ? 0.6 : 0.46),
                  ),
                ),
              ),
              AnimatedOpacity(
                duration: _duration,
                opacity: isRow ? 1 : 0,
                child: Padding(
                  padding: const EdgeInsets.only(left: 52, right: 16),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          card.title,
                          maxLines: 1,
                          softWrap: false,
                          overflow: TextOverflow.clip,
                          style: TextStyle(
                            color: ink,
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      Expanded(
                        child: Text(
                          card.note,
                          textAlign: TextAlign.end,
                          maxLines: 1,
                          softWrap: false,
                          overflow: TextOverflow.clip,
                          style: TextStyle(color: ink.withValues(alpha: 0.75)),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              AnimatedOpacity(
                duration: _duration,
                opacity: isLetter ? 1 : 0,
                child: Center(
                  child: Text(
                    card.letter,
                    softWrap: false,
                    overflow: TextOverflow.visible,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 40,
                      height: 1,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// A page about one card, which is pulled down to go back.
class _CardPage extends StatelessWidget {
  const _CardPage({required this.id});

  final int id;

  @override
  Widget build(BuildContext context) {
    final card = _cards[id];

    return Material(
      color: Palette.night,
      child: Stack(
        children: [
          Positioned.fromRect(
            rect: _board,
            child: const DecoratedBox(decoration: Palette.board),
          ),
          Positioned(
            left: 28,
            top: 28,
            width: 424,
            height: 270,
            child: Motion(
              tag: 'card-$id',
              resize: MotionResize.reflow,
              borderRadius: BorderRadius.circular(14),
              spec: const MotionSpec.spring(
                duration: Duration(milliseconds: 520),
                bounce: 0.12,
              ),
              child: MotionDismissHandle(child: _CardFace(id: id, radius: 14)),
            ),
          ),
          Positioned(
            left: 32,
            top: 322,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 12,
              children: [
                Text(
                  card.title,
                  style: const TextStyle(
                    color: Palette.night,
                    fontSize: 34,
                    height: 1.1,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                for (final width in const [400.0, 370.0, 240.0])
                  Container(
                    width: width,
                    height: 12,
                    decoration: BoxDecoration(
                      color: Palette.night.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(6),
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

class _Bag extends StatelessWidget {
  const _Bag({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Palette.night.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Palette.night.withValues(alpha: 0.2)),
      ),
      child: Row(
        children: [
          const SizedBox(width: 20),
          Icon(
            Icons.shopping_bag_outlined,
            color: Palette.night.withValues(alpha: 0.4),
          ),
          const Spacer(),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 200),
            transitionBuilder: (child, animation) =>
                ScaleTransition(scale: animation, child: child),
            child: Text(
              '$count',
              key: ValueKey(count),
              style: const TextStyle(
                color: Palette.night,
                fontSize: 28,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
          const SizedBox(width: 24),
        ],
      ),
    );
  }
}

class _Code extends StatelessWidget {
  const _Code();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
        decoration: BoxDecoration(
          color: Palette.night,
          borderRadius: BorderRadius.circular(12),
        ),
        child: const Text.rich(
          TextSpan(
            style: TextStyle(
              fontFamily: 'Mono',
              fontSize: 18,
              color: Colors.white,
            ),
            children: [
              TextSpan(
                text: 'Motion',
                style: TextStyle(color: Palette.yellow),
              ),
              TextSpan(text: '(child: '),
              TextSpan(
                text: 'YourWidget',
                style: TextStyle(color: Palette.orange),
              ),
              TextSpan(text: '())'),
            ],
          ),
        ),
      ),
    );
  }
}

class _Caption extends StatelessWidget {
  const _Caption({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 450),
      // One is gone before the next one comes.
      switchInCurve: const Interval(0.5, 1),
      switchOutCurve: const Interval(0.5, 1),
      transitionBuilder: (child, animation) => FadeTransition(
        opacity: animation,
        child: SlideTransition(
          position: animation.drive(
            Tween(begin: const Offset(0, 0.4), end: Offset.zero),
          ),
          child: child,
        ),
      ),
      child: Text(
        text,
        key: ValueKey(text),
        textAlign: TextAlign.center,
        style: const TextStyle(
          fontFamily: 'Roboto',
          color: Colors.white,
          fontSize: 28,
          fontWeight: FontWeight.w900,
        ),
      ),
    );
  }
}

class _FingerMark extends StatelessWidget {
  const _FingerMark({required this.finger});

  final Finger finger;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Stack(
        children: [
          Positioned.fromRect(
            rect: Rect.fromCircle(center: finger.position, radius: 24),
            child: AnimatedOpacity(
              duration: const Duration(milliseconds: 200),
              opacity: finger.isVisible ? 1 : 0,
              child: AnimatedScale(
                duration: const Duration(milliseconds: 120),
                scale: finger.isDown ? 0.75 : 1,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 120),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.white.withValues(
                      alpha: finger.isDown ? 0.9 : 0.5,
                    ),
                    border: Border.all(color: Palette.night, width: 3),
                    boxShadow: const [
                      BoxShadow(color: Colors.black38, blurRadius: 12),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
