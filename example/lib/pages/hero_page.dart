import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:in_motion/in_motion.dart';

import '../widgets/demo_scaffold.dart';

const BorderRadius _tileRadius = BorderRadius.all(Radius.circular(16));

/// The way the element travels, to compare the paths.
enum _Path {
  straight('Straight', MotionPath.straight),
  // Both ends of a tag take the same arc, so that the element goes back the
  // way it came.
  arc('Arc', MotionPath.arc(bend: 0.3)),
  material('Material', MotionPath.materialArc);

  const _Path(this.label, this.path);

  final String label;
  final MotionPath path;
}

/// How long the element takes, to compare the timings.
enum _Timing {
  route('With the page', MotionSpec.route()),
  spring('Spring', MotionSpec.spring(bounce: 0.2)),
  slow(
    'Slow',
    MotionSpec.curve(
      duration: Duration(milliseconds: 1500),
      curve: Curves.easeInOut,
    ),
  );

  const _Timing(this.label, this.spec);

  final String label;
  final MotionSpec spec;
}

/// What the two ends of the tag share: they need the same path to go back
/// the way they came, and both let the element follow a back gesture, which
/// only happens when they agree.
@immutable
class _HeroSettings {
  const _HeroSettings({
    this.path = _Path.arc,
    this.timing = _Timing.route,
    this.shuttle = true,
  });

  final _Path path;
  final _Timing timing;
  final bool shuttle;

  _HeroSettings copyWith({_Path? path, _Timing? timing, bool? shuttle}) {
    return _HeroSettings(
      path: path ?? this.path,
      timing: timing ?? this.timing,
      shuttle: shuttle ?? this.shuttle,
    );
  }
}

/// A tile shared by two routes: it opens into the page that is pushed, and
/// closes back when that page is popped.
class HeroPage extends StatefulWidget {
  const HeroPage({super.key});

  @override
  State<HeroPage> createState() => _HeroPageState();
}

class _HeroPageState extends State<HeroPage> {
  _HeroSettings _settings = const _HeroSettings();

  @override
  Widget build(BuildContext context) {
    final settings = _settings;

    return DemoScaffold(
      title: 'Between routes',
      hint:
          'Tap a tile: it opens into the header of a new page and closes '
          'back when you go back. The two pages only share a tag. Change the '
          'path, the timing and the shuttle above the grid to compare them.',
      onReset: () {
        Navigator.of(context).popUntil((route) => route.isFirst);
        setState(() => _settings = const _HeroSettings());
      },
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
            child: Wrap(
              spacing: 12,
              runSpacing: 12,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                SegmentedButton<_Path>(
                  segments: [
                    for (final path in _Path.values)
                      ButtonSegment(value: path, label: Text(path.label)),
                  ],
                  selected: {settings.path},
                  onSelectionChanged: (selection) {
                    setState(() {
                      _settings = settings.copyWith(path: selection.first);
                    });
                  },
                ),
                SegmentedButton<_Timing>(
                  segments: [
                    for (final timing in _Timing.values)
                      ButtonSegment(value: timing, label: Text(timing.label)),
                  ],
                  selected: {settings.timing},
                  onSelectionChanged: (selection) {
                    setState(() {
                      _settings = settings.copyWith(timing: selection.first);
                    });
                  },
                ),
                FilterChip(
                  label: const Text('Shuttle'),
                  selected: settings.shuttle,
                  onSelected: (selected) {
                    setState(() {
                      _settings = settings.copyWith(shuttle: selected);
                    });
                  },
                ),
              ],
            ),
          ),
          Expanded(
            child: GridView.count(
              padding: const EdgeInsets.all(16),
              crossAxisCount: 4,
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              children: [
                for (var id = 0; id < 24; id++)
                  Motion(
                    tag: 'hero-$id',
                    path: settings.path.path,
                    spec: settings.timing.spec,
                    transitionOnUserGestures: true,
                    resize: MotionResize.morph,
                    borderRadius: _tileRadius,
                    child: GestureDetector(
                      onTap: () {
                        Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (context) {
                              return _HeroDetailPage(
                                id: id,
                                settings: settings,
                              );
                            },
                          ),
                        );
                      },
                      child: _HeroFace(id: id, back: false, radius: 16),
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

class _HeroDetailPage extends StatelessWidget {
  const _HeroDetailPage({required this.id, required this.settings});

  final int id;
  final _HeroSettings settings;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('Tile $id')),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          Motion(
            tag: 'hero-$id',
            path: settings.path.path,
            spec: settings.timing.spec,
            transitionOnUserGestures: true,
            resize: MotionResize.morph,
            borderRadius: const BorderRadius.all(Radius.circular(32)),
            // The builder of the header is used both ways: on the way back,
            // the tile has none of its own. Without it, the two contents fade
            // into one another.
            flightShuttleBuilder: settings.shuttle
                ? (context, flight) => _HeroShuttle(id: id, flight: flight)
                : null,
            child: SizedBox(
              height: 260,
              child: _HeroFace(id: id, back: true, radius: 32),
            ),
          ),
          const SizedBox(height: 24),
          Text(
            'The header above and the tile in the grid are two widgets with '
            'different contents. While this page is open the tile is hidden; '
            'pop the page and it takes the element back from where the '
            'header is. On the way, a shuttle built for the flight takes '
            'their place: the tile is the front of a card, the header its '
            'back, and the card turns over from one to the other.',
            style: Theme.of(context).textTheme.bodyLarge,
          ),
        ],
      ),
    );
  }
}

