import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in_motion/in_motion.dart';
import 'package:material_ui/material_ui.dart' show MaterialRectArcTween;

import 'support/found.dart';

const _linear = MotionSpec.curve(
  duration: Duration(milliseconds: 200),
  curve: Curves.linear,
);
const _halfway = Duration(milliseconds: 100);

final Finder _box = find.byKey(const ValueKey('box'));

/// A box placed at [at], below a scope that may set a default path.
Widget _placed(
  Offset at, {
  MotionPath? path,
  MotionPath scopePath = MotionPath.straight,
  MotionSpec spec = _linear,
  Size size = const Size(50, 50),
}) {
  return Directionality(
    textDirection: TextDirection.ltr,
    child: MotionScope(
      child: MotionDefaults(
        spec: spec,
        path: scopePath,
        child: Align(
          alignment: Alignment.topLeft,
          child: Padding(
            padding: EdgeInsets.only(left: at.dx, top: at.dy),
            child: Motion(
              path: path,
              // Stretched, the child fills its frame exactly: its rectangle on
              // screen is the one of the path.
              resize: MotionResize.stretch,
              child: SizedBox.fromSize(key: const ValueKey('box'), size: size),
            ),
          ),
        ),
      ),
    ),
  );
}

/// Bends the travel into a right angle: across first, then down.
class _AcrossThenDown extends MotionPath {
  const _AcrossThenDown();

  @override
  Rect transform(Rect from, Rect to, double progress) {
    final corner = Offset(to.left, from.top);
    final topLeft = progress < 0.5
        ? found(Offset.lerp(from.topLeft, corner, 2 * progress))
        : found(Offset.lerp(corner, to.topLeft, 2 * progress - 1));

    return topLeft & to.size;
  }
}

