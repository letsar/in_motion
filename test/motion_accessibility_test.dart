import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in_motion/in_motion.dart';

const _linear = MotionSpec.curve(
  duration: Duration(milliseconds: 200),
  curve: Curves.linear,
);
const _halfway = Duration(milliseconds: 100);

Finder _box(Object id) => find.byKey(ValueKey('box-$id'));

Widget _column(
  List<int> ids, {
  required bool disableAnimations,
  bool respectReducedMotion = true,
}) {
  return MediaQuery(
    data: MediaQueryData(disableAnimations: disableAnimations),
    child: Directionality(
      textDirection: TextDirection.ltr,
      child: Align(
        alignment: Alignment.topLeft,
        child: MotionScope(
          child: MotionDefaults(
            spec: _linear,
            respectReducedMotion: respectReducedMotion,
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
      ),
    ),
  );
}

Widget _presence(List<int> ids, {required bool disableAnimations}) {
  return MediaQuery(
    data: MediaQueryData(disableAnimations: disableAnimations),
    child: Directionality(
      textDirection: TextDirection.ltr,
      child: Align(
        alignment: Alignment.topLeft,
        child: MotionPresence(
          builder: (context, children) {
            return Column(mainAxisSize: MainAxisSize.min, children: children);
          },
          children: [
            for (final id in ids)
              SizedBox(key: ValueKey('box-$id'), width: 100, height: 50),
          ],
        ),
      ),
    ),
  );
}

Widget _shared({required bool detail}) {
  Widget holder(String label) {
    return Motion(
      tag: 'element',
      child: Semantics(
        label: label,
        child: const SizedBox(width: 100, height: 50),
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
            Positioned(left: 0, top: 0, child: holder('thumbnail')),
            if (detail)
              Positioned(left: 400, top: 300, child: holder('detail')),
          ],
        ),
      ),
    ),
  );
}

void main() {
  group('when the system asks for animations to be turned off', () {
    testWidgets('a child moved by layout goes straight to its place', (
      tester,
    ) async {
      await tester.pumpWidget(_column([1, 2], disableAnimations: true));

      await tester.pumpWidget(_column([2, 1], disableAnimations: true));

      expect(tester.getTopLeft(_box(1)), const Offset(0, 50));
    });

    testWidgets('a child still travels below a scope that says to ignore it', (
      tester,
    ) async {
      await tester.pumpWidget(
        _column([1, 2], disableAnimations: true, respectReducedMotion: false),
      );

      await tester.pumpWidget(
        _column([2, 1], disableAnimations: true, respectReducedMotion: false),
      );
      await tester.pump(_halfway);

      expect(tester.getTopLeft(_box(1)), const Offset(0, 25));
    });

    testWidgets('a child removed from a presence disappears at once', (
      tester,
    ) async {
      await tester.pumpWidget(_presence([1, 2], disableAnimations: true));

      await tester.pumpWidget(_presence([1], disableAnimations: true));
      await tester.pump();
      await tester.pump();

      expect(_box(2), findsNothing);
    });
  });

  group('when the system allows animations', () {
    testWidgets('a child moved by layout travels', (tester) async {
      await tester.pumpWidget(_column([1, 2], disableAnimations: false));

      await tester.pumpWidget(_column([2, 1], disableAnimations: false));
      await tester.pump(_halfway);

      expect(tester.getTopLeft(_box(1)), const Offset(0, 25));
    });
  });

  group('an element shown by another holder of its tag', () {
    testWidgets('is read once by assistive technologies', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(_shared(detail: false));

      expect(find.semantics.byLabel('thumbnail'), findsOne);

      await tester.pumpWidget(_shared(detail: true));
      await tester.pumpAndSettle();

      expect(find.semantics.byLabel('thumbnail'), findsNothing);
      expect(find.semantics.byLabel('detail'), findsOne);

      await tester.pumpWidget(_shared(detail: false));
      await tester.pumpAndSettle();

      expect(find.semantics.byLabel('thumbnail'), findsOne);
      handle.dispose();
    });
  });

  group('two motions that appear together with one tag', () {
    testWidgets('are reported once to the developer', (tester) async {
      final printed = <String>[];
      final previous = debugPrint;
      debugPrint = (message, {wrapWidth}) => printed.add(message ?? '');
      addTearDown(() => debugPrint = previous);

      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: MotionScope(
            child: Row(
              children: [
                for (var index = 0; index < 3; index++)
                  const Motion(
                    tag: 'same-for-all',
                    child: SizedBox(width: 10, height: 10),
                  ),
              ],
            ),
          ),
        ),
      );
      debugPrint = previous;

      expect(
        printed.where((message) => message.contains('same-for-all')),
        hasLength(1),
      );
    });
  });
}
