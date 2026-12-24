import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in_motion/in_motion.dart';
import 'package:material_ui/material_ui.dart';

import 'support/found.dart';
import 'support/red_area.dart';

const _frame = Duration(milliseconds: 16);
const _tile = Rect.fromLTWH(20, 30, 100, 100);
const _photo = Rect.fromLTWH(250, 40, 240, 240);

Widget _red(Rect place, {String? tag = 'photo', bool handle = false}) {
  const Widget box = ColoredBox(color: red, child: SizedBox.expand());

  return Stack(
    children: [
      Positioned.fromRect(
        rect: place,
        child: Motion(
          tag: tag,
          child: handle ? const MotionDismissHandle(child: box) : box,
        ),
      ),
    ],
  );
}

typedef _RouteBuilder = Route<void> Function(WidgetBuilder builder);

final Map<String, _RouteBuilder> _routes = {
  'fade': (builder) => PageRouteBuilder<void>(
    pageBuilder: (context, _, _) => builder(context),
    transitionsBuilder: (context, animation, _, child) =>
        FadeTransition(opacity: animation, child: child),
  ),
  'material': (builder) => MaterialPageRoute<void>(builder: builder),
  'cupertino': (builder) => CupertinoPageRoute<void>(builder: builder),
  'full screen dialog': (builder) =>
      CupertinoPageRoute<void>(builder: builder, fullscreenDialog: true),
};

class _Observer extends NavigatorObserver {
  int gestures = 0;

  @override
  void didStartUserGesture(Route<dynamic> route, Route<dynamic>? previous) {
    gestures++;
  }

  @override
  void didStopUserGesture() => gestures--;
}

class _Harness {
  _Harness(this.tester);

  final WidgetTester tester;
  final GlobalKey boundary = GlobalKey();
  final GlobalKey<NavigatorState> navigator = GlobalKey();
  final _Observer observer = _Observer();

  Future<Rect?> area() => redArea(tester, boundary);

