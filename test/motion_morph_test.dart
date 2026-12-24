import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in_motion/in_motion.dart';

const _linear = MotionSpec.curve(
  duration: Duration(milliseconds: 200),
  curve: Curves.linear,
);
const _halfway = Duration(milliseconds: 100);
const _red = Color(0xFFFF0000);
const _blue = Color(0xFF0000FF);

/// The pixels of what is on screen.
class _Screen {
  _Screen(this._bytes, this._width, this._height);

  final ByteData _bytes;
  final int _width;
  final int _height;

  ({int red, int green, int blue, int alpha}) at(int x, int y) {
    final index = (y * _width + x) * 4;

    return (
      red: _bytes.getUint8(index),
      green: _bytes.getUint8(index + 1),
      blue: _bytes.getUint8(index + 2),
      alpha: _bytes.getUint8(index + 3),
    );
  }

  bool isRed(int x, int y) {
    final pixel = at(x, y);

    return pixel.alpha > 250 && pixel.red > 250 && pixel.blue < 5;
  }

  bool isBlue(int x, int y) {
    final pixel = at(x, y);

    return pixel.alpha > 250 && pixel.blue > 250 && pixel.red < 5;
  }

  bool isEmpty(int x, int y) => at(x, y).alpha == 0;

  /// The bounding box of everything that is painted.
  Rect get painted {
    var left = _width;
    var top = _height;
    var right = -1;
    var bottom = -1;

    for (var y = 0; y < _height; y++) {
      for (var x = 0; x < _width; x++) {
        if (_bytes.getUint8((y * _width + x) * 4 + 3) > 0) {
          left = x < left ? x : left;
          top = y < top ? y : top;
          right = x > right ? x : right;
          bottom = y > bottom ? y : bottom;
        }
      }
    }

    return Rect.fromLTRB(
      left.toDouble(),
      top.toDouble(),
      right + 1.0,
      bottom + 1.0,
    );
  }
}

final GlobalKey _boundary = GlobalKey();

Future<_Screen> _capture(WidgetTester tester) async {
  final screen = await tester.runAsync(() async {
    final render = _boundary.currentContext!.findRenderObject()!;
    final image = await (render as RenderRepaintBoundary).toImage();
    final bytes = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    final screen = _Screen(bytes!, image.width, image.height);
    image.dispose();

    return screen;
  });

  return screen!;
}

Widget _app(Widget child) {
  return Directionality(
    textDirection: TextDirection.ltr,
    child: RepaintBoundary(
      key: _boundary,
      child: MotionScope(
        child: MotionDefaults(spec: _linear, child: child),
      ),
    ),
  );
}

/// A box with a red band of 50 at the top and blue below.
Widget _banded({required double height, MotionResize? resize}) {
  return _app(
    Align(
      alignment: Alignment.topLeft,
      child: Motion(
        resize: resize ?? MotionResize.morph,
        child: SizedBox(
          width: 100,
          height: height,
          child: const Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ColoredBox(color: _red, child: SizedBox(height: 50)),
              Expanded(child: ColoredBox(color: _blue)),
            ],
          ),
        ),
      ),
    ),
  );
}

/// A red thumbnail at the top left that never leaves, and a blue detail that
/// comes and goes.
Widget _shared({
  required bool detail,
  BorderRadius borderRadius = BorderRadius.zero,
}) {
  Widget holder(Color color, double side) {
    return Motion(
      tag: 'element',
      resize: MotionResize.morph,
      borderRadius: borderRadius,
      child: ColoredBox(
        color: color,
        child: SizedBox.square(dimension: side),
      ),
    );
  }

  return _app(
    Stack(
      children: [
        Positioned(left: 0, top: 0, child: holder(_red, 100)),
        if (detail) Positioned(left: 400, top: 300, child: holder(_blue, 200)),
      ],
    ),
  );
}

