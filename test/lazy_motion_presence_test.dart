import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in_motion/in_motion.dart';

import 'support/found.dart';

const _linear = MotionSpec.curve(
  duration: Duration(milliseconds: 200),
  curve: Curves.linear,
);
const _duration = Duration(milliseconds: 200);
const _halfway = Duration(milliseconds: 100);

Finder _box(Object id) => find.byKey(ValueKey('box-$id'));

double _opacityOf(WidgetTester tester, Object id) {
  final fade = tester.widget<FadeTransition>(
    find.ancestor(of: _box(id), matching: find.byType(FadeTransition)),
  );

  return fade.opacity.value;
}

class _Row extends StatefulWidget {
  const _Row(this.id);

  final int id;

  @override
  State<_Row> createState() => _RowState();
}

class _RowState extends State<_Row> {
  @override
  Widget build(BuildContext context) {
    return SizedBox(key: ValueKey('box-${widget.id}'), height: 50);
  }
}

Widget _presence(
  List<int> ids, {
  required LazyMotionPresenceBuilder builder,
  bool animateInitial = false,
}) {
  return Directionality(
    textDirection: TextDirection.ltr,
    child: LazyMotionPresence<int>(
      items: ids,
      idOf: (id) => id,
      spec: _linear,
      duration: _duration,
      curve: Curves.linear,
      reverseCurve: Curves.linear,
      animateInitial: animateInitial,
      itemBuilder: (context, id) => _Row(id),
      builder: builder,
    ),
  );
}

Widget _list(
  List<int> ids, {
  ScrollController? controller,
  bool animateInitial = false,
}) {
  return _presence(
    ids,
    animateInitial: animateInitial,
    builder: (context, delegate) {
      return ListView.custom(
        controller: controller,
        childrenDelegate: delegate,
      );
    },
  );
}

Widget _grid(List<int> ids) {
  return _presence(
    ids,
    builder: (context, delegate) {
      return GridView.custom(
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          mainAxisExtent: 50,
        ),
        childrenDelegate: delegate,
      );
    },
  );
}

