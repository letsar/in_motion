import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in_motion/in_motion.dart';

const _linear = MotionSpec.curve(
  duration: Duration(milliseconds: 200),
  curve: Curves.linear,
);
const _halfway = Duration(milliseconds: 100);

Finder _box(Object id) => find.byKey(ValueKey('box-$id'));

RenderMotion _motion(WidgetTester tester, Object id) {
  return tester.renderObject<RenderMotion>(find.byKey(ValueKey(id)));
}

Widget _item(
  Object id, {
  MotionSpec spec = _linear,
  double width = 100,
  double height = 50,
  bool animateSize = false,
  bool enabled = true,
  VoidCallback? onEnd,
  Key? key,
}) {
  return Motion(
    key: key ?? ValueKey(id),
    spec: spec,
    resize: animateSize ? MotionResize.stretch : MotionResize.none,
    enabled: enabled,
    onEnd: onEnd,
    child: SizedBox(key: ValueKey('box-$id'), width: width, height: height),
  );
}

Widget _app(Widget child) {
  return Directionality(
    textDirection: TextDirection.ltr,
    child: Align(alignment: Alignment.topLeft, child: child),
  );
}

Widget _column(List<Object> ids, {MotionSpec spec = _linear}) {
  return _app(
    Column(
      mainAxisSize: MainAxisSize.min,
      children: [for (final id in ids) _item(id, spec: spec)],
    ),
  );
}

