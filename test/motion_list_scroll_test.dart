import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in_motion/in_motion.dart';

const MotionSpec _spec = MotionSpec.curve(
  duration: Duration(milliseconds: 400),
  curve: Curves.linear,
);

class _Screen extends StatelessWidget {
  const _Screen({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.ltr,
      child: MediaQuery(
        data: MediaQueryData.fromView(View.of(context)),
        child: child,
      ),
    );
  }
}

class _List extends StatelessWidget {
  const _List({
    required this.ids,
    this.controller,
    this.tall = const {},
    this.reverse = false,
    this.onTap,
  });

  final List<int> ids;
  final ScrollController? controller;
  final Set<int> tall;
  final bool reverse;
  final ValueChanged<int>? onTap;

  @override
  Widget build(BuildContext context) {
    return _Screen(
      child: ListView.builder(
        controller: controller,
        reverse: reverse,
        itemCount: ids.length,
        findChildIndexCallback: Motion.indexIn(ids),
        itemBuilder: (context, index) {
          final id = ids[index];

          return Motion(
            key: ValueKey(id),
            spec: _spec,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => onTap?.call(id),
              child: SizedBox(
                height: tall.contains(id) ? 200 : 100,
                child: Text('item $id'),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// How far the motion shown the furthest from its place is from it.
double _furthest(WidgetTester tester) {
  return tester.allRenderObjects
      .whereType<RenderMotion>()
      .map((motion) => motion.translation.distance)
      .fold(0, (furthest, distance) {
        return distance > furthest ? distance : furthest;
      });
}

void main() {
  final ids = [for (var id = 0; id < 60; id++) id];

  for (final reverse in [false, true]) {
    for (final grows in [false, true]) {
      testWidgets('scrolling back to items that '
          '${grows ? 'grew' : 'shrank'} out of sight moves nothing, '
          'reverse: $reverse', (tester) async {
        final controller = ScrollController();
        addTearDown(controller.dispose);
        const some = {0, 1, 2, 3, 4};
        await tester.pumpWidget(
          _List(
            ids: ids,
            controller: controller,
            reverse: reverse,
            tall: grows ? const {} : some,
          ),
        );
        controller.jumpTo(3000);
        await tester.pump();
        await tester.pumpWidget(
          _List(
            ids: ids,
            controller: controller,
            reverse: reverse,
            tall: grows ? some : const {},
          ),
        );
        await tester.pumpAndSettle();

        while (controller.offset > 0) {
          controller.jumpTo((controller.offset - 60).clamp(0, 1e9));
          await tester.pump();
          expect(_furthest(tester), 0, reason: 'at ${controller.offset}');
        }
      });
    }
  }

  testWidgets('a change of order is followed while the list scrolls', (
    tester,
  ) async {
    final controller = ScrollController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(_List(ids: ids, controller: controller));
    controller.jumpTo(1000);
    await tester.pump();
    final swapped = [...ids];
    swapped[11] = 12;
    swapped[12] = 11;
    controller.jumpTo(1030);
    await tester.pumpWidget(_List(ids: swapped, controller: controller));

    expect(_furthest(tester), moreOrLessEquals(100, epsilon: 0.1));
    await tester.pumpAndSettle();
  });

  testWidgets('an item added at the top still pushes the others', (
    tester,
  ) async {
    await tester.pumpWidget(_List(ids: ids));
    await tester.pumpWidget(_List(ids: [100, ...ids]));

    expect(_furthest(tester), moreOrLessEquals(100, epsilon: 0.1));
    await tester.pumpAndSettle();
  });

  testWidgets('an item is tapped where it is painted on its way', (
    tester,
  ) async {
    final taps = <int>[];
    await tester.pumpWidget(_List(ids: const [1, 2, 3], onTap: taps.add));
    await tester.pumpWidget(_List(ids: const [2, 3, 1], onTap: taps.add));
    await tester.pump(const Duration(milliseconds: 40));

    // The one laid out last is painted over the others.
    final first = tester.getTopLeft(find.text('item 1'));
    expect(first.dy, inExclusiveRange(10, 30));
    await tester.tapAt(first + const Offset(400, 50));
    expect(taps, [1]);

    // Below it, the next one is still on its way to the top.
    await tester.tapAt(const Offset(400, 185));
    expect(taps, [1, 2]);

    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(400, 50));
    await tester.tapAt(const Offset(400, 250));
    expect(taps, [1, 2, 2, 1]);
  });
}
