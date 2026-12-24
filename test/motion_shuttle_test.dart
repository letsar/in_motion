import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoPageRoute;
import 'package:flutter_test/flutter_test.dart';
import 'package:in_motion/in_motion.dart';
import 'package:material_ui/material_ui.dart';

import 'support/red_area.dart';

const _linear = MotionSpec.curve(
  duration: Duration(milliseconds: 200),
  curve: Curves.linear,
);
const _frame = Duration(milliseconds: 16);
const _halfway = Duration(milliseconds: 100);

const _topLeft = Offset.zero;
const _bottomRight = Offset(700, 550);

Rect _restingAt(Offset place) => place & const Size(100, 50);

/// Every flight a shuttle was built for, in order.
final List<MotionFlight> _flights = [];

Widget _blueShuttle(BuildContext context, MotionFlight flight) {
  _flights.add(flight);

  return const ColoredBox(color: blue);
}

/// Counts the states created, to see whether the child keeps its own.
class _Counted extends StatefulWidget {
  const _Counted();

  static int created = 0;

  @override
  State<_Counted> createState() => _CountedState();
}

class _CountedState extends State<_Counted> {
  @override
  void initState() {
    super.initState();
    _Counted.created++;
  }

  @override
  Widget build(BuildContext context) {
    return const ColoredBox(
      color: red,
      child: SizedBox(width: 100, height: 50),
    );
  }
}

/// Tells when it is painted.
class _Probe extends CustomPainter {
  const _Probe(this.onPaint);

  final VoidCallback onPaint;

  @override
  void paint(Canvas canvas, Size size) => onPaint();

  @override
  bool shouldRepaint(_Probe oldDelegate) => true;
}

Widget _holder(String key, {MotionFlightShuttleBuilder? shuttle}) {
  return Motion(
    key: ValueKey(key),
    tag: 'element',
    flightShuttleBuilder: shuttle,
    child: const _Counted(),
  );
}

Future<GlobalKey<NavigatorState>> _open(
  WidgetTester tester,
  GlobalKey boundary, {
  MotionFlightShuttleBuilder? onList,
  MotionFlightShuttleBuilder? onDetail,
  MotionSpec spec = _linear,
}) async {
  final navigator = GlobalKey<NavigatorState>();
  await tester.pumpWidget(
    RepaintBoundary(
      key: boundary,
      child: MaterialApp(
        navigatorKey: navigator,
        builder: (context, child) => MotionScope(
          child: MotionDefaults(spec: spec, child: child!),
        ),
        home: Align(
          alignment: Alignment.topLeft,
          child: _holder('list', shuttle: onList),
        ),
      ),
    ),
  );
  navigator.currentState!.push(
    MaterialPageRoute<void>(
      builder: (context) {
        return Align(
          alignment: Alignment.bottomRight,
          child: _holder('detail', shuttle: onDetail),
        );
      },
    ),
  );

  return navigator;
}

/// Lets the next route be built, then waits for half of the flight.
Future<void> _toHalfway(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(_frame);
  await tester.pump(_halfway);
}