  Future<void> open({
    String route = 'fade',
    bool scoped = false,
    bool reduced = false,
    Widget? home,
    WidgetBuilder? page,
  }) async {
    await tester.pumpWidget(
      RepaintBoundary(
        key: boundary,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          navigatorKey: navigator,
          navigatorObservers: [observer],
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: reduced),
            child: scoped ? MotionScope(child: found(child)) : found(child),
          ),
          home: ColoredBox(
            color: const Color(0xFFFFFFFF),
            child: home ?? _red(_tile),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    navigator.state.push(
      found(_routes[route])(
        (context) => ColoredBox(
          color: const Color(0xFFFFFFFF),
          child: page?.call(context) ?? _red(_photo, handle: true),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  bool get isOpen => navigator.state.canPop();

  /// Moves the finger by [delta] in small steps.
  Future<void> pull(TestGesture gesture, Offset delta) async {
    for (var step = 0; step < 20; step++) {
      await gesture.moveBy(delta / 20);
      await tester.pump(_frame);
    }
  }

  /// Pumps frames until all is at rest, and checks that the element never
  /// goes away nor jumps on its way from [from].
  Future<Rect> settle(Rect from, {double maxStep = 60}) async {
    var last = from;

    for (var frame = 0; frame < 120; frame++) {
      await tester.pump(_frame);
      final now = found(await area());
      expect(
        (now.center - last.center).distance,
        lessThan(maxStep),
        reason: 'frame $frame: $last to $now',
      );
      expect(
        (now.width - last.width).abs(),
        lessThan(maxStep),
        reason: 'frame $frame: $last to $now',
      );
      last = now;

      if (!tester.binding.hasScheduledFrame) {
        break;
      }
    }

    await tester.pumpAndSettle();

    return found(await area());
  }
}

void main() {
  for (final route in _routes.keys) {
    for (final scoped in [false, true]) {
      final kind = '$route route${scoped ? ', in a scope' : ''}';

      testWidgets('$kind: pulled down far enough, it closes the page', (
        tester,
      ) async {
        final harness = _Harness(tester);
        await harness.open(route: route, scoped: scoped);
        expect(await harness.area(), _photo);
        final gesture = await tester.startGesture(_photo.center);
        await harness.pull(gesture, const Offset(40, 200));

        // Under the finger, smaller. The slop is not made up for.
        final held = found(await harness.area());
        expect(held.width, inExclusiveRange(150, 235));
        expect(held.height, moreOrLessEquals(held.width, epsilon: 2));
        expect(
          (held.center - (_photo.center + const Offset(40, 200))).distance,
          lessThan(26),
        );
        expect(harness.observer.gestures, 1);

        await gesture.up();
        expect(await harness.settle(held), _tile);
        expect(harness.isOpen, isFalse);
        expect(harness.observer.gestures, 0);
      });

      testWidgets('$kind: let go of too early, it goes back', (tester) async {
        final harness = _Harness(tester);
        await harness.open(route: route, scoped: scoped);
        final gesture = await tester.startGesture(_photo.center);
        await harness.pull(gesture, const Offset(20, 70));
        // Long enough to have no velocity.
        await tester.pump(const Duration(milliseconds: 200));
        final held = found(await harness.area());
        await gesture.up();
        expect(await harness.settle(held), _photo);
        expect(harness.isOpen, isTrue);
        expect(harness.observer.gestures, 0);

        // It can be pulled again.
        final again = await tester.startGesture(_photo.center);
        await harness.pull(again, const Offset(0, 250));
        final heldAgain = found(await harness.area());
        await again.up();
        expect(await harness.settle(heldAgain), _tile);
        expect(harness.isOpen, isFalse);
      });
    }
  }

  testWidgets('a flick closes the page, and the element keeps its speed', (
    tester,
  ) async {
    final harness = _Harness(tester);
    await harness.open();
    await tester.flingFrom(_photo.center, const Offset(0, 80), 1500);
    final before = found(await harness.area());
    await tester.pump(_frame);
    await tester.pump(_frame);
    await tester.pump(_frame);
    // Still on its way down, though the tile is above.
    expect(
      found(await harness.area()).center.dy,
      greaterThan(before.center.dy),
    );
    await tester.pumpAndSettle();
    expect(harness.isOpen, isFalse);
    expect(await harness.area(), _tile);
  });

  testWidgets('a flick back up keeps the page', (tester) async {
    final harness = _Harness(tester);
    await harness.open();
    final gesture = await tester.startGesture(_photo.center);
    var time = Duration.zero;

    for (var step = 0; step < 20; step++) {
      time += _frame;
      await gesture.moveBy(const Offset(0, 12), timeStamp: time);
      await tester.pump(_frame);
    }

    for (var step = 0; step < 5; step++) {
      time += _frame;
      await gesture.moveBy(const Offset(0, -16), timeStamp: time);
      await tester.pump(_frame);
    }

    await gesture.up(timeStamp: time);
    await tester.pumpAndSettle();
    expect(harness.isOpen, isTrue);
    expect(await harness.area(), _photo);
  });

  testWidgets('a gesture the system interrupts keeps the page', (tester) async {
    final harness = _Harness(tester);
    await harness.open();
    final gesture = await tester.startGesture(_photo.center);
    await harness.pull(gesture, const Offset(0, 250));
    final held = found(await harness.area());
    await gesture.cancel();
    await harness.settle(held);
    expect(harness.observer.gestures, 0);
  });

  testWidgets('a drag up or sideways does nothing', (tester) async {
    final harness = _Harness(tester);
    await harness.open();

    for (final delta in const [Offset(0, -150), Offset(150, 30)]) {
      final gesture = await tester.startGesture(_photo.center);
      await harness.pull(gesture, delta);
      expect(await harness.area(), _photo);
      await gesture.up();
      await tester.pumpAndSettle();
    }

    expect(harness.isOpen, isTrue);
    expect(harness.observer.gestures, 0);
  });

  testWidgets('a route that cannot be popped, or a handle that is turned off, '
      'stays', (tester) async {
    for (final page in [
      PopScope(canPop: false, child: _red(_photo, handle: true)),
      Stack(
        children: [
          Positioned.fromRect(
            rect: _photo,
            child: const Motion(
              tag: 'photo',
              child: MotionDismissHandle(
                enabled: false,
                child: ColoredBox(color: red, child: SizedBox.expand()),
              ),
            ),
          ),
        ],
      ),
    ]) {
      final harness = _Harness(tester);
      await harness.open(page: (context) => page);
      final gesture = await tester.startGesture(_photo.center);
      await harness.pull(gesture, const Offset(0, 250));
      expect(await harness.area(), _photo);
      await gesture.up();
      await tester.pumpAndSettle();
      expect(harness.isOpen, isTrue);
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('in a scroll view, it is pulled once there is nothing to '
      'scroll', (tester) async {
    final harness = _Harness(tester);
    final controller = ScrollController();
    addTearDown(controller.dispose);
    await harness.open(
      page: (context) => ListView(
        controller: controller,
        children: [
          SizedBox(height: 600, child: _red(_photo, handle: true)),
          const SizedBox(height: 1000),
        ],
      ),
    );
    // Up: the page scrolls.
    var gesture = await tester.startGesture(_photo.center);
    await harness.pull(gesture, const Offset(0, -150));
    await gesture.up();
    await tester.pumpAndSettle();
    expect(controller.offset, greaterThan(100));

    // Down: it scrolls back.
    gesture = await tester.startGesture(_photo.center);
    await harness.pull(gesture, const Offset(0, 250));
    await tester.pump(const Duration(milliseconds: 200));
    await gesture.up();
    await tester.pumpAndSettle();
    expect(controller.offset, 0);
    expect(harness.isOpen, isTrue);

    gesture = await tester.startGesture(_photo.center);
    await harness.pull(gesture, const Offset(0, 250));
    final held = found(await harness.area());
    await gesture.up();
    expect(await harness.settle(held), _tile);
    expect(harness.isOpen, isFalse);
  });

  testWidgets('in a PageView, it is pulled down and the pages still turn', (
    tester,
  ) async {
    final harness = _Harness(tester);
    final controller = PageController();
    addTearDown(controller.dispose);
    await harness.open(
      page: (context) => PageView(
        controller: controller,
        children: [_red(_photo, handle: true), const SizedBox()],
      ),
    );
    var gesture = await tester.startGesture(_photo.center);
    await harness.pull(gesture, const Offset(-300, 40));
    expect(controller.page, greaterThan(0.2));
    await harness.pull(gesture, const Offset(300, 0));
    await gesture.up();
    await tester.pumpAndSettle();
    expect(controller.page, 0);

    gesture = await tester.startGesture(_photo.center);
    await harness.pull(gesture, const Offset(40, 250));
    expect(controller.page, 0);
    await gesture.up();
    await tester.pumpAndSettle();
    expect(harness.isOpen, isFalse);
    expect(await harness.area(), _tile);
  });

  testWidgets('in a viewer, the next photo turns with its page, and goes back '
      'to its own tile', (tester) async {
    final harness = _Harness(tester);
    final controller = PageController();
    addTearDown(controller.dispose);
    await harness.open(
      home: Stack(
        children: [
          Positioned.fromRect(
            rect: const Rect.fromLTWH(20, 400, 50, 50),
            child: const Motion(
              tag: 'other',
              child: ColoredBox(color: blue, child: SizedBox.expand()),
            ),
          ),
          Positioned.fill(child: _red(_tile)),
        ],
      ),
      page: (context) => PageView(
        controller: controller,
        children: [
          Stack(
            children: [
              Positioned.fromRect(
                rect: _photo,
                child: const Motion(
                  tag: 'other',
                  child: MotionDismissHandle(
                    child: ColoredBox(color: blue, child: SizedBox.expand()),
                  ),
                ),
              ),
            ],
          ),
          _red(_photo, handle: true),
        ],
      ),
    );
    // Right after the page has come in: no frame since the grid was last seen
    // but the one that hid it.
    final width = tester.view.physicalSize.width / tester.view.devicePixelRatio;
    final gesture = await tester.startGesture(_photo.center);
    await gesture.moveBy(const Offset(-20, 0));
    await gesture.moveBy(const Offset(-400, 0));
    await tester.pump();
    expect(
      (await harness.area())?.top,
      _photo.top,
      reason: 'page ${controller.page}',
    );
    await gesture.moveBy(const Offset(420, 0));
    await tester.pump();

    for (var step = 0; step < 20; step++) {
      await gesture.moveBy(const Offset(-20, 0));
      await tester.pump(_frame);
      final page = found(controller.page);
      final left = _photo.left + width * (1 - page);
      final area = await harness.area();

      if (left < width - 2) {
        expect(
          area?.left,
          moreOrLessEquals(left, epsilon: 2),
          reason: 'step $step, page $page',
        );
        expect(found(area).top, _photo.top);
      }
    }

    await gesture.up();
    await tester.pumpAndSettle();
    controller.jumpToPage(1);
    await tester.pumpAndSettle();
    expect(await harness.area(), _photo);

    final pull = await tester.startGesture(_photo.center);
    await harness.pull(pull, const Offset(0, 250));
    final held = found(await harness.area());
    await pull.up();
    expect(await harness.settle(held), _tile);
    expect(
      await colorArea(tester, harness.boundary, blue),
      const Rect.fromLTWH(20, 400, 50, 50),
    );
  });

  for (final pulled in [false, true]) {
    testWidgets('two elements that go back together both fly above the page '
        '(pulled: $pulled)', (tester) async {
      final harness = _Harness(tester);

      Widget both(Rect red, Rect blue, {bool handle = false}) {
        return Stack(
          children: [
            Positioned.fill(child: _red(red, handle: handle)),
            Positioned.fromRect(
              rect: blue,
              child: const Motion(
                tag: 'title',
                transitionOnUserGestures: true,
                child: ColoredBox(
                  color: Color(0xFF0000FF),
                  child: SizedBox.expand(),
                ),
              ),
            ),
          ],
        );
      }

      await harness.open(
        home: both(_tile, const Rect.fromLTWH(20, 400, 50, 50)),
        page: (context) => ColoredBox(
          color: const Color(0xFF000000),
          child: both(
            _photo,
            const Rect.fromLTWH(600, 400, 100, 100),
            handle: true,
          ),
        ),
      );

      if (pulled) {
        final gesture = await tester.startGesture(_photo.center);
        await harness.pull(gesture, const Offset(0, 200));
        await gesture.up();
      } else {
        harness.navigator.state.pop();
      }

      for (var frame = 0; frame < 15; frame++) {
        await tester.pump(_frame);
        // Darker, below what is left of the page, they would not be found.
        expect(await harness.area(), isNotNull, reason: 'red, frame $frame');
        expect(
          await colorArea(tester, harness.boundary, blue),
          isNotNull,
          reason: 'blue, frame $frame',
        );
      }

      await tester.pumpAndSettle();
    });
  }

  testWidgets('without a holder below, it leaves with its page', (
    tester,
  ) async {
    for (final tag in ['photo', null]) {
      final harness = _Harness(tester);
      await harness.open(
        home: const SizedBox(),
        page: (context) => _red(_photo, tag: tag, handle: true),
      );
      final gesture = await tester.startGesture(_photo.center);
      await harness.pull(gesture, const Offset(0, 250));
      await gesture.up();
      await tester.pumpAndSettle();
      expect(harness.isOpen, isFalse);
      expect(harness.observer.gestures, 0);
      expect(await harness.area(), isNull);
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('a page closed by something else takes the element from the '
      'finger', (tester) async {
    final harness = _Harness(tester);
    await harness.open();
    final gesture = await tester.startGesture(_photo.center);
    await harness.pull(gesture, const Offset(0, 200));
    final held = found(await harness.area());
    harness.navigator.state.pop();
    await harness.settle(held);
    await gesture.moveBy(const Offset(0, 10));
    await gesture.up();
    await tester.pumpAndSettle();
    expect(harness.isOpen, isFalse);
    expect(await harness.area(), _tile);
    expect(harness.observer.gestures, 0);
  });

  for (final route in _routes.keys) {
    for (final (opaque, isRemoved) in [
      (true, false),
      (false, false),
      (false, true),
    ]) {
      testWidgets('$route route: a page covered by another one during a pull '
          'is whole again, opaque: $opaque, element removed: $isRemoved', (
        tester,
      ) async {
        final harness = _Harness(tester);
        final isThere = ValueNotifier(true);
        addTearDown(isThere.dispose);
        final context = GlobalKey();
        await harness.open(
          route: route,
          page: (_) => ValueListenableBuilder(
            key: context,
            valueListenable: isThere,
            builder: (context, value, _) =>
                value ? _red(_photo, handle: true) : const SizedBox(),
          ),
        );
        final page = found(ModalRoute.of(found(context.currentContext)));
        final gesture = await tester.startGesture(_photo.center);
        await harness.pull(gesture, const Offset(0, 200));
        expect(page.animation?.value, lessThan(0.95));

        harness.navigator.state.push(
          PageRouteBuilder<void>(
            opaque: opaque,
            pageBuilder: (context, _, _) => const SizedBox(),
          ),
        );
        await tester.pumpAndSettle();
        isThere.value = !isRemoved;
        await tester.pumpAndSettle();
        await gesture.up();
        await tester.pumpAndSettle();
        expect(page.animation?.isCompleted, isTrue);
        expect(harness.observer.gestures, 0);

        harness.navigator.state.pop();
        isThere.value = true;
        await tester.pumpAndSettle();
        expect(await harness.area(), _photo);

        // It can be pulled again.
        final again = await tester.startGesture(_photo.center);
        await harness.pull(again, const Offset(0, 250));
        await again.up();
        await tester.pumpAndSettle();
        expect(harness.isOpen, isFalse);
        expect(await harness.area(), _tile);
        expect(harness.observer.gestures, 0);
      });
    }
  }

  testWidgets('an element removed under the finger ends the gesture', (
    tester,
  ) async {
    final harness = _Harness(tester);
    final isThere = ValueNotifier(true);
    addTearDown(isThere.dispose);
    await harness.open(
      page: (context) => ValueListenableBuilder(
        valueListenable: isThere,
        builder: (context, value, _) =>
            value ? _red(_photo, handle: true) : const SizedBox(),
      ),
    );
    final gesture = await tester.startGesture(_photo.center);
    await harness.pull(gesture, const Offset(0, 200));
    isThere.value = false;
    await tester.pumpAndSettle();
    expect(harness.observer.gestures, 0);
    expect(harness.isOpen, isTrue);
    await gesture.up();
  });

  testWidgets('with animations turned off, it still closes the page', (
    tester,
  ) async {
    final harness = _Harness(tester);
    await harness.open(reduced: true);
    final gesture = await tester.startGesture(_photo.center);
    await harness.pull(gesture, const Offset(0, 250));
    await gesture.up();
    await tester.pumpAndSettle();
    expect(harness.isOpen, isFalse);
    expect(await harness.area(), _tile);
  });
}
