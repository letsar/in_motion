import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in_motion/in_motion.dart';

import 'support/found.dart';

const _frame = Duration(milliseconds: 16);
const _white = Color(0xFFFFFFFF);
const _blue = Color(0xFF0000FF);

/// Columns of 200x600 side by side, with items 50 high.
class _Board extends StatefulWidget {
  const _Board({
    required this.columns,
    this.lazy = false,
    this.refuses = false,
    this.reverse = false,
    this.restores = false,
  });

  final List<List<int>> columns;
  final bool lazy;
  final bool refuses;
  final bool reverse;

  /// Whether a canceled drag brings the previous order back.
  final bool restores;

  @override
  State<_Board> createState() => _BoardState();
}

class _BoardState extends State<_Board> {
  late List<List<int>> columns = [
    for (final column in widget.columns) [...column],
  ];
  List<List<int>> _before = [];
  final List<String> log = [];

  void _remove(int id) {
    for (final column in columns) {
      column.remove(id);
    }
  }

  void _onMove(int id, int targetId) {
    log.add('$id to $targetId');
    setState(() {
      final to = columns.firstWhere((column) => column.contains(targetId));
      final target = to.indexOf(targetId);
      _remove(id);
      to.insert(target, id);
    });
  }

  void _onAppend(int id, int column) {
    log.add('$id in $column');

    if (widget.refuses) {
      return;
    }

    setState(() {
      _remove(id);
      columns[column].add(id);
    });
  }

  @override
  Widget build(BuildContext context) {
    return MotionReorder<int>(
      lift: MotionLift.none,
      onMove: _onMove,
      onDragStart: (id) {
        log.add('start $id');
        _before = [
          for (final column in columns) [...column],
        ];
      },
      onDragEnd: (id) => log.add('end $id'),
      onDragCancel: widget.restores
          ? (id) {
              log.add('cancel $id');
              setState(() => columns = _before);
            }
          : null,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final (index, ids) in columns.indexed)
            MotionDropZone<int>(
              onAppend: (id) => _onAppend(id, index),
              child: SizedBox(
                width: 200,
                height: 600,
                child: widget.lazy
                    ? ListView.builder(
                        reverse: widget.reverse,
                        itemCount: ids.length,
                        itemBuilder: (context, index) =>
                            _Item(ids[index], key: ValueKey(ids[index])),
                      )
                    : Column(
                        children: [
                          for (final id in ids) _Item(id, key: ValueKey(id)),
                        ],
                      ),
              ),
            ),
        ],
      ),
    );
  }
}

class _Item extends StatelessWidget {
  const _Item(this.id, {super.key});

  final int id;

  @override
  Widget build(BuildContext context) {
    return Motion(
      child: MotionDragHandle(
        id: id,
        child: SizedBox(
          key: ValueKey('box $id'),
          width: 200,
          height: 50,
          child: ColoredBox(color: _blue, child: Text('item $id')),
        ),
      ),
    );
  }
}

Widget _app(Widget child) {
  return WidgetsApp(
    color: _white,
    pageRouteBuilder: <T>(settings, builder) => PageRouteBuilder<T>(
      settings: settings,
      pageBuilder: (context, _, _) => builder(context),
    ),
    home: child,
  );
}

Finder _box(int id) => find.byKey(ValueKey('box $id'));

_BoardState _board(WidgetTester tester) => tester.state(find.byType(_Board));

Future<TestGesture> _grab(WidgetTester tester, int id) async {
  final gesture = await tester.startGesture(tester.getCenter(_box(id)));
  await gesture.moveBy(const Offset(0, 20));
  await gesture.moveBy(const Offset(0, -20));
  await tester.pump(_frame);

  return gesture;
}

Future<void> _drag(
  WidgetTester tester,
  TestGesture gesture,
  Offset from,
  Offset to,
) async {
  for (var step = 1; step <= 20; step++) {
    await gesture.moveTo(from + (to - from) * (step / 20));
    await tester.pump(_frame);
  }
}