void main() {
  const from = Rect.fromLTWH(-200, -100, 50, 50);
  const to = Rect.fromLTWH(0, 0, 150, 100);

  group('MotionPath.straight', () {
    test('moves and resizes evenly', () {
      expect(
        MotionPath.straight.transform(from, to, 0.5),
        const Rect.fromLTWH(-100, -50, 100, 75),
      );
    });
  });

  group('MotionPath.arc', () {
    test('starts at the start and ends at the place', () {
      const arc = MotionPath.arc();

      expect(arc.transform(from, to, 0), from);
      expect(arc.transform(from, to, 1), to);
    });

    test('is straight with no bend', () {
      const arc = MotionPath.arc(bend: 0);

      expect(
        arc.transform(from, to, 0.25),
        MotionPath.straight.transform(from, to, 0.25),
      );
    });

    test('bends the way of its centre, and resizes evenly', () {
      const arc = MotionPath.arc();
      final halfway = arc.transform(from, to, 0.5);

      expect(halfway.size, const Size(100, 75));
      expect(halfway.center, isNot(found(Rect.lerp(from, to, 0.5)).center));
    });

    test('is the same arc both ways', () {
      const arc = MotionPath.arc();

      for (final t in [0.1, 0.3, 0.5, 0.8]) {
        final going = arc.transform(from, to, t);
        final coming = arc.transform(to, from, 1 - t);

        expect((going.topLeft - coming.topLeft).distance, lessThan(1e-9));
        expect(
          (going.bottomRight - coming.bottomRight).distance,
          lessThan(1e-9),
        );
      }
    });
  });

  group('MotionPath.materialArc', () {
    const ends = [
      (Rect.fromLTWH(-200, -100, 50, 50), 'growing, going down right'),
      (Rect.fromLTWH(200, 100, 300, 120), 'shrinking, going up left'),
      (Rect.fromLTWH(-60, -300, 150, 100), 'same size, going down right'),
      (Rect.fromLTWH(60, -300, 20, 400), 'taller, going down left'),
      (Rect.fromLTWH(-80, 250, 80, 60), 'going up right'),
      (Rect.fromLTWH(150, 1, 150, 100), 'aligned horizontally'),
    ];

    for (final (start, description) in ends) {
      test('is the path of MaterialRectArcTween, $description', () {
        final tween = MaterialRectArcTween(begin: start, end: to);

        for (final t in [0.0, 0.2, 0.5, 0.7, 1.0]) {
          final ours = MotionPath.materialArc.transform(start, to, t);
          final theirs = tween.lerp(t);

          expect((ours.topLeft - theirs.topLeft).distance, lessThan(1e-9));
          expect(
            (ours.bottomRight - theirs.bottomRight).distance,
            lessThan(1e-9),
          );
        }
      });
    }
  });

  group('a motion with a path', () {
    testWidgets('goes in a straight line by default', (tester) async {
      await tester.pumpWidget(_placed(Offset.zero));
      await tester.pumpWidget(_placed(const Offset(200, 100)));
      await tester.pump(_halfway);

      expect(tester.getTopLeft(_box), const Offset(100, 50));
    });

    testWidgets('follows an arc', (tester) async {
      const arc = MotionPath.arc();
      await tester.pumpWidget(_placed(Offset.zero, path: arc));
      await tester.pumpWidget(_placed(const Offset(200, 100), path: arc));
      await tester.pump(_halfway);

      expect(tester.getTopLeft(_box), const Offset(75, 100));

      await tester.pump(_halfway);

      expect(tester.getTopLeft(_box), const Offset(200, 100));
    });

    testWidgets('comes back along the same arc', (tester) async {
      const arc = MotionPath.arc();
      await tester.pumpWidget(_placed(const Offset(200, 100), path: arc));
      await tester.pumpWidget(_placed(Offset.zero, path: arc));
      await tester.pump(_halfway);

      expect(tester.getTopLeft(_box), const Offset(75, 100));
    });

    testWidgets('follows the material arc', (tester) async {
      const path = MotionPath.materialArc;
      await tester.pumpWidget(_placed(Offset.zero, path: path));
      await tester.pumpWidget(_placed(const Offset(200, 100), path: path));
      await tester.pump(_halfway);

      final expected = MaterialRectArcTween(
        begin: const Rect.fromLTWH(0, 0, 50, 50),
        end: const Rect.fromLTWH(200, 100, 50, 50),
      ).lerp(0.5);

      expect(
        (tester.getTopLeft(_box) - expected.topLeft).distance,
        lessThan(1e-6),
      );
    });

    testWidgets('follows the material arc as it changes size, like a Hero', (
      tester,
    ) async {
      const path = MotionPath.materialArc;
      await tester.pumpWidget(_placed(Offset.zero, path: path));
      await tester.pumpWidget(
        _placed(const Offset(200, 100), path: path, size: const Size(150, 100)),
      );

      for (final t in [0.25, 0.5, 0.75]) {
        await tester.pump(const Duration(milliseconds: 50));
        final expected = MaterialRectArcTween(
          begin: const Rect.fromLTWH(0, 0, 50, 50),
          end: const Rect.fromLTWH(200, 100, 150, 100),
        ).lerp(t);
        final painted = tester.getRect(_box);

        expect((painted.topLeft - expected.topLeft).distance, lessThan(1e-6));
        expect(
          (painted.bottomRight - expected.bottomRight).distance,
          lessThan(1e-6),
        );
      }
    });

    testWidgets('takes the path of its scope', (tester) async {
      const arc = MotionPath.arc();
      await tester.pumpWidget(_placed(Offset.zero, scopePath: arc));
      await tester.pumpWidget(_placed(const Offset(200, 100), scopePath: arc));
      await tester.pump(_halfway);

      expect(tester.getTopLeft(_box), const Offset(75, 100));
    });

    testWidgets('follows a path of its own', (tester) async {
      const path = _AcrossThenDown();
      await tester.pumpWidget(_placed(Offset.zero, path: path));
      await tester.pumpWidget(_placed(const Offset(200, 100), path: path));
      await tester.pump(const Duration(milliseconds: 50));

      expect(tester.getTopLeft(_box), const Offset(100, 0));

      await tester.pump(const Duration(milliseconds: 100));

      expect(
        (tester.getTopLeft(_box) - const Offset(200, 50)).distance,
        lessThan(1e-6),
      );
    });

    testWidgets('starts a new arc from where it is when interrupted', (
      tester,
    ) async {
      const arc = MotionPath.arc();
      const spring = MotionSpec.spring();
      await tester.pumpWidget(_placed(Offset.zero, path: arc, spec: spring));
      await tester.pumpWidget(
        _placed(const Offset(200, 100), path: arc, spec: spring),
      );
      await tester.pump(const Duration(milliseconds: 80));
      final before = tester.getTopLeft(_box);

      await tester.pumpWidget(
        _placed(const Offset(0, 200), path: arc, spec: spring),
      );

      expect(tester.getTopLeft(_box), before);

      await tester.pump(const Duration(milliseconds: 16));

      expect((tester.getTopLeft(_box) - before).distance, lessThan(30));

      await tester.pumpAndSettle();

      expect(tester.getTopLeft(_box), const Offset(0, 200));
    });
  });
}
