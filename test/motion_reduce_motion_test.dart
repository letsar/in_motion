import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in_motion/in_motion.dart';

const _duration = Duration(milliseconds: 200);
const _halfway = Duration(milliseconds: 100);
const _linear = MotionSpec.curve(duration: _duration, curve: Curves.linear);

Finder _box(int id) => find.byKey(ValueKey('box $id'));

/// Turns the "Reduce Motion" setting of iOS on or off.
void _setReduceMotion(WidgetTester tester, {required bool on}) {
  tester.platformDispatcher.accessibilityFeaturesTestValue =
      FakeAccessibilityFeatures(reduceMotion: on);
  addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
}

class _App extends StatelessWidget {
  const _App({this.respects, required this.child});

  final bool? respects;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return MediaQuery.fromView(
      view: View.of(context),
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: MotionDefaults(
          spec: _linear,
          respectReducedMotion: respects,
          child: Align(alignment: Alignment.topLeft, child: child),
        ),
      ),
    );
  }
}

class _Box extends StatefulWidget {
  const _Box(this.id, {super.key});

  final int id;

  @override
  State<_Box> createState() => _BoxState();
}

class _BoxState extends State<_Box> {
  @override
  Widget build(BuildContext context) {
    return SizedBox(key: ValueKey('box ${widget.id}'), width: 100, height: 50);
  }
}

class _Motions extends StatelessWidget {
  const _Motions(this.ids);

  final List<int> ids;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final id in ids) Motion(key: ValueKey(id), child: _Box(id)),
      ],
    );
  }
}

class _Presence extends StatelessWidget {
  const _Presence(this.ids, {required this.lazy});

  final List<int> ids;
  final bool lazy;

  @override
  Widget build(BuildContext context) {
    return lazy
        ? LazyMotionPresence<int>(
            items: ids,
            idOf: (id) => id,
            duration: _duration,
            curve: Curves.linear,
            itemBuilder: (context, id) => _Box(id),
            builder: (context, delegate) {
              return ListView.custom(childrenDelegate: delegate);
            },
          )
        : MotionPresence(
            duration: _duration,
            curve: Curves.linear,
            builder: (context, children) {
              return Column(mainAxisSize: MainAxisSize.min, children: children);
            },
            children: [for (final id in ids) _Box(id, key: ValueKey(id))],
          );
  }
}

double _opacityOf(WidgetTester tester, int id) {
  return tester
      .widget<FadeTransition>(
        find.ancestor(of: _box(id), matching: find.byType(FadeTransition)),
      )
      .opacity
      .value;
}

double _scaleOf(WidgetTester tester, int id) {
  return tester
      .widget<ScaleTransition>(
        find.ancestor(of: _box(id), matching: find.byType(ScaleTransition)),
      )
      .scale
      .value;
}

void main() {
  testWidgets('motions go straight to their place', (tester) async {
    _setReduceMotion(tester, on: true);
    await tester.pumpWidget(const _App(child: _Motions([1, 2])));
    await tester.pumpWidget(const _App(child: _Motions([2, 1])));
    await tester.pump(_halfway);
    expect(tester.getTopLeft(_box(1)).dy, 50);
  });

  testWidgets('motions travel when told to ignore it', (tester) async {
    _setReduceMotion(tester, on: true);
    await tester.pumpWidget(
      const _App(respects: false, child: _Motions([1, 2])),
    );
    await tester.pumpWidget(
      const _App(respects: false, child: _Motions([2, 1])),
    );
    await tester.pump(_halfway);
    expect(tester.getTopLeft(_box(1)).dy, moreOrLessEquals(25, epsilon: 0.1));
    await tester.pumpAndSettle();
  });

  testWidgets('motions that are not built again follow a change of setting', (
    tester,
  ) async {
    late StateSetter setOrder;
    var isSwapped = false;
    const one = Motion(key: ValueKey(1), child: _Box(1));
    const two = Motion(key: ValueKey(2), child: _Box(2));
    await tester.pumpWidget(
      _App(
        child: StatefulBuilder(
          builder: (context, setState) {
            setOrder = setState;

            return Column(
              mainAxisSize: MainAxisSize.min,
              children: isSwapped ? const [two, one] : const [one, two],
            );
          },
        ),
      ),
    );

    for (final on in [true, false]) {
      _setReduceMotion(tester, on: on);
      await tester.pump();
      setOrder(() => isSwapped = !isSwapped);
      await tester.pump();
      await tester.pump(_halfway);
      expect(
        tester.getTopLeft(_box(1)).dy,
        moreOrLessEquals(on ? 50 : 25, epsilon: 0.1),
      );
      await tester.pumpAndSettle();
    }
  });

  for (final lazy in [false, true]) {
    final name = lazy ? 'LazyMotionPresence' : 'MotionPresence';

    testWidgets('children of a $name fade without changing size', (
      tester,
    ) async {
      _setReduceMotion(tester, on: true);
      await tester.pumpWidget(_App(child: _Presence(const [1], lazy: lazy)));
      await tester.pumpWidget(_App(child: _Presence(const [1, 2], lazy: lazy)));
      await tester.pump(_halfway);
      expect(_opacityOf(tester, 2), moreOrLessEquals(0.5));
      expect(_scaleOf(tester, 2), 1);
      await tester.pumpAndSettle();
    });

    testWidgets('children of a $name keep their state when the setting '
        'changes', (tester) async {
      await tester.pumpWidget(_App(child: _Presence(const [1], lazy: lazy)));
      await tester.pumpWidget(_App(child: _Presence(const [1, 2], lazy: lazy)));
      await tester.pump(_halfway);
      expect(_scaleOf(tester, 2), lessThan(1));
      final state = tester.state(find.byType(_Box).last);
      _setReduceMotion(tester, on: true);
      await tester.pump();
      expect(tester.state(find.byType(_Box).last), same(state));
      expect(_opacityOf(tester, 2), moreOrLessEquals(0.5));
      expect(_scaleOf(tester, 2), 1);
      await tester.pumpAndSettle();
    });
  }
}
