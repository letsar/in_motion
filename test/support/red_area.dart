import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// The colour of the shared element in the navigation tests.
const Color red = Color(0xFFFF0000);

/// The colour of the shuttles in the navigation tests.
const Color blue = Color(0xFF0000FF);

/// The bounding box of everything painted in [red] below [boundary]: where
/// the shared element is on screen, whichever widget shows it and whatever
/// its page is doing. Null when nothing is red.
Future<Rect?> redArea(WidgetTester tester, GlobalKey boundary) {
  return colorArea(tester, boundary, red);
}

/// The bounding box of everything painted in [color], a pure red, green or
/// blue, below [boundary]. Null when nothing is of that colour.
Future<Rect?> colorArea(WidgetTester tester, GlobalKey boundary, Color color) {
  final wanted = [color.r > 0.5, color.g > 0.5, color.b > 0.5];

  return tester.runAsync<Rect?>(() async {
    final render = boundary.currentContext!.findRenderObject()!;
    final image = await (render as RenderRepaintBoundary).toImage();
    final bytes = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    var left = image.width;
    var top = image.height;
    var right = -1;
    var bottom = -1;

    for (var y = 0; y < image.height; y++) {
      for (var x = 0; x < image.width; x++) {
        final index = (y * image.width + x) * 4;
        var matches = true;

        for (var channel = 0; channel < 3; channel++) {
          final level = bytes!.getUint8(index + channel);

          if (wanted[channel] ? level <= 200 : level >= 60) {
            matches = false;
            break;
          }
        }

        if (matches) {
          left = x < left ? x : left;
          top = y < top ? y : top;
          right = x > right ? x : right;
          bottom = y > bottom ? y : bottom;
        }
      }
    }

    image.dispose();

    if (right < 0) {
      return null;
    }

    return Rect.fromLTRB(
      left.toDouble(),
      top.toDouble(),
      right + 1.0,
      bottom + 1.0,
    );
  });
}

/// A 100x50 area strictly between [from] and [to], on the straight line that
/// joins them: an element in flight.
Matcher isBetween(Offset from, Offset to) {
  return predicate<Rect?>((area) {
    if (area == null ||
        (area.width - 100).abs() > 1 ||
        (area.height - 50).abs() > 1) {
      return false;
    }

    final delta = to - from;
    final along = delta.dx.abs() >= delta.dy.abs()
        ? (area.left - from.dx) / delta.dx
        : (area.top - from.dy) / delta.dy;
    final onLine = from + delta * along;

    return along > 0.05 && along < 0.95 && (onLine - area.topLeft).distance < 2;
  }, 'a 100x50 area on the way from $from to $to');
}
