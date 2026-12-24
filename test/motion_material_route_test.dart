import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:in_motion/in_motion.dart';

const _linear = MotionSpec.curve(
  duration: Duration(milliseconds: 200),
  curve: Curves.linear,
);
const _frame = Duration(milliseconds: 16);
const _halfway = Duration(milliseconds: 100);
const _red = Color(0xFFFF0000);

Widget _holder({
  double scale = 1,
  MotionResize resize = MotionResize.none,
  bool? transitionOnUserGestures,
}) {
  return Motion(
    tag: 'element',
    resize: resize,
    transitionOnUserGestures: transitionOnUserGestures,
    child: ColoredBox(
      color: _red,
      child: SizedBox(width: 100 * scale, height: 50 * scale),
    ),
  );
}

/// The bounding box of everything painted in red: where the shared element
/// is on screen, whichever widget shows it and whatever its page is doing.
Future<Rect?> _redArea(WidgetTester tester, GlobalKey boundary) {
  return tester.runAsync(() async {
    final render = boundary.currentContext!.findRenderObject()!;
    final image = await (render as RenderRepaintBoundary).toImage();
    final bytes = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    var left = image.width;
    var top = image.height;
    var right = -1;
    var bottom = -1;

    for (var y = 0; y < image.height; y++) {
      for (var x = 0; x < image.width; x++) {
        final index = (y * image.width + x) * 4;
        final isRed =
            bytes!.getUint8(index) > 200 &&
            bytes.getUint8(index + 1) < 60 &&
            bytes.getUint8(index + 2) < 60;

        if (isRed) {
          left = x < left ? x : left;
          top = y < top ? y : top;
          right = x > right ? x : right;
          bottom = y > bottom ? y : bottom;
        }
      }
    }

    image.dispose();

    return Rect.fromLTRB(
      left.toDouble(),
      top.toDouble(),
      right + 1.0,
      bottom + 1.0,
    );
  });
}

/// Mid-flight: one element of the right size, somewhere on the straight line
/// between the two resting places and at neither of them.
final Matcher _isOnTheWay = predicate<Rect?>((area) {
  // Half a pixel either way: the place on the way is not a whole number.
  if (area == null ||
      (area.width - 100).abs() > 1 ||
      (area.height - 50).abs() > 1) {
    return false;
  }

  final alongX = area.left / 700;
  final alongY = area.top / 550;

  return alongX > 0.1 && alongX < 0.9 && (alongX - alongY).abs() < 0.01;
}, 'a 100x50 area on the straight line between the two resting places');

