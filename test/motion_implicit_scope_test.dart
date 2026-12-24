import 'package:flutter_test/flutter_test.dart';
import 'package:in_motion/in_motion.dart';
import 'package:material_ui/material_ui.dart';

import 'support/found.dart';
import 'support/red_area.dart';

const _linear = MotionSpec.curve(
  duration: Duration(milliseconds: 200),
  curve: Curves.linear,
);
const _frame = Duration(milliseconds: 16);
const _halfway = Duration(milliseconds: 100);

const _topLeft = Offset.zero;
const _bottomRight = Offset(700, 550);
const _center = Offset(350, 275);

Rect _restingAt(Offset place) => place & const Size(100, 50);

Widget _holder({MotionFlightShuttleBuilder? shuttle}) {
  return Motion(
    tag: 'element',
    spec: _linear,
    flightShuttleBuilder: shuttle,
    child: const ColoredBox(
      color: red,
      child: SizedBox(width: 100, height: 50),
    ),
  );
}

Widget _at(Alignment alignment) {
  return Align(alignment: alignment, child: _holder());
}

/// An app without any `MotionScope`.
Widget _app({
  required GlobalKey boundary,
  required GlobalKey<NavigatorState> navigator,
  required Widget home,
}) {
  return RepaintBoundary(
    key: boundary,
    child: MaterialApp(navigatorKey: navigator, home: home),
  );
}

Future<void> _toHalfway(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(_frame);
  await tester.pump(_halfway);
}

