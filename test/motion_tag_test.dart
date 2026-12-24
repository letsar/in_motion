import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in_motion/in_motion.dart';

const _linear = MotionSpec.curve(
  duration: Duration(milliseconds: 200),
  curve: Curves.linear,
);
const _halfway = Duration(milliseconds: 100);

final Finder _mark = find.byKey(const ValueKey('mark'));

/// Three slots in a row. The mark is a new widget in whichever slot holds it:
/// nothing but its tag links it to the one of the previous build.
Widget _slots({
  int? markIn,
  Object tag = 'mark',
  double markWidth = 100,
  bool animateSize = false,
}) {
  return Directionality(
    textDirection: TextDirection.ltr,
    child: Align(
      alignment: Alignment.topLeft,
      child: MotionScope(
        child: MotionDefaults(
          spec: _linear,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var slot = 0; slot < 3; slot++)
                SizedBox(
                  key: ValueKey('slot-$slot'),
                  width: 200,
                  height: 50,
                  child: slot == markIn
                      ? Align(
                          alignment: Alignment.topLeft,
                          child: Motion(
                            tag: tag,
                            resize: animateSize
                                ? MotionResize.stretch
                                : MotionResize.none,
                            child: SizedBox(
                              key: const ValueKey('mark'),
                              width: markWidth,
                              height: 50,
                            ),
                          ),
                        )
                      : null,
                ),
            ],
          ),
        ),
      ),
    ),
  );
}

void main() {
  group('a motion that appears with the tag of one that just left', () {
    testWidgets('starts where the other one was', (tester) async {
      await tester.pumpWidget(_slots(markIn: 0));

      await tester.pumpWidget(_slots(markIn: 2));

      expect(tester.getTopLeft(_mark), Offset.zero);

      await tester.pump(_halfway);

      expect(tester.getTopLeft(_mark), const Offset(200, 0));

      await tester.pump(_halfway);

      expect(tester.getTopLeft(_mark), const Offset(400, 0));
    });

    testWidgets('starts from where the other one was painted, mid-flight', (
      tester,
    ) async {
      await tester.pumpWidget(_slots(markIn: 0));
      await tester.pumpWidget(_slots(markIn: 2));
      await tester.pump(_halfway);

      await tester.pumpWidget(_slots(markIn: 1));

      expect(tester.getTopLeft(_mark), const Offset(200, 0));
    });

    testWidgets('grows from the size of the other one when asked to', (
      tester,
    ) async {
      await tester.pumpWidget(
        _slots(markIn: 0, markWidth: 100, animateSize: true),
      );

      await tester.pumpWidget(
        _slots(markIn: 2, markWidth: 200, animateSize: true),
      );

      expect(tester.getRect(_mark).width, moreOrLessEquals(100));

      await tester.pump(_halfway);

      expect(tester.getRect(_mark).left, moreOrLessEquals(200));
      expect(tester.getRect(_mark).width, moreOrLessEquals(150));
    });

    testWidgets('keeps the centres aligned when its size is not animated', (
      tester,
    ) async {
      await tester.pumpWidget(_slots(markIn: 0, markWidth: 100));

      await tester.pumpWidget(_slots(markIn: 2, markWidth: 200));

      expect(tester.getCenter(_mark), const Offset(50, 25));
    });
  });

  group('a motion that appears with a tag', () {
    testWidgets('stays put when no motion held that tag', (tester) async {
      await tester.pumpWidget(_slots(markIn: 0, tag: 'a'));

      await tester.pumpWidget(_slots(markIn: 2, tag: 'b'));

      expect(tester.getTopLeft(_mark), const Offset(400, 0));
    });

    testWidgets('stays put when the previous holder left earlier', (
      tester,
    ) async {
      await tester.pumpWidget(_slots(markIn: 0));
      await tester.pumpWidget(_slots());

      await tester.pumpWidget(_slots(markIn: 2));

      expect(tester.getTopLeft(_mark), const Offset(400, 0));
    });
  });
}
