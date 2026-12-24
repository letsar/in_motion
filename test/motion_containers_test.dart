import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in_motion/in_motion.dart';

import 'support/red_area.dart';

const _duration = Duration(milliseconds: 400);
const _half = Duration(milliseconds: 200);
const _white = Color(0xFFFFFFFF);
const _green = Color(0xFF00FF00);
const _linear = MotionSpec.curve(duration: _duration, curve: Curves.linear);

const _small = Rect.fromLTWH(0, 0, 100, 100);
const _middle = Rect.fromLTRB(300, 200, 450, 350);
const _large = Rect.fromLTWH(600, 400, 200, 200);

/// The shared element, in the top left corner or, twice as big, in the
/// bottom right one.
class _Element extends StatelessWidget {
  const _Element({super.key, required this.large, this.spec = _linear});

  final bool large;
  final MotionSpec spec;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: large ? Alignment.bottomRight : Alignment.topLeft,
      child: Motion(
        tag: 'element',
        spec: spec,
        child: SizedBox.square(
          dimension: large ? 200 : 100,
          child: const ColoredBox(color: red),
        ),
      ),
    );
  }
}

/// A card that holds the element, both of them shared between two pages.
class _Card extends StatelessWidget {
  const _Card({required this.open, required this.spec});

  final bool open;
  final MotionSpec spec;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.topLeft,
      child: Motion(
        tag: 'card',
        spec: spec,
        child: SizedBox(
          width: open ? 800 : 200,
          height: open ? 600 : 200,
          child: ColoredBox(
            color: _green,
            child: _Element(large: open, spec: spec),
          ),
        ),
      ),
    );
  }
}

class _App extends StatelessWidget {
  const _App({required this.boundary, required this.home});

  final GlobalKey boundary;
  final Widget home;

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      key: boundary,
      child: ColoredBox(
        color: _white,
        child: WidgetsApp(
          color: _white,
          pageRouteBuilder: <T>(settings, builder) => PageRouteBuilder<T>(
            settings: settings,
            pageBuilder: (context, _, _) => builder(context),
          ),
          home: home,
        ),
      ),
    );
  }
}

Future<void> _expectRed(
  WidgetTester tester,
  GlobalKey boundary,
  Rect expected,
) async {
  final area = await redArea(tester, boundary);

  expect(area, isNotNull);
  expect(area, rectMoreOrLessEquals(expected, epsilon: 2));
}

