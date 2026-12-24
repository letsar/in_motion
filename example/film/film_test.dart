// Renders the film: flutter test film/film_test.dart
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'film.dart';
import 'render.dart';

void main() {
  setUpAll(loadFonts);

  testWidgets('film', (tester) async {
    tester.view
      ..physicalSize = filmSize
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final boundary = GlobalKey();
    final scene = GlobalKey<FilmSceneState>();
    final stage = ValueNotifier(FilmStage.pile);
    final caption = ValueNotifier('');
    final finger = ValueNotifier<Finger>((
      position: const Offset(400, 640),
      isDown: false,
      isVisible: false,
    ));
    await tester.pumpWidget(
      RepaintBoundary(
        key: boundary,
        child: Film(
          stage: stage,
          caption: caption,
          finger: finger,
          scene: scene,
        ),
      ),
    );
    await tester.pump(const Duration(seconds: 1));
    final output = Platform.environment['FILM'] ?? 'build/film.mp4';
    final film = await Recorder.start(
      tester,
      boundary,
      size: filmSize,
      scale: 2.25,
      fps: 60,
      output: [
        // Without loss for the GIFs, whose colours must be exact.
        if (output.endsWith('.mkv')) ...[
          '-c:v',
          'ffv1',
          '-pix_fmt',
          'bgr0',
        ] else ...[
          ...['-c:v', 'libx264', '-preset', 'slow', '-crf', '14'],
          ...['-pix_fmt', 'yuv420p', '-movflags', '+faststart'],
        ],
        output,
      ],
    );
    TestGesture? touch;

    FilmSceneState sceneState() => found(scene.currentState, 'the scene');

    void show({Offset? position, bool? isDown, bool? isVisible}) {
      finger.value = (
        position: position ?? finger.value.position,
        isDown: isDown ?? finger.value.isDown,
        isVisible: isVisible ?? finger.value.isVisible,
      );
    }

    Future<void> moveTo(
      Offset to,
      int milliseconds, {
      Curve curve = Curves.easeInOutCubic,
    }) async {
      final from = finger.value.position;
      final frames = milliseconds * film.fps ~/ 1000;

      for (var frame = 1; frame <= frames; frame++) {
        final position = from + (to - from) * curve.transform(frame / frames);
        show(position: position, isVisible: true);
        await touch?.moveTo(position);
        await film.frame();
      }
    }

    Future<void> press() async {
      show(isDown: true);
      touch = await tester.startGesture(finger.value.position);
      await film.run(90);
    }

    Future<void> release() async {
      show(isDown: false);
      await found(touch, 'the finger').up();
      touch = null;
    }

    Offset centerOf(int id) => tester.getCenter(find.byKey(ValueKey(id)));

    // One pile becomes a grid.
    caption.value = 'One widget';
    await film.run(700);
    stage.value = FilmStage.grid;
    await film.run(1200);

    // Shuffled twice, the second time before the first one is over.
    caption.value = 'It moves when layout does';
    sceneState().arrange([4, 0, 7, 2, 8, 5, 1, 3, 6]);
    await film.run(420);
    sceneState().arrange([8, 3, 1, 6, 0, 4, 7, 5, 2]);
    await film.run(1300);

    caption.value = 'Any layout';
    stage.value = FilmStage.list;
    await film.run(1400);

    caption.value = 'Drag it';
    show(position: const Offset(420, 640));
    await moveTo(centerOf(7) + const Offset(60, 0), 550);
    await press();
    await moveTo(const Offset(290, 96), 1100);
    await film.run(150);
    await release();
    await film.run(250);
    show(isVisible: false);
    await film.run(350);

    stage.value = FilmStage.grid;
    await film.run(700);
    caption.value = 'Open it';
    await moveTo(centerOf(3), 600);
    await press();
    await release();
    await film.run(250);
    show(isVisible: false);
    await film.run(1100);

    caption.value = 'Pull it closed';
    show(position: const Offset(330, 250));
    await moveTo(const Offset(250, 150), 400);
    await press();
    await moveTo(const Offset(270, 370), 850);
    await release();
    await film.run(250);
    show(isVisible: false);
    await film.run(750);

    caption.value = 'Send it flying';
    stage.value = FilmStage.shop;
    await film.run(750);
    await moveTo(centerOf(sceneState().order[2]), 450);

    // As fast as a finger goes: the first ones are still on their way.
    for (final index in [2, 0, 3]) {
      final target = sceneState().order[index];
      final place = Offset(
        66 + index % 3 * 120 + 54,
        30 + index ~/ 3 * 120 + 54,
      );
      expect(target, isNotNull);
      await moveTo(place, 260);
      await press();
      await release();
      await film.run(60);
    }

    await film.run(200);
    show(isVisible: false);
    await film.run(1100);

    // Every card is a letter.
    sceneState().emptyBag();
    stage.value = FilmStage.logo;
    caption.value = 'Widgets in motion for Flutter';
    await film.run(3600);

    // Back to the first image.
    stage.value = FilmStage.pile;
    caption.value = '';
    await film.run(1100);
    await film.stop();
    debugPrint('${film.count / film.fps} s');
    await tester.pumpWidget(const SizedBox());
  }, timeout: const Timeout(Duration(minutes: 15)));
}