void main() {
  group('without a MotionScope', () {
    testWidgets('an element flies between two routes and back', (tester) async {
      final boundary = GlobalKey();
      final navigator = GlobalKey<NavigatorState>();
      await tester.pumpWidget(
        _app(
          boundary: boundary,
          navigator: navigator,
          home: _at(Alignment.topLeft),
        ),
      );
      await tester.pump();

      navigator.state.push(
        MaterialPageRoute<void>(
          builder: (context) => _at(Alignment.bottomRight),
        ),
      );
      await _toHalfway(tester);

      expect(
        await redArea(tester, boundary),
        isBetween(_topLeft, _bottomRight),
      );

      await tester.pumpAndSettle();

      expect(await redArea(tester, boundary), _restingAt(_bottomRight));

      navigator.state.pop();
      await _toHalfway(tester);

      expect(
        await redArea(tester, boundary),
        isBetween(_bottomRight, _topLeft),
      );

      await tester.pumpAndSettle();

      expect(await redArea(tester, boundary), _restingAt(_topLeft));
    });

    testWidgets('an element hands over within a page', (tester) async {
      final boundary = GlobalKey();
      final navigator = GlobalKey<NavigatorState>();
      final opened = ValueNotifier(false);
      addTearDown(opened.dispose);
      await tester.pumpWidget(
        _app(
          boundary: boundary,
          navigator: navigator,
          home: ValueListenableBuilder<bool>(
            valueListenable: opened,
            builder: (context, isOpened, _) {
              return Stack(
                children: [
                  _at(Alignment.topLeft),
                  if (isOpened) _at(Alignment.bottomRight),
                ],
              );
            },
          ),
        ),
      );
      await tester.pump();

      opened.value = true;
      await tester.pump();
      await tester.pump(_halfway);

      expect(
        await redArea(tester, boundary),
        isBetween(_topLeft, _bottomRight),
      );

      await tester.pumpAndSettle();

      expect(await redArea(tester, boundary), _restingAt(_bottomRight));
    });

    testWidgets('an element flies above a dialog it flies into', (
      tester,
    ) async {
      final boundary = GlobalKey();
      final navigator = GlobalKey<NavigatorState>();
      await tester.pumpWidget(
        _app(
          boundary: boundary,
          navigator: navigator,
          home: _at(Alignment.topLeft),
        ),
      );
      await tester.pump();

      showDialog<void>(
        context: found(navigator.currentContext),
        // An opaque barrier: an element below it would not be seen.
        barrierColor: const Color(0xFF000000),
        builder: (context) => Center(child: _holder()),
      );
      await tester.pump();
      await tester.pump(_frame);
      await tester.pump(const Duration(milliseconds: 40));

      expect(await redArea(tester, boundary), isBetween(_topLeft, _center));

      await tester.pumpAndSettle();

      expect(await redArea(tester, boundary), _restingAt(_center));
    });

    testWidgets('an element flies between the routes of a nested navigator', (
      tester,
    ) async {
      final boundary = GlobalKey();
      final navigator = GlobalKey<NavigatorState>();
      final nested = GlobalKey<NavigatorState>();
      await tester.pumpWidget(
        _app(
          boundary: boundary,
          navigator: navigator,
          home: Navigator(
            key: nested,
            onGenerateRoute: (settings) {
              return MaterialPageRoute<void>(
                builder: (context) => _at(Alignment.topLeft),
              );
            },
          ),
        ),
      );
      await tester.pump();

      nested.state.push(
        MaterialPageRoute<void>(
          builder: (context) => _at(Alignment.bottomRight),
        ),
      );
      await _toHalfway(tester);

      expect(
        await redArea(tester, boundary),
        isBetween(_topLeft, _bottomRight),
      );

      await tester.pumpAndSettle();

      expect(await redArea(tester, boundary), _restingAt(_bottomRight));
    });

    testWidgets('by default, a flight between routes lands with the page, and '
        'a move within a page is a spring', (tester) async {
      final boundary = GlobalKey();
      final navigator = GlobalKey<NavigatorState>();
      const box = ValueKey('box');
      Widget plain(Alignment alignment) {
        return Align(
          alignment: alignment,
          child: const Motion(
            tag: 'element',
            child: ColoredBox(
              key: box,
              color: red,
              child: SizedBox(width: 100, height: 50),
            ),
          ),
        );
      }

      final alignment = ValueNotifier(Alignment.topLeft);
      addTearDown(alignment.dispose);
      await tester.pumpWidget(
        _app(
          boundary: boundary,
          navigator: navigator,
          home: ValueListenableBuilder<Alignment>(
            valueListenable: alignment,
            builder: (context, value, _) => plain(value),
          ),
        ),
      );
      await tester.pump();

      // A page that takes a second to come in: far longer than the spring.
      navigator.state.push(
        PageRouteBuilder<void>(
          transitionDuration: const Duration(seconds: 1),
          reverseTransitionDuration: const Duration(seconds: 1),
          pageBuilder: (context, animation, secondaryAnimation) {
            return plain(Alignment.bottomRight);
          },
        ),
      );
      await tester.pump();
      await tester.pump(_frame);
      await tester.pump(const Duration(milliseconds: 600));

      expect(
        await redArea(tester, boundary),
        isBetween(_topLeft, _bottomRight),
      );

      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump();

      expect(await redArea(tester, boundary), _restingAt(_bottomRight));

      navigator.state.pop();
      await tester.pumpAndSettle();

      // Within the page, the spring settles in well under a second.
      alignment.value = Alignment.topRight;
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 700));

      expect(
        (tester.getTopLeft(find.byKey(box)) - const Offset(700, 0)).distance,
        lessThan(1),
      );
    });

    testWidgets('a shuttle is shown, from the frame the element takes off', (
      tester,
    ) async {
      final boundary = GlobalKey();
      final navigator = GlobalKey<NavigatorState>();
      await tester.pumpWidget(
        _app(
          boundary: boundary,
          navigator: navigator,
          home: _at(Alignment.topLeft),
        ),
      );
      await tester.pump();

      navigator.state.push(
        MaterialPageRoute<void>(
          builder: (context) {
            return Align(
              alignment: Alignment.bottomRight,
              child: _holder(
                shuttle: (context, flight) => const ColoredBox(color: blue),
              ),
            );
          },
        ),
      );
      await tester.pump();
      await tester.pump(_frame);

      expect(await colorArea(tester, boundary, blue), _restingAt(_topLeft));

      await tester.pumpAndSettle();

      expect(await redArea(tester, boundary), _restingAt(_bottomRight));
    });
  });

  testWidgets(
    'without a MotionScope, a child that changes parent travels above '
    'the one it leaves',
    (tester) async {
      final boundary = GlobalKey();
      final navigator = GlobalKey<NavigatorState>();
      final child = GlobalKey();
      final inSecond = ValueNotifier(true);
      addTearDown(inSecond.dispose);
      Widget column({required bool holds}) {
        return Container(
          width: 200,
          height: 300,
          color: const Color(0xFF00FF00),
          alignment: Alignment.topLeft,
          child: holds
              ? Motion(
                  key: child,
                  spec: _linear,
                  child: const ColoredBox(
                    color: red,
                    child: SizedBox(width: 100, height: 50),
                  ),
                )
              : null,
        );
      }

      await tester.pumpWidget(
        _app(
          boundary: boundary,
          navigator: navigator,
          home: Align(
            alignment: Alignment.topLeft,
            child: ValueListenableBuilder<bool>(
              valueListenable: inSecond,
              builder: (context, value, _) => Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  column(holds: !value),
                  column(holds: value),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      // To the first column, which is painted before the second.
      inSecond.value = false;
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(
        await redArea(tester, boundary),
        const Rect.fromLTWH(150, 0, 100, 50),
      );

      await tester.pumpAndSettle();

      expect(await redArea(tester, boundary), _restingAt(Offset.zero));
    },
  );

  testWidgets('an element travels with the curve of the motion it goes to', (
    tester,
  ) async {
    final boundary = GlobalKey();
    final navigator = GlobalKey<NavigatorState>();
    Widget holder(Alignment alignment, Curve curve) {
      return Align(
        alignment: alignment,
        child: Motion(
          tag: 'element',
          spec: MotionSpec.route(curve: curve),
          child: const ColoredBox(
            color: red,
            child: SizedBox(width: 100, height: 50),
          ),
        ),
      );
    }

    await tester.pumpWidget(
      _app(
        boundary: boundary,
        navigator: navigator,
        // Slow to start on the way back, fast on the way in.
        home: holder(Alignment.topLeft, Curves.easeInCubic),
      ),
    );
    await tester.pump();
    navigator.state.push(
      PageRouteBuilder<void>(
        transitionDuration: const Duration(milliseconds: 400),
        reverseTransitionDuration: const Duration(milliseconds: 400),
        pageBuilder: (context, animation, secondaryAnimation) {
          return holder(Alignment.bottomRight, Curves.easeOutCubic);
        },
      ),
    );
    await tester.pump();
    await tester.pump(_frame);
    await tester.pump(const Duration(milliseconds: 184));

    expect(found(await redArea(tester, boundary)).left, greaterThan(560));

    await tester.pumpAndSettle();
    navigator.state.pop();
    await tester.pump();
    await tester.pump(_frame);
    await tester.pump(const Duration(milliseconds: 184));

    // Halfway through, it has hardly left.
    expect(found(await redArea(tester, boundary)).left, greaterThan(560));

    await tester.pumpAndSettle();
  });

  group('the scope of the app', () {
    // There is no MotionScope in these tests: every scope is the one of the
    // app.
    int implicitScopes(WidgetTester tester) {
      return tester.allRenderObjects.whereType<RenderMotionScope>().length;
    }

    testWidgets('is there while motions with a tag need it, and only then', (
      tester,
    ) async {
      final shown = ValueNotifier(false);
      addTearDown(shown.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: ValueListenableBuilder<bool>(
            valueListenable: shown,
            builder: (context, isShown, _) {
              return isShown ? _at(Alignment.topLeft) : const SizedBox();
            },
          ),
        ),
      );

      expect(implicitScopes(tester), 0);

      shown.value = true;
      await tester.pump();
      await tester.pump();

      expect(implicitScopes(tester), 1);

      shown.value = false;
      await tester.pump();
      await tester.pump();

      expect(implicitScopes(tester), 0);

      // And again, with a new one.
      shown.value = true;
      await tester.pump();
      await tester.pump();

      expect(implicitScopes(tester), 1);
    });

    testWidgets('keeps the tags of a holder replaced in the same frame', (
      tester,
    ) async {
      final boundary = GlobalKey();
      final navigator = GlobalKey<NavigatorState>();
      final slot = ValueNotifier(0);
      addTearDown(slot.dispose);
      await tester.pumpWidget(
        _app(
          boundary: boundary,
          navigator: navigator,
          home: ValueListenableBuilder<int>(
            valueListenable: slot,
            builder: (context, value, _) {
              // A new widget each time, at another place: only its tag
              // links it to the one it replaces.
              return Align(
                key: ValueKey(value),
                alignment: value == 0
                    ? Alignment.topLeft
                    : Alignment.bottomRight,
                child: _holder(),
              );
            },
          ),
        ),
      );
      await tester.pump();

      slot.value = 1;
      await tester.pump();
      await tester.pump(_halfway);

      expect(
        await redArea(tester, boundary),
        isBetween(_topLeft, _bottomRight),
      );
      expect(implicitScopes(tester), 1);

      await tester.pumpAndSettle();

      expect(await redArea(tester, boundary), _restingAt(_bottomRight));
    });

    testWidgets('keeps the tags of a route replaced by another', (
      tester,
    ) async {
      final boundary = GlobalKey();
      final navigator = GlobalKey<NavigatorState>();
      await tester.pumpWidget(
        _app(
          boundary: boundary,
          navigator: navigator,
          home: _at(Alignment.topLeft),
        ),
      );
      await tester.pump();

      navigator.state.pushReplacement(
        MaterialPageRoute<void>(
          builder: (context) => _at(Alignment.bottomRight),
        ),
      );
      await _toHalfway(tester);

      expect(
        await redArea(tester, boundary),
        isBetween(_topLeft, _bottomRight),
      );

      await tester.pumpAndSettle();

      expect(await redArea(tester, boundary), _restingAt(_bottomRight));
      expect(implicitScopes(tester), 1);
    });

    testWidgets(
      'it is there from the first frame of an app built outside one',
      (tester) async {
        // As `runApp` does.
        tester.binding.attachRootWidget(
          tester.binding.wrapWithDefaultView(
            _app(
              boundary: GlobalKey(),
              navigator: GlobalKey<NavigatorState>(),
              home: _at(Alignment.topLeft),
            ),
          ),
        );
        found(
          tester.binding.buildOwner,
        ).buildScope(found(tester.binding.rootElement));

        expect(tester.takeException(), isNull);
        expect(find.byType(Motion), findsOneWidget);

        await tester.idle();
        await tester.pump();

        expect(implicitScopes(tester), 1);
      },
    );
  });
}