void main() {
  for (final lazy in [false, true]) {
    final kind = lazy ? 'lazy lists' : 'columns';

    testWidgets('$kind: an item goes to an empty one, and back', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(
          _Board(
            columns: const [
              [0, 1, 2],
              [],
            ],
            lazy: lazy,
          ),
        ),
      );
      final start = tester.getCenter(_box(1));
      const goal = Offset(300, 400);
      final gesture = await _grab(tester, 1);
      await _drag(tester, gesture, start, goal);
      expect(_board(tester).columns, [
        [0, 2],
        [1],
      ]);
      // Still in hand.
      expect(tester.getCenter(_box(1)), offsetMoreOrLessEquals(goal));

      await _drag(tester, gesture, goal, start);
      expect(_board(tester).columns, [
        [0, 1, 2],
        <int>[],
      ]);
      await _drag(tester, gesture, start, goal);
      await gesture.up();
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(_box(1)), const Offset(200, 0));
      expect(_board(tester).log.last, 'end 1');
    });

    testWidgets('$kind: an item goes after the last one, or between two', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(
          _Board(
            columns: const [
              [0],
              [1, 2, 3],
            ],
            lazy: lazy,
          ),
        ),
      );
      final start = tester.getCenter(_box(0));
      var gesture = await _grab(tester, 0);
      const below = Offset(300, 500);
      // Down first, away from the items of the other column.
      await _drag(tester, gesture, start, const Offset(100, 500));
      await _drag(tester, gesture, const Offset(100, 500), below);
      expect(_board(tester).columns.last, [1, 2, 3, 0]);
      expect(_board(tester).log, ['start 0', '0 in 1']);

      // From there, items are reached as usual.
      await _drag(tester, gesture, below, const Offset(300, 80));
      expect(_board(tester).columns.last, [1, 0, 2, 3]);
      await gesture.up();
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(_box(0)), const Offset(200, 50));

      // Sideways, at the height of an item.
      final from = tester.getCenter(_box(3));
      gesture = await _grab(tester, 3);
      await _drag(tester, gesture, from, const Offset(100, 175));
      expect(_board(tester).columns.first, [3]);
      await _drag(
        tester,
        gesture,
        const Offset(100, 175),
        const Offset(300, 75),
      );
      expect(_board(tester).columns.last, [1, 3, 0, 2]);
      await gesture.up();
      await tester.pumpAndSettle();
    });
  }

  testWidgets('in a reversed list, after the last item is above it', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        const _Board(
          columns: [
            [0],
            [1, 2],
          ],
          lazy: true,
          reverse: true,
        ),
      ),
    );
    final start = tester.getCenter(_box(0));
    final gesture = await _grab(tester, 0);
    await _drag(tester, gesture, start, const Offset(100, 100));
    await _drag(
      tester,
      gesture,
      const Offset(100, 100),
      const Offset(300, 100),
    );
    expect(_board(tester).columns.last, [1, 2, 0]);
    expect(_board(tester).log.last, '0 in 1');
    await gesture.up();
    await tester.pumpAndSettle();
  });

  testWidgets('an item does not go to the end of a list that goes on', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        _Board(
          columns: [
            [0],
            [for (var id = 1; id < 40; id++) id],
          ],
          lazy: true,
        ),
      ),
    );
    // The last item on screen shows its first 10 pixels.
    tester
        .stateList<ScrollableState>(find.byType(Scrollable))
        .last
        .position
        .jumpTo(10);
    await tester.pump(_frame);
    final start = tester.getCenter(_box(0));
    final gesture = await _grab(tester, 0);
    await _drag(tester, gesture, start, const Offset(100, 595));
    await _drag(
      tester,
      gesture,
      const Offset(100, 595),
      const Offset(201, 595),
    );
    expect(_board(tester).log, isNot(contains('0 in 1')));
    expect(_board(tester).columns.last.indexOf(0), inInclusiveRange(9, 14));
    await gesture.up();
    await tester.pumpAndSettle();
  });

  testWidgets('an item that is refused is offered once per visit', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        const _Board(
          columns: [
            [0],
            [],
          ],
          refuses: true,
        ),
      ),
    );
    final start = tester.getCenter(_box(0));
    const goal = Offset(300, 300);
    final gesture = await _grab(tester, 0);
    await _drag(tester, gesture, start, goal);
    await _drag(tester, gesture, goal, const Offset(320, 500));
    expect(_board(tester).log, ['start 0', '0 in 1']);

    await _drag(tester, gesture, const Offset(320, 500), start);
    await _drag(tester, gesture, start, goal);
    expect(_board(tester).log.where((entry) => entry == '0 in 1').length, 2);
    await gesture.up();
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(_box(0)), Offset.zero);
  });

  testWidgets('a pointer at rest on an edge does not move the item again', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        const _Board(
          columns: [
            [0, 1],
            [2, 3],
          ],
        ),
      ),
    );
    final start = tester.getCenter(_box(0));
    final gesture = await _grab(tester, 0);

    for (final x in [198.0, 200.0, 201.0]) {
      await _drag(tester, gesture, start, Offset(x, 60));
      final count = _board(tester).log.length;

      for (var frame = 0; frame < 60; frame++) {
        await tester.pump(_frame);
      }

      expect(_board(tester).log.length, count, reason: 'x = $x');
    }

    await gesture.up();
    await tester.pumpAndSettle();
  });

  for (final lazy in [false, true]) {
    for (final way in ['escape', 'system', 'code']) {
      testWidgets('a drag canceled by $way goes back (lazy: $lazy)', (
        tester,
      ) async {
        await tester.pumpWidget(
          _app(
            _Board(
              columns: const [
                [0, 1, 2],
                [3],
              ],
              lazy: lazy,
              restores: true,
            ),
          ),
        );
        final start = tester.getCenter(_box(1));
        const goal = Offset(300, 400);
        final gesture = await _grab(tester, 1);
        await _drag(tester, gesture, start, goal);
        expect(_board(tester).columns.last, [3, 1]);

        switch (way) {
          case 'escape':
            await tester.sendKeyEvent(LogicalKeyboardKey.escape);
          case 'system':
            await gesture.cancel();
          case 'code':
            expect(MotionReorder.cancel(tester.element(_box(3))), isTrue);
        }

        // It travels from where it was, though it is in its column again.
        await tester.pump();
        expect(tester.getCenter(_box(1)), offsetMoreOrLessEquals(goal));
        await tester.pump(_frame);
        await tester.pump(const Duration(milliseconds: 60));
        final center = tester.getCenter(_box(1));
        expect(center.dx, inExclusiveRange(start.dx, goal.dx));
        expect(center.dy, inExclusiveRange(start.dy, goal.dy));

        // The pointer has no hold on it any more.
        if (way != 'system') {
          await gesture.moveBy(const Offset(20, 20));
          await gesture.up();
        }

        await tester.pumpAndSettle();
        expect(tester.getCenter(_box(1)), start);
        expect(_board(tester).columns, [
          [0, 1, 2],
          [3],
        ]);
        expect(_board(tester).log.last, 'cancel 1');
        expect(_board(tester).log, isNot(contains('end 1')));
        expect(MotionReorder.cancel(tester.element(_box(3))), isFalse);

        // Another drag can start.
        final next = await _grab(tester, 0);
        await next.up();
        await tester.pumpAndSettle();
        expect(_board(tester).log.last, 'end 0');
      });
    }
  }

  testWidgets('without onDragCancel, a canceled drag ends where it is', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        const _Board(
          columns: [
            [0, 1],
            [],
          ],
        ),
      ),
    );
    final start = tester.getCenter(_box(0));
    final gesture = await _grab(tester, 0);
    await _drag(tester, gesture, start, const Offset(300, 300));
    await gesture.cancel();
    await tester.pumpAndSettle();
    expect(_board(tester).columns.last, [0]);
    expect(_board(tester).log.last, 'end 0');
  });

  testWidgets('a zone that goes away is no longer asked', (tester) async {
    final hasZone = ValueNotifier(true);
    addTearDown(hasZone.dispose);
    final appended = <int>[];
    await tester.pumpWidget(
      _app(
        MotionReorder<int>(
          onMove: (_, _) {},
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(width: 200, child: _Item(0)),
              ValueListenableBuilder(
                valueListenable: hasZone,
                builder: (context, value, _) => value
                    ? MotionDropZone<int>(
                        onAppend: appended.add,
                        child: const SizedBox(width: 200, height: 600),
                      )
                    : const SizedBox(width: 200, height: 600),
              ),
            ],
          ),
        ),
      ),
    );
    final start = tester.getCenter(_box(0));
    final gesture = await _grab(tester, 0);
    hasZone.value = false;
    await tester.pump(_frame);
    await _drag(tester, gesture, start, const Offset(300, 300));
    expect(appended, isEmpty);

    hasZone.value = true;
    await tester.pump(_frame);
    await gesture.moveBy(const Offset(0, 5));
    await tester.pump(_frame);
    expect(appended, [0]);
    await gesture.up();
    await tester.pumpAndSettle();
  });

  testWidgets('screen readers can move an item to an empty zone', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      _app(
        const _Board(
          columns: [
            [0, 1],
            [],
            [2],
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();
    final node = tester.getSemantics(find.text('item 0'));
    found(node.owner).performAction(
      node.id,
      SemanticsAction.customAction,
      CustomSemanticsAction.getIdentifier(
        const CustomSemanticsAction(label: 'Move right'),
      ),
    );
    await tester.pumpAndSettle();
    expect(_board(tester).columns, [
      [1],
      [0],
      [2],
    ]);
    handle.dispose();
  });

  testWidgets('a zone needs a MotionReorder', (tester) async {
    await tester.pumpWidget(
      _app(MotionDropZone<int>(onAppend: (_) {}, child: const SizedBox())),
    );
    expect(tester.takeException(), isAssertionError);
  });
}
