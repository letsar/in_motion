import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in_motion/in_motion.dart';

import 'support/found.dart';
import 'support/red_area.dart';

const _frame = Duration(milliseconds: 16);
const _white = Color(0xFFFFFFFF);

typedef _LayoutBuilder =
    Widget Function(BuildContext context, List<Widget> children);

/// Items that can be reordered in any layout. The first one is red.
class _Board extends StatefulWidget {
  const _Board({
    super.key,
    required this.sizes,
    required this.builder,
    this.delay = Duration.zero,
    this.ignoresReorders = false,
    this.lift = MotionLift.none,
    this.disabled = const {},
  });

  final List<Size> sizes;
  final _LayoutBuilder builder;
  final Duration delay;
  final bool ignoresReorders;
  final MotionLift lift;
  final Set<int> disabled;

  @override
  State<_Board> createState() => _BoardState();
}

class _BoardState extends State<_Board> {
  late List<int> ids = [for (var id = 0; id < widget.sizes.length; id++) id];
  final List<String> log = [];
  int reorders = 0;

  void remove(int id) => setState(() => ids.remove(id));

  void _onMove(int id, int targetId) {
    reorders++;

    if (widget.ignoresReorders) {
      return;
    }

    setState(() => MotionReorder.move(ids, id, targetId));
  }

  @override
  Widget build(BuildContext context) {
    return MotionReorder<int>(
      onMove: _onMove,
      lift: widget.lift,
      onDragStart: (id) => log.add('start $id'),
      onDragEnd: (id) => log.add('end $id'),
      child: widget.builder(context, [
        for (final id in ids)
          Motion(
            key: ValueKey(id),
            child: MotionDragHandle(
              id: id,
              enabled: !widget.disabled.contains(id),
              delay: widget.delay,
              child: SizedBox.fromSize(
                key: ValueKey('box $id'),
                size: widget.sizes[id],
                child: ColoredBox(
                  color: id == 0 ? red : blue,
                  child: Text('item $id'),
                ),
              ),
            ),
          ),
      ]),
    );
  }
}

Widget _app(Widget child, {GlobalKey? boundary, bool reduced = false}) {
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
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: reduced),
          child: found(child),
        ),
        home: Align(alignment: Alignment.topLeft, child: child),
      ),
    ),
  );
}

Widget _row(BuildContext context, List<Widget> children) {
  return Row(mainAxisSize: MainAxisSize.min, children: children);
}

Widget _column(BuildContext context, List<Widget> children) {
  return Column(mainAxisSize: MainAxisSize.min, children: children);
}

Finder _box(int id) => find.byKey(ValueKey('box $id'));

_BoardState _board(WidgetTester tester) => tester.state(find.byType(_Board));

/// Where the item [id] is shown: the frame its content is seen through.
Rect _frameOf(WidgetTester tester, int id) {
  final motion = found(
    _box(id).evaluate().single.findAncestorRenderObjectOfType<RenderMotion>(),
  );
  final properties = DiagnosticPropertiesBuilder();
  motion.debugFillProperties(properties);
  double scale(String name) {
    return (properties.properties.firstWhere((p) => p.name == name)
                as DoubleProperty)
            .value ??
        1;
  }

  return motion.localToGlobal(motion.translation) &
      Size(
        motion.size.width * scale('scaleX'),
        motion.size.height * scale('scaleY'),
      );
}

/// Presses the item [id] in its middle, and gets past the touch slop without
/// going anywhere.
Future<TestGesture> _grab(WidgetTester tester, int id) async {
  final gesture = await tester.startGesture(tester.getCenter(_box(id)));
  await gesture.moveBy(const Offset(0, 20));
  await gesture.moveBy(const Offset(0, -20));
  await tester.pump(_frame);

  return gesture;
}

