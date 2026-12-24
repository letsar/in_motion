import 'package:flutter_test/flutter_test.dart';
import 'package:in_motion/in_motion.dart';
import 'package:material_ui/material_ui.dart';

import 'support/found.dart';
import 'support/red_area.dart';

const _duration = Duration(milliseconds: 400);
const _frame = Duration(milliseconds: 20);

final Finder _list = find.byKey(const ValueKey('list'));
final Finder _detail = find.byKey(const ValueKey('detail'));

Widget _holder(
  String name,
  Size size,
  MotionResize resize, {
  MotionFlightShuttleBuilder? shuttle,
}) {
  return Motion(
    tag: 'element',
    // Timed by the route, which is the default.
    spec: const MotionSpec.route(curve: Curves.linear),
    resize: resize,
    flightShuttleBuilder: shuttle,
    child: SizedBox.fromSize(
      size: size,
      child: SizedBox.expand(key: ValueKey(name)),
    ),
  );
}

/// Opens a page whose element is wider than the one of the list.
Future<NavigatorState> _open(
  WidgetTester tester,
  GlobalKey boundary,
  MotionResize resize, {
  MotionFlightShuttleBuilder? shuttle,
}) async {
  final navigator = GlobalKey<NavigatorState>();
  await tester.pumpWidget(
    RepaintBoundary(
      key: boundary,
      child: MaterialApp(
        navigatorKey: navigator,
        home: Align(
          alignment: Alignment.topLeft,
          child: _holder('list', const Size(100, 100), resize),
        ),
      ),
    ),
  );
  await tester.pump();
  navigator.state.push(
    PageRouteBuilder<void>(
      transitionDuration: _duration,
      reverseTransitionDuration: _duration,
      pageBuilder: (context, animation, secondaryAnimation) {
        return Align(
          alignment: Alignment.bottomRight,
          child: _holder(
            'detail',
            const Size(300, 200),
            resize,
            shuttle: shuttle,
          ),
        );
      },
    ),
  );
  // Built offstage, then taking off.
  await tester.pump();
  await tester.pump(_frame);

  return navigator.state;
}

/// Pumps frames until [finder] has [end] as size, and checks that it is laid
/// out at the size it is painted at in each of them. Returns the widths.
Future<List<double>> _expectReflows(
  WidgetTester tester,
  Finder finder,
  Size end,
) async {
  final widths = <double>[];

  for (var frame = 0; frame < 25; frame++) {
    await tester.pump(_frame);
    final box = tester.renderObject<RenderBox>(finder);
    final painted = MatrixUtils.transformRect(
      box.getTransformTo(null),
      Offset.zero & box.size,
    );

    expect(painted.width, moreOrLessEquals(box.size.width, epsilon: 0.01));
    expect(painted.height, moreOrLessEquals(box.size.height, epsilon: 0.01));
    widths.add(box.size.width);
  }

  expect(widths.last, end.width);

  return widths;
}

void main() {
  testWidgets('a child reflows on its way between two routes', (tester) async {
    final navigator = await _open(tester, GlobalKey(), MotionResize.reflow);
    final going = await _expectReflows(tester, _detail, const Size(300, 200));

    expect(going.where((width) => width > 110 && width < 290).length, isNot(0));
    expect(going.toSet().length, greaterThan(15));

    navigator.pop();
    await tester.pump();
    await tester.pump(_frame);
    final coming = await _expectReflows(tester, _list, const Size(100, 100));

    expect(coming.toSet().length, greaterThan(15));
  });

  testWidgets('a shuttle is laid out at the size of the frame, in the same '
      'frame, on its way between two routes', (tester) async {
    final boundary = GlobalKey();
    await _open(
      tester,
      boundary,
      MotionResize.morph,
      shuttle: (context, flight) {
        return const ColoredBox(
          color: blue,
          child: SizedBox.expand(key: ValueKey('shuttle')),
        );
      },
    );

    for (var frame = 0; frame < 15; frame++) {
      await tester.pump(_frame);
      final area = found(await colorArea(tester, boundary, blue));
      final size = tester.getSize(find.byKey(const ValueKey('shuttle')).last);

      expect(size.width, moreOrLessEquals(area.width, epsilon: 1.5));
      expect(size.height, moreOrLessEquals(area.height, epsilon: 1.5));
    }

    await tester.pumpAndSettle();
  });
}