void main() {
  setUp(() {
    _flights.clear();
    _Counted.created = 0;
  });

  testWidgets('a shuttle is shown in place of the element while it flies', (
    tester,
  ) async {
    final boundary = GlobalKey();
    final navigator = await _open(tester, boundary, onDetail: _blueShuttle);
    await _toHalfway(tester);

    expect(
      await colorArea(tester, boundary, blue),
      isBetween(_topLeft, _bottomRight),
    );
    expect(await redArea(tester, boundary), isNull);

    await tester.pumpAndSettle();

    expect(await colorArea(tester, boundary, blue), isNull);
    expect(await redArea(tester, boundary), _restingAt(_bottomRight));

    navigator.currentState!.pop();
    await _toHalfway(tester);

    expect(
      await colorArea(tester, boundary, blue),
      isBetween(_bottomRight, _topLeft),
    );

    await tester.pumpAndSettle();

    expect(await colorArea(tester, boundary, blue), isNull);
    expect(await redArea(tester, boundary), _restingAt(_topLeft));
  });

  testWidgets('the shuttle of the motion the element leaves is used when the '
      'other has none', (tester) async {
    final boundary = GlobalKey();
    await _open(tester, boundary, onList: _blueShuttle);
    await _toHalfway(tester);

    expect(
      await colorArea(tester, boundary, blue),
      isBetween(_topLeft, _bottomRight),
    );

    await tester.pumpAndSettle();
  });

  testWidgets('a shuttle knows the way and the progress of the flight', (
    tester,
  ) async {
    final boundary = GlobalKey();
    final navigator = await _open(tester, boundary, onDetail: _blueShuttle);
    // Taking off once the new page is built, the shuttle comes a frame later.
    await tester.pump();
    await tester.pump(_frame);
    await tester.pump(_frame);
    final going = _flights.last;
    final progress = <double>[];
    going.animation.addListener(() => progress.add(going.animation.value));

    expect(going.direction, MotionFlightDirection.forward);
    expect(going.fromContext?.widget.key, const ValueKey('list'));
    expect(going.toContext.widget.key, const ValueKey('detail'));

    await tester.pumpAndSettle();

    expect(progress, isNotEmpty);
    expect(progress, orderedEquals([...progress]..sort()));
    expect(going.animation.value, 1);
    expect(going.animation.status, AnimationStatus.completed);

    navigator.currentState!.pop();
    await tester.pump();
    await tester.pump(_frame);
    await tester.pump(_frame);
    final coming = _flights.last;

    expect(coming.direction, MotionFlightDirection.reverse);
    expect(coming.fromContext?.widget.key, const ValueKey('detail'));
    expect(coming.toContext.widget.key, const ValueKey('list'));

    await tester.pumpAndSettle();
  });

  testWidgets('the child keeps its state behind its shuttle', (tester) async {
    final boundary = GlobalKey();
    await _open(tester, boundary, onDetail: _blueShuttle);
    await tester.pump();
    final created = _Counted.created;
    await _toHalfway(tester);
    await tester.pumpAndSettle();

    expect(_flights, isNotEmpty);
    expect(_Counted.created, created);
  });

  testWidgets('a shuttle fills the frame between two shapes, uncropped', (
    tester,
  ) async {
    const green = Color(0xFF00FF00);
    final boundary = GlobalKey();
    final navigator = GlobalKey<NavigatorState>();
    Widget shaped(Size size, {MotionFlightShuttleBuilder? shuttle}) {
      return Motion(
        tag: 'element',
        flightShuttleBuilder: shuttle,
        child: ColoredBox(
          color: red,
          child: SizedBox.fromSize(size: size),
        ),
      );
    }

    await tester.pumpWidget(
      RepaintBoundary(
        key: boundary,
        child: MaterialApp(
          navigatorKey: navigator,
          builder: (context, child) {
            return MotionScope(
              child: MotionDefaults(spec: _linear, child: child!),
            );
          },
          home: Align(
            alignment: Alignment.topLeft,
            child: shaped(const Size(50, 50)),
          ),
        ),
      ),
    );
    navigator.currentState!.push(
      MaterialPageRoute<void>(
        builder: (context) {
          return Align(
            alignment: Alignment.bottomRight,
            child: shaped(
              const Size(300, 100),
              // A mark in the bottom right corner: gone if cropped.
              shuttle: (context, flight) {
                return const ColoredBox(
                  color: blue,
                  child: Align(
                    alignment: Alignment.bottomRight,
                    child: ColoredBox(
                      color: green,
                      child: SizedBox(width: 10, height: 10),
                    ),
                  ),
                );
              },
            ),
          );
        },
      ),
    );
    await tester.pumpAndSettle();

    // On the way back, the shuttle is built by the square, and has to fill
    // a frame that starts wide.
    navigator.currentState!.pop();
    await _toHalfway(tester);
    final frame = (await colorArea(tester, boundary, blue))!;
    final mark = (await colorArea(tester, boundary, green))!;

    expect(frame.width / frame.height, greaterThan(1.5));
    expect(mark.size, const Size(10, 10));
    expect((mark.bottomRight - frame.bottomRight).distance, lessThan(2));

    await tester.pumpAndSettle();
  });

  testWidgets('a shuttle may paint past the frame, a shadow say', (
    tester,
  ) async {
    const green = Color(0xFF00FF00);
    final boundary = GlobalKey();
    await _open(
      tester,
      boundary,
      onDetail: (context, flight) {
        // A mark that hangs below the shuttle, past the frame.
        return const ColoredBox(
          color: blue,
          child: Align(
            alignment: Alignment.bottomCenter,
            child: FractionalTranslation(
              translation: Offset(0, 1),
              child: ColoredBox(
                color: green,
                child: SizedBox(width: 10, height: 10),
              ),
            ),
          ),
        );
      },
    );
    await _toHalfway(tester);
    final frame = (await colorArea(tester, boundary, blue))!;
    final mark = await colorArea(tester, boundary, green);

    expect(mark, isNotNull);
    expect(mark!.top, closeTo(frame.bottom, 1));

    await tester.pumpAndSettle();
  });

  group('a shuttle is not a frame late', () {
    testWidgets('it is there in the frame the element takes off to a pushed '
        'route', (tester) async {
      final boundary = GlobalKey();
      await _open(tester, boundary, onDetail: _blueShuttle);
      // The new page is built offstage, then the element takes off.
      await tester.pump();
      await tester.pump(_frame);

      expect(await colorArea(tester, boundary, blue), _restingAt(_topLeft));
      expect(await redArea(tester, boundary), isNull);

      await tester.pumpAndSettle();
    });

    for (final fades in [true, false]) {
      testWidgets('it takes off at the size of the element, to a page that '
          '${fades ? 'fades in' : 'is there at once'}', (tester) async {
        final sizes = <Size>[];
        Widget shuttle(BuildContext context, MotionFlight flight) {
          return LayoutBuilder(
            builder: (context, constraints) {
              sizes.add(constraints.biggest);

              return const ColoredBox(color: blue);
            },
          );
        }

        final navigator = GlobalKey<NavigatorState>();
        await tester.pumpWidget(
          MaterialApp(
            navigatorKey: navigator,
            home: Align(
              alignment: Alignment.topLeft,
              child: _holder('list', shuttle: shuttle),
            ),
          ),
        );
        await tester.pumpAndSettle();
        navigator.currentState!.push(
          PageRouteBuilder<void>(
            pageBuilder: (context, _, _) => Motion(
              tag: 'element',
              spec: _linear,
              flightShuttleBuilder: shuttle,
              child: const SizedBox.expand(child: ColoredBox(color: red)),
            ),
            transitionsBuilder: (context, animation, _, child) => fades
                ? FadeTransition(opacity: animation, child: child)
                : child,
          ),
        );
        await tester.pump();
        await tester.pump();

        // Nothing takes off while the page is fully transparent.
        if (fades) {
          await tester.pump(_frame);
        }

        expect(sizes, isNotEmpty);
        expect(sizes.toSet(), {const Size(100, 50)});
        await tester.pump(_halfway);
        expect(sizes.toSet(), hasLength(greaterThan(1)));
        await tester.pumpAndSettle();
      });
    }

    testWidgets('it goes on from where the element is when the page below, '
        'not painted before, takes it back on its way', (tester) async {
      final steps = <(String, double, double)>[];
      Widget shuttle(BuildContext context, MotionFlight flight) {
        return LayoutBuilder(
          builder: (context, constraints) => AnimatedBuilder(
            animation: flight.animation,
            builder: (context, _) {
              final value = flight.animation.value;

              return CustomPaint(
                painter: _Probe(() {
                  steps.add((
                    flight.direction.name,
                    flight.direction == MotionFlightDirection.forward
                        ? value
                        : 1 - value,
                    constraints.maxWidth,
                  ));
                }),
              );
            },
          ),
        );
      }

      final navigator = GlobalKey<NavigatorState>();
      final showsBelow = ValueNotifier(true);
      addTearDown(showsBelow.dispose);
      await tester.pumpWidget(
        MaterialApp(
          navigatorKey: navigator,
          home: ValueListenableBuilder(
            valueListenable: showsBelow,
            builder: (context, shows, child) =>
                Opacity(opacity: shows ? 1 : 0, child: child),
            child: Align(
              alignment: Alignment.topLeft,
              child: _holder('list', shuttle: shuttle),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      navigator.currentState!.push(
        PageRouteBuilder<void>(
          opaque: false,
          transitionDuration: const Duration(milliseconds: 400),
          reverseTransitionDuration: const Duration(milliseconds: 400),
          pageBuilder: (context, _, _) => Motion(
            tag: 'element',
            spec: const MotionSpec.route(curve: Curves.linear),
            flightShuttleBuilder: shuttle,
            child: const SizedBox.expand(child: ColoredBox(color: red)),
          ),
        ),
      );
      await tester.pump();
      await tester.pump();
      showsBelow.value = false;
      await tester.pump(const Duration(milliseconds: 240));
      navigator.currentState!.pop();
      await tester.pump();
      await tester.pump(_frame);
      await tester.pump(_frame);
      showsBelow.value = true;

      for (var frame = 0; frame < 4; frame++) {
        await tester.pump(_frame);
      }

      final back = steps.indexWhere((step) => step.$1 == 'reverse');
      expect(back, greaterThan(0));
      // How open it is, and how wide, change little by little.
      final (_, before, widthBefore) = steps[back - 1];

      for (final (_, open, width) in steps.sublist(back)) {
        expect(open, closeTo(before, 0.25));
        expect(width, closeTo(widthBefore, 0.25 * 700));
      }

      await tester.pumpAndSettle();
    });

    testWidgets('it is there in the frame the element takes off back to the '
        'page below', (tester) async {
      final boundary = GlobalKey();
      final navigator = await _open(tester, boundary, onDetail: _blueShuttle);
      await tester.pumpAndSettle();

      navigator.currentState!.pop();
      await tester.pump();

      // The page below comes back on screen: until it is in the scene, the
      // page that leaves keeps showing the element where it is.
      expect(await redArea(tester, boundary), _restingAt(_bottomRight));
      expect(await colorArea(tester, boundary, blue), isNull);

      // It takes off as soon as the page below is there, with its shuttle.
      await tester.pump(_frame);

      expect(await colorArea(tester, boundary, blue), _restingAt(_bottomRight));
      expect(await redArea(tester, boundary), isNull);

      await tester.pumpAndSettle();
    });

    for (final spec in [
      _linear,
      const MotionSpec.route(curve: Curves.linear),
    ]) {
      testWidgets('what it shows follows the element in the same frame, with '
          '$spec', (tester) async {
        const green = Color(0xFF00FF00);
        final boundary = GlobalKey();
        await _open(
          tester,
          boundary,
          spec: spec,
          // A mark that slides across the shuttle as the flight goes on.
          onDetail: (context, flight) {
            return ColoredBox(
              color: blue,
              child: AnimatedBuilder(
                animation: flight.animation,
                builder: (context, _) {
                  return Align(
                    alignment: Alignment(-1 + 2 * flight.animation.value, 0),
                    child: const ColoredBox(
                      color: green,
                      child: SizedBox(width: 10, height: 10),
                    ),
                  );
                },
              ),
            );
          },
        );
        await tester.pump();
        await tester.pump(_frame);

        for (var frame = 0; frame < 5; frame++) {
          await tester.pump(const Duration(milliseconds: 30));
          final area = (await colorArea(tester, boundary, blue))!;
          final mark = (await colorArea(tester, boundary, green))!;
          final shown = (mark.left - area.left) / (area.width - 10);

          expect(shown, closeTo(area.left / _bottomRight.dx, 0.02));
        }

        await tester.pumpAndSettle();
      });
    }

    testWidgets('it is there in the frame a holder is removed from the page', (
      tester,
    ) async {
      final boundary = GlobalKey();
      Widget scene({required bool opened}) {
        return RepaintBoundary(
          key: boundary,
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: MotionScope(
              child: MotionDefaults(
                spec: _linear,
                child: Stack(
                  children: [
                    Align(
                      alignment: Alignment.topLeft,
                      child: _holder('tile', shuttle: _blueShuttle),
                    ),
                    if (opened)
                      Align(
                        alignment: Alignment.bottomRight,
                        child: _holder('card'),
                      ),
                  ],
                ),
              ),
            ),
          ),
        );
      }

      await tester.pumpWidget(scene(opened: false));
      await tester.pumpWidget(scene(opened: true));
      await tester.pumpAndSettle();

      // The tile is hidden: it has built the shuttle that brings the element
      // back, ahead of it.
      await tester.pumpWidget(scene(opened: false));

      expect(await colorArea(tester, boundary, blue), _restingAt(_bottomRight));

      await tester.pumpAndSettle();

      expect(await colorArea(tester, boundary, blue), isNull);
      expect(await redArea(tester, boundary), _restingAt(_topLeft));
    });

    testWidgets('a shuttle built ahead of a flight that does not come is not '
        'shown', (tester) async {
      final boundary = GlobalKey();
      Widget scene({required bool secondOn}) {
        return RepaintBoundary(
          key: boundary,
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: MotionScope(
              child: MotionDefaults(
                spec: _linear,
                child: Stack(
                  children: [
                    Align(
                      alignment: Alignment.topLeft,
                      child: _holder('first', shuttle: _blueShuttle),
                    ),
                    Align(
                      alignment: Alignment.bottomRight,
                      child: MotionMode(
                        enabled: secondOn,
                        child: _holder('second'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      }

      await tester.pumpWidget(scene(secondOn: false));
      await tester.pumpWidget(scene(secondOn: true));
      await tester.pumpAndSettle();

      // Turned off, the second one lets go of the tag: the first one shows
      // the element again, in place, without a flight.
      await tester.pumpWidget(scene(secondOn: false));

      for (var frame = 0; frame < 5; frame++) {
        await tester.pump(_frame);

        expect(await colorArea(tester, boundary, blue), isNull);
      }

      await tester.pumpAndSettle();
    });
  });

  testWidgets('a shuttle stays for the whole flight back, after the page '
      'that built it is gone', (tester) async {
    final boundary = GlobalKey();
    // Far longer than the page that leaves.
    const slow = MotionSpec.curve(
      duration: Duration(milliseconds: 1500),
      curve: Curves.linear,
    );
    final navigator = await _open(
      tester,
      boundary,
      onDetail: _blueShuttle,
      spec: slow,
    );
    await tester.pumpAndSettle();

    navigator.currentState!.pop();
    await tester.pump();
    await tester.pump(_frame);

    for (var frame = 0; frame < 10; frame++) {
      await tester.pump(const Duration(milliseconds: 100));

      expect(await redArea(tester, boundary), isNull);
      expect(
        await colorArea(tester, boundary, blue),
        isBetween(_bottomRight, _topLeft),
      );
    }

    await tester.pumpAndSettle();

    expect(await colorArea(tester, boundary, blue), isNull);
    expect(await redArea(tester, boundary), _restingAt(_topLeft));
  });

  for (final interrupted in [false, true]) {
    final when = interrupted ? 'interrupted on the way' : 'at rest';

    testWidgets('a shuttle takes off for the way back at the size of the '
        'element, $when', (tester) async {
      final boundary = GlobalKey();
      final navigator = GlobalKey<NavigatorState>();
      Widget shaped(Size size, {MotionFlightShuttleBuilder? shuttle}) {
        return Motion(
          tag: 'element',
          flightShuttleBuilder: shuttle,
          child: ColoredBox(
            color: blue,
            child: SizedBox.fromSize(size: size),
          ),
        );
      }

      await tester.pumpWidget(
        RepaintBoundary(
          key: boundary,
          child: MaterialApp(
            navigatorKey: navigator,
            home: Align(
              alignment: Alignment.topLeft,
              child: shaped(const Size(50, 50)),
            ),
          ),
        ),
      );
      await tester.pump();
      navigator.currentState!.push(
        MaterialPageRoute<void>(
          builder: (context) {
            return Align(
              alignment: Alignment.bottomRight,
              child: shaped(
                const Size(300, 100),
                // The mark in the corner is distorted or gone when the shuttle
                // is not laid out at the size it is shown at.
                shuttle: (context, flight) => const ColoredBox(
                  color: blue,
                  child: Align(
                    alignment: Alignment.bottomRight,
                    child: ColoredBox(
                      color: Color(0xFF00FF00),
                      child: SizedBox(width: 10, height: 10),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      );

      if (interrupted) {
        await _toHalfway(tester);
      } else {
        await tester.pumpAndSettle();
      }

      var last = (await colorArea(tester, boundary, blue))!;
      navigator.currentState!.pop();
      var marks = 0;

      // The element is blue whatever shows it: from one frame to the next, it
      // neither vanishes nor jumps.
      for (var frame = 0; frame < 12; frame++) {
        await tester.pump(const Duration(milliseconds: 4));
        final area = (await colorArea(tester, boundary, blue))!;

        expect((area.topLeft - last.topLeft).distance, lessThan(40));
        expect((area.width - last.width).abs(), lessThan(20));
        last = area;
        final mark = await colorArea(tester, boundary, const Color(0xFF00FF00));

        if (mark != null) {
          marks++;
          expect(mark.width, moreOrLessEquals(10, epsilon: 2));
          expect(mark.height, moreOrLessEquals(10, epsilon: 2));
        }
      }

      expect(marks, greaterThan(8));

      await tester.pumpAndSettle();
    });
  }

  testWidgets('a finger that holds a flight still asks for no frame', (
    tester,
  ) async {
    Widget holder(double size) {
      return Motion(
        tag: 'element',
        transitionOnUserGestures: true,
        flightShuttleBuilder: _blueShuttle,
        child: SizedBox.square(dimension: size),
      );
    }

    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: navigator,
        home: Align(alignment: Alignment.topLeft, child: holder(50)),
      ),
    );
    navigator.currentState!.push(
      CupertinoPageRoute<void>(
        builder: (context) => Center(child: holder(200)),
      ),
    );
    await tester.pumpAndSettle();

    final gesture = await tester.startGesture(const Offset(5, 300));

    for (var step = 0; step < 5; step++) {
      await gesture.moveBy(const Offset(50, 0));
      await tester.pump(_frame);
    }

    // The shuttle may be laid out once more.
    await tester.pump(_frame);
    await tester.pump(_frame);

    final motions = tester.allRenderObjects.whereType<RenderMotion>();
    expect(motions.any((motion) => motion.isMoving), isTrue);
    expect(tester.binding.hasScheduledFrame, isFalse);

    await gesture.up();
    await tester.pumpAndSettle();
  });

  testWidgets('without a shuttle the two contents fade into one another', (
    tester,
  ) async {
    final boundary = GlobalKey();
    await _open(tester, boundary);
    await _toHalfway(tester);

    expect(await colorArea(tester, boundary, blue), isNull);
    expect(await redArea(tester, boundary), isBetween(_topLeft, _bottomRight));
    expect(_flights, isEmpty);

    await tester.pumpAndSettle();
  });
}
