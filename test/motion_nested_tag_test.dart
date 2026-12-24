import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in_motion/in_motion.dart';

const _linear = MotionSpec.curve(
  duration: Duration(milliseconds: 200),
  curve: Curves.linear,
);

/// A motion that moves from the left to [left], around tagged elements laid
/// out side by side, and maybe other holders of their tags at the bottom.
Widget _scene({required double left, required bool taken}) {
  Widget holder(String key, int id) {
    return Motion(
      key: ValueKey('$key-$id'),
      tag: id,
      resize: MotionResize.none,
      child: SizedBox(key: ValueKey('$key-box-$id'), width: 50, height: 50),
    );
  }

  return Directionality(
    textDirection: TextDirection.ltr,
    child: MotionScope(
      child: MotionDefaults(
        spec: _linear,
        child: Stack(
          children: [
            Positioned(
              left: left,
              top: 0,
              child: Motion(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (!taken)
                      for (var id = 0; id < 2; id++) holder('first', id),
                    const SizedBox(width: 10, height: 50),
                  ],
                ),
              ),
            ),
            if (taken)
              Positioned(
                left: 0,
                top: 400,
                child: Row(
                  children: [
                    for (var id = 0; id < 2; id++) holder('second', id),
                  ],
                ),
              ),
          ],
        ),
      ),
    ),
  );
}

void main() {
  testWidgets('tagged elements take off from where the motion around them is '
      'painted', (tester) async {
    await tester.pumpWidget(_scene(left: 0, taken: false));
    await tester.pumpWidget(_scene(left: 400, taken: false));
    await tester.pump(const Duration(milliseconds: 100));

    // Halfway, whatever layout says.
    expect(
      tester.getTopLeft(find.byKey(const ValueKey('first-box-1'))),
      const Offset(250, 0),
    );

    await tester.pumpWidget(_scene(left: 400, taken: true));

    expect(
      tester.getTopLeft(find.byKey(const ValueKey('second-box-0'))),
      const Offset(200, 0),
    );
    expect(
      tester.getTopLeft(find.byKey(const ValueKey('second-box-1'))),
      const Offset(250, 0),
    );
  });
}