void main() {
  for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
    testWidgets('an element shared by two material routes flies straight '
        'between its resting places on $platform', (tester) async {
      debugDefaultTargetPlatformOverride = platform;
      final navigator = GlobalKey<NavigatorState>();
      final boundary = GlobalKey();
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
            home: Align(alignment: Alignment.topLeft, child: _holder()),
          ),
        ),
      );

      navigator.currentState!.push(
        MaterialPageRoute<void>(
          builder: (context) {
            return Align(alignment: Alignment.bottomRight, child: _holder());
          },
        ),
      );
      await tester.pump();
      await tester.pump(_frame);
      await tester.pump(_halfway);

      expect(await _redArea(tester, boundary), _isOnTheWay);

      await tester.pumpAndSettle();

      expect(
        await _redArea(tester, boundary),
        const Rect.fromLTWH(700, 550, 100, 50),
      );

      navigator.currentState!.pop();
      await tester.pump();
      await tester.pump(_frame);
      await tester.pump(_halfway);

      expect(await _redArea(tester, boundary), _isOnTheWay);

      await tester.pumpAndSettle();

      expect(
        await _redArea(tester, boundary),
        const Rect.fromLTWH(0, 0, 100, 50),
      );
      debugDefaultTargetPlatformOverride = null;
    });
  }

  group('an element timed by the route transition', () {
    const transition = Duration(milliseconds: 400);
    // Far slower than the transition: an element that followed it instead
    // of the route would be nowhere near its place when the route lands.
    const slow = MotionSpec.curve(
      duration: Duration(seconds: 4),
      curve: Curves.linear,
    );
    const spec = MotionSpec.route(curve: Curves.linear, otherwise: slow);

    Route<void> page(Widget child) {
      return PageRouteBuilder<void>(
        transitionDuration: transition,
        reverseTransitionDuration: transition,
        pageBuilder: (context, animation, secondaryAnimation) => child,
      );
    }

    Future<GlobalKey<NavigatorState>> open(
      WidgetTester tester,
      GlobalKey boundary,
    ) async {
      final navigator = GlobalKey<NavigatorState>();
      await tester.pumpWidget(
        RepaintBoundary(
          key: boundary,
          child: MaterialApp(
            navigatorKey: navigator,
            builder: (context, child) {
              return MotionScope(
                child: MotionDefaults(spec: spec, child: child!),
              );
            },
            home: Align(alignment: Alignment.topLeft, child: _holder()),
          ),
        ),
      );
      navigator.currentState!.push(
        page(Align(alignment: Alignment.bottomRight, child: _holder())),
      );
      // The new page is built offstage first: it takes over on the next one.
      await tester.pump();
      await tester.pump(_frame);

      return navigator;
    }

    testWidgets('takes off and lands with the pushed route', (tester) async {
      final boundary = GlobalKey();
      await open(tester, boundary);

      await tester.pump(const Duration(milliseconds: 184));
      final halfway = (await _redArea(tester, boundary))!;

      expect(halfway, _isOnTheWay);
      expect(halfway.left / 700, closeTo(0.5, 0.1));

      await tester.pump(const Duration(milliseconds: 200));
      await tester.pump();

      expect(
        await _redArea(tester, boundary),
        const Rect.fromLTWH(700, 550, 100, 50),
      );
    });

    testWidgets('takes off and lands with the popped route', (tester) async {
      final boundary = GlobalKey();
      final navigator = await open(tester, boundary);
      await tester.pumpAndSettle();

      navigator.currentState!.pop();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      final halfway = (await _redArea(tester, boundary))!;

      expect(halfway, _isOnTheWay);
      expect(halfway.left / 700, closeTo(0.5, 0.1));

      await tester.pump(const Duration(milliseconds: 200));
      await tester.pump();

      expect(
        await _redArea(tester, boundary),
        const Rect.fromLTWH(0, 0, 100, 50),
      );
    });

    testWidgets('turns back with a route popped while it is pushed', (
      tester,
    ) async {
      final boundary = GlobalKey();
      final navigator = await open(tester, boundary);

      await tester.pump(const Duration(milliseconds: 184));
      navigator.currentState!.pop();
      await tester.pump();
      final turning = (await _redArea(tester, boundary))!;

      expect(turning, _isOnTheWay);

      await tester.pump(const Duration(milliseconds: 100));
      final back = (await _redArea(tester, boundary))!;

      expect(back.left, lessThan(turning.left));

      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump();

      expect(
        await _redArea(tester, boundary),
        const Rect.fromLTWH(0, 0, 100, 50),
      );
    });

    testWidgets('hands an element over within a page that comes in with its '
        'other spec', (tester) async {
      final navigator = GlobalKey<NavigatorState>();
      final selected = ValueNotifier(0);
      addTearDown(selected.dispose);
      final mark = find.byKey(const ValueKey('mark'));
      await tester.pumpWidget(
        MaterialApp(
          navigatorKey: navigator,
          builder: (context, child) {
            return MotionScope(
              child: MotionDefaults(spec: spec, child: child!),
            );
          },
          home: const SizedBox(),
        ),
      );
      navigator.currentState!.push(
        page(
          Align(
            alignment: Alignment.topLeft,
            child: ValueListenableBuilder<int>(
              valueListenable: selected,
              builder: (context, value, _) {
                return Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (var slot = 0; slot < 2; slot++)
                      SizedBox(
                        width: 200,
                        height: 50,
                        child: slot == value
                            ? const Align(
                                alignment: Alignment.topLeft,
                                child: Motion(
                                  tag: 'mark',
                                  child: SizedBox(
                                    key: ValueKey('mark'),
                                    width: 100,
                                    height: 50,
                                  ),
                                ),
                              )
                            : null,
                      ),
                  ],
                );
              },
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(_frame);

      // The page is still coming in when the mark moves to the other slot.
      selected.value = 1;
      await tester.pump();
      await tester.pump(_frame);
      await tester.pump(const Duration(milliseconds: 400));

      // Timed by the page, it would have landed with it.
      final left = tester.getTopLeft(mark).dx;

      expect(left, greaterThan(0));
      expect(left, lessThan(50));
    });

    testWidgets('moves within a page with its other spec', (tester) async {
      Widget at(Alignment alignment) {
        return Directionality(
          textDirection: TextDirection.ltr,
          child: Align(
            alignment: alignment,
            child: const Motion(
              spec: spec,
              child: SizedBox(key: ValueKey('box'), width: 100, height: 50),
            ),
          ),
        );
      }

      await tester.pumpWidget(at(Alignment.topLeft));
      await tester.pumpWidget(at(Alignment.topRight));
      await tester.pump(const Duration(seconds: 2));

      expect(
        tester.getTopLeft(find.byKey(const ValueKey('box'))).dx,
        closeTo(350, 1),
      );
    });
  });

  testWidgets('an element shared by two material routes morphs from one size '
      'to the other', (tester) async {
    final navigator = GlobalKey<NavigatorState>();
    final boundary = GlobalKey();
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
            child: _holder(resize: MotionResize.morph),
          ),
        ),
      ),
    );

    navigator.currentState!.push(
      MaterialPageRoute<void>(
        builder: (context) {
          return Align(
            alignment: Alignment.bottomRight,
            child: _holder(scale: 2, resize: MotionResize.morph),
          );
        },
      ),
    );
    await tester.pump();
    await tester.pump(_frame);
    await tester.pump(_halfway);
    final onTheWay = (await _redArea(tester, boundary))!;

    expect(onTheWay.width, inExclusiveRange(110, 190));
    expect(
      onTheWay.width / onTheWay.height,
      moreOrLessEquals(2, epsilon: 0.05),
    );
    expect(
      onTheWay.left / 600,
      moreOrLessEquals(onTheWay.top / 500, epsilon: 0.02),
    );

    await tester.pumpAndSettle();

    expect(
      await _redArea(tester, boundary),
      const Rect.fromLTWH(600, 500, 200, 100),
    );

    navigator.currentState!.pop();
    await tester.pumpAndSettle();

    expect(
      await _redArea(tester, boundary),
      const Rect.fromLTWH(0, 0, 100, 50),
    );
  });

  group('an element shared by two routes, during a back swipe', () {
    late GlobalKey<NavigatorState> navigator;
    late GlobalKey boundary;

    Future<TestGesture> openThenStartSwiping(
      WidgetTester tester, {
      bool travels = true,
      bool? belowTravels,
      bool? aboveTravels,
    }) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      navigator = GlobalKey<NavigatorState>();
      boundary = GlobalKey();
      await tester.pumpWidget(
        RepaintBoundary(
          key: boundary,
          child: MaterialApp(
            navigatorKey: navigator,
            builder: (context, child) {
              return MotionScope(
                child: MotionDefaults(
                  spec: _linear,
                  transitionOnUserGestures: travels,
                  child: child!,
                ),
              );
            },
            home: Align(
              alignment: Alignment.topLeft,
              child: _holder(transitionOnUserGestures: belowTravels),
            ),
          ),
        ),
      );
      navigator.currentState!.push(
        MaterialPageRoute<void>(
          builder: (context) {
            return Align(
              alignment: Alignment.bottomRight,
              child: _holder(transitionOnUserGestures: aboveTravels),
            );
          },
        ),
      );
      await tester.pumpAndSettle();
      final gesture = await tester.startGesture(const Offset(5, 300));
      await gesture.moveBy(const Offset(50, 0));
      await tester.pump();

      return gesture;
    }

    testWidgets('follows the finger towards where it came from', (
      tester,
    ) async {
      final gesture = await openThenStartSwiping(tester);

      await gesture.moveBy(const Offset(150, 0));
      await tester.pump();
      final early = (await _redArea(tester, boundary))!;

      expect(early, _isOnTheWay);

      await gesture.moveBy(const Offset(300, 0));
      await tester.pump();
      final later = (await _redArea(tester, boundary))!;

      expect(later, _isOnTheWay);
      expect(later.left, lessThan(early.left - 100));

      // Standing still, it stays where the finger left it.
      await tester.pump(const Duration(milliseconds: 500));

      expect(await _redArea(tester, boundary), later);

      await gesture.up();
      await tester.pumpAndSettle();

      expect(navigator.currentState!.canPop(), isFalse);
      expect(
        await _redArea(tester, boundary),
        const Rect.fromLTWH(0, 0, 100, 50),
      );
      debugDefaultTargetPlatformOverride = null;
    });

    testWidgets('goes back to its place when the swipe is abandoned', (
      tester,
    ) async {
      final gesture = await openThenStartSwiping(tester);

      await gesture.moveBy(const Offset(100, 0));
      await tester.pump();

      expect(await _redArea(tester, boundary), _isOnTheWay);

      await gesture.up();
      await tester.pumpAndSettle();

      expect(navigator.currentState!.canPop(), isTrue);
      expect(
        await _redArea(tester, boundary),
        const Rect.fromLTWH(700, 550, 100, 50),
      );
      debugDefaultTargetPlatformOverride = null;
    });

    testWidgets('stays in each page by default, and lands without a flight', (
      tester,
    ) async {
      final gesture = await openThenStartSwiping(tester, travels: false);

      await gesture.moveBy(const Offset(200, 0));
      await tester.pump();
      final motions = tester
          .renderObjectList<RenderMotion>(find.byType(Motion))
          .toList();

      expect(motions, hasLength(2));
      expect(motions.where((motion) => motion.isSuppressed), isEmpty);
      expect(motions.where((motion) => motion.isMoving), isEmpty);
      expect(await _redArea(tester, boundary), isNot(_isOnTheWay));

      await gesture.moveBy(const Offset(400, 0));
      await gesture.up();

      for (var frame = 0; frame < 30; frame++) {
        await tester.pump(_frame);

        expect(
          tester
              .renderObjectList<RenderMotion>(find.byType(Motion))
              .where((motion) => motion.isMoving),
          isEmpty,
        );
      }

      await tester.pumpAndSettle();

      expect(navigator.currentState!.canPop(), isFalse);
      expect(
        await _redArea(tester, boundary),
        const Rect.fromLTWH(0, 0, 100, 50),
      );
      debugDefaultTargetPlatformOverride = null;
    });

    for (final (below, above) in [(false, null), (null, false)]) {
      final end = below == false ? 'below' : 'in the dragged route';

      testWidgets('stays in each page when the motion $end refuses', (
        tester,
      ) async {
        final gesture = await openThenStartSwiping(
          tester,
          belowTravels: below,
          aboveTravels: above,
        );

        await gesture.moveBy(const Offset(200, 0));
        await tester.pump();
        final motions = tester
            .renderObjectList<RenderMotion>(find.byType(Motion))
            .toList();

        expect(motions.where((motion) => motion.isSuppressed), isEmpty);
        expect(motions.where((motion) => motion.isMoving), isEmpty);
        expect(await _redArea(tester, boundary), isNot(_isOnTheWay));

        await gesture.up();
        await tester.pumpAndSettle();
        debugDefaultTargetPlatformOverride = null;
      });
    }

    testWidgets('hides the element below again when the swipe is abandoned', (
      tester,
    ) async {
      final gesture = await openThenStartSwiping(tester, travels: false);

      await gesture.moveBy(const Offset(100, 0));
      await tester.pump();
      await gesture.up();
      await tester.pumpAndSettle();

      expect(navigator.currentState!.canPop(), isTrue);
      expect(
        await _redArea(tester, boundary),
        const Rect.fromLTWH(700, 550, 100, 50),
      );

      // The element still flies back when the route is popped otherwise.
      navigator.currentState!.pop();
      await tester.pump();
      await tester.pump(_halfway);

      expect(await _redArea(tester, boundary), _isOnTheWay);

      await tester.pumpAndSettle();
      debugDefaultTargetPlatformOverride = null;
    });
  });

  group(
    'an element shared by two routes, during an Android predictive back',
    () {
      Future<void> send(
        WidgetTester tester,
        String method, [
        Object? arguments,
      ]) {
        return tester.binding.defaultBinaryMessenger.handlePlatformMessage(
          'flutter/backgesture',
          const StandardMethodCodec().encodeMethodCall(
            MethodCall(method, arguments),
          ),
          (_) {},
        );
      }

      Map<String, Object?> event(double progress) {
        return {
          'touchOffset': <double>[5 + 300 * progress, 300],
          'progress': progress,
          'swipeEdge': 0,
        };
      }

      testWidgets('follows the gesture towards where it came from', (
        tester,
      ) async {
        const travels = true;
        debugDefaultTargetPlatformOverride = TargetPlatform.android;
        final navigator = GlobalKey<NavigatorState>();
        final boundary = GlobalKey();
        await tester.pumpWidget(
          RepaintBoundary(
            key: boundary,
            child: MaterialApp(
              navigatorKey: navigator,
              theme: ThemeData(
                pageTransitionsTheme: const PageTransitionsTheme(
                  builders: {
                    TargetPlatform.android:
                        PredictiveBackPageTransitionsBuilder(),
                  },
                ),
              ),
              builder: (context, child) {
                return MotionScope(
                  child: MotionDefaults(
                    spec: _linear,
                    transitionOnUserGestures: travels,
                    child: child!,
                  ),
                );
              },
              home: Align(alignment: Alignment.topLeft, child: _holder()),
            ),
          ),
        );
        navigator.currentState!.push(
          MaterialPageRoute<void>(
            builder: (context) {
              return Align(alignment: Alignment.bottomRight, child: _holder());
            },
          ),
        );
        await tester.pumpAndSettle();

        await send(tester, 'startBackGesture', event(0));
        await tester.pump();
        await send(tester, 'updateBackGestureProgress', event(0.3));
        await tester.pump();
        final early = (await _redArea(tester, boundary))!;
        await send(tester, 'updateBackGestureProgress', event(0.8));
        await tester.pump();
        final later = (await _redArea(tester, boundary))!;

        expect(early, _isOnTheWay);
        expect(later, _isOnTheWay);
        expect(later.left, lessThan(early.left - 100));

        await send(tester, 'commitBackGesture');
        await tester.pumpAndSettle();

        expect(navigator.currentState!.canPop(), isFalse);
        expect(
          await _redArea(tester, boundary),
          const Rect.fromLTWH(0, 0, 100, 50),
        );
        debugDefaultTargetPlatformOverride = null;
      });
    },
  );
}
