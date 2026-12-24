import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in_motion/in_motion.dart';
import 'package:material_ui/material_ui.dart' show MaterialApp;

import 'support/found.dart';

const MotionSpec _linear = MotionSpec.curve(
  duration: Duration(milliseconds: 300),
  curve: Curves.linear,
);

Widget _square([Alignment alignment = Alignment.topLeft]) {
  return Align(
    alignment: alignment,
    child: const Motion(tag: 'a', child: SizedBox.square(dimension: 50)),
  );
}

Widget _app(Widget child) => MaterialApp(home: child);

Set<RenderMotion> _motions(WidgetTester tester) {
  return tester.allRenderObjects.whereType<RenderMotion>().toSet();
}

/// What the only motion uses, as the inspector shows it.
Map<String?, Object?> _properties(WidgetTester tester) {
  final motion = _motions(tester).single;

  return {
    for (final property in motion.toDiagnosticsNode().getProperties())
      property.name: property.value,
  };
}

void main() {
  testWidgets('what is left out comes from the defaults above', (tester) async {
    await tester.pumpWidget(
      _app(
        MotionDefaults(
          spec: _linear,
          child: MotionDefaults(path: MotionPath.materialArc, child: _square()),
        ),
      ),
    );

    expect(_properties(tester)['spec'], _linear);
    expect(_properties(tester)['path'], MotionPath.materialArc);

    await tester.pumpWidget(
      _app(
        MotionDefaults(
          spec: const MotionSpec.spring(),
          child: MotionDefaults(path: MotionPath.materialArc, child: _square()),
        ),
      ),
    );

    expect(_properties(tester)['spec'], const MotionSpec.spring());
  });

  testWidgets('a scope keeps the defaults above it', (tester) async {
    await tester.pumpWidget(
      _app(
        MotionDefaults(
          spec: _linear,
          child: MotionScope(child: _square()),
        ),
      ),
    );

    expect(_properties(tester)['spec'], _linear);
  });

  testWidgets('elements fly to a page with defaults of its own', (
    tester,
  ) async {
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      MaterialApp(navigatorKey: navigator, home: _square()),
    );
    navigator.state.push(
      PageRouteBuilder<void>(
        pageBuilder: (context, animation, secondaryAnimation) {
          return MotionDefaults(
            spec: _linear,
            child: _square(Alignment.bottomRight),
          );
        },
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(_motions(tester).where((motion) => motion.isMoving), hasLength(1));

    await tester.pumpAndSettle();
  });

  group('respectReducedMotion', () {
    double opacityOf(WidgetTester tester) {
      return tester
          .widget<FadeTransition>(
            find
                .ancestor(
                  of: find.text('item'),
                  matching: find.byType(FadeTransition),
                )
                .first,
          )
          .opacity
          .value;
    }

    Widget presence({
      required bool lazy,
      required bool shows,
      bool animateInitial = false,
    }) {
      return lazy
          ? LazyMotionPresence<int>(
              items: [if (shows) 1],
              idOf: (id) => id,
              curve: Curves.linear,
              animateInitial: animateInitial,
              itemBuilder: (context, id) => const Text('item'),
              builder: (context, delegate) {
                return ListView.custom(childrenDelegate: delegate);
              },
            )
          : MotionPresence(
              curve: Curves.linear,
              animateInitial: animateInitial,
              builder: (context, children) => Column(children: children),
              children: [if (shows) const Text('item', key: ValueKey('item'))],
            );
    }

    for (final lazy in [false, true]) {
      final name = lazy ? 'LazyMotionPresence' : 'MotionPresence';

      testWidgets('$name shows its first children at once', (tester) async {
        await tester.pumpWidget(
          MediaQuery(
            data: const MediaQueryData(
              size: Size(800, 600),
              disableAnimations: true,
            ),
            child: Directionality(
              textDirection: TextDirection.ltr,
              child: presence(lazy: lazy, shows: true, animateInitial: true),
            ),
          ),
        );
        await tester.pump();
        expect(opacityOf(tester), 1);
      });

      testWidgets('$name runs in full when told to ignore it', (tester) async {
        tester.platformDispatcher.accessibilityFeaturesTestValue =
            const FakeAccessibilityFeatures(disableAnimations: true);
        addTearDown(
          tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
        );
        Widget app({required bool shows}) {
          return _app(
            MotionDefaults(
              respectReducedMotion: false,
              child: presence(lazy: lazy, shows: shows),
            ),
          );
        }

        await tester.pumpWidget(app(shows: false));
        await tester.pumpWidget(app(shows: true));
        await tester.pump(const Duration(milliseconds: 150));
        expect(opacityOf(tester), moreOrLessEquals(0.5, epsilon: 0.01));
        await tester.pumpAndSettle();
      });
    }
  });
}
