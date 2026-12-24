import 'package:flutter_test/flutter_test.dart';
import 'package:in_motion/in_motion.dart';
import 'package:material_ui/material_ui.dart';

import 'support/red_area.dart';

const _frame = Duration(milliseconds: 16);
const _white = Color(0xFFFFFFFF);
const _green = Color(0xFF00FF00);
const _spec = MotionSpec.curve(
  duration: Duration(milliseconds: 320),
  curve: Curves.linear,
);

/// Halfway of the flights below.
const _badge = Rect.fromLTWH(380, 280, 40, 40);
const _start = Rect.fromLTWH(0, 200, 200, 200);
const _end = Rect.fromLTWH(600, 200, 200, 200);

Widget _element(Rect place, {MotionSpec spec = _spec, Widget? child}) {
  return Positioned.fromRect(
    rect: place,
    child: Motion(
      key: ValueKey(place),
      tag: 'element',
      spec: spec,
      child: ColoredBox(color: red, child: child ?? const SizedBox.expand()),
    ),
  );
}

Widget _front({Rect place = _badge, bool foreground = true}) {
  const Widget box = ColoredBox(color: _green, child: SizedBox.expand());

  return Positioned.fromRect(
    rect: place,
    child: foreground ? const MotionForeground(child: box) : box,
  );
}

Widget _page(List<Widget> children) {
  return ColoredBox(
    color: _white,
    child: Stack(children: children),
  );
}

Route<void> _route(Widget page, {int milliseconds = 300}) {
  return PageRouteBuilder<void>(
    transitionDuration: Duration(milliseconds: milliseconds),
    reverseTransitionDuration: Duration(milliseconds: milliseconds),
    pageBuilder: (_, _, _) => page,
    transitionsBuilder: (_, animation, _, child) =>
        FadeTransition(opacity: animation, child: child),
  );
}

Widget _app(
  GlobalKey boundary,
  Widget home, {
  GlobalKey<NavigatorState>? navigator,
}) {
  return RepaintBoundary(
    key: boundary,
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      navigatorKey: navigator,
      home: home,
    ),
  );
}

