import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoPageRoute;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in_motion/in_motion.dart';

import 'support/found.dart';
import 'support/red_area.dart';

const _frame = Duration(milliseconds: 16);
const _topLeft = Offset.zero;
const _bottomRight = Offset(700, 550);

Rect _restingAt(Offset place) => place & const Size(100, 50);

Widget _holder(Alignment alignment, {required bool travels}) {
  return Align(
    alignment: alignment,
    child: Motion(
      tag: 'element',
      transitionOnUserGestures: travels,
      child: const ColoredBox(
        color: red,
        child: SizedBox(width: 100, height: 50),
      ),
    ),
  );
}

/// An app without a scope nor a spec, whose pages are Cupertino ones, on its
/// second page.
Future<NavigatorState> _open(
  WidgetTester tester,
  GlobalKey boundary, {
  bool travels = false,
  bool fullscreenDialog = false,
}) async {
  await tester.pumpWidget(
    RepaintBoundary(
      key: boundary,
      child: WidgetsApp(
        color: blue,
        pageRouteBuilder: <T>(settings, builder) {
          return CupertinoPageRoute<T>(settings: settings, builder: builder);
        },
        home: _holder(Alignment.topLeft, travels: travels),
      ),
    ),
  );
  await tester.pump();
  final navigator = tester.state<NavigatorState>(find.byType(Navigator));
  navigator.push(
    CupertinoPageRoute<void>(
      fullscreenDialog: fullscreenDialog,
      builder: (context) => _holder(Alignment.bottomRight, travels: travels),
    ),
  );
  await tester.pump();
  await tester.pump(_frame);

  return navigator;
}

Future<TestGesture> _swipe(WidgetTester tester, double distance) async {
  final gesture = await tester.startGesture(const Offset(5, 300));
  await gesture.moveBy(const Offset(30, 0));
  await tester.pump(_frame);
  await gesture.moveBy(Offset(distance - 30, 0));
  await tester.pump(_frame);

  return gesture;
}

