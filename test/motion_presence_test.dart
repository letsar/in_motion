import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in_motion/in_motion.dart';

import 'support/found.dart';

const _linear = MotionSpec.curve(
  duration: Duration(milliseconds: 200),
  curve: Curves.linear,
);
const _duration = Duration(milliseconds: 200);
const _halfway = Duration(milliseconds: 100);

Finder _box(Object id) => find.byKey(ValueKey('box-$id'));

double _opacityOf(WidgetTester tester, Object id) {
  final fade = tester.widget<FadeTransition>(
    find.ancestor(of: _box(id), matching: find.byType(FadeTransition)),
  );

  return fade.opacity.value;
}

class _Tile extends StatefulWidget {
  const _Tile(this.id);

  final Object id;

  @override
  State<_Tile> createState() => _TileState();
}

class _TileState extends State<_Tile> {
  @override
  Widget build(BuildContext context) {
    return SizedBox(key: ValueKey('box-${widget.id}'), width: 100, height: 50);
  }
}

Widget _presence(List<int> ids, {bool animateInitial = false}) {
  return Directionality(
    textDirection: TextDirection.ltr,
    child: Align(
      alignment: Alignment.topLeft,
      child: MotionPresence(
        duration: _duration,
        curve: Curves.linear,
        reverseCurve: Curves.linear,
        animateInitial: animateInitial,
        builder: (context, children) {
          return Column(mainAxisSize: MainAxisSize.min, children: children);
        },
        children: [
          for (final id in ids)
            Motion(key: ValueKey(id), spec: _linear, child: _Tile(id)),
        ],
      ),
    ),
  );
}

