import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in_motion/in_motion.dart';

import 'support/found.dart';

const _linear = MotionSpec.curve(
  duration: Duration(milliseconds: 200),
  curve: Curves.linear,
);
const _halfway = Duration(milliseconds: 100);

final Finder _thumbnail = find.byKey(const ValueKey('thumbnail'));
final Finder _detail = find.byKey(const ValueKey('detail'));

RenderMotion _motionOf(WidgetTester tester, Finder child) {
  return tester.renderObject<RenderMotion>(
    find.ancestor(of: child, matching: find.byType(Motion)),
  );
}

Widget _holder(String name, {VoidCallback? onTap}) {
  return Motion(
    tag: 'element',
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: SizedBox(key: ValueKey(name), width: 100, height: 50),
    ),
  );
}

/// A thumbnail at the top left that never leaves, and a detail at the bottom
/// right that comes and goes.
Widget _page({required bool detail, VoidCallback? onThumbnailTap}) {
  return Directionality(
    textDirection: TextDirection.ltr,
    child: MotionScope(
      child: MotionDefaults(
        spec: _linear,
        child: Stack(
          children: [
            Positioned(
              left: 0,
              top: 0,
              child: _holder('thumbnail', onTap: onThumbnailTap),
            ),
            if (detail)
              Positioned(left: 400, top: 300, child: _holder('detail')),
          ],
        ),
      ),
    ),
  );
}

void main() {
  group('a motion that appears while another one holds its tag', () {
    testWidgets('starts where the other one is and travels to its place', (
      tester,
    ) async {
      await tester.pumpWidget(_page(detail: false));

      await tester.pumpWidget(_page(detail: true));

      expect(tester.getTopLeft(_detail), Offset.zero);

      await tester.pump(_halfway);

      expect(tester.getTopLeft(_detail), const Offset(200, 150));

      await tester.pumpAndSettle();

      expect(tester.getTopLeft(_detail), const Offset(400, 300));
    });

    testWidgets('hides the other one for as long as it is there', (
      tester,
    ) async {
      var taps = 0;
      await tester.pumpWidget(
        _page(detail: false, onThumbnailTap: () => taps++),
      );
      await tester.pumpWidget(
        _page(detail: true, onThumbnailTap: () => taps++),
      );
      await tester.pumpAndSettle();

      await tester.tapAt(const Offset(50, 25));

      expect(_motionOf(tester, _thumbnail).isSuppressed, isTrue);
      expect(_motionOf(tester, _detail).isSuppressed, isFalse);
      expect(taps, 0);
    });

    testWidgets('gives the element back when it is removed', (tester) async {
      await tester.pumpWidget(_page(detail: false));
      await tester.pumpWidget(_page(detail: true));
      await tester.pumpAndSettle();

      await tester.pumpWidget(_page(detail: false));

      expect(_motionOf(tester, _thumbnail).isSuppressed, isFalse);
      expect(tester.getTopLeft(_thumbnail), const Offset(400, 300));

      await tester.pump(_halfway);

      expect(tester.getTopLeft(_thumbnail), const Offset(200, 150));

      await tester.pumpAndSettle();

      expect(tester.getTopLeft(_thumbnail), Offset.zero);
    });

    testWidgets('gives it back from where it is when removed mid-flight', (
      tester,
    ) async {
      await tester.pumpWidget(_page(detail: false));
      await tester.pumpWidget(_page(detail: true));
      await tester.pump(_halfway);

      await tester.pumpWidget(_page(detail: false));

      expect(tester.getTopLeft(_thumbnail), const Offset(200, 150));
    });
  });

  group('two motions that show up together with one tag', () {
    testWidgets('are both shown, each at its place', (tester) async {
      await tester.pumpWidget(_page(detail: true));
      await tester.pump();

      expect(tester.getTopLeft(_thumbnail), Offset.zero);
      expect(tester.getTopLeft(_detail), const Offset(400, 300));
      expect(_motionOf(tester, _thumbnail).isSuppressed, isFalse);
      expect(_motionOf(tester, _detail).isSuppressed, isFalse);
    });
  });

  group('a motion in a pushed route that shares the tag of one below', () {
    final navigator = GlobalKey<NavigatorState>();

    Route<void> route(Widget child) {
      return PageRouteBuilder<void>(
        transitionDuration: const Duration(milliseconds: 400),
        reverseTransitionDuration: const Duration(milliseconds: 400),
        pageBuilder: (context, animation, secondaryAnimation) => child,
      );
    }

    Widget app() {
      return Directionality(
        textDirection: TextDirection.ltr,
        child: MotionScope(
          child: MotionDefaults(
            spec: _linear,
            child: Navigator(
              key: navigator,
              onGenerateRoute: (settings) {
                return route(
                  Align(
                    alignment: Alignment.topLeft,
                    child: _holder('thumbnail'),
                  ),
                );
              },
            ),
          ),
        ),
      );
    }

    void pushDetail() {
      navigator.state.push(
        route(
          Align(alignment: Alignment.bottomRight, child: _holder('detail')),
        ),
      );
    }

    testWidgets('flies from it when the route is pushed', (tester) async {
      await tester.pumpWidget(app());
      await tester.pumpAndSettle();

      pushDetail();
      await tester.pump();

      expect(tester.getTopLeft(_detail), Offset.zero);
      expect(_motionOf(tester, _thumbnail).isSuppressed, isFalse);

      await tester.pump();

      expect(_motionOf(tester, _thumbnail).isSuppressed, isTrue);

      await tester.pump(_halfway);

      expect(tester.getTopLeft(_detail), const Offset(350, 275));

      await tester.pumpAndSettle();

      expect(tester.getTopLeft(_detail), const Offset(700, 550));
    });

    testWidgets('lets it fly back as soon as the route is popped', (
      tester,
    ) async {
      await tester.pumpWidget(app());
      await tester.pumpAndSettle();
      pushDetail();
      await tester.pumpAndSettle();

      navigator.state.pop();
      await tester.pump();

      expect(tester.getTopLeft(_thumbnail), const Offset(700, 550));

      await tester.pump(_halfway);

      expect(_motionOf(tester, _detail).isSuppressed, isTrue);
      expect(tester.getTopLeft(_thumbnail), const Offset(350, 275));

      await tester.pumpAndSettle();

      expect(tester.getTopLeft(_thumbnail), Offset.zero);
      expect(_detail, findsNothing);
    });
  });
}