/// What the element shows while it flies between the tile and the header: a
/// card that turns over, lifted off the page, from the face of the tile to
/// the face of the header.
///
/// It is laid out at the size of the motion that shows it, the header on the
/// way in and the tile on the way back, so it fits both.
class _HeroShuttle extends StatelessWidget {
  const _HeroShuttle({required this.id, required this.flight});

  final int id;
  final MotionFlight flight;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: flight.animation,
      builder: (context, _) {
        // How open the element is, whichever way it travels: 0 as the tile,
        // 1 as the header. A spring may carry it a little past either end.
        final progress = flight.animation.value;
        final open = flight.direction == MotionFlightDirection.forward
            ? progress
            : 1 - progress;
        final angle = math.pi * open.clamp(0.0, 1.0);
        // 0 at both ends, 1 halfway: how high the card is lifted. A shuttle
        // is not clipped to the frame of the flight: the card grows a little
        // as it rises, and casts its shadow around it.
        final lift = math.sin(angle);
        final showsBack = angle > math.pi / 2;

        return Transform(
          alignment: Alignment.center,
          transform: Matrix4.identity()
            ..setEntry(3, 2, 0.0012)
            ..scaleByDouble(1 + 0.08 * lift, 1 + 0.08 * lift, 1, 1)
            ..rotateY(angle)
            // The back is seen from behind: turn it once more so that it
            // reads the right way.
            ..rotateY(showsBack ? math.pi : 0),
          child: _HeroFace(
            id: id,
            back: showsBack,
            radius: 16 + 16 * open,
            lift: lift,
          ),
        );
      },
    );
  }
}

/// A face of the card of a tile: the front, with its number, is the tile of
/// the grid; the back, with the title of the page, is the header of the page.
/// The shuttle shows one and then the other, so that the element lands on
/// what it showed on the way.
class _HeroFace extends StatelessWidget {
  const _HeroFace({
    required this.id,
    required this.back,
    required this.radius,
    this.lift = 0,
  });

  final int id;
  final bool back;
  final double radius;

  /// How high the face is lifted off the page, from 0 to 1: the shadow it
  /// casts.
  final double lift;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        gradient: _gradient(),
        boxShadow: [
          if (lift > 0)
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.35 * lift),
              blurRadius: 32 * lift,
              offset: Offset(0, 16 * lift),
            ),
        ],
      ),
      child: back ? _HeroTitle(id: id) : _HeroNumber(id: id),
    );
  }

  LinearGradient _gradient() {
    final color = DemoTile.colorOf(id);
    final hsl = HSLColor.fromColor(color);
    final other = hsl
        .withHue((hsl.hue + (back ? 60 : 25)) % 360)
        .withLightness((hsl.lightness + 0.1).clamp(0.0, 1.0))
        .toColor();

    return LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: back ? [other, color] : [color, other],
    );
  }
}

/// The content of the front: the number of the tile.
class _HeroNumber extends StatelessWidget {
  const _HeroNumber({required this.id});

  final int id;

  @override
  Widget build(BuildContext context) {
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Text(
          '$id',
          style: const TextStyle(
            color: Colors.white,
            fontSize: 28,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
    );
  }
}

/// The content of the back: the title of the page, scaled down to fit a tile.
class _HeroTitle extends StatelessWidget {
  const _HeroTitle({required this.id});

  final int id;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final padding = constraints.biggest.shortestSide * 0.1;

        return Padding(
          padding: EdgeInsets.all(padding),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.bottomLeft,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.auto_awesome, color: Colors.white, size: 32),
                const SizedBox(width: 12),
                Text(
                  'Everything about tile $id',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 28,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
