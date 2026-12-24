import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in_motion/in_motion.dart';

import 'support/found.dart';

const _frame = Duration(milliseconds: 16);
const _count = 200;

typedef _SliverBuilder = Widget Function(SliverChildDelegate delegate);

class _Item extends StatefulWidget {
  const _Item(this.id, {this.height});

  final int id;
  final double? height;

  @override
  State<_Item> createState() => _ItemState();
}

class _ItemState extends State<_Item> {
  @override
  Widget build(BuildContext context) {
    return MotionDragHandle(
      id: widget.id,
      child: SizedBox(
        key: ValueKey('box ${widget.id}'),
        height: widget.height,
        child: Text('item ${widget.id}'),
      ),
    );
  }
}

/// Lazy items reordered in [builder], maybe without a way to tell the list
/// where they went.
class _Lazy extends StatefulWidget {
  const _Lazy({
    super.key,
    required this.builder,
    this.findsIndexes = true,
    this.keepsAlive = true,
    this.accepts = true,
    this.heightOf,
  });

  final _SliverBuilder builder;
  final bool findsIndexes;
  final bool keepsAlive;
  final bool accepts;
  final double Function(int id)? heightOf;

  @override
  State<_Lazy> createState() => _LazyState();
}

class _LazyState extends State<_Lazy> {
  final List<int> ids = [for (var id = 0; id < _count; id++) id];
  final List<String> log = [];

  void remove(int id) => setState(() => ids.remove(id));

  void insert(int index, int id) => setState(() => ids.insert(index, id));

  @override
  Widget build(BuildContext context) {
    return MotionReorder<int>(
      onDragStart: (id) => log.add('start $id'),
      onDragEnd: (id) => log.add('end $id'),
      onMove: (id, targetId) {
        if (!widget.accepts) {
          return;
        }

        setState(() {
          final target = ids.indexOf(targetId);
          ids
            ..remove(id)
            ..insert(target, id);
        });
      },
      child: widget.builder(
        SliverChildBuilderDelegate(
          (context, index) => Motion(
            key: ValueKey(ids[index]),
            child: _Item(ids[index], height: widget.heightOf?.call(ids[index])),
          ),
          childCount: ids.length,
          addAutomaticKeepAlives: widget.keepsAlive,
          findChildIndexCallback: widget.findsIndexes
              ? Motion.indexIn(ids)
              : null,
        ),
      ),
    );
  }
}

Widget _app(Widget child) {
  return WidgetsApp(
    color: const Color(0xFFFFFFFF),
    pageRouteBuilder: <T>(settings, builder) => PageRouteBuilder<T>(
      settings: settings,
      pageBuilder: (context, _, _) => builder(context),
    ),
    home: Align(
      alignment: Alignment.topLeft,
      child: SizedBox(width: 300, height: 600, child: child),
    ),
  );
}

Widget _view(List<Widget> slivers, {bool reverse = false}) {
  return CustomScrollView(reverse: reverse, slivers: slivers);
}

Widget _list(SliverChildDelegate delegate) => SliverList(delegate: delegate);

class _Header extends SliverPersistentHeaderDelegate {
  const _Header();

  @override
  double get minExtent => 100;

  @override
  double get maxExtent => 200;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlaps) {
    return const SizedBox.expand(child: Text('header'));
  }

  @override
  bool shouldRebuild(_Header oldDelegate) => false;
}

Finder _box(int id) => find.byKey(ValueKey('box $id'));

_LazyState _lazy(WidgetTester tester) => tester.state(find.byType(_Lazy));

ScrollPosition _position(WidgetTester tester) {
  return tester.state<ScrollableState>(find.byType(Scrollable).first).position;
}

/// Presses the item [id] in its middle, and gets past the touch slop without
/// going anywhere.
Future<TestGesture> _grab(WidgetTester tester, int id) async {
  final gesture = await tester.startGesture(tester.getCenter(_box(id)));
  await gesture.moveBy(const Offset(20, 0));
  await gesture.moveBy(const Offset(-20, 0));
  await tester.pump(_frame);

  return gesture;
}

/// Whether the motion of the item [id] is part of the scene.
bool _isPainted(WidgetTester tester, int id) {
  return _motionOf(tester, id).debugLayer?.attached ?? false;
}