void main() {
  group('AnimatedSwitcher', () {
    Widget app(GlobalKey boundary, {required bool large}) {
      return _App(
        boundary: boundary,
        home: AnimatedSwitcher(
          duration: _duration,
          child: _Element(key: ValueKey(large), large: large),
        ),
      );
    }

    testWidgets('the element flies to the new child, and back', (tester) async {
      final boundary = GlobalKey();
      await tester.pumpWidget(app(boundary, large: false));
      await tester.pumpAndSettle();

      await tester.pumpWidget(app(boundary, large: true));
      // The new child is fully transparent in its first frame.
      await tester.pump(const Duration(milliseconds: 1));
      await _expectRed(tester, boundary, _small);
      await tester.pump(_half);
      await _expectRed(tester, boundary, _middle);
      await tester.pumpAndSettle();
      await _expectRed(tester, boundary, _large);

      await tester.pumpWidget(app(boundary, large: false));
      await tester.pump(const Duration(milliseconds: 1));
      await _expectRed(tester, boundary, _large);
      await tester.pump(_half);
      await _expectRed(tester, boundary, _middle);
      await tester.pumpAndSettle();
      await _expectRed(tester, boundary, _small);
    });

    testWidgets('the element turns back from where it is when the child '
        'changes again on the way', (tester) async {
      final boundary = GlobalKey();
      await tester.pumpWidget(app(boundary, large: false));
      await tester.pumpAndSettle();
      await tester.pumpWidget(app(boundary, large: true));
      await tester.pump(const Duration(milliseconds: 1));
      await tester.pump(_half);

      await tester.pumpWidget(app(boundary, large: false));
      await tester.pump(const Duration(milliseconds: 1));
      await _expectRed(tester, boundary, _middle);
      await tester.pumpAndSettle();
      await _expectRed(tester, boundary, _small);
    });
  });

  group('PageView', () {
    Widget app(GlobalKey boundary, PageController controller) {
      return _App(
        boundary: boundary,
        home: PageView(
          controller: controller,
          children: const [_Element(large: false), _Element(large: true)],
        ),
      );
    }

    testWidgets('the element flies to the page scrolled to, and back', (
      tester,
    ) async {
      final boundary = GlobalKey();
      final controller = PageController();
      addTearDown(controller.dispose);
      await tester.pumpWidget(app(boundary, controller));
      await tester.pumpAndSettle();

      for (final (page, end) in [(1, _large), (0, _small)]) {
        controller.animateToPage(
          page,
          duration: _duration,
          curve: Curves.linear,
        );
        await tester.pump();
        var frames = 0;

        while (tester.binding.hasScheduledFrame) {
          await tester.pump(const Duration(milliseconds: 40));
          expect(
            await redArea(tester, boundary),
            isNotNull,
            reason: 'to page $page, frame $frames',
          );
          expect(++frames, lessThan(50));
        }

        await _expectRed(tester, boundary, end);
      }
    });

    testWidgets('the element comes back when a drag is given up', (
      tester,
    ) async {
      final boundary = GlobalKey();
      final controller = PageController();
      addTearDown(controller.dispose);
      await tester.pumpWidget(app(boundary, controller));
      await tester.pumpAndSettle();

      final gesture = await tester.startGesture(const Offset(600, 300));
      await gesture.moveBy(const Offset(-30, 0));
      await gesture.moveBy(const Offset(-100, 0));
      await tester.pump(_duration);
      await gesture.moveBy(const Offset(100, 0));
      await gesture.up();
      await tester.pumpAndSettle();

      expect(controller.page, 0);
      await _expectRed(tester, boundary, _small);
    });
  });

  group('an element in a card that opens into a page', () {
    for (final (name, spec) in [
      ('timed by the route', const MotionSpec.route(curve: Curves.linear)),
      ('at its own pace', _linear),
    ]) {
      testWidgets('flies above the card, $name', (tester) async {
        final boundary = GlobalKey();
        await tester.pumpWidget(
          _App(
            boundary: boundary,
            home: _Card(open: false, spec: spec),
          ),
        );
        await tester.pumpAndSettle();
        final navigator = tester.state<NavigatorState>(find.byType(Navigator));

        Future<void> expectFlight(Rect from, Rect to) async {
          var last = from;
          final goesDown = to.top > from.top;

          for (var elapsed = 0; elapsed <= 400; elapsed += 40) {
            await tester.pump(const Duration(milliseconds: 40));
            expect(tester.takeException(), isNull);
            final area = await redArea(tester, boundary);
            expect(area, isNotNull, reason: 'after $elapsed ms');
            // Always on its way, without a jump back.
            expect(
              goesDown ? area!.top - last.top : last.top - area!.top,
              greaterThan(-2),
              reason: 'after $elapsed ms',
            );
            expect(area.width, inInclusiveRange(98, 202));
            last = area;
          }

          await tester.pumpAndSettle();
          await _expectRed(tester, boundary, to);
        }

        navigator.push(
          PageRouteBuilder<void>(
            transitionDuration: _duration,
            reverseTransitionDuration: _duration,
            pageBuilder: (_, _, _) => _Card(open: true, spec: spec),
          ),
        );
        await tester.pump();
        await expectFlight(_small, _large);

        navigator.pop();
        await tester.pump();
        await expectFlight(_large, _small);
      });
    }
  });
}
