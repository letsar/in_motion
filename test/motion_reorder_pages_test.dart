import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in_motion/in_motion.dart';

import 'support/found.dart';

const _frame = Duration(milliseconds: 16);

/// Three pages of 800x600, with items 100 high at the top.
class _Pages extends StatefulWidget {
  const _Pages({
    this.axis = Axis.horizontal,
    this.reverse = false,
    this.locked = false,
  });

  final Axis axis;
  final bool reverse;
  final bool locked;

  @override
  State<_Pages> createState() => _PagesState();
}

class _PagesState extends State<_Pages> {
  final controller = PageController();
  final List<List<int>> pages = [
    [0, 1],
    [2],
    [],
  ];

  void _remove(int id) {
    for (final page in pages) {
      page.remove(id);
    }
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.ltr,
      child: MotionReorder<int>(
        lift: MotionLift.none,
        onMove: (id, targetId) => setState(() {
          final to = pages.firstWhere((page) => page.contains(targetId));
          final index = to.indexOf(targetId);
          _remove(id);
          to.insert(index, id);
        }),
        child: PageView(
          controller: controller,
          scrollDirection: widget.axis,
          reverse: widget.reverse,
          physics: widget.locked ? const NeverScrollableScrollPhysics() : null,
          children: [
            for (final page in pages)
              MotionDropZone<int>(
                onAppend: (id) => setState(() {
                  _remove(id);
                  page.add(id);
                }),
                child: Column(
                  children: [
                    for (final id in page)
                      Motion(
                        key: ValueKey(id),
                        child: MotionDragHandle(
                          id: id,
                          child: SizedBox(
                            key: ValueKey('box $id'),
                            width: 100,
                            height: 100,
                          ),
                        ),
                      ),
                    const Spacer(),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

Finder _box(int id) => find.byKey(ValueKey('box $id'));

_PagesState _state(WidgetTester tester) => tester.state(find.byType(_Pages));

Future<void> _wait(WidgetTester tester, int milliseconds) async {
  for (var time = 0; time < milliseconds; time += 16) {
    await tester.pump(_frame);
  }
}

void main() {
  const right = Offset(790, 400);
  const left = Offset(10, 400);
  const top = Offset(400, 10);
  const bottom = Offset(400, 590);

  for (final (name, widget, forward, back) in [
    ('horizontal', const _Pages(), right, left),
    ('reversed', const _Pages(reverse: true), left, right),
    ('vertical', const _Pages(axis: Axis.vertical), bottom, top),
  ]) {
    testWidgets('$name: a page turns when an item stays at its edge', (
      tester,
    ) async {
      await tester.pumpWidget(widget);
      final controller = _state(tester).controller;
      final gesture = await tester.startGesture(tester.getCenter(_box(0)));
      await gesture.moveTo(const Offset(400, 300));
      await tester.pump(_frame);

      // Only passing by.
      await gesture.moveTo(forward);
      await _wait(tester, 300);
      expect(controller.page, 0);
      await gesture.moveTo(const Offset(400, 300));
      await _wait(tester, 800);
      expect(controller.page, 0);

      // One page at a time, whole, with the item still in hand.
      await gesture.moveTo(forward);
      await _wait(tester, 960);
      expect(controller.page, 1);
      expect(tester.getCenter(_box(0)), offsetMoreOrLessEquals(forward));
      expect(_state(tester).pages[1], unorderedEquals([0, 2]));
      await _wait(tester, 950);
      expect(controller.page, 2);
      expect(_state(tester).pages[2], [0]);
      // The last one.
      await _wait(tester, 1500);
      expect(controller.page, 2);

      await gesture.moveTo(back);
      await _wait(tester, 960);
      expect(controller.page, 1);
      await gesture.moveTo(const Offset(400, 500));
      await _wait(tester, 100);
      await gesture.up();
      await tester.pumpAndSettle();
      expect(controller.page, 1);
      expect(_state(tester).pages[1], contains(0));
      expect(_state(tester).pages.expand((page) => page).length, 3);
    });
  }

  testWidgets('pages that do not turn under a finger do not turn', (
    tester,
  ) async {
    await tester.pumpWidget(const _Pages(locked: true));
    final gesture = await tester.startGesture(tester.getCenter(_box(0)));
    await gesture.moveTo(const Offset(400, 300));
    await gesture.moveTo(right);
    await _wait(tester, 2000);
    expect(_state(tester).controller.page, 0);
    await gesture.up();
    await tester.pumpAndSettle();
  });

  testWidgets('an item let go of while the page turns lands on a page', (
    tester,
  ) async {
    await tester.pumpWidget(const _Pages());
    final gesture = await tester.startGesture(tester.getCenter(_box(0)));
    await gesture.moveTo(const Offset(400, 300));
    await gesture.moveTo(right);
    await _wait(tester, 700);
    final page = found(_state(tester).controller.page);
    expect(page, inExclusiveRange(0, 1));
    await gesture.up();
    await tester.pumpAndSettle();
    expect(_state(tester).controller.page, 1);
    expect(_state(tester).pages.expand((page) => page), hasLength(3));
  });
}
