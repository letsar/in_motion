import 'package:in_motion/in_motion.dart';
import 'package:material_ui/material_ui.dart';

import 'palette.dart';

/// The size of the banner, in logical pixels.
const Size bannerSize = Size(1200, 420);

/// Where a tile is, in cells of the board.
typedef Cells = ({int column, int row, int columns, int rows});

/// The place of each tile, in their order.
enum BannerLayout {
  grid([
    (column: 0, row: 0, columns: 2, rows: 2),
    (column: 2, row: 0, columns: 2, rows: 2),
    (column: 4, row: 0, columns: 2, rows: 2),
    (column: 6, row: 0, columns: 2, rows: 2),
    (column: 0, row: 2, columns: 2, rows: 2),
    (column: 2, row: 2, columns: 2, rows: 2),
    (column: 4, row: 2, columns: 2, rows: 2),
    (column: 6, row: 2, columns: 2, rows: 2),
  ]),
  mosaic([
    (column: 0, row: 0, columns: 3, rows: 4),
    (column: 3, row: 0, columns: 3, rows: 2),
    (column: 6, row: 0, columns: 2, rows: 2),
    (column: 3, row: 2, columns: 2, rows: 2),
    (column: 5, row: 2, columns: 3, rows: 1),
    (column: 5, row: 3, columns: 1, rows: 1),
    (column: 6, row: 3, columns: 1, rows: 1),
    (column: 7, row: 3, columns: 1, rows: 1),
  ]),
  lists([
    (column: 0, row: 0, columns: 4, rows: 1),
    (column: 0, row: 1, columns: 4, rows: 1),
    (column: 0, row: 2, columns: 4, rows: 1),
    (column: 0, row: 3, columns: 4, rows: 1),
    (column: 4, row: 0, columns: 4, rows: 1),
    (column: 4, row: 1, columns: 4, rows: 1),
    (column: 4, row: 2, columns: 4, rows: 1),
    (column: 4, row: 3, columns: 4, rows: 1),
  ]);

  const BannerLayout(this.places);

  final List<Cells> places;
}

/// What the board shows at a given time.
typedef Board = ({BannerLayout layout, List<int> ids});

/// The banner of the README, in the style of the other packages.
class PackageBanner extends StatelessWidget {
  const PackageBanner({super.key, required this.board});

  final ValueNotifier<Board> board;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      home: Material(
        color: Palette.night,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(56, 36, 48, 36),
          child: Row(
            children: [
              const SizedBox(width: 464, child: _Title()),
              Expanded(
                child: DecoratedBox(
                  decoration: Palette.board,
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: ValueListenableBuilder(
                      valueListenable: board,
                      builder: (context, value, _) => _Tiles(board: value),
                    ),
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

class _Title extends StatelessWidget {
  const _Title();

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'in_motion',
          style: TextStyle(
            color: Colors.white,
            fontSize: 56,
            fontWeight: FontWeight.w900,
            height: 1.1,
          ),
        ),
        Container(
          width: 56,
          height: 6,
          margin: const EdgeInsets.only(top: 16, bottom: 18),
          color: Palette.yellow,
        ),
        const Padding(
          padding: EdgeInsets.only(right: 40),
          child: Text(
            'Change the layout. Your widgets travel to their new place.',
            style: TextStyle(
              color: Color(0xFFD0DADD),
              fontSize: 25,
              height: 1.25,
            ),
          ),
        ),
      ],
    );
  }
}

class _Tiles extends StatelessWidget {
  const _Tiles({required this.board});

  static const double _gap = 12;

  final Board board;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = (constraints.maxWidth + _gap) / 8;
        final height = (constraints.maxHeight + _gap) / 4;

        return Stack(
          clipBehavior: Clip.none,
          children: [
            for (final (index, id) in board.ids.indexed)
              if (board.layout.places[index] case final place)
                Positioned(
                  key: ValueKey(id),
                  left: place.column * width,
                  top: place.row * height,
                  width: place.columns * width - _gap,
                  height: place.rows * height - _gap,
                  child: Motion(
                    spec: const MotionSpec.spring(bounce: 0.2),
                    resize: MotionResize.reflow,
                    child: _Tile(id: id),
                  ),
                ),
          ],
        );
      },
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({required this.id});

  static const _looks = [
    (Palette.teal, Icons.music_note),
    (Palette.orange, Icons.photo_camera),
    (Palette.blue, Icons.flight),
    (Palette.red, Icons.favorite),
    (Palette.yellow, Icons.palette),
    (Palette.red, Icons.coffee),
    (Palette.teal, Icons.sailing),
    (Palette.orange, Icons.forest),
  ];

  final int id;

  @override
  Widget build(BuildContext context) {
    final (color, icon) = _looks[id];

    return DecoratedBox(
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Center(child: Icon(icon, color: Colors.white, size: 34)),
    );
  }
}
