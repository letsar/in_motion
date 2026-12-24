import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:in_motion/in_motion.dart';
import 'package:material_ui/material_ui.dart';

import '../widgets/color_mix.dart';
import '../widgets/demo_scaffold.dart';
import '../widgets/scenery.dart';

typedef _Story = ({String text, String age, Scenery scenery});
typedef _Person = ({int id, String name, List<_Story> stories});

const List<Color> _dawn = [
  Color(0xFF3B3A78),
  Color(0xFFC76B98),
  Color(0xFFFFC48C),
];
const List<Color> _dusk = [
  Color(0xFF1F1B4B),
  Color(0xFF8E3B76),
  Color(0xFFFF8A5C),
];
const List<Color> _day = [
  Color(0xFF2E7BC4),
  Color(0xFF7DBDE8),
  Color(0xFFE3F3F7),
];
const List<Color> _nightSky = [
  Color(0xFF070B24),
  Color(0xFF1B2A5C),
  Color(0xFF4A5C99),
];
const List<Color> _aurora = [
  Color(0xFF06122B),
  Color(0xFF0F5C5C),
  Color(0xFF6FD6A3),
];
const List<Color> _heat = [
  Color(0xFFE8743B),
  Color(0xFFF7B267),
  Color(0xFFFFE8C2),
];
const Color _sun = Color(0xFFFFF3D6);
const Color _moon = Color(0xFFF2F4FF);

const List<_Person> _people = [
  (
    id: 0,
    name: 'Ada',
    stories: [
      (
        text: 'Up before everyone else',
        age: '2 h',
        scenery: Scenery(
          Place.mountains,
          sky: _dawn,
          ground: Color(0xFF231F47),
          light: _sun,
          seed: 4,
        ),
      ),
      (
        text: 'Made it to the top',
        age: '1 h',
        scenery: Scenery(
          Place.mountains,
          sky: _day,
          ground: Color(0xFF1D3F5E),
          light: _sun,
          seed: 9,
        ),
      ),
      (
        text: 'Home for tonight',
        age: '12 min',
        scenery: Scenery(
          Place.forest,
          sky: _nightSky,
          ground: Color(0xFF050A1C),
          light: _moon,
          night: true,
          seed: 3,
        ),
      ),
    ],
  ),
  (
    id: 1,
    name: 'Linus',
    stories: [
      (
        text: 'Last ferry of the day',
        age: '5 h',
        scenery: Scenery(
          Place.sea,
          sky: _dusk,
          ground: Color(0xFF1E1840),
          light: Color(0xFFFFD9A0),
          seed: 2,
        ),
      ),
      (
        text: 'The city never sleeps, neither do I',
        age: '3 h',
        scenery: Scenery(
          Place.city,
          sky: _nightSky,
          ground: Color(0xFF070A1E),
          light: _moon,
          night: true,
          seed: 6,
        ),
      ),
    ],
  ),
  (
    id: 2,
    name: 'Grace',
    stories: [
      (
        text: 'Worth waking up for',
        age: '4 h',
        scenery: Scenery(
          Place.forest,
          sky: _aurora,
          ground: Color(0xFF041A1C),
          light: _moon,
          night: true,
          seed: 8,
        ),
      ),
    ],
  ),
  (
    id: 3,
    name: 'Alan',
    stories: [
      (
        text: '80 km today, all of it sand',
        age: '7 h',
        scenery: Scenery(
          Place.dunes,
          sky: _heat,
          ground: Color(0xFF9C3D1E),
          light: _sun,
          seed: 5,
        ),
      ),
      (
        text: 'It does cool down',
        age: '1 h',
        scenery: Scenery(
          Place.dunes,
          sky: _dusk,
          ground: Color(0xFF2A1238),
          light: Color(0xFFFFE0B8),
          night: true,
          seed: 7,
        ),
      ),
    ],
  ),
  (
    id: 4,
    name: 'Joan',
    stories: [
      (
        text: 'Sound check with a view',
        age: '6 h',
        scenery: Scenery(
          Place.city,
          sky: _dusk,
          ground: Color(0xFF1A1033),
          light: Color(0xFFFFD0A0),
          seed: 12,
        ),
      ),
      (
        text: 'Day off',
        age: '2 h',
        scenery: Scenery(
          Place.sea,
          sky: _day,
          ground: Color(0xFF0E5A86),
          light: _sun,
          seed: 1,
        ),
      ),
      (
        text: 'We came back with a song',
        age: '40 min',
        scenery: Scenery(
          Place.mountains,
          sky: _dusk,
          ground: Color(0xFF1C1038),
          light: Color(0xFFFFD0A0),
          seed: 14,
        ),
      ),
    ],
  ),
  (
    id: 5,
    name: 'Ken',
    stories: [
      (
        text: 'My kind of weather',
        age: '9 h',
        scenery: Scenery(
          Place.forest,
          sky: [Color(0xFF5B7C8D), Color(0xFF9DB8BF), Color(0xFFDDE8E4)],
          ground: Color(0xFF16302F),
          light: Color(0xFFF6FBF7),
          seed: 10,
        ),
      ),
    ],
  ),
  (
    id: 6,
    name: 'Mary',
    stories: [
      (
        text: 'Hello from the other side',
        age: '11 h',
        scenery: Scenery(
          Place.sea,
          sky: _nightSky,
          ground: Color(0xFF080D26),
          light: _moon,
          night: true,
          seed: 11,
        ),
      ),
      (
        text: 'Follow the ridge',
        age: '8 h',
        scenery: Scenery(
          Place.mountains,
          sky: _aurora,
          ground: Color(0xFF05202A),
          light: _moon,
          night: true,
          seed: 13,
        ),
      ),
    ],
  ),
];