void main() {
  group('a child moved by layout', () {
    testWidgets('travels from where it was to where it now is', (tester) async {
      await tester.pumpWidget(_column([1, 2]));

      await tester.pumpWidget(_column([2, 1]));

      expect(tester.getTopLeft(_box(1)), Offset.zero);
      expect(tester.getTopLeft(_box(2)), const Offset(0, 50));

      await tester.pump(_halfway);

      expect(tester.getTopLeft(_box(1)), const Offset(0, 25));
      expect(tester.getTopLeft(_box(2)), const Offset(0, 25));

      await tester.pump(_halfway);

      expect(tester.getTopLeft(_box(1)), const Offset(0, 50));
      expect(tester.getTopLeft(_box(2)), Offset.zero);
      expect(_motion(tester, 1).isMoving, isFalse);
    });

    testWidgets('stays where it is on its first layout', (tester) async {
      await tester.pumpWidget(_column([1]));

      await tester.pumpWidget(_column([2, 1]));

      expect(tester.getTopLeft(_box(2)), Offset.zero);
      expect(_motion(tester, 2).isMoving, isFalse);
    });

    testWidgets('travels behind a repaint boundary', (tester) async {
      Widget build(List<int> ids) {
        return _app(
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final id in ids)
                RepaintBoundary(
                  key: ValueKey('boundary-$id'),
                  child: _item(id),
                ),
            ],
          ),
        );
      }

      await tester.pumpWidget(build([1, 2]));

      await tester.pumpWidget(build([2, 1]));
      await tester.pump(_halfway);

      expect(tester.getTopLeft(_box(1)), const Offset(0, 25));
    });

    testWidgets('travels between two parents with a global key', (
      tester,
    ) async {
      final key = GlobalKey();
      Widget build({required bool first}) {
        final item = _item('a', key: key);

        return _app(
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(width: 100, height: 50, child: first ? item : null),
              SizedBox(width: 100, height: 50, child: first ? null : item),
            ],
          ),
        );
      }

      await tester.pumpWidget(build(first: true));

      await tester.pumpWidget(build(first: false));
      await tester.pump(_halfway);

      expect(tester.getTopLeft(_box('a')), const Offset(50, 0));
    });

    testWidgets('keeps its place on screen when interrupted', (tester) async {
      const spring = MotionSpec.spring();
      await tester.pumpWidget(_column([1, 2], spec: spring));
      await tester.pumpWidget(_column([2, 1], spec: spring));
      await tester.pump(_halfway);
      final interruptedAt = tester.getTopLeft(_box(1));

      await tester.pumpWidget(_column([1, 2], spec: spring));

      expect(interruptedAt.dy, inExclusiveRange(0, 50));
      expect(tester.getTopLeft(_box(1)), interruptedAt);

      await tester.pumpAndSettle();

      expect(tester.getTopLeft(_box(1)), Offset.zero);
    });

    testWidgets('can be tapped where it is painted', (tester) async {
      final tapped = <int>[];
      Widget build(List<int> ids) {
        return _app(
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final id in ids)
                Motion(
                  key: ValueKey(id),
                  spec: _linear,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => tapped.add(id),
                    child: const SizedBox(width: 100, height: 50),
                  ),
                ),
            ],
          ),
        );
      }

      await tester.pumpWidget(build([1, 2]));
      await tester.pumpWidget(build([2, 1]));

      await tester.tapAt(const Offset(50, 10));

      expect(tapped, [1]);
    });

    testWidgets('tells when it comes to rest', (tester) async {
      var ended = 0;
      Widget build(List<int> ids) {
        return _app(
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [for (final id in ids) _item(id, onEnd: () => ended++)],
          ),
        );
      }

      await tester.pumpWidget(build([1, 2]));
      await tester.pumpWidget(build([2, 1]));
      await tester.pump(_halfway);

      expect(ended, 0);

      await tester.pump(_halfway);

      expect(ended, 2);
    });

    testWidgets('jumps when motion is disabled', (tester) async {
      Widget build(List<int> ids) {
        return _app(
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [for (final id in ids) _item(id, enabled: false)],
          ),
        );
      }

      await tester.pumpWidget(build([1, 2]));

      await tester.pumpWidget(build([2, 1]));

      expect(tester.getTopLeft(_box(1)), const Offset(0, 50));
    });
  });

  group('a child removed while it travels', () {
    testWidgets('is disposed without leaving a ticker behind', (tester) async {
      await tester.pumpWidget(_column([1, 2]));
      await tester.pumpWidget(_column([2, 1]));
      await tester.pump(_halfway);

      await tester.pumpWidget(_column([]));

      expect(tester.takeException(), isNull);
      expect(_box(1), findsNothing);
    });
  });

  group('a child of a grid', () {
    testWidgets('travels across rows and columns', (tester) async {
      Widget build(List<int> ids) {
        return _app(
          SizedBox(
            width: 200,
            child: GridView.count(
              crossAxisCount: 2,
              childAspectRatio: 2,
              children: [for (final id in ids) _item(id)],
            ),
          ),
        );
      }

      await tester.pumpWidget(build([1, 2, 3]));

      await tester.pumpWidget(build([2, 3, 1]));
      await tester.pump(_halfway);

      expect(tester.getTopLeft(_box(1)), const Offset(0, 25));
      expect(tester.getTopLeft(_box(2)), const Offset(50, 0));
      expect(tester.getTopLeft(_box(3)), const Offset(50, 25));
    });
  });

  group('a motion nested in another one', () {
    testWidgets('is only carried by its ancestor when that one moves', (
      tester,
    ) async {
      Widget build(List<int> ids) {
        return _app(
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final id in ids)
                Motion(
                  key: ValueKey('outer-$id'),
                  spec: _linear,
                  child: _item(id),
                ),
            ],
          ),
        );
      }

      await tester.pumpWidget(build([1, 2]));

      await tester.pumpWidget(build([2, 1]));
      await tester.pump(_halfway);

      expect(tester.getTopLeft(_box(1)), const Offset(0, 25));
    });
  });

  group('a child travelling to another parent inside a scope', () {
    testWidgets('is painted above the parent it comes from', (tester) async {
      const tileColor = Color(0xFFFF0000);
      const parentColor = Color(0xFF0000FF);
      final key = GlobalKey();
      final boundary = GlobalKey();
      Widget build({required bool inFirst}) {
        final tile = Motion(
          key: key,
          spec: _linear,
          child: const ColoredBox(
            color: tileColor,
            child: SizedBox(width: 100, height: 50),
          ),
        );
        Widget parent(bool hasTile) {
          return ColoredBox(
            color: parentColor,
            child: SizedBox(
              width: 100,
              height: 50,
              child: hasTile ? tile : null,
            ),
          );
        }

        return _app(
          RepaintBoundary(
            key: boundary,
            child: MotionScope(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [parent(inFirst), parent(!inFirst)],
              ),
            ),
          ),
        );
      }

      await tester.pumpWidget(build(inFirst: false));

      // The tile now belongs to the first parent, painted before the second
      // one, and is still shown over the second one.
      await tester.pumpWidget(build(inFirst: true));

      final pixel = await tester.runAsync(() async {
        final render = boundary.currentContext!.findRenderObject()!;
        final image = await (render as RenderRepaintBoundary).toImage();
        final bytes = await image.toByteData(
          format: ui.ImageByteFormat.rawRgba,
        );
        final index = (25 * image.width + 150) * 4;
        image.dispose();

        return Color.fromARGB(
          bytes!.getUint8(index + 3),
          bytes.getUint8(index),
          bytes.getUint8(index + 1),
          bytes.getUint8(index + 2),
        );
      });

      expect(pixel, tileColor);
    });
  });

  group('a child resized by layout', () {
    testWidgets('grows from its previous size when asked to', (tester) async {
      Widget build(double width) {
        return _app(_item(1, width: width, animateSize: true));
      }

      await tester.pumpWidget(build(100));

      await tester.pumpWidget(build(200));

      expect(tester.getRect(_box(1)).width, moreOrLessEquals(100));

      await tester.pump(_halfway);

      expect(tester.getRect(_box(1)).width, moreOrLessEquals(150));

      await tester.pump(_halfway);

      expect(tester.getRect(_box(1)).width, 200);
    });

    testWidgets('takes its new size at once by default', (tester) async {
      await tester.pumpWidget(_app(_item(1, width: 100)));

      await tester.pumpWidget(_app(_item(1, width: 200)));

      expect(tester.getRect(_box(1)).width, 200);
    });
  });

  group('a child that only moves on screen', () {
    testWidgets('does not travel when a list scrolls', (tester) async {
      final controller = ScrollController();
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        _app(
          ListView(
            controller: controller,
            children: [for (var id = 0; id < 30; id++) _item(id)],
          ),
        ),
      );

      controller.jumpTo(120);
      await tester.pump();

      expect(tester.getTopLeft(_box(3)), const Offset(0, 30));
      expect(_motion(tester, 3).isMoving, isFalse);
    });

    testWidgets('does not travel when a single child scroll view scrolls', (
      tester,
    ) async {
      final controller = ScrollController();
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        _app(
          SingleChildScrollView(
            controller: controller,
            child: Column(
              children: [for (var id = 0; id < 30; id++) _item(id)],
            ),
          ),
        ),
      );

      controller.jumpTo(120);
      await tester.pump();

      expect(tester.getTopLeft(_box(3)), const Offset(0, 30));
      expect(_motion(tester, 3).isMoving, isFalse);
    });

    testWidgets('does not travel when an ancestor is transformed', (
      tester,
    ) async {
      Widget build(double dx) {
        return _app(
          Transform.translate(offset: Offset(dx, 0), child: _item(1)),
        );
      }

      await tester.pumpWidget(build(0));

      await tester.pumpWidget(build(80));

      expect(tester.getTopLeft(_box(1)), const Offset(80, 0));
      expect(_motion(tester, 1).isMoving, isFalse);
    });

    testWidgets('does not travel when its scope is moved by layout', (
      tester,
    ) async {
      Widget build(double left) {
        return _app(
          Padding(
            padding: EdgeInsets.only(left: left),
            child: MotionScope(child: _item(1)),
          ),
        );
      }

      await tester.pumpWidget(build(0));

      await tester.pumpWidget(build(80));

      expect(tester.getTopLeft(_box(1)), const Offset(80, 0));
      expect(_motion(tester, 1).isMoving, isFalse);
    });
  });

  group('a child of a lazy list', () {
    Widget list(List<int> ids, {bool reverse = false}) {
      return _app(
        ListView(reverse: reverse, children: [for (final id in ids) _item(id)]),
      );
    }

    testWidgets('closes the gap left by a removed item', (tester) async {
      await tester.pumpWidget(list([1, 2, 3]));

      await tester.pumpWidget(list([1, 3]));

      expect(tester.getTopLeft(_box(3)), const Offset(0, 100));

      await tester.pump(_halfway);

      expect(tester.getTopLeft(_box(3)), const Offset(0, 75));

      await tester.pump(_halfway);

      expect(tester.getTopLeft(_box(3)), const Offset(0, 50));
    });

    testWidgets('closes the gap in a reversed list', (tester) async {
      await tester.pumpWidget(list([1, 2, 3], reverse: true));
      final start = tester.getTopLeft(_box(3));

      await tester.pumpWidget(list([1, 3], reverse: true));

      expect(tester.getTopLeft(_box(3)), start);

      await tester.pump(_halfway);

      expect(tester.getTopLeft(_box(3)), start + const Offset(0, 25));
    });

    testWidgets('travels while the list is scrolled', (tester) async {
      final controller = ScrollController();
      addTearDown(controller.dispose);
      Widget build(List<int> ids) {
        return _app(
          ListView(
            controller: controller,
            children: [for (final id in ids) _item(id)],
          ),
        );
      }

      final ids = [for (var id = 0; id < 30; id++) id];
      await tester.pumpWidget(build(ids));
      controller.jumpTo(100);
      await tester.pump();

      await tester.pumpWidget(build([...ids]..remove(3)));
      await tester.pump(_halfway);

      expect(tester.getTopLeft(_box(4)), const Offset(0, 75));
    });
  });

  group('a motion scope', () {
    testWidgets('gives its spec to the motions below it', (tester) async {
      Widget build(List<int> ids) {
        return _app(
          MotionScope(
            child: MotionDefaults(
              spec: _linear,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final id in ids)
                    Motion(
                      key: ValueKey(id),
                      child: SizedBox(
                        key: ValueKey('box-$id'),
                        width: 100,
                        height: 50,
                      ),
                    ),
                ],
              ),
            ),
          ),
        );
      }

      await tester.pumpWidget(build([1, 2]));

      await tester.pumpWidget(build([2, 1]));
      await tester.pump(_halfway);

      expect(tester.getTopLeft(_box(1)), const Offset(0, 25));
    });
  });
}