void main() {
  group('a child that grows with a morphing frame', () {
    testWidgets('is revealed, not stretched', (tester) async {
      await tester.pumpWidget(_banded(height: 100, resize: MotionResize.morph));

      await tester.pumpWidget(_banded(height: 200, resize: MotionResize.morph));
      await tester.pump(_halfway);
      final screen = await _capture(tester);

      expect(screen.painted, const Rect.fromLTWH(0, 0, 100, 150));
      expect(screen.isRed(50, 48), isTrue);
      expect(screen.isBlue(50, 52), isTrue);
    });

    testWidgets('is stretched when asked to stretch', (tester) async {
      await tester.pumpWidget(
        _banded(height: 100, resize: MotionResize.stretch),
      );

      await tester.pumpWidget(
        _banded(height: 200, resize: MotionResize.stretch),
      );
      await tester.pump(_halfway);
      final screen = await _capture(tester);

      expect(screen.painted, const Rect.fromLTWH(0, 0, 100, 150));
      expect(screen.isRed(50, 36), isTrue);
      expect(screen.isBlue(50, 40), isTrue);
    });
  });

  group('a morphing motion that takes over a tag from one still there', () {
    testWidgets('shows a single frame going from one place and size to the '
        'other', (tester) async {
      await tester.pumpWidget(_shared(detail: false));

      await tester.pumpWidget(_shared(detail: true));

      expect(
        (await _capture(tester)).painted,
        const Rect.fromLTWH(0, 0, 100, 100),
      );

      await tester.pump(_halfway);

      expect(
        (await _capture(tester)).painted,
        const Rect.fromLTWH(200, 150, 150, 150),
      );

      await tester.pumpAndSettle();

      expect(
        (await _capture(tester)).painted,
        const Rect.fromLTWH(400, 300, 200, 200),
      );
    });

    testWidgets('fades the content of the other one into its own', (
      tester,
    ) async {
      await tester.pumpWidget(_shared(detail: false));
      await tester.pumpWidget(_shared(detail: true));

      expect((await _capture(tester)).isRed(50, 50), isTrue);

      await tester.pump(_halfway);
      final middle = (await _capture(tester)).at(275, 225);

      expect(middle.alpha, 255);
      expect(middle.red, inExclusiveRange(10, 245));
      expect(middle.blue, inExclusiveRange(10, 245));

      await tester.pumpAndSettle();

      expect((await _capture(tester)).isBlue(500, 400), isTrue);
    });

    testWidgets('fades back into the other one when it is removed', (
      tester,
    ) async {
      await tester.pumpWidget(_shared(detail: false));
      await tester.pumpWidget(_shared(detail: true));
      await tester.pumpAndSettle();

      await tester.pumpWidget(_shared(detail: false));
      await tester.pump(_halfway);

      expect(
        (await _capture(tester)).painted,
        const Rect.fromLTWH(200, 150, 150, 150),
      );

      await tester.pumpAndSettle();
      final screen = await _capture(tester);

      expect(screen.painted, const Rect.fromLTWH(0, 0, 100, 100));
      expect(screen.isRed(50, 50), isTrue);
    });

    testWidgets('rounds the corners of the frame on the way', (tester) async {
      const radius = BorderRadius.all(Radius.circular(40));
      await tester.pumpWidget(_shared(detail: false, borderRadius: radius));

      await tester.pumpWidget(_shared(detail: true, borderRadius: radius));
      await tester.pump(_halfway);
      final screen = await _capture(tester);

      expect(screen.isEmpty(202, 152), isTrue);
      expect(screen.isEmpty(347, 297), isTrue);
      expect(screen.at(275, 152).alpha, 255);
    });
  });

  group('an element on its way back when another one is opened', () {
    const green = Color(0xFF00FF00);
    const white = Color(0xFFFFFFFF);

    /// Two thumbnails, and when one is open: an opaque veil over the page and
    /// its detail on top.
    Widget page({String? open}) {
      Widget holder(String tag, Color color, double side) {
        return Motion(
          key: ValueKey('$tag-$side'),
          tag: tag,
          resize: MotionResize.morph,
          child: ColoredBox(
            color: color,
            child: SizedBox.square(dimension: side),
          ),
        );
      }

      return _app(
        Stack(
          children: [
            Positioned(left: 0, top: 0, child: holder('a', _red, 100)),
            Positioned(left: 0, top: 200, child: holder('b', _blue, 100)),
            if (open != null)
              const Positioned.fill(child: ColoredBox(color: green)),
            if (open != null)
              Positioned(left: 400, top: 300, child: holder(open, white, 200)),
          ],
        ),
      );
    }

    bool showsRed(_Screen screen) {
      for (var y = 0; y < 600; y += 5) {
        for (var x = 0; x < 800; x += 5) {
          if (screen.isRed(x, y)) {
            return true;
          }
        }
      }

      return false;
    }

    testWidgets('goes below what the other one opens', (tester) async {
      await tester.pumpWidget(page());
      await tester.pumpWidget(page(open: 'a'));
      await tester.pumpAndSettle();
      await tester.pumpWidget(page());
      await tester.pump(const Duration(milliseconds: 50));

      expect(showsRed(await _capture(tester)), isTrue);

      await tester.pumpWidget(page(open: 'b'));
      await tester.pump(const Duration(milliseconds: 16));

      expect(showsRed(await _capture(tester)), isFalse);

      await tester.pumpAndSettle();
      await tester.pumpWidget(page());
      await tester.pumpAndSettle();
      final screen = await _capture(tester);

      expect(screen.isRed(50, 50), isTrue);
      expect(screen.isBlue(50, 250), isTrue);
    });
  });

  testWidgets('contents that fade into one another go on from the mix they '
      'had reached when the element is taken back', (tester) async {
    final boundary = GlobalKey();

    Future<Color> colorAt(Offset point) async {
      final data = await tester.runAsync(() async {
        final render =
            boundary.currentContext!.findRenderObject()!
                as RenderRepaintBoundary;
        final image = await render.toImage();
        final data = await image.toByteData();
        image.dispose();

        return data;
      });
      final index = (point.dy.toInt() * 800 + point.dx.toInt()) * 4;

      return Color.fromARGB(
        255,
        data!.getUint8(index),
        data.getUint8(index + 1),
        data.getUint8(index + 2),
      );
    }

    Widget page({required bool isOpen}) {
      return Directionality(
        textDirection: TextDirection.ltr,
        child: RepaintBoundary(
          key: boundary,
          child: MotionScope(
            child: MotionDefaults(
              spec: const MotionSpec.curve(
                duration: Duration(milliseconds: 1000),
                curve: Curves.linear,
              ),
              child: Stack(
                children: [
                  const Motion(
                    tag: 'element',
                    resize: MotionResize.morph,
                    child: SizedBox(
                      width: 200,
                      height: 200,
                      child: ColoredBox(color: Color(0xFFFF0000)),
                    ),
                  ),
                  MotionPresence.single(
                    duration: const Duration(milliseconds: 1000),
                    transitionBuilder: (context, animation, child) => child,
                    child: isOpen
                        ? const Motion(
                            tag: 'element',
                            resize: MotionResize.morph,
                            child: SizedBox(
                              width: 400,
                              height: 400,
                              child: ColoredBox(color: Color(0xFF0000FF)),
                            ),
                          )
                        : null,
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    for (final elapsed in [300, 500, 800]) {
      await tester.pumpWidget(page(isOpen: false));
      await tester.pumpWidget(page(isOpen: true));
      await tester.pump(Duration(milliseconds: elapsed));
      final before = await colorAt(const Offset(100, 100));

      await tester.pumpWidget(page(isOpen: false));
      await tester.pump(const Duration(milliseconds: 1));
      final after = await colorAt(const Offset(100, 100));

      expect(after.r, closeTo(before.r, 0.02), reason: 'after $elapsed ms');
      expect(after.b, closeTo(before.b, 0.02), reason: 'after $elapsed ms');

      await tester.pumpAndSettle();
      expect(
        await colorAt(const Offset(100, 100)),
        isSameColorAs(const Color(0xFFFF0000)),
      );
    }
  });
}
