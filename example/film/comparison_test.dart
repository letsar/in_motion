// Renders the comparison: flutter test film/comparison_test.dart
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'comparison.dart';
import 'render.dart';

void main() {
  setUpAll(loadFonts);

  testWidgets('comparison', (tester) async {
    tester.view
      ..physicalSize = comparisonSize
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    const first = (ids: [0, 1, 2, 3, 4, 5, 6, 7], columns: 4, large: null);
    final boundary = GlobalKey();
    final arrangement = ValueNotifier<Arrangement>(first);
    await tester.pumpWidget(
      RepaintBoundary(
        key: boundary,
        child: Comparison(arrangement: arrangement),
      ),
    );
    await tester.pump(const Duration(seconds: 1));
    final film = await Recorder.start(
      tester,
      boundary,
      size: comparisonSize,
      scale: 2,
      fps: 25,
      // Without loss: it is made into a GIF afterwards.
      output: [
        ...['-c:v', 'ffv1', '-pix_fmt', 'bgr0'],
        Platform.environment['FILM'] ?? 'build/comparison.mkv',
      ],
    );
    await film.run(700);

    for (final next in <Arrangement>[
      (ids: [5, 2, 7, 0, 3, 6, 1, 4], columns: 4, large: null),
      (ids: [5, 2, 7, 0, 3, 6, 1, 4], columns: 4, large: 2),
      (ids: [5, 2, 7, 0, 3, 6, 1, 4], columns: 3, large: null),
      (ids: [1, 4, 0, 6, 2, 7, 5, 3], columns: 3, large: 6),
      first,
    ]) {
      arrangement.value = next;
      await film.run(1400);
    }

    await film.stop();
    await tester.pumpWidget(const SizedBox());
  }, timeout: const Timeout(Duration(minutes: 5)));
}
