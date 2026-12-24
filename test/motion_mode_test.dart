import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in_motion/in_motion.dart';

const _linear = MotionSpec.curve(
  duration: Duration(milliseconds: 200),
  curve: Curves.linear,
);
const _halfway = Duration(milliseconds: 100);

final Finder _box = find.byKey(const ValueKey('box'));

Widget _app(Widget child) {
  return Directionality(
    textDirection: TextDirection.ltr,
    child: MotionScope(
      child: MotionDefaults(
        spec: _linear,
        child: Align(alignment: Alignment.topLeft, child: child),
      ),
    ),
  );
}

/// A box placed at [left], below the modes in [modes] from the outermost.
Widget _placed(double left, {List<bool> modes = const []}) {
  Widget child = Padding(
    padding: EdgeInsets.only(left: left),
    child: const Motion(
      child: SizedBox(key: ValueKey('box'), width: 50, height: 50),
    ),
  );

  for (final enabled in modes.reversed) {
    child = MotionMode(enabled: enabled, child: child);
  }

  return _app(child);
}

/// The holder of a tag in a first slot, and maybe a second one, below a
/// mode, in a second slot.
Widget _twoHolders({required bool second, bool secondEnabled = true}) {
  Widget holder(String key) {
    return Motion(
      tag: 'element',
      child: SizedBox(key: ValueKey(key), width: 50, height: 50),
    );
  }

  return _app(
    Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(width: 200, child: holder('first')),
        SizedBox(
          width: 200,
          child: second
              ? MotionMode(enabled: secondEnabled, child: holder('second'))
              : null,
        ),
      ],
    ),
  );
}

RenderMotion _motionOf(WidgetTester tester, String key) {
  return tester.renderObject<RenderMotion>(
    find.ancestor(of: find.byKey(ValueKey(key)), matching: find.byType(Motion)),
  );
}

void main() {
  group('below a disabled MotionMode', () {
    testWidgets('a child moved by layout jumps', (tester) async {
      await tester.pumpWidget(_placed(0, modes: [false]));
      await tester.pumpWidget(_placed(200, modes: [false]));

      expect(tester.getTopLeft(_box), const Offset(200, 0));
    });

    testWidgets('an enabled MotionMode turns motions back on', (tester) async {
      await tester.pumpWidget(_placed(0, modes: [false, true]));
      await tester.pumpWidget(_placed(200, modes: [false, true]));
      await tester.pump(_halfway);

      expect(tester.getTopLeft(_box), const Offset(100, 0));
    });

    testWidgets('a motion ignores its tag', (tester) async {
      await tester.pumpWidget(_twoHolders(second: false));
      await tester.pumpWidget(_twoHolders(second: true, secondEnabled: false));
      await tester.pump();

      expect(_motionOf(tester, 'first').isSuppressed, isFalse);
      expect(_motionOf(tester, 'second').isSuppressed, isFalse);
      expect(_motionOf(tester, 'second').isMoving, isFalse);
      expect(
        tester.getTopLeft(find.byKey(const ValueKey('second'))),
        const Offset(200, 0),
      );
    });
  });

  testWidgets('turning a holder off gives the element back to the other', (
    tester,
  ) async {
    await tester.pumpWidget(_twoHolders(second: false));
    await tester.pumpWidget(_twoHolders(second: true));
    await tester.pumpAndSettle();

    expect(_motionOf(tester, 'first').isSuppressed, isTrue);

    await tester.pumpWidget(_twoHolders(second: true, secondEnabled: false));
    await tester.pumpAndSettle();

    expect(_motionOf(tester, 'first').isSuppressed, isFalse);
    expect(_motionOf(tester, 'second').isSuppressed, isFalse);
  });
}
