// Renders the formations: flutter test film/formations_test.dart
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in_motion/in_motion.dart';
import 'package:in_motion_example/pages/formations_page.dart';
import 'package:material_ui/material_ui.dart' show MaterialApp;

import 'render.dart';

void main() {
  setUpAll(loadFonts);

  testWidgets('formations', (tester) async {
    const size = Size(480, 800);
    const scale = 2;
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final boundary = GlobalKey();
    await tester.pumpWidget(
      RepaintBoundary(
        key: boundary,
        child: const MaterialApp(
          debugShowCheckedModeBanner: false,
          home: FormationsPage(initialCount: 400),
        ),
      ),
    );
    // All the shapes once, up to the grid again: the film loops.
    await tester.pump();

    for (var shape = 0; shape < 6; shape++) {
      await tester.pump(const Duration(milliseconds: 1800));
    }

    await tester.pump(const Duration(milliseconds: 1600));
    // Only the dots, without the bars of the page.
    final stack = find.ancestor(
      of: find.byType(Motion).first,
      matching: find.byType(Stack),
    );
    final center = tester.getCenter(stack.first) * scale.toDouble();
    final side = size.width.round() * scale;
    final left = center.dx.round() - side ~/ 2;
    final top = center.dy.round() - side ~/ 2;
    final film = await Recorder.start(
      tester,
      boundary,
      size: size,
      scale: scale.toDouble(),
      fps: 25,
      output: [
        ...['-vf', 'crop=$side:$side:$left:$top'],
        ...['-c:v', 'ffv1', '-pix_fmt', 'bgr0'],
        Platform.environment['FILM'] ?? 'build/formations.mkv',
      ],
    );
    await film.run(6 * 1800);
    await film.stop();
    await tester.pumpWidget(const SizedBox());
  }, timeout: const Timeout(Duration(minutes: 10)));
}