/// Which stories were seen and liked, and where each person's are at.
class _Progress extends ChangeNotifier {
  final Set<_Story> _seen = {};
  final Set<_Story> _liked = {};
  final Map<int, int> _positions = {};

  /// How far the story on screen is, for its picture to leave from there.
  final ValueNotifier<double> time = ValueNotifier(0);

  /// How visible what is written over it is, from 0 to 1.
  double captions = 0;

  bool isSeen(_Story story) => _seen.contains(story);
  bool isLiked(_Story story) => _liked.contains(story);

  /// The story of [person] shown last: its avatar is a part of it.
  int positionOf(_Person person) => _positions[person.id] ?? 0;

  /// The story the avatar of [person] showed before it was opened.
  _Story leftBy(_Person person) => person.stories[_left[person.id] ?? 0];
  final Map<int, int> _left = {};

  /// Goes to the first story of [person] not seen yet, or to the first one.
  void resume(_Person person) {
    _left[person.id] = positionOf(person);
    final next = person.stories.indexWhere((story) => !isSeen(story));
    show(person, next < 0 ? 0 : next);
  }

  void show(_Person person, int position) {
    _positions[person.id] = position;
    _seen.add(person.stories[position]);
    notifyListeners();
  }

  void toggleLike(_Story story) {
    if (!_liked.remove(story)) {
      _liked.add(story);
    }

    notifyListeners();
  }

  void reset() {
    _seen.clear();
    _liked.clear();
    _positions.clear();
    _left.clear();
    notifyListeners();
  }
}

/// Round avatars that open into full screen stories. Those turn from one person
/// to the next like the faces of a cube, and shrink back into the avatar of the
/// one on screen when they are pulled down or over.
class StoriesPage extends StatefulWidget {
  const StoriesPage({super.key});

  @override
  State<StoriesPage> createState() => _StoriesPageState();
}

class _StoriesPageState extends State<StoriesPage> {
  final _Progress _progress = _Progress();
  final ScrollController _tray = ScrollController();

  @override
  void dispose() {
    _progress.dispose();
    _tray.dispose();
    super.dispose();
  }

  void _open(_Person person) {
    _progress.resume(person);
    _progress.time.value = 0;
    Navigator.of(context).push(
      PageRouteBuilder<void>(
        pageBuilder: (context, _, _) => _Viewer(
          initial: person.id,
          progress: _progress,
          onPersonChanged: _reveal,
        ),
        transitionsBuilder: (context, animation, _, child) =>
            FadeTransition(opacity: animation, child: child),
      ),
    );
  }

  /// Brings the avatar of the person [id] on screen, for the stories to have a
  /// place to go back to.
  void _reveal(int id) {
    final position = _tray.position;
    final centered =
        (id + 0.5) * _Avatar.width - position.viewportDimension / 2;
    _tray.jumpTo(centered.clamp(0, position.maxScrollExtent));
  }