void main() {
  final onIOS = TargetPlatformVariant.only(TargetPlatform.iOS);

  for (final fullscreenDialog in [false, true]) {
    final page = fullscreenDialog ? 'a full screen dialog' : 'a page';

    testWidgets('an element flies to $page and back with the transition', (
      tester,
    ) async {
      final boundary = GlobalKey();
      final navigator = await _open(
        tester,
        boundary,
        fullscreenDialog: fullscreenDialog,
      );
      await tester.pump(const Duration(milliseconds: 200));

      expect(
        await redArea(tester, boundary),
        isBetween(_topLeft, _bottomRight),
      );

      await tester.pumpAndSettle();

      expect(await redArea(tester, boundary), _restingAt(_bottomRight));

      navigator.pop();
      await tester.pump();
      await tester.pump(_frame);
      await tester.pump(const Duration(milliseconds: 200));

      expect(
        await redArea(tester, boundary),
        isBetween(_bottomRight, _topLeft),
      );

      await tester.pumpAndSettle();

      expect(await redArea(tester, boundary), _restingAt(_topLeft));
    }, variant: onIOS);
  }

  testWidgets('an element that travels follows the swipe, then flies on from '
      'where the finger leaves it', (tester) async {
    final boundary = GlobalKey();
    final navigator = await _open(tester, boundary, travels: true);
    await tester.pumpAndSettle();
    final gesture = await _swipe(tester, 500);
    final dragged = found(await redArea(tester, boundary));

    expect(dragged, isBetween(_bottomRight, _topLeft));

    await gesture.up();
    var last = dragged.left;

    // It never jumps nor turns back.
    for (var frame = 0; frame < 60; frame++) {
      await tester.pump(_frame);
      final left = found(await redArea(tester, boundary)).left;

      expect(left, lessThanOrEqualTo(last + 1));
      expect(last - left, lessThan(80));
      last = left;
    }

    await tester.pumpAndSettle();

    expect(navigator.canPop(), isFalse);
    expect(await redArea(tester, boundary), _restingAt(_topLeft));
  }, variant: onIOS);

  testWidgets(
    'a shuttle and a child that reflows follow the finger in the same '
    'frame',
    (tester) async {
      const green = Color(0xFF00FF00);
      final boundary = GlobalKey();
      Widget holder(Alignment alignment, Size size, {required bool shuttle}) {
        return Align(
          alignment: alignment,
          child: Motion(
            tag: 'element',
            transitionOnUserGestures: true,
            resize: MotionResize.reflow,
            // A mark goes across the shuttle along with its animation.
            flightShuttleBuilder: !shuttle
                ? null
                : (context, flight) => ColoredBox(
                    color: red,
                    child: AnimatedBuilder(
                      animation: flight.animation,
                      builder: (context, _) => Align(
                        alignment: Alignment(
                          -1 + 2 * flight.animation.value,
                          0,
                        ),
                        child: const ColoredBox(
                          color: green,
                          child: SizedBox(width: 10, height: 10),
                        ),
                      ),
                    ),
                  ),
            child: SizedBox.fromSize(
              size: size,
              child: SizedBox.expand(key: ValueKey(size)),
            ),
          ),
        );
      }

      await tester.pumpWidget(
        RepaintBoundary(
          key: boundary,
          child: WidgetsApp(
            color: blue,
            pageRouteBuilder: <T>(settings, builder) {
              return CupertinoPageRoute<T>(
                settings: settings,
                builder: builder,
              );
            },
            home: holder(
              Alignment.topLeft,
              const Size(100, 100),
              shuttle: false,
            ),
          ),
        ),
      );
      await tester.pump();
      const large = Size(300, 200);
      tester
          .state<NavigatorState>(find.byType(Navigator))
          .push(
            CupertinoPageRoute<void>(
              builder: (context) {
                return holder(Alignment.bottomRight, large, shuttle: true);
              },
            ),
          );
      await tester.pumpAndSettle();
      final gesture = await _swipe(tester, 80);
      await tester.pump(_frame);

      for (var step = 0; step < 8; step++) {
        await gesture.moveBy(const Offset(50, 0));
        await tester.pump(_frame);
        final area = found(await redArea(tester, boundary));
        final mark = found(await colorArea(tester, boundary, green));
        final along = 1 - area.left / 500;

        expect(
          (mark.left - area.left) / (area.width - 10),
          closeTo(along, 0.02),
        );
        expect(
          tester
              .renderObject<RenderBox>(find.byKey(const ValueKey(large)))
              .size
              .width,
          closeTo(area.width, 2),
        );
      }

      await gesture.up();
      await tester.pumpAndSettle();
    },
    variant: onIOS,
  );

  for (final travels in [false, true]) {
    final how = travels ? 'followed by the element' : 'it does not follow';

    testWidgets('an abandoned swipe, $how, leaves the element in its page', (
      tester,
    ) async {
      final boundary = GlobalKey();
      final navigator = await _open(tester, boundary, travels: travels);
      await tester.pumpAndSettle();
      final gesture = await _swipe(tester, 150);
      await tester.pump(const Duration(milliseconds: 300));
      await gesture.up();
      await tester.pumpAndSettle();

      expect(navigator.canPop(), isTrue);
      expect(await redArea(tester, boundary), _restingAt(_bottomRight));
    }, variant: onIOS);
  }

  testWidgets('an element that does not travel is back in place after a '
      'swipe', (tester) async {
    final boundary = GlobalKey();
    final navigator = await _open(tester, boundary);
    await tester.pumpAndSettle();
    final gesture = await _swipe(tester, 500);
    await gesture.up();
    await tester.pumpAndSettle();

    expect(navigator.canPop(), isFalse);
    expect(await redArea(tester, boundary), _restingAt(_topLeft));
  }, variant: onIOS);
}