void main() {
  group('an item removed from the list', () {
    testWidgets('fades out where it was before it disappears', (tester) async {
      await tester.pumpWidget(_list([1, 2, 3]));

      await tester.pumpWidget(_list([1, 3]));
      await tester.pump(_halfway);

      expect(tester.getCenter(_box(2)), const Offset(400, 75));
      expect(_opacityOf(tester, 2), moreOrLessEquals(0.5));

      await tester.pumpAndSettle();

      expect(_box(2), findsNothing);
    });

    testWidgets('lets the items after it close the gap at once', (
      tester,
    ) async {
      await tester.pumpWidget(_list([1, 2, 3]));

      await tester.pumpWidget(_list([1, 3]));

      expect(tester.getTopLeft(_box(3)), const Offset(0, 100));

      await tester.pump(_halfway);

      expect(tester.getTopLeft(_box(3)), const Offset(0, 75));

      await tester.pumpAndSettle();

      expect(tester.getTopLeft(_box(3)), const Offset(0, 50));
    });

    testWidgets('keeps its state while it leaves', (tester) async {
      final row = find.ancestor(of: _box(2), matching: find.byType(_Row));
      await tester.pumpWidget(_list([1, 2, 3]));
      final before = tester.state<_RowState>(row);

      await tester.pumpWidget(_list([1, 3]));
      await tester.pump(_halfway);

      expect(tester.state<_RowState>(row), same(before));
    });

    testWidgets('comes back when it is added again in time', (tester) async {
      await tester.pumpWidget(_list([1, 2, 3]));
      await tester.pumpWidget(_list([1, 3]));
      await tester.pump(_halfway);

      await tester.pumpWidget(_list([1, 2, 3]));
      await tester.pumpAndSettle();

      expect(tester.getTopLeft(_box(2)), const Offset(0, 50));
      expect(tester.getTopLeft(_box(3)), const Offset(0, 100));
      expect(_opacityOf(tester, 2), 1);
    });

    testWidgets('leaves from where it is in a scrolled list', (tester) async {
      final controller = ScrollController();
      addTearDown(controller.dispose);
      final ids = [for (var id = 0; id < 100; id++) id];
      await tester.pumpWidget(_list(ids, controller: controller));
      controller.jumpTo(1000);
      await tester.pump();

      await tester.pumpWidget(
        _list([...ids]..remove(22), controller: controller),
      );
      await tester.pump(_halfway);

      expect(tester.getCenter(_box(22)), const Offset(400, 125));
      expect(tester.getTopLeft(_box(23)), const Offset(0, 125));
    });
  });

  group('an item removed from a grid', () {
    testWidgets('keeps its cell while it fades, then the gap closes', (
      tester,
    ) async {
      await tester.pumpWidget(_grid([1, 2, 3]));

      await tester.pumpWidget(_grid([1, 3]));
      await tester.pump(_halfway);

      expect(tester.getCenter(_box(2)), const Offset(600, 25));
      expect(_opacityOf(tester, 2), moreOrLessEquals(0.5));
      expect(tester.getTopLeft(_box(3)), const Offset(0, 50));

      await tester.pump(_halfway);
      await tester.pump(const Duration(milliseconds: 1));
      await tester.pump();

      expect(_box(2), findsNothing);
      expect(tester.getTopLeft(_box(3)), const Offset(0, 50));

      await tester.pumpAndSettle();

      expect(tester.getTopLeft(_box(3)), const Offset(400, 0));
    });
  });

  group('an item added to the list', () {
    testWidgets('fades in while the items after it make room', (tester) async {
      await tester.pumpWidget(_list([1, 3]));

      await tester.pumpWidget(_list([1, 2, 3]));
      await tester.pump(_halfway);

      expect(tester.getCenter(_box(2)), const Offset(400, 75));
      expect(_opacityOf(tester, 2), moreOrLessEquals(0.5));
      expect(tester.getTopLeft(_box(3)), const Offset(0, 75));

      await tester.pumpAndSettle();

      expect(_opacityOf(tester, 2), 1);
      expect(tester.getTopLeft(_box(3)), const Offset(0, 100));
    });
  });

  group('items that change order', () {
    testWidgets('travel to their new place', (tester) async {
      await tester.pumpWidget(_list([1, 2, 3]));

      await tester.pumpWidget(_list([3, 2, 1]));
      await tester.pump(_halfway);

      expect(tester.getTopLeft(_box(1)), const Offset(0, 50));
      expect(tester.getTopLeft(_box(3)), const Offset(0, 50));
    });

    testWidgets('keep their state', (tester) async {
      final row = find.ancestor(of: _box(1), matching: find.byType(_Row));
      await tester.pumpWidget(_list([1, 2, 3]));
      final before = tester.state<_RowState>(row);

      await tester.pumpWidget(_list([3, 2, 1]));

      expect(tester.state<_RowState>(row), same(before));
    });
  });

  group('a long list', () {
    testWidgets('only builds the items near the viewport', (tester) async {
      await tester.pumpWidget(_list([for (var id = 0; id < 10000; id++) id]));

      expect(find.byType(_Row).evaluate().length, lessThan(40));
    });
  });

  group('the items present from the start', () {
    testWidgets('are shown without a transition', (tester) async {
      await tester.pumpWidget(_list([1]));

      expect(_opacityOf(tester, 1), 1);
    });

    testWidgets('fade in when asked to', (tester) async {
      await tester.pumpWidget(_list([1], animateInitial: true));
      await tester.pump(_halfway);

      expect(_opacityOf(tester, 1), moreOrLessEquals(0.5));
    });
  });

  testWidgets('removed items fade out where they were, at the top of a '
      'list too', (tester) async {
    final boundary = GlobalKey();

    Widget list(List<int> ids) {
      return Directionality(
        textDirection: TextDirection.ltr,
        child: RepaintBoundary(
          key: boundary,
          child: LazyMotionPresence<int>(
            items: ids,
            idOf: (id) => id,
            spec: _linear,
            duration: _duration,
            reverseCurve: Curves.linear,
            transitionBuilder: (context, animation, child) =>
                FadeTransition(opacity: animation, child: child),
            itemBuilder: (context, id) => SizedBox(
              height: 50,
              child: ColoredBox(
                color: id < 3
                    ? const Color(0xFFFF0000)
                    : const Color(0xFF0000FF),
              ),
            ),
            builder: (context, delegate) =>
                ListView.custom(childrenDelegate: delegate),
          ),
        ),
      );
    }

    Future<int> alphaAt(double y) async {
      final data = found(
        await tester.runAsync(() async {
          final render = boundaryOf(boundary);
          final image = await render.toImage();
          final data = await image.toByteData();
          image.dispose();

          return data;
        }),
      );

      return data.getUint8((y.toInt() * 800 + 400) * 4 + 3);
    }

    await tester.pumpWidget(list([1, 2, 3]));
    await tester.pumpWidget(list([3]));

    expect(await alphaAt(10), 255);

    await tester.pump(_halfway);

    // The third row is halfway to the top, over the second.
    expect(await alphaAt(10), closeTo(191, 66));
    expect(await alphaAt(10), isNot(255));
    expect(await alphaAt(60), 255);

    await tester.pumpAndSettle();

    // The same below an item that stays, which moves the last one.
    await tester.pumpWidget(list([3, 1, 2]));
    await tester.pumpAndSettle();
    await tester.pumpWidget(list([3]));

    expect(await alphaAt(60), 255);
    expect(await alphaAt(110), 255);

    await tester.pump(_halfway);

    expect(await alphaAt(110), closeTo(128, 3));

    await tester.pumpAndSettle();
  });

  group('an item that was not built', () {
    testWidgets('is not built to leave', (tester) async {
      final ids = [for (var id = 0; id < 200; id++) id];
      await tester.pumpWidget(_list(ids));
      expect(_box(150), findsNothing);

      // All that is left is the first row and some that were far below.
      await tester.pumpWidget(
        _list([0, for (var id = 100; id < 200; id++) id]),
      );

      expect(_box(1), findsOneWidget);
      expect(_box(60), findsNothing);
      expect(tester.getCenter(_box(100)).dy, 75);
    });

    testWidgets('fades in when a change brings it', (tester) async {
      final ids = [for (var id = 0; id < 200; id++) id];
      await tester.pumpWidget(_list(ids));
      await tester.pumpWidget(
        _list([0, for (var id = 100; id < 200; id++) id]),
      );

      expect(_opacityOf(tester, 100), 0);
      expect(_opacityOf(tester, 0), 1);

      await tester.pump(_halfway);

      expect(_opacityOf(tester, 100), moreOrLessEquals(0.5));

      await tester.pumpAndSettle();

      expect(_opacityOf(tester, 100), 1);
    });

    testWidgets('is there at once when scrolling brings it', (tester) async {
      final controller = ScrollController();
      addTearDown(controller.dispose);
      final ids = [for (var id = 0; id < 200; id++) id];
      await tester.pumpWidget(_list(ids, controller: controller));

      controller.jumpTo(3000);
      await tester.pump();

      expect(_opacityOf(tester, 60), 1);

      // The list may be rebuilt while it scrolls.
      controller.animateTo(6000, duration: _duration, curve: Curves.linear);
      await tester.pump();
      await tester.pumpWidget(_list(ids, controller: controller));
      await tester.pumpWidget(
        _list(ids, controller: controller),
        duration: _halfway,
      );

      expect(_opacityOf(tester, 92), 1);

      await tester.pumpAndSettle();
    });
  });

  testWidgets('the items are resized as asked for', (tester) async {
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: LazyMotionPresence<int>(
          items: const [1],
          idOf: (id) => id,
          resize: MotionResize.reflow,
          borderRadius: BorderRadius.circular(8),
          itemBuilder: (context, id) => _Row(id),
          builder: (context, delegate) {
            return ListView.custom(childrenDelegate: delegate);
          },
        ),
      ),
    );

    final motion = tester.widget<Motion>(find.byType(Motion));
    expect(motion.resize, MotionResize.reflow);
    expect(motion.borderRadius, BorderRadius.circular(8));
  });

  group('in a long list', () {
    final ids = [for (var id = 0; id < 10000; id++) id];

    for (final animateInitial in [false, true]) {
      testWidgets('only the items that are built run a transition, '
          'from the start: $animateInitial', (tester) async {
        if (!animateInitial) {
          await tester.pumpWidget(_list([]));
        }

        await tester.pumpWidget(_list(ids, animateInitial: animateInitial));
        // One for each item on screen or just past it.
        expect(tester.binding.transientCallbackCount, inInclusiveRange(12, 20));
        await tester.pump(_halfway);
        expect(_opacityOf(tester, 0), moreOrLessEquals(0.5));
        await tester.pumpAndSettle();
        expect(tester.binding.transientCallbackCount, 0);
      });
    }

    testWidgets(
      'an item added out of sight is there at once when scrolled to',
      (tester) async {
        final controller = ScrollController();
        addTearDown(controller.dispose);
        await tester.pumpWidget(
          _list(ids.sublist(0, 100), controller: controller),
        );
        await tester.pumpWidget(_list(ids, controller: controller));
        controller.jumpTo(8000);
        await tester.pump();
        expect(_opacityOf(tester, 160), 1);
      },
    );
  });

  testWidgets('an item added on screen while the list scrolls fades in', (
    tester,
  ) async {
    final ids = [for (var id = 0; id < 100; id++) id];
    await tester.pumpWidget(_list(ids));
    final gesture = await tester.startGesture(const Offset(400, 300));
    await gesture.moveBy(const Offset(0, -30));
    await tester.pump();
    await tester.pumpWidget(_list([...ids]..insert(4, 1000)));
    await tester.pump(_halfway);
    expect(_opacityOf(tester, 1000), moreOrLessEquals(0.5));
    await gesture.up();
    await tester.pumpAndSettle();
  });

  testWidgets('an item removed and added back later fades in again', (
    tester,
  ) async {
    await tester.pumpWidget(_list([1, 2]));
    await tester.pumpWidget(_list([1]));
    await tester.pumpAndSettle();
    await tester.pumpWidget(_list([1, 2]));
    await tester.pump(_halfway);
    expect(_opacityOf(tester, 2), moreOrLessEquals(0.5));
    await tester.pumpAndSettle();
  });
}
