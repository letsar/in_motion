// Renders the banner of the README: flutter test film/banner_test.dart
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'banner.dart';
import 'render.dart';

void main() {
  setUpAll(loadFonts);

  testWidgets('banner', (tester) async {
    tester.view
      ..physicalSize = bannerSize
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    const Board first = (
      layout: BannerLayout.grid,
      ids: [0, 1, 2, 3, 4, 5, 6, 7],
    );
    final boundary = GlobalKey();
    final board = ValueNotifier<Board>(first);
    addTearDown(board.dispose);
    await tester.pumpWidget(
      RepaintBoundary(
        key: boundary,
        child: PackageBanner(board: board),
      ),
    );
    await tester.pump(const Duration(seconds: 1));
    final film = await Recorder.start(
      tester,
      boundary,
      size: bannerSize,
      scale: 2,
      fps: 20,
      // Without loss: it is made into a GIF afterwards.
      output: [
        ...['-c:v', 'ffv1', '-pix_fmt', 'bgr0'],
        Platform.environment['FILM'] ?? 'build/banner.mkv',
      ],
    );
    await film.run(600);

    for (final next in <Board>[
      (layout: BannerLayout.grid, ids: [5, 2, 7, 0, 3, 6, 1, 4]),
      (layout: BannerLayout.mosaic, ids: [2, 7, 5, 0, 3, 4, 1, 6]),
      (layout: BannerLayout.lists, ids: [7, 0, 4, 3, 2, 5, 1, 6]),
      (layout: BannerLayout.mosaic, ids: [0, 3, 4, 7, 1, 2, 6, 5]),
      first,
    ]) {
      board.value = next;
      await film.run(1300);
    }

    await film.stop();
    await tester.pumpWidget(const SizedBox());
  }, timeout: const Timeout(Duration(minutes: 5)));
}
