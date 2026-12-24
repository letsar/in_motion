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
const _center = Offset(350, 275);

Rect _restingAt(Offset place) => place & const Size(100, 50);

Widget _holder({Key? key}) {
  return Motion(
    tag: 'element',
    child: ColoredBox(
      key: key,
      color: red,
      child: const SizedBox(width: 100, height: 50),
    ),
  );
}

Widget _at(Alignment alignment) {
  return Align(alignment: alignment, child: _holder());
}

Route<void> _page(Alignment alignment) {
  return MaterialPageRoute<void>(builder: (context) => _at(alignment));
}

/// The spec of the scopes, set by each group.
MotionSpec _spec = _linear;

/// An app whose scope is above its navigator, showing [home].
Widget _app({
  required GlobalKey boundary,
  GlobalKey<NavigatorState>? navigator,
  required Widget home,
}) {
  return RepaintBoundary(
    key: boundary,
    child: MaterialApp(
      navigatorKey: navigator,
      builder: (context, child) => MotionScope(
        child: MotionDefaults(spec: _spec, child: child!),
      ),
      home: home,
    ),
  );
}

/// Lets the next route be built, then waits for [time] of the flight: by
/// default half of a flight that does not follow the route.
Future<void> _toHalfway(WidgetTester tester, [Duration time = _halfway]) async {
  await tester.pump();
  await tester.pump(_frame);
  await tester.pump(time);
}

/// A dialog comes in in 150 milliseconds: a flight that follows it is nearly
/// over by the middle of one that does not.
const _earlyInDialog = Duration(milliseconds: 40);

