import 'package:flutter_test/flutter_test.dart';
import 'package:in_motion/in_motion.dart';
import 'package:material_ui/material_ui.dart';

import 'support/found.dart';
import 'support/red_area.dart';

const _frame = Duration(milliseconds: 16);
const _spec = MotionSpec.curve(
  duration: Duration(milliseconds: 320),
  curve: Curves.linear,
);

/// A list of rows 100 high, in a viewport that is 600 high. The row 5 is red.
class _Rows extends StatelessWidget {
  const _Rows(
    this.ids, {
    required this.boundary,
    this.controller,
    this.reverse = false,
    this.tagged = false,
    this.columns,
    this.repaintBoundaries = true,
    this.enabled = true,
    this.extent = 100,
    this.nested = false,
  });

  final List<int> ids;
  final GlobalKey boundary;
  final ScrollController? controller;
  final bool reverse;
  final bool tagged;
  final int? columns;
  final bool repaintBoundaries;
  final bool enabled;
  final double extent;
  final bool nested;

  @override
  Widget build(BuildContext context) {
    final delegate = SliverChildBuilderDelegate(
      childCount: ids.length,
      findChildIndexCallback: Motion.indexIn(ids),
      addRepaintBoundaries: repaintBoundaries,
      (context, index) {
        final id = ids[index];
        final color = ColoredBox(color: id == 5 ? red : Colors.white);

        return Motion(
          key: ValueKey(id),
          tag: tagged ? id : null,
          spec: _spec,
          enabled: enabled,
          child: SizedBox(
            height: extent,
            child: nested ? Motion(spec: _spec, child: color) : color,
          ),
        );
      },
    );

    return RepaintBoundary(
      key: boundary,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        home: columns == null
            ? ListView.custom(
                controller: controller,
                reverse: reverse,
                childrenDelegate: delegate,
              )
            : GridView.custom(
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: found(columns),
                  mainAxisExtent: 100,
                ),
                childrenDelegate: delegate,
              ),
      ),
    );
  }
}

