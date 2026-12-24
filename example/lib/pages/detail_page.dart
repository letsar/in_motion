import 'package:material_ui/material_ui.dart';
import 'package:in_motion/in_motion.dart';

import '../widgets/demo_scaffold.dart';

/// A tile that opens into a card over the same page, with another content,
/// and closes back into its place: a container transform.
class DetailPage extends StatefulWidget {
  const DetailPage({super.key});

  @override
  State<DetailPage> createState() => _DetailPageState();
}

class _DetailPageState extends State<DetailPage> {
  int? _opened;

  @override
  Widget build(BuildContext context) {
    final opened = _opened;

    return DemoScaffold(
      title: 'Detail in place',
      hint:
          'Tap a tile to open it into a card, tap the card or around it to '
          'close it. Open another one before the first has settled. While '
          'a tile is open, a placeholder keeps its place in the grid.',
      onReset: () => setState(() => _opened = null),
      body: Stack(
        children: [
          GridView.count(
            padding: const EdgeInsets.all(16),
            crossAxisCount: 4,
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            children: [
              for (var id = 0; id < 24; id++)
                // Rounds the tile at rest. In flight it is above all this, and
                // the motion rounds it: corners of its own would be scaled
                // along with it, and let those of the card show.
                ClipRRect(
                  borderRadius: const BorderRadius.all(Radius.circular(16)),
                  child: Motion(
                    tag: 'detail-$id',
                    resize: MotionResize.morph,
                    borderRadius: const BorderRadius.all(Radius.circular(16)),
                    // Shown in the grid while the card shows the tile, and
                    // while the tile flies to the card and back.
                    placeholderBuilder: (context, size, child) {
                      return _TilePlaceholder(id: id);
                    },
                    child: DemoTile(
                      id: id,
                      width: null,
                      height: null,
                      radius: 0,
                      onTap: () => setState(() => _opened = id),
                    ),
                  ),
                ),
            ],
          ),
          Positioned.fill(
            child: IgnorePointer(
              ignoring: opened == null,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => setState(() => _opened = null),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 300),
                  color: Colors.black.withValues(
                    alpha: opened == null ? 0 : 0.4,
                  ),
                ),
              ),
            ),
          ),
          // Keeps the card while the element goes back to its tile: its
          // content fades into the one of the tile on the way.
          Positioned.fill(
            child: MotionPresence.single(
              duration: const Duration(milliseconds: 500),
              transitionBuilder: (context, animation, child) => child,
              child: opened == null
                  ? null
                  : Center(
                      key: ValueKey(opened),
                      child: ClipRRect(
                        borderRadius: const BorderRadius.all(
                          Radius.circular(28),
                        ),
                        child: Motion(
                          tag: 'detail-$opened',
                          resize: MotionResize.morph,
                          borderRadius: const BorderRadius.all(
                            Radius.circular(28),
                          ),
                          child: GestureDetector(
                            onTap: () => setState(() => _opened = null),
                            child: Container(
                              width: 340,
                              height: 300,
                              padding: const EdgeInsets.all(24),
                              color: Theme.of(context).colorScheme.surface,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                spacing: 12,
                                children: [
                                  CircleAvatar(
                                    radius: 28,
                                    backgroundColor: DemoTile.colorOf(opened),
                                    child: Text('$opened'),
                                  ),
                                  Text(
                                    'Tile $opened',
                                    style: Theme.of(context)
                                        .textTheme
                                        .headlineSmall,
                                  ),
                                  const Text(
                                    'A card with its own content. It grew out of the '
                                    'tile: the frame went from one size and corner '
                                    'radius to the other while the two contents faded '
                                    'into one another.',
                                  ),
                                ],
                              ),
                            ),
                          ),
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

/// The outline of a tile that is open elsewhere: a faint copy of its colour,
/// with the mark of an open tile.
class _TilePlaceholder extends StatelessWidget {
  const _TilePlaceholder({required this.id});

  final int id;

  @override
  Widget build(BuildContext context) {
    final color = DemoTile.colorOf(id);

    return DecoratedBox(
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: const BorderRadius.all(Radius.circular(16)),
        border: Border.all(color: color.withValues(alpha: 0.6), width: 2),
      ),
      child: Center(
        child: Icon(Icons.open_in_full, color: color.withValues(alpha: 0.8)),
      ),
    );
  }
}