void main() {
  group('a child removed from the presence', () {
    testWidgets('fades out where it was before it disappears', (tester) async {
      await tester.pumpWidget(_presence([1, 2, 3]));

      await tester.pumpWidget(_presence([1, 3]));
      await tester.pump(_halfway);

      expect(tester.getCenter(_box(2)), const Offset(50, 75));
      expect(_opacityOf(tester, 2), moreOrLessEquals(0.5));

      await tester.pumpAndSettle();

      expect(_box(2), findsNothing);
    });

    testWidgets('lets its siblings close the gap at once', (tester) async {
      await tester.pumpWidget(_presence([1, 2, 3]));

      await tester.pumpWidget(_presence([1, 3]));

      expect(tester.getTopLeft(_box(3)), const Offset(0, 100));

      await tester.pump(_halfway);

      expect(tester.getTopLeft(_box(3)), const Offset(0, 75));

      await tester.pump(_halfway);

      expect(tester.getTopLeft(_box(3)), const Offset(0, 50));
    });

    testWidgets('keeps its state while it leaves', (tester) async {
      final tile = find.ancestor(of: _box(2), matching: find.byType(_Tile));
      await tester.pumpWidget(_presence([1, 2]));
      final before = tester.state<_TileState>(tile);

      await tester.pumpWidget(_presence([1]));
      await tester.pump(_halfway);

      expect(tester.state<_TileState>(tile), same(before));
    });

    testWidgets('comes back when it is added again in time', (tester) async {
      await tester.pumpWidget(_presence([1, 2]));
      await tester.pumpWidget(_presence([1]));
      await tester.pump(_halfway);

      await tester.pumpWidget(_presence([1, 2]));
      await tester.pump(_halfway);
      await tester.pump(_halfway);

      expect(tester.getTopLeft(_box(2)), const Offset(0, 50));
      expect(_opacityOf(tester, 2), 1);
    });
  });

  group('a presence inside a scroll view', () {
    for (final inMotion in [false, true]) {
      testWidgets('stays where it was when what precedes the presence gets '
          'smaller${inMotion ? ', in a motion' : ''}', (tester) async {
        Widget page(List<int> ids, double above) {
          final presence = MotionPresence(
            duration: _duration,
            builder: (context, children) {
              return Column(mainAxisSize: MainAxisSize.min, children: children);
            },
            children: [
              for (final id in ids)
                Motion(key: ValueKey(id), spec: _linear, child: _Tile(id)),
            ],
          );

          return Directionality(
            textDirection: TextDirection.ltr,
            child: Align(
              alignment: Alignment.topLeft,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(height: above),
                  if (inMotion)
                    Motion(
                      spec: _linear,
                      resize: MotionResize.none,
                      child: presence,
                    )
                  else
                    presence,
                ],
              ),
            ),
          );
        }

        await tester.pumpWidget(page([1, 2, 3], 80));
        final center = tester.getCenter(_box(2));
        await tester.pumpWidget(page([1, 3], 0));

        expect(tester.getCenter(_box(2)), center);

        await tester.pump(_halfway);

        // In a motion, it goes along with it.
        expect(
          tester.getCenter(_box(2)),
          inMotion ? center - const Offset(0, 40) : center,
        );
      });
    }

    for (final inMotion in [false, true]) {
      testWidgets('is still painted in a list where it was the only child'
          '${inMotion ? ', in a motion' : ''}', (tester) async {
        Widget page({required bool shows}) {
          return Directionality(
            textDirection: TextDirection.ltr,
            child: ListView(
              children: [
                Motion(
                  enabled: inMotion,
                  spec: _linear,
                  resize: MotionResize.morph,
                  child: MotionPresence.single(
                    duration: _duration,
                    transitionBuilder: (context, animation, child) => child,
                    child: shows
                        ? const RepaintBoundary(
                            key: ValueKey('box-banner'),
                            child: SizedBox(width: 100, height: 50),
                          )
                        : null,
                  ),
                ),
                Motion(spec: _linear, child: const _Tile(1)),
              ],
            ),
          );
        }

        await tester.pumpWidget(page(shows: true));
        await tester.pumpWidget(page(shows: false));

        // A list does not paint a child without any extent.
        expect(
          found(tester.renderObject(_box('banner')).debugLayer).attached,
          isTrue,
        );
        expect(tester.getCenter(_box(1)).dy, 75);

        await tester.pumpAndSettle();

        expect(tester.getCenter(_box(1)).dy, 25);
        expect(_box('banner'), findsNothing);
      });
    }

    testWidgets('lets a child leave from where it is on screen', (
      tester,
    ) async {
      final controller = ScrollController();
      addTearDown(controller.dispose);
      Widget build(List<int> ids) {
        return Directionality(
          textDirection: TextDirection.ltr,
          child: SingleChildScrollView(
            controller: controller,
            child: MotionPresence(
              duration: _duration,
              curve: Curves.linear,
              reverseCurve: Curves.linear,
              builder: (context, children) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: children,
                );
              },
              children: [
                for (final id in ids)
                  Motion(key: ValueKey(id), spec: _linear, child: _Tile(id)),
              ],
            ),
          ),
        );
      }

      final ids = [for (var id = 0; id < 30; id++) id];
      await tester.pumpWidget(build(ids));
      controller.jumpTo(100);
      await tester.pump();

      await tester.pumpWidget(build([...ids]..remove(3)));
      await tester.pump(_halfway);

      expect(tester.getCenter(_box(3)), const Offset(50, 75));
      expect(tester.getTopLeft(_box(4)), const Offset(0, 75));
    });
  });

  group('a child added to the presence', () {
    testWidgets('fades in at its place', (tester) async {
      await tester.pumpWidget(_presence([1]));

      await tester.pumpWidget(_presence([1, 2]));
      await tester.pump(_halfway);

      expect(tester.getCenter(_box(2)), const Offset(50, 75));
      expect(_opacityOf(tester, 2), moreOrLessEquals(0.5));

      await tester.pump(_halfway);

      expect(_opacityOf(tester, 2), 1);
    });

    testWidgets('pushes the siblings that follow it', (tester) async {
      await tester.pumpWidget(_presence([1, 3]));

      await tester.pumpWidget(_presence([1, 2, 3]));
      await tester.pump(_halfway);

      expect(tester.getTopLeft(_box(3)), const Offset(0, 75));
    });
  });

  group('the children present from the start', () {
    testWidgets('are shown without a transition', (tester) async {
      await tester.pumpWidget(_presence([1]));

      expect(_opacityOf(tester, 1), 1);
    });

    testWidgets('fade in when asked to', (tester) async {
      await tester.pumpWidget(_presence([1], animateInitial: true));
      await tester.pump(_halfway);

      expect(_opacityOf(tester, 1), moreOrLessEquals(0.5));
    });
  });

  group('a tagged motion in a child that leaves', () {
    Widget page({required bool isOpen}) {
      return Directionality(
        textDirection: TextDirection.ltr,
        child: MotionScope(
          child: MotionDefaults(
            spec: _linear,
            child: Stack(
              children: [
                const Positioned(
                  left: 0,
                  top: 0,
                  child: Motion(
                    tag: 'element',
                    child: SizedBox(
                      key: ValueKey('box-tile'),
                      width: 100,
                      height: 100,
                    ),
                  ),
                ),
                MotionPresence.single(
                  duration: _duration,
                  transitionBuilder: (context, animation, child) => child,
                  child: isOpen
                      ? const Padding(
                          key: ValueKey('card'),
                          padding: EdgeInsets.only(left: 200, top: 200),
                          child: Motion(
                            tag: 'element',
                            child: SizedBox(
                              key: ValueKey('box-card'),
                              width: 300,
                              height: 300,
                            ),
                          ),
                        )
                      : null,
                ),
              ],
            ),
          ),
        ),
      );
    }

    testWidgets('hands the element back at once', (tester) async {
      await tester.pumpWidget(page(isOpen: false));
      await tester.pumpWidget(page(isOpen: true));
      await tester.pumpAndSettle();
      await tester.pumpWidget(page(isOpen: false));

      expect(
        tester.getRect(_box('tile')),
        const Rect.fromLTWH(200, 200, 300, 300),
      );

      await tester.pump(_halfway);

      expect(
        tester.getRect(_box('tile')),
        const Rect.fromLTWH(100, 100, 200, 200),
      );
      // Still there, to fade into the other.
      expect(_box('card'), findsOneWidget);

      await tester.pumpAndSettle();

      expect(_box('card'), findsNothing);
      expect(tester.getRect(_box('tile')), const Rect.fromLTWH(0, 0, 100, 100));
    });

    testWidgets('takes it again when the child comes back', (tester) async {
      await tester.pumpWidget(page(isOpen: false));
      await tester.pumpWidget(page(isOpen: true));
      await tester.pumpAndSettle();
      await tester.pumpWidget(page(isOpen: false));
      await tester.pump(_halfway);
      await tester.pumpWidget(page(isOpen: true));

      expect(
        tester.getRect(_box('card')),
        const Rect.fromLTWH(100, 100, 200, 200),
      );

      await tester.pumpAndSettle();

      expect(
        tester.getRect(_box('card')),
        const Rect.fromLTWH(200, 200, 300, 300),
      );
    });
  });

  group('a single optional child', () {
    Widget banner({required bool visible, String name = 'banner'}) {
      return Directionality(
        textDirection: TextDirection.ltr,
        child: Align(
          alignment: Alignment.topLeft,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              MotionPresence.single(
                duration: _duration,
                curve: Curves.linear,
                reverseCurve: Curves.linear,
                child: visible
                    ? SizedBox(
                        key: ValueKey('box-$name'),
                        width: 100,
                        height: 50,
                      )
                    : null,
              ),
              const Motion(
                spec: _linear,
                child: SizedBox(
                  key: ValueKey('box-below'),
                  width: 100,
                  height: 50,
                ),
              ),
            ],
          ),
        ),
      );
    }

    testWidgets('fades in when it is given', (tester) async {
      await tester.pumpWidget(banner(visible: false));

      await tester.pumpWidget(banner(visible: true));
      await tester.pump(_halfway);

      expect(_opacityOf(tester, 'banner'), moreOrLessEquals(0.5));
      expect(tester.getTopLeft(_box('below')), const Offset(0, 25));
    });

    testWidgets('fades out where it was when it is taken away', (tester) async {
      await tester.pumpWidget(banner(visible: true));

      await tester.pumpWidget(banner(visible: false));
      await tester.pump(_halfway);

      expect(tester.getCenter(_box('banner')), const Offset(50, 25));
      expect(_opacityOf(tester, 'banner'), moreOrLessEquals(0.5));
      expect(tester.getTopLeft(_box('below')), const Offset(0, 25));

      await tester.pumpAndSettle();

      expect(_box('banner'), findsNothing);
      expect(tester.getTopLeft(_box('below')), Offset.zero);
    });

    testWidgets('is replaced by another one', (tester) async {
      await tester.pumpWidget(banner(visible: true, name: 'first'));

      await tester.pumpWidget(banner(visible: true, name: 'second'));
      await tester.pump(_halfway);

      expect(_opacityOf(tester, 'first'), moreOrLessEquals(0.5));
      expect(_opacityOf(tester, 'second'), moreOrLessEquals(0.5));

      await tester.pumpAndSettle();

      expect(_box('first'), findsNothing);
      expect(_opacityOf(tester, 'second'), 1);
    });
  });

  group('a child with a GlobalKey', () {
    Widget columns(List<Widget> left, List<Widget>? right, {Widget? plain}) {
      Widget presence(List<Widget> children) => SizedBox(
        width: 100,
        height: 300,
        child: MotionPresence(
          duration: _duration,
          curve: Curves.linear,
          reverseCurve: Curves.linear,
          builder: (context, children) => Column(children: children),
          children: children,
        ),
      );

      return Directionality(
        textDirection: TextDirection.ltr,
        child: Align(
          alignment: Alignment.topLeft,
          child: Row(
            children: [
              presence(left),
              if (right != null) presence(right),
              ?plain,
            ],
          ),
        ),
      );
    }

    testWidgets('travels from one presence to another, both ways', (
      tester,
    ) async {
      final key = GlobalKey();
      final child = Motion(key: key, spec: _linear, child: const _Tile('a'));
      await tester.pumpWidget(columns([child], []));
      final state = tester.state(find.byType(_Tile));

      for (final goesRight in [true, false]) {
        await tester.pumpWidget(
          goesRight ? columns([], [child]) : columns([child], []),
        );
        expect(tester.takeException(), isNull);
        expect(tester.state(find.byType(_Tile)), same(state));
        await tester.pump(_halfway);
        // It is there all along: it does not fade in.
        expect(_opacityOf(tester, 'a'), 1);
        expect(
          tester.getTopLeft(_box('a')).dx,
          moreOrLessEquals(50, epsilon: 1),
        );
        await tester.pumpAndSettle();
        expect(tester.getTopLeft(_box('a')).dx, goesRight ? 100 : 0);
      }
    });

    testWidgets('comes back before its place is cleared', (tester) async {
      final key = GlobalKey();
      final child = Motion(key: key, spec: _linear, child: const _Tile('a'));
      await tester.pumpWidget(columns([child], []));
      await tester.pumpWidget(columns([], [child]));
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pumpWidget(columns([child], []));
      expect(tester.takeException(), isNull);
      await tester.pumpAndSettle();
      expect(_box('a'), findsOneWidget);
      expect(_opacityOf(tester, 'a'), 1);
      expect(tester.getTopLeft(_box('a')).dx, 0);
    });

    testWidgets('goes to a parent that is not a presence', (tester) async {
      final key = GlobalKey();
      final child = Motion(key: key, spec: _linear, child: const _Tile('a'));
      await tester.pumpWidget(columns([child], null, plain: const SizedBox()));
      await tester.pumpWidget(columns([], null, plain: child));
      expect(tester.takeException(), isNull);
      await tester.pumpAndSettle();
      expect(_box('a'), findsOneWidget);
      expect(tester.getTopLeft(_box('a')).dx, 100);
    });

    testWidgets('leaves with its state when it goes nowhere', (tester) async {
      final key = GlobalKey();
      final child = Motion(key: key, spec: _linear, child: const _Tile('a'));
      await tester.pumpWidget(columns([child], []));
      final state = tester.state(find.byType(_Tile));
      await tester.pumpWidget(columns([], []));
      expect(tester.state(find.byType(_Tile)), same(state));
      await tester.pump(_halfway);
      expect(_opacityOf(tester, 'a'), moreOrLessEquals(0.5, epsilon: 0.01));
      await tester.pumpAndSettle();
      expect(_box('a'), findsNothing);
    });
  });
}
