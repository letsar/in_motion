import 'package:cupertino_ui/cupertino_ui.dart'
    show CupertinoPage, CupertinoPageRoute;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in_motion/in_motion.dart';

import 'support/found.dart';
import 'support/red_area.dart';

const _linear = MotionSpec.curve(
  duration: Duration(milliseconds: 200),
  curve: Curves.linear,
);
Rect _at(Offset place) => place & const Size(100, 50);

Widget _holder(Alignment alignment, {MotionSpec? spec, bool? travels}) => Align(
  alignment: alignment,
  child: Motion(
    tag: 'element',
    spec: spec,
    transitionOnUserGestures: travels,
    child: const ColoredBox(
      color: red,
      child: SizedBox(width: 100, height: 50),
    ),
  ),
);

Widget _app(GlobalKey boundary, Widget home) => RepaintBoundary(
  key: boundary,
  child: WidgetsApp(
    color: blue,
    pageRouteBuilder: <T>(settings, builder) =>
        CupertinoPageRoute<T>(settings: settings, builder: builder),
    home: home,
  ),
);

void main() {
  testWidgets(
    'a flight between routes lands when motions are turned off on the way',
    (tester) async {
      final boundary = GlobalKey();
      final on = ValueNotifier(true);
      addTearDown(on.dispose);
      await tester.pumpWidget(_app(boundary, _holder(Alignment.topLeft)));
      await tester.pump();
      tester
          .state<NavigatorState>(find.byType(Navigator))
          .push(
            PageRouteBuilder<void>(
              transitionDuration: const Duration(milliseconds: 400),
              pageBuilder: (_, _, _) => ValueListenableBuilder(
                valueListenable: on,
                builder: (_, value, child) =>
                    MotionMode(enabled: value, child: found(child)),
                child: _holder(Alignment.bottomRight),
              ),
            ),
          );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 16));
      await tester.pump(const Duration(milliseconds: 150));
      on.value = false;
      await tester.pumpAndSettle();
      expect(
        tester
            .renderObjectList<RenderMotion>(find.byType(Motion))
            .last
            .translation,
        Offset.zero,
      );
    },
  );

  testWidgets(
    'a holder in a tab that is not selected leaves the element to the one on '
    'screen',
    (tester) async {
      final boundary = GlobalKey();
      final tab = ValueNotifier(0);
      addTearDown(tab.dispose);
      await tester.pumpWidget(
        _app(
          boundary,
          ValueListenableBuilder(
            valueListenable: tab,
            builder: (_, value, _) => IndexedStack(
              index: value,
              children: [
                _holder(Alignment.topLeft, spec: _linear),
                _holder(Alignment.bottomRight, spec: _linear),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      tab.value = 1;
      await tester.pumpAndSettle();
      expect(await redArea(tester, boundary), _at(const Offset(700, 550)));
      tab.value = 0;
      await tester.pumpAndSettle();
      expect(await redArea(tester, boundary), _at(Offset.zero));
    },
  );

  testWidgets(
    'a page uncovered for the first time does not take the element from the '
    'one above it',
    (tester) async {
      final boundary = GlobalKey();
      await tester.pumpWidget(
        _app(
          boundary,
          Navigator(
            pages: [
              CupertinoPage<void>(child: _holder(Alignment.topLeft)),
              CupertinoPage<void>(child: _holder(Alignment.bottomRight)),
            ],
            onDidRemovePage: (_) {},
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(await redArea(tester, boundary), _at(const Offset(700, 550)));
      final gesture = await tester.startGesture(const Offset(5, 300));
      await gesture.moveBy(const Offset(50, 0));
      await tester.pump();
      await gesture.moveBy(const Offset(60, 0));
      await tester.pump(const Duration(milliseconds: 300));
      await gesture.moveBy(const Offset(-60, 0));
      await tester.pump(const Duration(milliseconds: 300));
      await gesture.up();
      await tester.pumpAndSettle();
      expect(await redArea(tester, boundary), _at(const Offset(700, 550)));
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );
}
