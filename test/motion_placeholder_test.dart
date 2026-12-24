import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in_motion/in_motion.dart';

import 'support/red_area.dart';

const _linear = MotionSpec.curve(
  duration: Duration(milliseconds: 200),
  curve: Curves.linear,
);
const _frame = Duration(milliseconds: 16);
const _halfway = Duration(milliseconds: 100);
const _green = Color(0xFF00FF00);

const _topLeft = Offset.zero;
const _bottomRight = Offset(700, 550);

Rect _restingAt(Offset place) => place & const Size(100, 50);

/// Counts the states created, to see whether the child keeps its own.
class _Counted extends StatefulWidget {
  const _Counted();

  static int created = 0;

  @override
  State<_Counted> createState() => _CountedState();
}

class _CountedState extends State<_Counted> {
  @override
  void initState() {
    super.initState();
    _Counted.created++;
  }

  @override
  Widget build(BuildContext context) {
    return const ColoredBox(
      color: red,
      child: SizedBox(width: 100, height: 50),
    );
  }
}

Widget _placeholderOf(Color color) {
  return ColoredBox(color: color);
}

/// A holder of the tag in the top left corner, with a green placeholder, and
/// maybe another one in the bottom right corner, with a blue one.
Widget _scene(
  GlobalKey boundary, {
  required bool second,
  bool firstHasPlaceholder = true,
  MotionPlaceholderBuilder? firstPlaceholder,
}) {
  return RepaintBoundary(
    key: boundary,
    child: Directionality(
      textDirection: TextDirection.ltr,
      child: MotionScope(
        child: MotionDefaults(
          spec: _linear,
          child: Stack(
            children: [
              Align(
                alignment: Alignment.topLeft,
                child: Motion(
                  key: const ValueKey('first'),
                  tag: 'element',
                  placeholderBuilder: firstHasPlaceholder
                      ? firstPlaceholder ??
                            (context, size, child) => _placeholderOf(_green)
                      : null,
                  child: const _Counted(),
                ),
              ),
              if (second)
                Align(
                  alignment: Alignment.bottomRight,
                  child: Motion(
                    key: const ValueKey('second'),
                    tag: 'element',
                    placeholderBuilder: (context, size, child) {
                      return _placeholderOf(blue);
                    },
                    child: const _Counted(),
                  ),
                ),
            ],
          ),
        ),
      ),
    ),
  );
}

void main() {
  setUp(() => _Counted.created = 0);

  testWidgets('a placeholder is not shown while its motion shows the element', (
    tester,
  ) async {
    final boundary = GlobalKey();
    await tester.pumpWidget(_scene(boundary, second: false));

    expect(await colorArea(tester, boundary, _green), isNull);
    expect(await redArea(tester, boundary), _restingAt(_topLeft));
  });

  testWidgets('a placeholder stands in the place left by the element', (
    tester,
  ) async {
    final boundary = GlobalKey();
    await tester.pumpWidget(_scene(boundary, second: false));

    await tester.pumpWidget(_scene(boundary, second: true));
    await tester.pump(_frame);

    // The first motion is hidden: its placeholder takes its place, and the
    // element flies to the second, whose place is held by its own.
    expect(await colorArea(tester, boundary, _green), _restingAt(_topLeft));
    expect(await colorArea(tester, boundary, blue), _restingAt(_bottomRight));

    await tester.pump(_halfway);

    expect(await redArea(tester, boundary), isBetween(_topLeft, _bottomRight));

    await tester.pumpAndSettle();

    // Landed: only the place of the first one is left empty.
    expect(await colorArea(tester, boundary, _green), _restingAt(_topLeft));
    expect(await colorArea(tester, boundary, blue), isNull);
    expect(await redArea(tester, boundary), _restingAt(_bottomRight));

    await tester.pumpWidget(_scene(boundary, second: false));
    await tester.pump(_frame);

    expect(await colorArea(tester, boundary, _green), _restingAt(_topLeft));

    await tester.pumpAndSettle();

    expect(await colorArea(tester, boundary, _green), isNull);
    expect(await redArea(tester, boundary), _restingAt(_topLeft));
  });

  testWidgets('a placeholder gets the size and the child of its motion', (
    tester,
  ) async {
    final boundary = GlobalKey();
    Size? given;
    Widget? child;
    Widget builder(BuildContext context, Size size, Widget motionChild) {
      given = size;
      child = motionChild;

      return const SizedBox();
    }

    await tester.pumpWidget(
      _scene(boundary, second: false, firstPlaceholder: builder),
    );

    expect(given, const Size(100, 50));
    expect(child, isA<_Counted>());
  });

  testWidgets('a placeholder does not take pointers', (tester) async {
    final boundary = GlobalKey();
    var taps = 0;
    await tester.pumpWidget(
      _scene(
        boundary,
        second: false,
        firstPlaceholder: (context, size, child) {
          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => taps++,
          );
        },
      ),
    );
    await tester.pumpWidget(
      _scene(
        boundary,
        second: true,
        firstPlaceholder: (context, size, child) {
          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => taps++,
          );
        },
      ),
    );
    await tester.pumpAndSettle();

    await tester.tapAt(const Offset(50, 25));

    expect(taps, 0);
  });

  testWidgets('the child keeps its state when a placeholder comes or goes', (
    tester,
  ) async {
    final boundary = GlobalKey();
    await tester.pumpWidget(_scene(boundary, second: false));
    final created = _Counted.created;

    await tester.pumpWidget(
      _scene(boundary, second: false, firstHasPlaceholder: false),
    );
    await tester.pumpWidget(_scene(boundary, second: false));

    expect(_Counted.created, created);
  });
}