void main() {
  for (final scoped in [false, true]) {
    for (final after in [false, true]) {
      testWidgets('it stays in front of a flight (scope: $scoped, last in the '
          'tree: $after)', (tester) async {
        final boundary = GlobalKey();
        final moved = ValueNotifier(false);
        addTearDown(moved.dispose);

        Widget page({required bool foreground}) {
          final content = ValueListenableBuilder(
            valueListenable: moved,
            builder: (context, value, _) => _page([
              if (!after) _front(foreground: foreground),
              _element(value ? _end : _start),
              if (after) _front(foreground: foreground),
            ]),
          );

          return _app(boundary, scoped ? MotionScope(child: content) : content);
        }

        Future<List<Rect?>> flight({required bool foreground}) async {
          await tester.pumpWidget(const SizedBox());
          moved.value = false;
          await tester.pumpWidget(page(foreground: foreground));
          await tester.pumpAndSettle();
          moved.value = true;
          final areas = <Rect?>[];

          for (var frame = 0; frame < 24; frame++) {
            await tester.pump(_frame);
            areas.add(await colorArea(tester, boundary, _green));
          }

          await tester.pumpAndSettle();
          areas.add(await colorArea(tester, boundary, _green));

          return areas;
        }

        expect(await flight(foreground: true), everyElement(_badge));
        // It would be hidden without it.
        expect(await flight(foreground: false), contains(isNull));
      });
    }
  }

  testWidgets('it stays in front of a dragged item', (tester) async {
    final boundary = GlobalKey();
    await tester.pumpWidget(
      _app(
        boundary,
        MotionReorder<int>(
          onMove: (_, _) {},
          lift: MotionLift.none,
          child: _page([
            _front(),
            const Positioned(
              left: 0,
              top: 200,
              child: Motion(
                child: MotionDragHandle(
                  id: 0,
                  child: ColoredBox(
                    color: red,
                    child: SizedBox.square(dimension: 200),
                  ),
                ),
              ),
            ),
          ]),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final gesture = await tester.startGesture(const Offset(100, 300));

    for (var step = 0; step < 15; step++) {
      await gesture.moveBy(const Offset(20, 0));
      await tester.pump(_frame);
    }

    expect(await colorArea(tester, boundary, _green), _badge);
    await gesture.up();
    await tester.pumpAndSettle();
  });

  testWidgets('it stays below a page opened above its own, both ways', (
    tester,
  ) async {
    final boundary = GlobalKey();
    final navigator = GlobalKey<NavigatorState>();
    // Away from the flight: only the pages can cover it.
    const place = Rect.fromLTWH(380, 20, 40, 40);
    await tester.pumpWidget(
      _app(
        boundary,
        _page([_element(_start), _front(place: place)]),
        navigator: navigator,
      ),
    );
    await tester.pumpAndSettle();
    expect(await colorArea(tester, boundary, _green), place);
    navigator.currentState!.push(_route(_page([_element(_end)])));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 150));

    for (var frame = 0; frame < 20; frame++) {
      await tester.pump(_frame);
      // Half covered by white, it is not of that colour any more.
      expect(
        await colorArea(tester, boundary, _green),
        isNull,
        reason: 'in, frame $frame',
      );
    }

    await tester.pumpAndSettle();
    navigator.currentState!.pop();
    await tester.pump();

    for (var frame = 0; frame < 7; frame++) {
      await tester.pump(_frame);
      expect(
        await colorArea(tester, boundary, _green),
        isNull,
        reason: 'out, frame $frame',
      );
    }

    await tester.pumpAndSettle();
    expect(await colorArea(tester, boundary, _green), place);
  });

  testWidgets('in a page that comes in, it fades with it in front of the '
      'flight', (tester) async {
    final boundary = GlobalKey();
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      _app(boundary, _page([_element(_start)]), navigator: navigator),
    );
    await tester.pumpAndSettle();
    navigator.currentState!.push(
      _route(
        _page([_front(), _element(_end)]),
        // Still faint when the element is over it.
        milliseconds: 1600,
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));
    await tester.pump(const Duration(milliseconds: 160));
    expect(await colorArea(tester, boundary, _green), isNull);
    // It does not hide the element either, nor is it out of sight.
    await tester.pumpAndSettle();
    expect(await colorArea(tester, boundary, _green), _badge);
  });

  testWidgets('a bar around a nested navigator stays in front, both ways', (
    tester,
  ) async {
    final boundary = GlobalKey();
    final nested = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      _app(
        boundary,
        Stack(
          children: [
            Positioned.fill(
              child: Navigator(
                key: nested,
                onGenerateRoute: (_) => _route(_page([_element(_start)])),
              ),
            ),
            _front(),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();
    nested.currentState!.push(_route(_page([_element(_end)])));

    for (final way in ['in', 'out']) {
      for (var frame = 0; frame < 24; frame++) {
        await tester.pump(_frame);
        expect(
          await colorArea(tester, boundary, _green),
          _badge,
          reason: '$way, frame $frame',
        );
      }

      await tester.pumpAndSettle();

      if (way == 'in') {
        nested.currentState!.pop();
      }
    }
  });

  testWidgets('it stays clipped, and where transforms put it', (tester) async {
    final boundary = GlobalKey();
    final moved = ValueNotifier(false);
    addTearDown(moved.dispose);
    await tester.pumpWidget(
      _app(
        boundary,
        ValueListenableBuilder(
          valueListenable: moved,
          builder: (context, value, _) => _page([
            Positioned(
              left: 360,
              top: 260,
              width: 40,
              height: 40,
              child: ClipRect(
                child: Transform.translate(
                  offset: const Offset(20, 20),
                  child: const RepaintBoundary(
                    child: MotionForeground(child: ColoredBox(color: _green)),
                  ),
                ),
              ),
            ),
            _element(value ? _end : _start),
          ]),
        ),
      ),
    );
    await tester.pumpAndSettle();
    const visible = Rect.fromLTWH(380, 280, 20, 20);
    expect(await colorArea(tester, boundary, _green), visible);
    moved.value = true;

    for (var frame = 0; frame < 24; frame++) {
      await tester.pump(_frame);
      expect(
        await colorArea(tester, boundary, _green),
        visible,
        reason: 'frame $frame',
      );
    }
  });

  testWidgets('in an element that flies, it goes along', (tester) async {
    final boundary = GlobalKey();
    final moved = ValueNotifier(false);
    addTearDown(moved.dispose);
    await tester.pumpWidget(
      _app(
        boundary,
        ValueListenableBuilder(
          valueListenable: moved,
          builder: (context, value, _) => _page([
            _element(
              value ? _end : _start,
              child: const Center(
                child: SizedBox.square(
                  dimension: 40,
                  child: MotionForeground(child: ColoredBox(color: _green)),
                ),
              ),
            ),
          ]),
        ),
      ),
    );
    await tester.pumpAndSettle();
    moved.value = true;
    await tester.pump();
    await tester.pump(_frame);
    await tester.pump(const Duration(milliseconds: 160));
    final area = await colorArea(tester, boundary, _green);
    expect(area?.left, inExclusiveRange(200, 600));
    await tester.pumpAndSettle();
  });

  for (final flying in [false, true]) {
    final when = flying ? 'while an element flies' : 'at rest';

    testWidgets('the whole app can go away $when', (tester) async {
      final moved = ValueNotifier(false);
      addTearDown(moved.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: ValueListenableBuilder(
            valueListenable: moved,
            builder: (context, value, _) => _page([
              _element(value ? _end : _start),
              // In a layer of its own, which goes away with it.
              RepaintBoundary(child: Stack(children: [_front()])),
            ]),
          ),
        ),
      );
      await tester.pumpAndSettle();
      moved.value = true;
      await tester.pump();

      if (flying) {
        await tester.pump(_frame);
        await tester.pump(const Duration(milliseconds: 160));
      } else {
        await tester.pumpAndSettle();
      }

      await tester.pumpWidget(const SizedBox());
      expect(tester.takeException(), isNull);
    });
  }
}