void main() {
  for (final spec in [_linear, const MotionSpec.route(otherwise: _linear)]) {
    group('with $spec', () {
      setUp(() => _spec = spec);

      testWidgets('an element flies to a route that replaces its own', (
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

        navigator.currentState!.pushReplacement(_page(Alignment.bottomRight));
        await _toHalfway(tester);

        expect(
          await redArea(tester, boundary),
          isBetween(_topLeft, _bottomRight),
        );

        await tester.pumpAndSettle();

        expect(await redArea(tester, boundary), _restingAt(_bottomRight));
        expect(navigator.currentState!.canPop(), isFalse);
      });

      testWidgets('an element flies back over the routes popped at once', (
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
        navigator.currentState!.push(_page(Alignment.bottomRight));
        await tester.pumpAndSettle();
        navigator.currentState!.push(_page(Alignment.center));
        await tester.pumpAndSettle();

        expect(await redArea(tester, boundary), _restingAt(_center));

        navigator.currentState!.popUntil((route) => route.isFirst);
        await _toHalfway(tester);

        expect(await redArea(tester, boundary), isBetween(_center, _topLeft));

        await tester.pumpAndSettle();

        expect(await redArea(tester, boundary), _restingAt(_topLeft));
      });

      for (final scopeInside in [false, true]) {
        final where = scopeInside
            ? 'with a scope inside it'
            : 'with the scope of the app';

        testWidgets('an element flies between the routes of a nested navigator '
            '$where', (tester) async {
          final boundary = GlobalKey();
          final nested = GlobalKey<NavigatorState>();
          Widget navigator = Navigator(
            key: nested,
            onGenerateRoute: (settings) => _page(Alignment.topLeft),
          );

          if (scopeInside) {
            navigator = MotionScope(
              child: MotionDefaults(spec: _spec, child: navigator),
            );
          }

          await tester.pumpWidget(_app(boundary: boundary, home: navigator));

          nested.currentState!.push(_page(Alignment.bottomRight));
          await _toHalfway(tester);

          expect(
            await redArea(tester, boundary),
            isBetween(_topLeft, _bottomRight),
          );

          await tester.pumpAndSettle();

          expect(await redArea(tester, boundary), _restingAt(_bottomRight));

          nested.currentState!.pop();
          await _toHalfway(tester);

          expect(
            await redArea(tester, boundary),
            isBetween(_bottomRight, _topLeft),
          );

          await tester.pumpAndSettle();

          expect(await redArea(tester, boundary), _restingAt(_topLeft));
        });
      }

      testWidgets('an element flies between pages of a declarative navigator', (
        tester,
      ) async {
        final boundary = GlobalKey();
        final open = ValueNotifier(false);
        addTearDown(open.dispose);
        await tester.pumpWidget(
          _app(
            boundary: boundary,
            home: ValueListenableBuilder<bool>(
              valueListenable: open,
              builder: (context, isOpen, _) {
                return Navigator(
                  pages: [
                    MaterialPage<void>(
                      key: const ValueKey('list'),
                      child: _at(Alignment.topLeft),
                    ),
                    if (isOpen)
                      MaterialPage<void>(
                        key: const ValueKey('detail'),
                        child: _at(Alignment.bottomRight),
                      ),
                  ],
                  onDidRemovePage: (page) {},
                );
              },
            ),
          ),
        );

        open.value = true;
        await _toHalfway(tester);

        expect(
          await redArea(tester, boundary),
          isBetween(_topLeft, _bottomRight),
        );

        await tester.pumpAndSettle();

        expect(await redArea(tester, boundary), _restingAt(_bottomRight));

        open.value = false;
        await _toHalfway(tester);

        expect(
          await redArea(tester, boundary),
          isBetween(_bottomRight, _topLeft),
        );

        await tester.pumpAndSettle();

        expect(await redArea(tester, boundary), _restingAt(_topLeft));
      });

      testWidgets('an element in flight leaves with the page it is in', (
        tester,
      ) async {
        final boundary = GlobalKey();
        final navigator = GlobalKey<NavigatorState>();
        final opened = ValueNotifier(false);
        addTearDown(opened.dispose);
        await tester.pumpWidget(
          _app(
            boundary: boundary,
            navigator: navigator,
            home: const SizedBox(),
          ),
        );
        navigator.currentState!.push(
          PageRouteBuilder<void>(
            transitionDuration: const Duration(milliseconds: 200),
            reverseTransitionDuration: const Duration(milliseconds: 200),
            pageBuilder: (context, animation, secondaryAnimation) {
              return ValueListenableBuilder<bool>(
                valueListenable: opened,
                builder: (context, isOpened, _) {
                  // Like a tile of a grid opening into a card above it:
                  // the tile stays, hidden while the card shows the element.
                  return Stack(
                    children: [
                      _at(Alignment.topLeft),
                      if (isOpened) _at(Alignment.bottomRight),
                    ],
                  );
                },
              );
            },
            transitionsBuilder:
                (context, animation, secondaryAnimation, child) {
                  return FadeTransition(opacity: animation, child: child);
                },
          ),
        );
        await tester.pumpAndSettle();

        // Within the page, the element flies to its other holder...
        opened.value = true;
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));

        expect(
          await redArea(tester, boundary),
          isBetween(_topLeft, _bottomRight),
        );

        // ...when the page goes away: the element fades with it.
        navigator.currentState!.pop();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 120));

        expect(await redArea(tester, boundary), isNull);

        await tester.pumpAndSettle();

        expect(await redArea(tester, boundary), isNull);
      });

      testWidgets('an element flies into a dialog and back', (tester) async {
        final boundary = GlobalKey();
        final navigator = GlobalKey<NavigatorState>();
        await tester.pumpWidget(
          _app(
            boundary: boundary,
            navigator: navigator,
            home: _at(Alignment.topLeft),
          ),
        );

        showDialog<void>(
          context: navigator.currentContext!,
          barrierColor: const Color(0x00000000),
          builder: (context) => Center(child: _holder()),
        );
        await _toHalfway(tester, _earlyInDialog);

        expect(await redArea(tester, boundary), isBetween(_topLeft, _center));

        await tester.pumpAndSettle();

        expect(await redArea(tester, boundary), _restingAt(_center));

        navigator.currentState!.pop();
        await _toHalfway(tester, _earlyInDialog);

        expect(await redArea(tester, boundary), isBetween(_center, _topLeft));

        await tester.pumpAndSettle();

        expect(await redArea(tester, boundary), _restingAt(_topLeft));
      });

      testWidgets('an element flies into a bottom sheet and back', (
        tester,
      ) async {
        final boundary = GlobalKey();
        final navigator = GlobalKey<NavigatorState>();
        final inSheet = GlobalKey();
        await tester.pumpWidget(
          _app(
            boundary: boundary,
            navigator: navigator,
            home: Scaffold(body: _at(Alignment.topLeft)),
          ),
        );

        showModalBottomSheet<void>(
          context: navigator.currentContext!,
          barrierColor: const Color(0x00000000),
          builder: (context) {
            return SizedBox(
              height: 200,
              child: Center(child: _holder(key: inSheet)),
            );
          },
        );
        await tester.pumpAndSettle();
        final sheetPlace = tester.getTopLeft(find.byKey(inSheet));

        expect(await redArea(tester, boundary), _restingAt(sheetPlace));

        navigator.currentState!.pop();
        await tester.pumpAndSettle();

        expect(await redArea(tester, boundary), _restingAt(_topLeft));
      });
    });
  }
}