void main() {
  test('move puts an item at the index of another one', () {
    List<String> moved(String id, String targetId) {
      final ids = ['a', 'b', 'c', 'd'];
      MotionReorder.move(ids, id, targetId);

      return ids;
    }

    expect(moved('a', 'c'), ['b', 'c', 'a', 'd']);
    expect(moved('d', 'b'), ['a', 'd', 'b', 'c']);
    expect(moved('b', 'b'), ['a', 'b', 'c', 'd']);
    expect(moved('b', 'z'), ['a', 'b', 'c', 'd']);
    expect(moved('z', 'b'), ['a', 'b', 'c', 'd']);
  });

  testWidgets('an item follows the pointer and the others make room', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(_Board(sizes: List.filled(4, const Size(100, 100)), builder: _row)),
    );
    final gesture = await _grab(tester, 0);
    expect(_board(tester).log, ['start 0']);

    await gesture.moveBy(const Offset(40, 0));
    await tester.pump(_frame);
    expect(_board(tester).ids, [0, 1, 2, 3]);
    expect(tester.getTopLeft(_box(0)), const Offset(40, 0));

    // Past the middle of the next one.
    await gesture.moveBy(const Offset(20, 0));

    for (var frame = 0; frame < 60; frame++) {
      await tester.pump(_frame);
      // It stays in hand while layout gives it another place.
      expect(
        tester.getTopLeft(_box(0)),
        offsetMoreOrLessEquals(const Offset(60, 0)),
      );
    }

    expect(_board(tester).ids, [1, 0, 2, 3]);
    expect(_board(tester).reorders, 1);
    expect(tester.getTopLeft(_box(1)), Offset.zero);

    await gesture.up();
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(_box(0)), const Offset(100, 0));
    expect(_board(tester).log, ['start 0', 'end 0']);
  });

  testWidgets('a long jump ends at the place under the pointer', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        _Board(sizes: List.filled(5, const Size(100, 60)), builder: _column),
      ),
    );
    final gesture = await _grab(tester, 0);
    await gesture.moveBy(const Offset(0, 240));
    await tester.pumpAndSettle();
    expect(_board(tester).ids, [1, 2, 3, 4, 0]);

    await gesture.moveBy(const Offset(0, -120));
    await tester.pumpAndSettle();
    expect(_board(tester).ids, [1, 2, 0, 3, 4]);
    await gesture.up();
    await tester.pumpAndSettle();
  });

  testWidgets('a wide item passes all the narrow ones it covers', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        _Board(
          sizes: [const Size(200, 50), ...List.filled(4, const Size(50, 50))],
          builder: _row,
        ),
      ),
    );
    final gesture = await _grab(tester, 0);
    await gesture.moveBy(const Offset(200, 0));
    await tester.pumpAndSettle();
    expect(_board(tester).ids.last, 0);
    await gesture.up();
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(_box(0)), const Offset(200, 0));
  });

  testWidgets('items of different sizes do not keep trading places', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(const _Board(sizes: [Size(50, 50), Size(300, 50)], builder: _row)),
    );
    final gesture = await _grab(tester, 0);
    var x = 0.0;

    // Slowly there and back: one exchange each way, wherever the pointer is.
    for (; x < 320; x += 4) {
      await gesture.moveBy(const Offset(4, 0));
      await tester.pump(_frame);
    }

    expect(_board(tester).ids, [1, 0]);
    expect(_board(tester).reorders, 1);

    for (; x > 0; x -= 4) {
      await gesture.moveBy(const Offset(-4, 0));
      await tester.pump(_frame);
    }

    expect(_board(tester).ids, [0, 1]);
    expect(_board(tester).reorders, 2);
    await gesture.up();
    await tester.pumpAndSettle();
  });

  testWidgets('in a Wrap of uneven items, a hesitating pointer settles', (
    tester,
  ) async {
    final random = Random(7);

    for (var round = 0; round < 40; round++) {
      await tester.pumpWidget(
        _app(
          _Board(
            key: ValueKey('round $round'),
            sizes: [
              for (var i = 0; i < 14; i++) Size(30.0 + random.nextInt(220), 50),
            ],
            builder: (context, children) => SizedBox(
              width: 500,
              child: Wrap(spacing: 8, runSpacing: 8, children: children),
            ),
          ),
        ),
      );
      final id = random.nextInt(14);
      final gesture = await _grab(tester, id);
      final center = tester.getCenter(_box(id));
      final goal = Offset(random.nextDouble() * 500, random.nextDouble() * 250);
      await gesture.moveBy(goal - center);

      for (var frame = 0; frame < 20; frame++) {
        await tester.pump(_frame);
      }

      final before = _board(tester).reorders;

      for (var move = 0; move < 60; move++) {
        await gesture.moveBy(Offset(move.isEven ? 1 : -1, 0));
        await tester.pump(_frame);
      }

      expect(
        _board(tester).reorders - before,
        lessThanOrEqualTo(2),
        reason: 'round $round',
      );
      await gesture.up();
      await tester.pumpAndSettle();
    }
  });

  testWidgets('in a Wrap of uneven items, an item lands near the pointer', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        _Board(
          sizes: [for (var id = 0; id < 8; id++) Size(72 + id % 3 * 48, 72)],
          builder: (context, children) => SizedBox(
            width: 328,
            child: Wrap(spacing: 12, runSpacing: 12, children: children),
          ),
        ),
      ),
    );
    final goal = tester.getCenter(_box(4));
    final gesture = await _grab(tester, 0);
    final step = (goal - tester.getCenter(_box(0))) / 20;

    for (var move = 0; move < 20; move++) {
      await gesture.moveBy(step);
      await tester.pump(_frame);
    }

    await tester.pumpAndSettle();
    await gesture.up();
    await tester.pumpAndSettle();
    // No order of these items gives it a place nearer than 87 pixels.
    expect((tester.getCenter(_box(0)) - goal).distance, lessThan(110));
  });

  testWidgets('the layout of a dragged item can change', (tester) async {
    Widget app(double width) =>
        _app(_Board(sizes: List.filled(3, Size(width, 100)), builder: _column));
    await tester.pumpWidget(app(100));
    final gesture = await _grab(tester, 0);
    await gesture.moveBy(const Offset(10, 10));
    await tester.pumpWidget(app(200));
    await tester.pump(_frame);
    // It takes its new size in hand, still held by its middle.
    await tester.pump(const Duration(milliseconds: 100));
    final frame = _frameOf(tester, 0);
    expect(frame.width, inExclusiveRange(110, 190));
    expect(frame.center, offsetMoreOrLessEquals(const Offset(60, 60)));
    await tester.pumpAndSettle();
    expect(
      _frameOf(tester, 0),
      rectMoreOrLessEquals(const Rect.fromLTWH(-40, 10, 200, 100)),
    );
    await gesture.up();
    await tester.pumpAndSettle();
    expect(_frameOf(tester, 0), const Rect.fromLTWH(0, 0, 200, 100));
  });

  testWidgets('any place of a grid can be reached', (tester) async {
    for (var goal = 1; goal < 9; goal++) {
      await tester.pumpWidget(
        _app(
          _Board(
            key: ValueKey(goal),
            sizes: List.filled(9, const Size(100, 100)),
            builder: (context, children) =>
                SizedBox(width: 300, child: Wrap(children: children)),
          ),
        ),
      );
      final gesture = await _grab(tester, 0);
      await gesture.moveBy(Offset(goal % 3 * 100, goal ~/ 3 * 100));
      await tester.pumpAndSettle();
      expect(_board(tester).ids.indexOf(0), goal);
      await gesture.up();
      await tester.pumpAndSettle();
    }
  });

  testWidgets('the dragged item is painted above the others, which come '
      'after it', (tester) async {
    final boundary = GlobalKey();
    await tester.pumpWidget(
      _app(
        boundary: boundary,
        _Board(sizes: List.filled(3, const Size(100, 100)), builder: _row),
      ),
    );
    final gesture = await _grab(tester, 0);
    await gesture.moveBy(const Offset(45, 0));
    await tester.pump(_frame);

    final area = await redArea(tester, boundary);
    expect(found(area).right, moreOrLessEquals(145, epsilon: 1));
    await gesture.up();
    await tester.pumpAndSettle();
  });

  testWidgets('an item let go of keeps the velocity of the pointer', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(const _Board(sizes: [Size(100, 100)], builder: _row)),
    );
    await tester.fling(_box(0), const Offset(100, 0), 1000);
    final start = tester.getTopLeft(_box(0)).dx;
    // The first tick has no time elapsed.
    await tester.pump(_frame);
    await tester.pump(_frame);
    expect(tester.getTopLeft(_box(0)).dx, greaterThan(start));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(_box(0)), Offset.zero);
  });

  testWidgets('an order that does not change is not asked for in a loop', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        _Board(
          sizes: List.filled(3, const Size(100, 100)),
          builder: _row,
          ignoresReorders: true,
        ),
      ),
    );
    final gesture = await _grab(tester, 0);
    await gesture.moveBy(const Offset(80, 0));

    for (var move = 0; move < 20; move++) {
      await gesture.moveBy(const Offset(0.5, 0));
      await tester.pump(_frame);
    }

    expect(_board(tester).reorders, lessThanOrEqualTo(2));
    await gesture.up();
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(_box(0)), Offset.zero);
  });

  testWidgets('with a delay, a finger scrolls first and drags after a long '
      'press', (tester) async {
    final controller = ScrollController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      _app(
        SingleChildScrollView(
          controller: controller,
          child: _Board(
            sizes: List.filled(20, const Size(200, 100)),
            builder: _column,
            delay: kLongPressTimeout,
          ),
        ),
      ),
    );
    await tester.drag(_box(1), const Offset(0, -60));
    await tester.pumpAndSettle();
    expect(controller.offset, greaterThan(0));
    expect(_board(tester).log, isEmpty);

    controller.jumpTo(0);
    await tester.pump();
    final gesture = await tester.startGesture(tester.getCenter(_box(1)));
    await tester.pump(kLongPressTimeout);
    await gesture.moveBy(const Offset(0, 70));
    await tester.pumpAndSettle();
    expect(controller.offset, 0);
    expect(_board(tester).ids.take(3), [0, 2, 1]);

    // The content may still scroll under the pointer.
    final place = tester.getTopLeft(_box(1));
    controller.jumpTo(30);
    await tester.pump();
    expect(tester.getTopLeft(_box(1)), offsetMoreOrLessEquals(place));
    await gesture.up();
    await tester.pumpAndSettle();
  });

  testWidgets('an item is held where it is grabbed under a scaled parent', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        Transform.scale(
          scale: 0.5,
          alignment: Alignment.topLeft,
          child: _Board(
            sizes: List.filled(3, const Size(100, 100)),
            builder: _row,
          ),
        ),
      ),
    );
    final gesture = await _grab(tester, 0);
    await gesture.moveBy(const Offset(30, 10));
    await tester.pumpAndSettle();
    expect(_board(tester).ids, [1, 0, 2]);
    expect(
      tester.getTopLeft(_box(0)),
      offsetMoreOrLessEquals(const Offset(30, 10)),
    );
    await gesture.up();
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(_box(0)), const Offset(50, 0));
  });

  testWidgets('an item removed while it is dragged ends the drag', (
    tester,
  ) async {
    for (final presence in [false, true]) {
      await tester.pumpWidget(
        _app(
          _Board(
            key: ValueKey(presence),
            sizes: List.filled(3, const Size(100, 100)),
            builder: presence
                ? (context, children) =>
                      MotionPresence(builder: _row, children: children)
                : _row,
          ),
        ),
      );
      final gesture = await _grab(tester, 0);
      _board(tester).remove(0);
      await tester.pump(_frame);
      await gesture.moveBy(const Offset(120, 0));
      await tester.pumpAndSettle();
      await gesture.up();
      expect(_board(tester).log, ['start 0', 'end 0']);
      expect(_board(tester).reorders, 0);

      // Another one can be dragged.
      final next = await _grab(tester, 1);
      await next.moveBy(const Offset(60, 0));
      await tester.pumpAndSettle();
      expect(_board(tester).ids, [2, 1]);
      await next.up();
      await tester.pumpAndSettle();
    }
  });

  testWidgets('an item that is leaving is no target', (tester) async {
    await tester.pumpWidget(
      _app(
        _Board(
          sizes: List.filled(3, const Size(100, 100)),
          builder: (context, children) => MotionPresence(
            duration: const Duration(seconds: 1),
            builder: _row,
            children: children,
          ),
        ),
      ),
    );
    _board(tester).remove(1);
    await tester.pump(_frame);
    final gesture = await _grab(tester, 0);
    await gesture.moveBy(const Offset(60, 0));
    await tester.pumpAndSettle();
    expect(_board(tester).ids, [2, 0]);
    await gesture.up();
    await tester.pumpAndSettle();
  });

  testWidgets('an item rises when it can be dragged, and comes down', (
    tester,
  ) async {
    final calls = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        calls.add(call.method);
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    final boundary = GlobalKey();
    await tester.pumpWidget(
      _app(
        boundary: boundary,
        Padding(
          padding: const EdgeInsets.all(50),
          child: _Board(
            sizes: const [Size(100, 100)],
            builder: _row,
            delay: kLongPressTimeout,
            lift: const MotionLift(
              scale: 1.2,
              shadows: [BoxShadow(color: Color(0xFF00FF00), spreadRadius: 10)],
            ),
          ),
        ),
      ),
    );

    Future<Rect?> area(Color color) => colorArea(tester, boundary, color);

    calls.clear();
    final gesture = await tester.startGesture(tester.getCenter(_box(0)));
    await tester.pump(const Duration(milliseconds: 400));
    expect(
      await redArea(tester, boundary),
      const Rect.fromLTWH(50, 50, 100, 100),
    );
    expect(calls, isEmpty);

    // Without moving.
    await tester.pump(const Duration(milliseconds: 100));
    expect(calls, contains('HapticFeedback.vibrate'));
    await tester.pumpAndSettle();
    expect(
      await redArea(tester, boundary),
      const Rect.fromLTWH(40, 40, 120, 120),
    );
    expect(
      await area(const Color(0xFF00FF00)),
      const Rect.fromLTWH(28, 28, 144, 144),
    );

    await gesture.up();
    await tester.pumpAndSettle();
    expect(
      await redArea(tester, boundary),
      const Rect.fromLTWH(50, 50, 100, 100),
    );
    expect(await area(const Color(0xFF00FF00)), isNull);
  });

  testWidgets('an item caught again on its way down rises from there', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        _Board(
          sizes: List.filled(2, const Size(100, 100)),
          builder: _row,
          lift: const MotionLift(opacity: 0.5),
        ),
      ),
    );
    final first = await _grab(tester, 0);
    await tester.pumpAndSettle();
    await first.up();
    await tester.pump(_frame);
    await tester.pump(_frame);
    final second = await _grab(tester, 0);
    await tester.pumpAndSettle();
    // The whole board goes away with an item in hand.
    await tester.pumpWidget(const SizedBox());
    await second.up();
    expect(tester.takeException(), isNull);
  });

  testWidgets('one item is dragged at a time', (tester) async {
    await tester.pumpWidget(
      _app(_Board(sizes: List.filled(3, const Size(100, 100)), builder: _row)),
    );
    final first = await _grab(tester, 0);
    final second = await _grab(tester, 2);
    await second.moveBy(const Offset(0, 50));
    await tester.pump(_frame);
    expect(_board(tester).log, ['start 0']);
    expect(tester.getTopLeft(_box(2)), const Offset(200, 0));
    await second.up();
    await first.up();
    await tester.pumpAndSettle();
  });

  testWidgets('with animations turned off, an item can still be dragged', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        reduced: true,
        _Board(sizes: List.filled(3, const Size(100, 100)), builder: _row),
      ),
    );
    final gesture = await _grab(tester, 0);
    await gesture.moveBy(const Offset(70, 0));
    await tester.pump(_frame);
    expect(tester.getTopLeft(_box(0)), const Offset(70, 0));
    await tester.pump(_frame);
    expect(tester.getTopLeft(_box(1)), Offset.zero);
    await gesture.up();
    await tester.pump(_frame);
    expect(tester.getTopLeft(_box(0)), const Offset(100, 0));
  });

  testWidgets('an item stays in hand from one column to another', (
    tester,
  ) async {
    final keys = [for (var id = 0; id < 4; id++) GlobalKey()];
    var columns = [
      [0, 1],
      [2, 3],
    ];
    late StateSetter setState;
    await tester.pumpWidget(
      _app(
        StatefulBuilder(
          builder: (context, setter) {
            setState = setter;

            return MotionReorder<int>(
              onMove: (id, target) => setState(() {
                final from = columns.indexWhere((c) => c.contains(target));
                final index = columns[from].indexOf(target);
                columns = [
                  for (final column in columns) [...column]..remove(id),
                ];
                columns[from].insert(index, id);
              }),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final column in columns)
                    Column(
                      children: [
                        for (final id in column)
                          Motion(
                            key: keys[id],
                            child: MotionDragHandle(
                              id: id,
                              child: SizedBox.square(
                                key: ValueKey('box $id'),
                                dimension: 100,
                              ),
                            ),
                          ),
                      ],
                    ),
                ],
              ),
            );
          },
        ),
      ),
    );
    final gesture = await _grab(tester, 0);
    await gesture.moveBy(const Offset(90, 10));
    await tester.pumpAndSettle();
    expect(columns, [
      [1],
      [0, 2, 3],
    ]);
    expect(
      tester.getTopLeft(_box(0)),
      offsetMoreOrLessEquals(const Offset(90, 10)),
    );
    await gesture.up();
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(_box(0)), const Offset(100, 0));
  });

  testWidgets('screen readers can move an item one place at a time', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      _app(
        _Board(sizes: List.filled(3, const Size(100, 100)), builder: _column),
      ),
    );
    await tester.pumpAndSettle();

    List<String?> labels(int id) {
      final data = tester
          .getSemantics(find.text('item $id'))
          .getSemanticsData();

      return [
        for (final action in data.customSemanticsActionIds ?? <int>[])
          found(CustomSemanticsAction.getAction(action)).label,
      ];
    }

    expect(labels(0), ['Move down']);
    expect(labels(1), unorderedEquals(['Move up', 'Move down']));
    expect(labels(2), ['Move up']);

    final node = tester.getSemantics(find.text('item 0'));
    found(node.owner).performAction(
      node.id,
      SemanticsAction.customAction,
      CustomSemanticsAction.getIdentifier(
        const CustomSemanticsAction(label: 'Move down'),
      ),
    );
    await tester.pumpAndSettle();
    expect(_board(tester).ids, [1, 0, 2]);
    expect(_board(tester).log, ['start 0', 'end 0']);
    expect(labels(0), unorderedEquals(['Move up', 'Move down']));
    expect(labels(1), ['Move down']);
    handle.dispose();
  });

  testWidgets('a disabled handle leaves its item out, and keeps its state', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();

    Future<void> pump(Set<int> disabled) async {
      await tester.pumpWidget(
        _app(
          _Board(
            sizes: List.filled(3, const Size(100, 100)),
            builder: _column,
            disabled: disabled,
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    Future<void> drag(int id, Offset by) async {
      final gesture = await tester.startGesture(
        tester.getCenter(find.text('item $id')),
      );

      for (var step = 0; step < 10; step++) {
        await gesture.moveBy(by / 10);
        await tester.pump(_frame);
      }

      await gesture.up();
      await tester.pumpAndSettle();
    }

    bool hasActions(int id) {
      final data = tester
          .getSemantics(find.text('item $id'))
          .getSemanticsData();

      return data.customSemanticsActionIds?.isNotEmpty ?? false;
    }

    await pump({});
    final element = tester.element(find.text('item 1'));
    expect(hasActions(1), isTrue);

    await pump({1});
    expect(tester.element(find.text('item 1')), same(element));
    expect(hasActions(1), isFalse);
    expect(hasActions(0), isTrue);

    // It cannot be dragged, nor lose its place to another one.
    await drag(1, const Offset(0, 100));
    expect(_board(tester).log, isEmpty);
    await drag(0, const Offset(0, 90));
    expect(_board(tester).reorders, 0);

    await pump({});
    expect(hasActions(1), isTrue);
    await drag(1, const Offset(0, 100));
    expect(_board(tester).ids, [0, 2, 1]);
    semantics.dispose();
  });

  testWidgets('disabling the handle of the dragged item ends its drag', (
    tester,
  ) async {
    Widget board(Set<int> disabled) => _app(
      _Board(
        sizes: List.filled(3, const Size(100, 100)),
        builder: _column,
        disabled: disabled,
      ),
    );
    await tester.pumpWidget(board({}));
    final gesture = await tester.startGesture(const Offset(50, 50));
    await gesture.moveBy(const Offset(0, 30));
    await tester.pump(_frame);
    expect(_board(tester).log, ['start 0']);

    await tester.pumpWidget(board({0}));
    await tester.pumpAndSettle();
    expect(_board(tester).log, ['start 0', 'end 0']);

    await gesture.moveBy(const Offset(0, 100));
    await gesture.up();
    await tester.pumpAndSettle();
    expect(_board(tester).ids, [0, 1, 2]);
    expect(tester.takeException(), isNull);
  });

  test('moveBetween', () {
    final lists = [
      [1, 2, 3],
      <int>[],
      [4, 5],
    ];

    MotionReorder.moveBetween(lists, 1, 5);
    expect(lists, [
      [2, 3],
      <int>[],
      [4, 1, 5],
    ]);

    // In one list, as `move`.
    MotionReorder.moveBetween(lists, 4, 5);
    expect(lists[2], [1, 5, 4]);

    // Nothing to do.
    MotionReorder.moveBetween(lists, 2, 2);
    MotionReorder.moveBetween(lists, 9, 2);
    MotionReorder.moveBetween(lists, 2, 9);
    expect(lists, [
      [2, 3],
      <int>[],
      [1, 5, 4],
    ]);
  });

  for (final isCanceled in [false, true]) {
    testWidgets('a drag whose MotionReorder is removed ends once, '
        'canceled: $isCanceled', (tester) async {
      final log = <String>[];
      Widget reorder() => _app(
        MotionReorder<int>(
          onMove: (id, targetId) {},
          onDragStart: (id) => log.add('start $id'),
          onDragEnd: (id) => log.add('end $id'),
          onDragCancel: (id) => log.add('cancel $id'),
          child: const Motion(
            child: MotionDragHandle(
              id: 0,
              child: SizedBox.square(key: ValueKey('box 0'), dimension: 100),
            ),
          ),
        ),
      );
      await tester.pumpWidget(reorder());
      final gesture = await _grab(tester, 0);
      await gesture.moveBy(const Offset(0, 30));
      await tester.pump(_frame);

      if (isCanceled) {
        MotionReorder.cancel(tester.element(_box(0)));
      }

      await tester.pumpWidget(_app(const SizedBox()));
      await gesture.up();
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(log, ['start 0', if (isCanceled) 'cancel 0' else 'end 0']);
    });
  }
}