  @override
  Widget build(BuildContext context) {
    return DemoScaffold(
      title: 'Stories',
      hint:
          'Tap someone. Swipe to turn to the next person, hold to pause, pull '
          'down to close.',
      onReset: _progress.reset,
      body: ListView(
        padding: const EdgeInsets.only(bottom: 32),
        children: [
          SingleChildScrollView(
            controller: _tray,
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Row(
              children: [
                for (final person in _people)
                  _Avatar(
                    person: person,
                    progress: _progress,
                    onTap: () => _open(person),
                  ),
              ],
            ),
          ),
          const Divider(height: 1),
          for (final person in [_people[4], _people[3], _people[2]])
            _Post(person: person),
        ],
      ),
    );
  }
}

/// The top of the current story of a person, in a ring with a part for each of
/// their stories.
class _Avatar extends StatelessWidget {
  const _Avatar({
    required this.person,
    required this.progress,
    required this.onTap,
  });

  static const double width = 96;
  static const double _size = 80;
  static const double _picture = 66;

  final _Person person;
  final _Progress progress;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Semantics(
      button: true,
      label: 'Stories of ${person.name}',
      excludeSemantics: true,
      onTap: onTap,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: SizedBox(
          width: width,
          child: ListenableBuilder(
            listenable: progress,
            builder: (context, _) {
              final seen = [
                for (final story in person.stories) progress.isSeen(story),
              ];

              return Column(
                spacing: 6,
                children: [
                  _Ring(
                    seen: seen,
                    child: SizedBox.square(
                      dimension: _size,
                      child: Center(
                        // Around the motion, which has its own shape on the
                        // way.
                        child: ClipOval(
                          child: ColoredBox(
                            color: scheme.surfaceContainerHighest,
                            child: SizedBox.square(
                              dimension: _picture,
                              child: Motion(
                                tag: 'story-${person.id}',
                                borderRadius: BorderRadius.circular(
                                  _picture / 2,
                                ),
                                flightShuttleBuilder: (context, flight) =>
                                    _Shuttle(
                                      flight: flight,
                                      person: person,
                                      progress: progress,
                                    ),
                                child: _FadingThumbnail(
                                  scenery: person
                                      .stories[progress.positionOf(person)]
                                      .scenery,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  Text(
                    person.name,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: seen.contains(false)
                          ? FontWeight.w600
                          : FontWeight.w400,
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

/// The picture alone, on its way between the avatar and the full screen: as wide
/// as its frame at every size, it is the same one all along.
class _Shuttle extends StatelessWidget {
  const _Shuttle({
    required this.flight,
    required this.person,
    required this.progress,
  });

  final MotionFlight flight;
  final _Person person;
  final _Progress progress;

  @override
  Widget build(BuildContext context) {
    final opens = flight.direction == MotionFlightDirection.forward;
    final position = progress.positionOf(person);
    final story = person.stories[position];

    return AnimatedBuilder(
      animation: flight.animation,
      child: opens
          ? null
          : FittedBox(
              fit: BoxFit.fitWidth,
              alignment: Alignment.topCenter,
              clipBehavior: Clip.hardEdge,
              // Laid out as on the full screen, status bar included: this page
              // has already made room for it.
              child: MediaQuery(
                data: MediaQueryData.fromView(View.of(context)),
                child: SizedBox.fromSize(
                  size: MediaQuery.sizeOf(context),
                  child: _Chrome(
                    person: person,
                    position: position,
                    time: progress.time,
                    liked: progress.isLiked(story),
                    onLike: () {},
                  ),
                ),
              ),
            ),
      builder: (context, captions) {
        final way = flight.animation.value.clamp(0.0, 1.0);
        final small = opens ? 1 - way : way;
        // What is written over a story fades away as it leaves.
        final opacity = progress.captions * (1 - way / 0.4).clamp(0.0, 1.0);

        return ClipRRect(
          borderRadius: BorderRadius.circular(_Avatar._picture / 2 * small),
          child: Stack(
            fit: StackFit.expand,
            children: [
              _Thumbnail(
                scenery: story.scenery,
                time: opens ? 0 : progress.time.value * (1 - way),
              ),
              // The avatar may have shown another story until now.
              if (opens && way < 0.5 && progress.leftBy(person) != story)
                Opacity(
                  opacity: 1 - way / 0.5,
                  child: _Thumbnail(scenery: progress.leftBy(person).scenery),
                ),
              if (captions != null) Opacity(opacity: opacity, child: captions),
            ],
          ),
        );
      },
    );
  }
}

/// A [_Thumbnail] that fades into the next one.
class _FadingThumbnail extends StatelessWidget {
  const _FadingThumbnail({required this.scenery});

  final Scenery scenery;

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 250),
      // The previous picture stays until the next one covers it.
      switchOutCurve: const Threshold(0),
      layoutBuilder: (current, previous) =>
          Stack(fit: StackFit.expand, children: [...previous, ?current]),
      child: _Thumbnail(key: ValueKey(scenery), scenery: scenery),
    );
  }
}

/// A part of a full screen [scenery], its top most often.
class _Thumbnail extends StatelessWidget {
  const _Thumbnail({
    super.key,
    required this.scenery,
    this.time = 0,
    this.alignment = Alignment.topCenter,
  });

  final Scenery scenery;
  final Alignment alignment;
  final double time;

  @override
  Widget build(BuildContext context) {
    final screen = MediaQuery.sizeOf(context);

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;

        return ClipRect(
          child: OverflowBox(
            alignment: alignment,
            maxHeight: double.infinity,
            child: CustomPaint(
              size: Size(width, width * max(1, screen.height / screen.width)),
              painter: SceneryPainter(scenery, time: time),
            ),
          ),
        );
      },
    );
  }
}

/// A circle in as many parts as there are stories, which lose their colours one
/// by one.
class _Ring extends StatelessWidget {
  const _Ring({required this.seen, required this.child});

  final List<bool> seen;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final seenColor = Theme.of(context).colorScheme.outlineVariant;

    return Stack(
      children: [
        for (final (index, seen) in seen.indexed)
          Positioned.fill(
            child: TweenAnimationBuilder<double>(
              tween: Tween(end: seen ? 1 : 0),
              duration: const Duration(milliseconds: 400),
              builder: (context, faded, _) => CustomPaint(
                painter: _RingPainter(
                  index: index,
                  count: this.seen.length,
                  faded: faded,
                  seenColor: seenColor,
                ),
              ),
            ),
          ),
        child,
      ],
    );
  }
}

class _RingPainter extends CustomPainter {
  const _RingPainter({
    required this.index,
    required this.count,
    required this.faded,
    required this.seenColor,
  });

  final int index;
  final int count;

  /// How much of the colours is gone, from 0 to 1.
  final double faded;
  final Color seenColor;

  @override
  void paint(Canvas canvas, Size size) {
    final ring = (Offset.zero & size).deflate(2);
    final gap = count == 1 ? 0.0 : 0.2;
    final part = 2 * pi / count;
    const colors = [Color(0xFFFFB347), Color(0xFFF0386B), Color(0xFF8E2DE2)];

    canvas.drawArc(
      ring,
      -pi / 2 + index * part + gap / 2,
      part - gap,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 3 - faded
        ..shader = LinearGradient(
          begin: Alignment.bottomLeft,
          end: Alignment.topRight,
          colors: [for (final color in colors) color.mix(seenColor, faded)],
        ).createShader(ring),
    );
  }

  @override
  bool shouldRepaint(_RingPainter oldDelegate) {
    return oldDelegate.faded != faded ||
        oldDelegate.count != count ||
        oldDelegate.seenColor != seenColor;
  }
}

/// Something to have the stories open from and go back to.
class _Post extends StatelessWidget {
  const _Post({required this.person});

  final _Person person;

  @override
  Widget build(BuildContext context) {
    final story = person.stories.last;
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 10,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: AspectRatio(
              aspectRatio: 4 / 3,
              child: _Thumbnail(
                scenery: story.scenery,
                alignment: const Alignment(0, -0.6),
              ),
            ),
          ),
          Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: '${person.name}  ',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                TextSpan(text: story.text),
              ],
            ),
            style: theme.textTheme.bodyMedium,
          ),
        ],
      ),
    );
  }
}

/// The stories, full screen: a page for each person.
class _Viewer extends StatefulWidget {
  const _Viewer({
    required this.initial,
    required this.progress,
    required this.onPersonChanged,
  });

  final int initial;
  final _Progress progress;
  final ValueChanged<int> onPersonChanged;

  @override
  State<_Viewer> createState() => _ViewerState();
}

class _ViewerState extends State<_Viewer> with SingleTickerProviderStateMixin {
  late final PageController _pages = PageController(
    initialPage: widget.initial,
  );
  late final AnimationController _time =
      AnimationController(vsync: this, duration: const Duration(seconds: 5))
        ..addStatusListener((status) {
          if (status.isCompleted) {
            _next();
          }
        })
        ..addListener(() => widget.progress.time.value = _time.value);

  /// Whether the first story has landed: nothing is written over it before.
  bool _landed = false;

  late int _current = widget.initial;

  /// Whether a finger is down: time stops, and only the picture is left.
  bool _held = false;

  _Person get _person => _people[_current];

  /// It may be on its way out already.
  bool get _isOpen => mounted && (ModalRoute.of(context)?.isCurrent ?? false);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();

    if (MediaQuery.disableAnimationsOf(context)) {
      _landed = true;
      _play();
    }
  }

  void _onLanded() {
    if (!_landed) {
      setState(() => _landed = true);
      _play();
    }
  }

  /// Lets time go by, unless the story is held or still on its way: its picture
  /// does not move until it has landed.
  void _play() {
    if (_landed && !_held) {
      _time.forward();
    }
  }

  @override
  void dispose() {
    _pages.dispose();
    _time.dispose();
    super.dispose();
  }

  void _hold() {
    _time.stop();
    setState(() => _held = true);
  }

  void _release() {
    // Once the gestures know about it too: one of them may close the page.
    scheduleMicrotask(() {
      if (_isOpen) {
        setState(() => _held = false);
        _play();
      }
    });
  }

  void _next() => _goTo(widget.progress.positionOf(_person) + 1);

  void _previous() => _goTo(widget.progress.positionOf(_person) - 1);

  void _goTo(int position) {
    if (!_isOpen) {
      return;
    }

    if (position >= 0 && position < _person.stories.length) {
      widget.progress.show(_person, position);
      _time.forward(from: 0);
    } else if (position < 0 && _current == 0) {
      _time.forward(from: 0);
    } else if (position > 0 && _current == _people.length - 1) {
      Navigator.of(context).pop();
    } else {
      _pages.animateToPage(
        _current + (position < 0 ? -1 : 1),
        duration: const Duration(milliseconds: 450),
        curve: Curves.easeInOutCubic,
      );
    }
  }

  void _onPageChanged(int page) {
    setState(() => _current = page);
    widget.progress.resume(_person);
    widget.onPersonChanged(page);
    _time.value = 0;
    _play();
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Material(
        color: Colors.black,
        child: Listener(
          onPointerDown: (_) => _hold(),
          onPointerUp: (_) => _release(),
          onPointerCancel: (_) => _release(),
          child: PageView.builder(
            controller: _pages,
            onPageChanged: _onPageChanged,
            itemCount: _people.length,
            itemBuilder: (context, index) => _CubeFace(
              index: index,
              pages: _pages,
              child: _StoryView(
                person: _people[index],
                progress: widget.progress,
                time: index == _current ? _time : kAlwaysDismissedAnimation,
                isCurrent: index == _current,
                bare: _held || !_landed,
                onLanded: _onLanded,
                onNext: _next,
                onPrevious: _previous,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Turns the page [index] around the edge it shares with the one next to it.
class _CubeFace extends StatelessWidget {
  const _CubeFace({
    required this.index,
    required this.pages,
    required this.child,
  });

  final int index;
  final PageController pages;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: pages,
      builder: (context, child) {
        // It has no page before it is first laid out.
        final shown = pages.position.hasContentDimensions ? pages.page : null;
        final page = shown ?? pages.initialPage.toDouble();
        final turn = (index - page).clamp(-1.0, 1.0);

        return Transform(
          alignment: turn > 0 ? Alignment.centerLeft : Alignment.centerRight,
          transform: Matrix4.identity()
            ..setEntry(3, 2, 0.0012)
            ..rotateY(-turn * pi / 2),
          child: DecoratedBox(
            position: DecorationPosition.foreground,
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: turn.abs() * 0.6),
            ),
            child: child,
          ),
        );
      },
      child: child,
    );
  }
}

class _StoryView extends StatelessWidget {
  const _StoryView({
    required this.person,
    required this.progress,
    required this.time,
    required this.isCurrent,
    required this.bare,
    required this.onLanded,
    required this.onNext,
    required this.onPrevious,
  });

  final _Person person;
  final _Progress progress;
  final Animation<double> time;

  final bool isCurrent;

  /// Whether only the picture shows.
  final bool bare;
  final VoidCallback onLanded;
  final VoidCallback onNext;
  final VoidCallback onPrevious;

  @override
  Widget build(BuildContext context) {
    return Motion(
      tag: 'story-${person.id}',
      onEnd: onLanded,
      flightShuttleBuilder: (context, flight) =>
          _Shuttle(flight: flight, person: person, progress: progress),
      child: MotionDismissHandle(
        child: ListenableBuilder(
          listenable: progress,
          builder: (context, _) {
            final position = progress.positionOf(person);
            final story = person.stories[position];

            return Stack(
              fit: StackFit.expand,
              children: [
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  // A long press only pauses.
                  onLongPress: () {},
                  onTapUp: (details) {
                    final width = MediaQuery.sizeOf(context).width;
                    details.globalPosition.dx < width / 3
                        ? onPrevious()
                        : onNext();
                  },
                  child: AnimatedBuilder(
                    animation: time,
                    builder: (context, _) => CustomPaint(
                      painter: SceneryPainter(story.scenery, time: time.value),
                    ),
                  ),
                ),
                IgnorePointer(
                  ignoring: bare,
                  child: TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0, end: bare ? 0 : 1),
                    // Not for a mere tap.
                    duration: Duration(milliseconds: bare ? 400 : 150),
                    curve: bare ? const Interval(0.5, 1) : Curves.linear,
                    builder: (context, opacity, child) {
                      if (isCurrent) {
                        progress.captions = opacity;
                      }

                      return Opacity(opacity: opacity, child: child);
                    },
                    child: _Chrome(
                      person: person,
                      position: position,
                      time: time,
                      liked: progress.isLiked(story),
                      onLike: () => progress.toggleLike(story),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// What is written over a story.
class _Chrome extends StatelessWidget {
  const _Chrome({
    required this.person,
    required this.position,
    required this.time,
    required this.liked,
    required this.onLike,
  });

  final _Person person;
  final int position;
  final ValueListenable<double> time;
  final bool liked;
  final VoidCallback onLike;

  @override
  Widget build(BuildContext context) {
    final story = person.stories[position];

    return Stack(
      children: [
        const Positioned.fill(
          child: IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  stops: [0, 0.18, 0.6, 1],
                  colors: [
                    Color(0x73000000),
                    Color(0x00000000),
                    Color(0x00000000),
                    Color(0x99000000),
                  ],
                ),
              ),
            ),
          ),
        ),
        SafeArea(
          minimum: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              IgnorePointer(
                child: Row(
                  spacing: 4,
                  children: [
                    for (var index = 0; index < person.stories.length; index++)
                      Expanded(
                        child: _Bar(
                          value: switch (index.compareTo(position)) {
                            < 0 => kAlwaysCompleteAnimation,
                            0 => time,
                            _ => kAlwaysDismissedAnimation,
                          },
                        ),
                      ),
                  ],
                ),
              ),
              Row(
                spacing: 8,
                children: [
                  Text(
                    person.name,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    story.age,
                    style: const TextStyle(color: Colors.white70, fontSize: 14),
                  ),
                  const Spacer(),
                  IconButton(
                    tooltip: 'Close',
                    color: Colors.white,
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              const Spacer(),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                spacing: 12,
                children: [
                  Expanded(
                    child: IgnorePointer(
                      child: Text(
                        story.text,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 32,
                          height: 1.15,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                  _LikeButton(liked: liked, onPressed: onLike),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Bar extends StatelessWidget {
  const _Bar({required this.value});

  final ValueListenable<double> value;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder(
      valueListenable: value,
      builder: (context, value, _) => LinearProgressIndicator(
        minHeight: 3,
        borderRadius: BorderRadius.circular(2),
        color: Colors.white,
        backgroundColor: Colors.white38,
        value: value,
      ),
    );
  }
}

class _LikeButton extends StatelessWidget {
  const _LikeButton({required this.liked, required this.onPressed});

  final bool liked;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: liked ? 'Unlike' : 'Like',
      iconSize: 32,
      color: liked ? const Color(0xFFFF4D6D) : Colors.white,
      onPressed: onPressed,
      icon: AnimatedScale(
        scale: liked ? 1.15 : 1,
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeOutBack,
        child: Icon(liked ? Icons.favorite : Icons.favorite_border),
      ),
    );
  }
}
