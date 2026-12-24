import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in_motion/in_motion.dart';

const _linear = MotionSpec.curve(
  duration: Duration(milliseconds: 200),
  curve: Curves.linear,
);
const _halfway = Duration(milliseconds: 100);

final Finder _content = find.byKey(const ValueKey('content'));
final Finder _below = find.byKey(const ValueKey('below'));

/// Counts how many times it is laid out.
class _CountedLayout extends SingleChildRenderObjectWidget {
  const _CountedLayout({required this.onLayout, super.child});

  final VoidCallback onLayout;

  @override
  RenderObject createRenderObject(BuildContext context) {
    return _RenderCountedLayout(onLayout);
  }
}

class _RenderCountedLayout extends RenderProxyBox {
  _RenderCountedLayout(this.onLayout);

  final VoidCallback onLayout;

  @override
  void performLayout() {
    onLayout();
    super.performLayout();
  }
}

/// Four boxes that sit on one row when there is room for them and wrap
/// otherwise, above a box that shows where the neighbours are.
Widget _wrapping({
  required double width,
  MotionResize resize = MotionResize.reflow,
  VoidCallback? onParentLayout,
}) {
  return Directionality(
    textDirection: TextDirection.ltr,
    child: Align(
      alignment: Alignment.topLeft,
      child: _CountedLayout(
        onLayout: onParentLayout ?? () {},
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Motion(
              spec: _linear,
              resize: resize,
              child: SizedBox(
                width: width,
                child: Wrap(
                  key: const ValueKey('content'),
                  children: [
                    for (var index = 0; index < 4; index++)
                      const SizedBox(width: 50, height: 50),
                  ],
                ),
              ),
            ),
            const Motion(
              spec: _linear,
              child: SizedBox(key: ValueKey('below'), width: 50, height: 50),
            ),
          ],
        ),
      ),
    ),
  );
}

Widget _shared({required bool detail}) {
  Widget holder(String name, double side) {
    return Motion(
      tag: 'element',
      resize: MotionResize.reflow,
      child: SizedBox.square(
        dimension: side,
        child: SizedBox.expand(key: ValueKey(name)),
      ),
    );
  }

  return Directionality(
    textDirection: TextDirection.ltr,
    child: MotionScope(
      child: MotionDefaults(
        spec: _linear,
        child: Stack(
          children: [
            Positioned(left: 0, top: 0, child: holder('thumbnail', 100)),
            if (detail)
              Positioned(left: 400, top: 300, child: holder('detail', 200)),
          ],
        ),
      ),
    ),
  );
}

void main() {
  group('a child that reflows while its size changes', () {
    testWidgets('is laid out at every size on the way', (tester) async {
      await tester.pumpWidget(_wrapping(width: 100));

      expect(tester.getSize(_content), const Size(100, 100));

      await tester.pumpWidget(_wrapping(width: 200));

      expect(tester.getSize(_content), const Size(100, 100));

      await tester.pump(_halfway);

      expect(tester.getSize(_content), const Size(150, 75));

      await tester.pumpAndSettle();

      expect(tester.getSize(_content), const Size(200, 50));
    });

    testWidgets('wraps its content anew on the way', (tester) async {
      await tester.pumpWidget(_wrapping(width: 100));

      await tester.pumpWidget(_wrapping(width: 200));
      await tester.pump(_halfway);

      // 150 wide: three boxes on the first row, the fourth below.
      final boxes = tester
          .widgetList(
            find.descendant(of: _content, matching: find.byType(SizedBox)),
          )
          .length;
      final third = tester.getTopLeft(
        find.descendant(of: _content, matching: find.byType(SizedBox)).at(2),
      );
      final fourth = tester.getTopLeft(
        find.descendant(of: _content, matching: find.byType(SizedBox)).at(3),
      );

      expect(boxes, 4);
      expect(third, const Offset(100, 0));
      expect(fourth, const Offset(0, 50));
    });

    testWidgets('lets its neighbours see its new size at once', (tester) async {
      await tester.pumpWidget(_wrapping(width: 100));

      expect(tester.getTopLeft(_below), const Offset(0, 100));

      await tester.pumpWidget(_wrapping(width: 200));
      await tester.pump(_halfway);

      // The neighbour travels from 100 to 50 as it would for any move.
      expect(tester.getTopLeft(_below), const Offset(0, 75));
      expect(tester.getSize(find.byType(Motion).first), const Size(200, 50));
    });

    testWidgets('does not make its parent lay out on every frame', (
      tester,
    ) async {
      var parentLayouts = 0;
      void count() => parentLayouts++;
      await tester.pumpWidget(_wrapping(width: 100, onParentLayout: count));
      await tester.pumpWidget(_wrapping(width: 200, onParentLayout: count));
      await tester.pump(const Duration(milliseconds: 20));
      parentLayouts = 0;

      for (var frame = 0; frame < 6; frame++) {
        await tester.pump(const Duration(milliseconds: 20));
      }

      expect(tester.getSize(_content).width, inExclusiveRange(100, 200));
      expect(parentLayouts, 0);
    });

    testWidgets('gets its own size back when it is interrupted', (
      tester,
    ) async {
      await tester.pumpWidget(_wrapping(width: 100));
      await tester.pumpWidget(_wrapping(width: 200));
      await tester.pump(_halfway);

      await tester.pumpWidget(_wrapping(width: 100));

      expect(tester.getSize(_content), const Size(150, 75));

      await tester.pumpAndSettle();

      expect(tester.getSize(_content), const Size(100, 100));
    });
  });

  group('a child that morphs while its size changes', () {
    testWidgets('is laid out once, at its new size', (tester) async {
      await tester.pumpWidget(
        _wrapping(width: 100, resize: MotionResize.morph),
      );

      await tester.pumpWidget(
        _wrapping(width: 200, resize: MotionResize.morph),
      );
      await tester.pump(_halfway);

      expect(
        tester.renderObject<RenderBox>(_content).size,
        const Size(200, 50),
      );
    });
  });

  group('a reflowing motion that takes over a tag', () {
    testWidgets('lays its content out at the size of the frame on the way', (
      tester,
    ) async {
      final detail = find.byKey(const ValueKey('detail'));
      await tester.pumpWidget(_shared(detail: false));

      await tester.pumpWidget(_shared(detail: true));
      await tester.pump(_halfway);
      await tester.pump();

      expect(tester.renderObject<RenderBox>(detail).size, const Size(150, 150));

      await tester.pumpAndSettle();

      expect(tester.renderObject<RenderBox>(detail).size, const Size(200, 200));
    });
  });
}