void main() {
  final ids = [for (var id = 0; id < 40; id++) id];
  final pushed = [99, ...ids];

  /// The top of the red row in the next scenes, four frames apart.
  Future<List<double?>> tops(WidgetTester tester, GlobalKey boundary) async {
    final result = <double?>[];

    for (var index = 0; index < 24; index++) {
      if (index % 4 == 0) {
        result.add((await redArea(tester, boundary))?.top);
      }

      await tester.pump(_frame);
    }

    return result;
  }

  for (final (name, tagged, boundaries, nested) in [
    ('', false, true, false),
    (' with a tag', true, true, false),
    (' without repaint boundaries', false, false, false),
    (' holding another motion', false, true, true),
  ]) {
    testWidgets('a row$name slides out of the list and back in', (
      tester,
    ) async {
      final boundary = GlobalKey();
      Widget rows(List<int> ids) => _Rows(
        ids,
        boundary: boundary,
        tagged: tagged,
        repaintBoundaries: boundaries,
        nested: nested,
      );
      await tester.pumpWidget(rows(ids));
      await tester.pumpAndSettle();
      await tester.pumpWidget(rows(pushed));
      expect(await tops(tester, boundary), [500, 520, 540, 560, 580, null]);
      await tester.pumpAndSettle();
      await tester.pumpWidget(rows(ids));
      expect(await tops(tester, boundary), [null, 580, 560, 540, 520, 500]);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('a row slides out above the list and back in', (tester) async {
    final boundary = GlobalKey();
    final controller = ScrollController(initialScrollOffset: 500);
    addTearDown(controller.dispose);
    Widget rows(List<int> ids) =>
        _Rows(ids, boundary: boundary, controller: controller);
    await tester.pumpWidget(rows(ids));
    await tester.pumpAndSettle();
    expect((await redArea(tester, boundary))?.top, 0);
    // An item goes away above the viewport: every row moves up by one.
    final up = [...ids]..removeAt(0);
    await tester.pumpWidget(rows(up));
    await tester.pump(_frame * 10);
    expect((await redArea(tester, boundary))?.bottom, closeTo(50, 1));
    await tester.pumpAndSettle();
    expect(await redArea(tester, boundary), isNull);
    await tester.pumpWidget(rows(ids));
    await tester.pump(_frame * 10);
    expect((await redArea(tester, boundary))?.bottom, closeTo(50, 1));
    await tester.pumpAndSettle();
    expect((await redArea(tester, boundary))?.top, 0);
  });

  testWidgets('a row slides out of a reversed list', (tester) async {
    final boundary = GlobalKey();
    await tester.pumpWidget(_Rows(ids, boundary: boundary, reverse: true));
    await tester.pumpAndSettle();
    expect((await redArea(tester, boundary))?.top, 0);
    await tester.pumpWidget(_Rows(pushed, boundary: boundary, reverse: true));
    await tester.pump(_frame * 10);
    expect((await redArea(tester, boundary))?.bottom, closeTo(50, 1));
    await tester.pumpAndSettle();
    expect(await redArea(tester, boundary), isNull);
  });

  testWidgets('a tile slides to the next line, out of the grid', (
    tester,
  ) async {
    final boundary = GlobalKey();
    // Two columns: the tile 11 is the last one on screen.
    final before = [for (var id = 10; id < 21; id++) id, 5, 30, 31, 32, 33];
    await tester.pumpWidget(_Rows(before, boundary: boundary, columns: 2));
    await tester.pumpAndSettle();
    expect(
      await redArea(tester, boundary),
      const Rect.fromLTRB(400, 500, 800, 600),
    );
    await tester.pumpWidget(
      _Rows([99, ...before], boundary: boundary, columns: 2),
    );
    await tester.pump(_frame * 10);
    final area = await redArea(tester, boundary);
    expect(area?.left, closeTo(200, 1));
    expect(area?.top, closeTo(550, 1));
    await tester.pumpAndSettle();
    expect(await redArea(tester, boundary), isNull);
  });

  testWidgets('a row pushed out as it grows keeps its picture in its frame', (
    tester,
  ) async {
    final boundary = GlobalKey();
    await tester.pumpWidget(_Rows(ids, boundary: boundary));
    await tester.pumpAndSettle();
    await tester.pumpWidget(_Rows(ids, boundary: boundary, extent: 130));
    expect((await redArea(tester, boundary))?.top, 500);
    await tester.pump(_frame * 10);
    expect((await redArea(tester, boundary))?.top, closeTo(575, 1));
    await tester.pumpAndSettle();
    expect(await redArea(tester, boundary), isNull);
  });

  testWidgets('a row on its way out follows the scroll, and can come back', (
    tester,
  ) async {
    final boundary = GlobalKey();
    final controller = ScrollController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      _Rows(ids, boundary: boundary, controller: controller),
    );
    await tester.pumpAndSettle();
    await tester.pumpWidget(
      _Rows(pushed, boundary: boundary, controller: controller),
    );
    await tester.pump(_frame * 10);
    expect((await redArea(tester, boundary))?.top, closeTo(550, 1));
    controller.jumpTo(60);
    await tester.pump();
    expect((await redArea(tester, boundary))?.top, closeTo(490, 1));
    await tester.pumpAndSettle();
    expect((await redArea(tester, boundary))?.top, 540);
  });

  testWidgets('scrolling a row out and in starts nothing', (tester) async {
    final boundary = GlobalKey();
    final controller = ScrollController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      _Rows(ids, boundary: boundary, controller: controller),
    );
    await tester.pumpAndSettle();

    for (final (offset, top) in [
      (620.0, null),
      (450.0, 50.0),
      (700.0, null),
      (0.0, 500.0),
    ]) {
      controller.jumpTo(offset);
      await tester.pump();
      final area = await redArea(tester, boundary);
      expect(area?.top, top);
      expect(tester.hasRunningAnimations, isFalse);
    }
  });

  testWidgets('a disabled row leaves at once', (tester) async {
    final boundary = GlobalKey();
    await tester.pumpWidget(_Rows(ids, boundary: boundary, enabled: false));
    await tester.pumpAndSettle();
    await tester.pumpWidget(_Rows(pushed, boundary: boundary, enabled: false));
    expect(await redArea(tester, boundary), isNull);
  });

  testWidgets('a disabled motion with a tag needs no scope', (tester) async {
    await tester.pumpWidget(
      const Directionality(
        textDirection: TextDirection.ltr,
        child: Motion(tag: 'a', enabled: false, child: SizedBox()),
      ),
    );
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(
      const Directionality(
        textDirection: TextDirection.ltr,
        child: Motion(tag: 'a', child: SizedBox()),
      ),
    );
    expect(tester.takeException(), isAssertionError);
  });
}