RenderMotion _motionOf(WidgetTester tester, int id) {
  // Even built ahead, out of the screen.
  return found(
    find
        .byKey(ValueKey('box $id'), skipOffstage: false)
        .evaluate()
        .single
        .findAncestorRenderObjectOfType<RenderMotion>(),
  );
}

Future<void> _pumpFrames(WidgetTester tester, int count) async {
  for (var frame = 0; frame < count; frame++) {
    await tester.pump(_frame);
  }
}

double _height(int id) => 50;
double _unevenHeight(int id) => 40 + id % 4 * 25;

void main() {
  final slivers = <String, _Lazy>{
    'a SliverList': _Lazy(
      heightOf: _height,
      builder: (delegate) => _view([_list(delegate)]),
    ),
    'a SliverList of uneven items': _Lazy(
      heightOf: _unevenHeight,
      builder: (delegate) => _view([_list(delegate)]),
    ),
    'a SliverFixedExtentList': _Lazy(
      builder: (delegate) =>
          _view([SliverFixedExtentList(delegate: delegate, itemExtent: 50)]),
    ),
    'a SliverGrid': _Lazy(
      builder: (delegate) => _view([
        SliverGrid(
          delegate: delegate,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 3,
          ),
        ),
      ]),
    ),
    'a padded SliverList after others': _Lazy(
      heightOf: _height,
      builder: (delegate) => _view([
        const SliverToBoxAdapter(child: SizedBox(height: 80)),
        SliverPadding(
          padding: const EdgeInsets.all(12),
          sliver: _list(delegate),
        ),
        const SliverToBoxAdapter(child: SizedBox(height: 80)),
      ]),
    ),
    'a SliverMainAxisGroup': _Lazy(
      heightOf: _height,
      builder: (delegate) => _view([
        SliverMainAxisGroup(
          slivers: [
            const SliverToBoxAdapter(child: SizedBox(height: 80)),
            _list(delegate),
          ],
        ),
      ]),
    ),
    'a SliverList below a pinned header': _Lazy(
      heightOf: _height,
      builder: (delegate) => _view([
        const SliverPersistentHeader(pinned: true, delegate: _Header()),
        _list(delegate),
      ]),
    ),
    'a ListView': _Lazy(
      heightOf: _height,
      builder: (delegate) => ListView.custom(childrenDelegate: delegate),
    ),
    'a SliverList that cannot find its items': _Lazy(
      findsIndexes: false,
      heightOf: _height,
      builder: (delegate) => _view([_list(delegate)]),
    ),
    'a SliverList without keep alives': _Lazy(
      findsIndexes: false,
      keepsAlive: false,
      heightOf: _height,
      builder: (delegate) => _view([_list(delegate)]),
    ),
  };

  for (final MapEntry(key: name, value: lazy) in slivers.entries) {
    testWidgets('in $name, an item goes far down and back', (tester) async {
      await tester.pumpWidget(_app(lazy));
      final gesture = await _grab(tester, 1);
      final start = tester.getCenter(_box(1));

      Future<void> expectInHand(double y) async {
        for (var frame = 0; frame < 120; frame++) {
          await tester.pump(_frame);
          expect(tester.takeException(), isNull);
          // Always there, under the pointer.
          expect(_box(1), findsOneWidget, reason: 'frame $frame');
          expect(
            tester.getCenter(_box(1)),
            offsetMoreOrLessEquals(Offset(start.dx, y), epsilon: 0.5),
            reason: 'frame $frame',
          );
          expect(_isPainted(tester, 1), isTrue, reason: 'frame $frame');
        }
      }

      await gesture.moveTo(Offset(start.dx, 595));
      await expectInHand(595);
      final scrolled = _position(tester).pixels;
      expect(scrolled, greaterThan(1000));
      final index = _lazy(tester).ids.indexOf(1);
      expect(index, greaterThan(20));
      expect(_lazy(tester).log, ['start 1']);

      // Away from the edge, it stops.
      await gesture.moveTo(Offset(start.dx, 300));
      await _pumpFrames(tester, 2);
      final stopped = _position(tester).pixels;
      await expectInHand(300);
      expect(_position(tester).pixels, stopped);

      await gesture.moveTo(Offset(start.dx, 5));
      await expectInHand(5);
      expect(_position(tester).pixels, lessThan(scrolled - 1000));
      expect(_lazy(tester).ids.indexOf(1), lessThan(index - 10));

      await gesture.moveTo(Offset(start.dx, 300));
      await _pumpFrames(tester, 3);
      await gesture.up();
      await tester.pumpAndSettle();
      expect(_lazy(tester).log, ['start 1', 'end 1']);
      // It lands near where it is let go of.
      expect((tester.getCenter(_box(1)).dy - 300).abs(), lessThan(100));
      expect([..._lazy(tester).ids]..sort(), [
        for (var id = 0; id < _count; id++) id,
      ]);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('the scroll stops at the end of the content', (tester) async {
    await tester.pumpWidget(
      _app(
        _Lazy(
          heightOf: _height,
          builder: (delegate) => _view([_list(delegate)]),
        ),
      ),
    );
    _position(tester).jumpTo(_count * 50 - 700);
    await tester.pump();
    final id = _lazy(tester).ids[_count - 10];
    final gesture = await _grab(tester, id);
    await gesture.moveTo(const Offset(100, 598));
    // Nothing left to animate.
    await tester.pumpAndSettle();
    expect(
      _position(tester).pixels,
      moreOrLessEquals(_position(tester).maxScrollExtent),
    );
    expect(_lazy(tester).ids.last, id);
    await gesture.up();
    await tester.pumpAndSettle();
  });

  testWidgets('in a reversed list, the content scrolls the other way', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        _Lazy(
          heightOf: _height,
          builder: (delegate) => _view(reverse: true, [_list(delegate)]),
        ),
      ),
    );
    final gesture = await _grab(tester, 1);
    await gesture.moveTo(const Offset(100, 5));
    await _pumpFrames(tester, 60);
    expect(_position(tester).pixels, greaterThan(300));
    expect(_lazy(tester).ids.indexOf(1), greaterThan(10));
    await gesture.up();
    await tester.pumpAndSettle();
  });

  testWidgets('an item picked up near an edge does not scroll the content '
      'before it is dragged towards it', (tester) async {
    await tester.pumpWidget(
      _app(
        _Lazy(
          heightOf: _height,
          builder: (delegate) => _view([_list(delegate)]),
        ),
      ),
    );
    final gesture = await _grab(tester, 11);
    await _pumpFrames(tester, 30);
    expect(_position(tester).pixels, 0);
    await gesture.moveBy(const Offset(0, 15));
    await _pumpFrames(tester, 30);
    expect(_position(tester).pixels, greaterThan(0));
    await gesture.up();
    await tester.pumpAndSettle();
  });

  testWidgets('items below a pinned header are no targets', (tester) async {
    await tester.pumpWidget(
      _app(
        _Lazy(
          heightOf: _height,
          builder: (delegate) => _view([
            const SliverPersistentHeader(pinned: true, delegate: _Header()),
            _list(delegate),
          ]),
        ),
      ),
    );
    _position(tester).jumpTo(5000);
    await tester.pump();
    final id = tester
        .widgetList<_Item>(find.byType(_Item))
        .map((item) => item.id)
        .firstWhere((id) => tester.getCenter(_box(id)).dy > 400);
    final gesture = await _grab(tester, id);
    await gesture.moveTo(const Offset(100, 20));
    await tester.pump(_frame);
    await tester.pump(_frame);
    // Where layout puts it, once let go of.
    await gesture.up();
    await tester.pumpAndSettle();
    expect(tester.getCenter(_box(id)).dy, greaterThan(100));
  });

  testWidgets('an item scrolled away at once joins the pointer', (
    tester,
  ) async {
    for (final findsIndexes in [true, false]) {
      await tester.pumpWidget(
        _app(
          _Lazy(
            key: ValueKey(findsIndexes),
            findsIndexes: findsIndexes,
            heightOf: _height,
            builder: (delegate) => _view([_list(delegate)]),
          ),
        ),
      );
      final place = tester.getCenter(_box(3));
      final gesture = await _grab(tester, 3);
      final state = tester.state(
        find.ancestor(of: _box(3), matching: find.byType(_Item)),
      );
      _position(tester).jumpTo(4000);
      await _pumpFrames(tester, 3);
      expect(tester.takeException(), isNull);
      expect(_lazy(tester).ids.indexOf(3), inInclusiveRange(80, 87));
      expect(
        tester.getCenter(_box(3)),
        offsetMoreOrLessEquals(place, epsilon: 0.5),
      );

      if (findsIndexes) {
        // Kept alive in the meantime.
        expect(state.mounted, isTrue);
      }

      await gesture.up();
      await tester.pumpAndSettle();
      expect(_lazy(tester).log, ['start 3', 'end 3']);
    }
  });

  testWidgets('an item let go of out of sight goes back to its place', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        _Lazy(
          accepts: false,
          heightOf: _height,
          builder: (delegate) => _view([_list(delegate)]),
        ),
      ),
    );
    final gesture = await _grab(tester, 3);
    _position(tester).jumpTo(4000);
    await _pumpFrames(tester, 5);
    await gesture.up();
    await tester.pumpAndSettle();
    expect(_lazy(tester).log, ['start 3', 'end 3']);
    _position(tester).jumpTo(0);
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(_box(3)), const Offset(0, 150));
  });

  testWidgets('a dragged item that is removed ends the drag', (tester) async {
    await tester.pumpWidget(
      _app(
        _Lazy(
          heightOf: _height,
          builder: (delegate) => _view([_list(delegate)]),
        ),
      ),
    );
    final gesture = await _grab(tester, 3);
    _lazy(tester).remove(3);
    await tester.pump(_frame);
    expect(_lazy(tester).log, ['start 3', 'end 3']);
    await gesture.moveBy(const Offset(0, 100));
    await gesture.up();
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('items that come on screen are at their place', (tester) async {
    await tester.pumpWidget(
      _app(
        _Lazy(
          heightOf: _height,
          builder: (delegate) => _view([
            // The last item on screen is cut in half.
            const SliverToBoxAdapter(child: SizedBox(height: 25)),
            _list(delegate),
          ]),
        ),
      ),
    );
    expect(_isPainted(tester, 11), isTrue);
    final lazy = _lazy(tester);
    // Pushes the last item out of the screen.
    lazy.insert(2, 500);
    await tester.pumpAndSettle();
    expect(_isPainted(tester, 11), isFalse);

    for (var step = 0; step < 10; step++) {
      _position(tester).jumpTo(_position(tester).pixels + 20);
      await tester.pump(_frame);
      expect(_motionOf(tester, 11).isMoving, isFalse);
    }

    expect(_isPainted(tester, 11), isTrue);
  });

  testWidgets('it works in a LazyMotionPresence', (tester) async {
    var ids = [for (var id = 0; id < _count; id++) id];
    await tester.pumpWidget(
      _app(
        StatefulBuilder(
          builder: (context, setState) => MotionReorder<int>(
            onMove: (id, targetId) => setState(() {
              final target = ids.indexOf(targetId);
              ids = [...ids]
                ..remove(id)
                ..insert(target, id);
            }),
            child: LazyMotionPresence<int>(
              items: ids,
              idOf: (id) => id,
              itemBuilder: (context, id) => _Item(id, height: 50),
              builder: (context, delegate) => _view([_list(delegate)]),
            ),
          ),
        ),
      ),
    );
    final gesture = await _grab(tester, 1);
    await gesture.moveTo(const Offset(100, 595));
    await _pumpFrames(tester, 100);
    expect(ids.indexOf(1), greaterThan(20));
    expect(tester.getCenter(_box(1)).dy, moreOrLessEquals(595, epsilon: 0.5));
    await gesture.up();
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('an item goes from one sliver to another without a global key', (
    tester,
  ) async {
    final lists = [
      [for (var id = 0; id < 5; id++) id],
      [for (var id = 5; id < 30; id++) id],
    ];
    await tester.pumpWidget(
      _app(
        StatefulBuilder(
          builder: (context, setState) => MotionReorder<int>(
            onMove: (id, targetId) => setState(() {
              final to = lists.firstWhere((list) => list.contains(targetId));
              final target = to.indexOf(targetId);

              for (final list in lists) {
                list.remove(id);
              }

              to.insert(target, id);
            }),
            child: _view([
              SliverList.builder(
                itemCount: lists[0].length,
                itemBuilder: (context, index) => Motion(
                  key: ValueKey(lists[0][index]),
                  child: _Item(lists[0][index], height: 50),
                ),
              ),
              SliverGrid.builder(
                itemCount: lists[1].length,
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 3,
                ),
                itemBuilder: (context, index) => Motion(
                  key: ValueKey(lists[1][index]),
                  child: _Item(lists[1][index]),
                ),
              ),
            ]),
          ),
        ),
      ),
    );
    final gesture = await _grab(tester, 1);
    final from = tester.getCenter(_box(1));
    final goal = tester.getCenter(_box(9));

    for (var move = 1; move <= 20; move++) {
      await gesture.moveTo(from + (goal - from) * (move / 20));
      await tester.pump(_frame);
    }

    expect(tester.takeException(), isNull);
    expect(lists[0], isNot(contains(1)));
    expect(lists[1], contains(1));
    // Much narrower there, it is still held by its middle.
    await tester.pumpAndSettle();
    expect(tester.getSize(_box(1)), const Size(100, 100));
    final motion = _motionOf(tester, 1);
    expect(
      motion.localToGlobal(motion.translation),
      offsetMoreOrLessEquals(goal - const Offset(50, 50)),
    );
    await gesture.up();
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('an item that changes parent is laid out at the size it is shown '
      'at, both ways', (tester) async {
    final lists = [
      [for (var id = 0; id < 6; id++) id],
      [for (var id = 6; id < 30; id++) id],
    ];
    await tester.pumpWidget(
      _app(
        StatefulBuilder(
          builder: (context, setState) {
            Widget item(int id) => Motion(
              key: ValueKey(id),
              resize: MotionResize.reflow,
              child: _Item(id),
            );

            return MotionReorder<int>(
              onMove: (id, targetId) => setState(() {
                final to = lists.firstWhere((list) => list.contains(targetId));
                final target = to.indexOf(targetId);

                for (final list in lists) {
                  list.remove(id);
                }

                to.insert(target, id);
              }),
              child: _view([
                SliverGrid.builder(
                  itemCount: lists[0].length,
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 3,
                  ),
                  itemBuilder: (context, index) => item(lists[0][index]),
                ),
                SliverFixedExtentList.builder(
                  itemCount: lists[1].length,
                  itemExtent: 50,
                  itemBuilder: (context, index) => item(lists[1][index]),
                ),
              ]),
            );
          },
        ),
      ),
    );
    final start = tester.getCenter(_box(1));
    final gesture = await _grab(tester, 1);
    var last = tester.getSize(_box(1));

    Future<void> move(Offset from, Offset to) async {
      for (var step = 1; step <= 60; step++) {
        await gesture.moveTo(
          found(Offset.lerp(from, to, math.min(1, step / 25))),
        );
        await tester.pump(_frame);
        final box = tester.renderObject<RenderBox>(_box(1));
        final shown = MatrixUtils.transformRect(
          box.getTransformTo(null),
          Offset.zero & box.size,
        );
        expect(
          shown.size.width,
          moreOrLessEquals(box.size.width, epsilon: 0.5),
          reason: 'step $step',
        );
        expect(
          shown.size.height,
          moreOrLessEquals(box.size.height, epsilon: 0.5),
          reason: 'step $step',
        );
        // It changes size smoothly.
        expect((box.size.width - last.width).abs(), lessThan(40));
        last = box.size;
      }
    }

    const below = Offset(150, 400);
    await move(start, below);
    expect(lists[1], contains(1));
    expect(last, within(distance: 1, from: const Size(300, 50)));
    await move(below, start);
    expect(lists[0], contains(1));
    expect(last, within(distance: 1, from: const Size(100, 100)));
    await gesture.up();
    await tester.pumpAndSettle();
  });

  testWidgets('a list in a board scrolls, and so does the board', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        _Lazy(
          heightOf: _height,
          builder: (delegate) => ListView(
            scrollDirection: Axis.horizontal,
            children: [
              SizedBox(width: 280, child: _view([_list(delegate)])),
              const SizedBox(width: 600),
            ],
          ),
        ),
      ),
    );
    final board = _position(tester);
    final list = tester
        .state<ScrollableState>(find.byType(Scrollable).at(1))
        .position;
    final gesture = await _grab(tester, 1);
    await gesture.moveTo(const Offset(150, 595));
    await _pumpFrames(tester, 30);
    expect(list.pixels, greaterThan(100));
    expect(board.pixels, 0);
    await gesture.moveTo(const Offset(295, 300));
    await _pumpFrames(tester, 10);
    expect(board.pixels, greaterThan(50));
    await gesture.up();
    await tester.pumpAndSettle();
  });
}
