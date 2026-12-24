import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// Loads the fonts of Flutter: tests have none of them.
Future<void> loadFonts() async {
  final fonts = Uri.directory(Platform.environment['FLUTTER_ROOT']!)
      .resolve('bin/cache/artifacts/material_fonts/');
  Future<ByteData> read(String path) async =>
      ByteData.sublistView(await File(path).readAsBytes());

  final roboto = FontLoader('Roboto');

  for (final weight in ['Regular', 'Medium', 'Bold', 'Black']) {
    roboto.addFont(read(fonts.resolve('Roboto-$weight.ttf').toFilePath()));
  }

  await roboto.load();
  await (FontLoader(
        'MaterialIcons',
      )..addFont(read(fonts.resolve('MaterialIcons-Regular.otf').toFilePath())))
      .load();
  await (FontLoader(
    'Mono',
  )..addFont(read('/System/Library/Fonts/SFNSMono.ttf'))).load();
}

/// Sends the images of the widget under [boundary] to ffmpeg, one by one.
class Recorder {
  Recorder._(this._tester, this._boundary, this._ffmpeg, this.fps, this.scale);

  static Future<Recorder> start(
    WidgetTester tester,
    GlobalKey boundary, {
    required Size size,
    required double scale,
    required int fps,
    required List<String> output,
  }) async {
    final image = size * scale;
    final ffmpeg = await tester.runAsync(
      () => Process.start('ffmpeg', [
        ...['-v', 'error', '-y', '-f', 'rawvideo', '-pix_fmt', 'rgba'],
        ...['-s', '${image.width.round()}x${image.height.round()}'],
        ...['-r', '$fps', '-i', '-', ...output],
      ]),
    );
    ffmpeg!.stderr.listen((data) => stderr.add(data));

    return Recorder._(tester, boundary, ffmpeg, fps, scale);
  }

  final WidgetTester _tester;
  final GlobalKey _boundary;
  final Process _ffmpeg;
  final int fps;
  final double scale;
  int count = 0;

  Future<void> frame() async {
    // Exact over time: a frame does not last a whole number of microseconds.
    final now = Duration.microsecondsPerSecond * (count + 1) ~/ fps;
    final last = Duration.microsecondsPerSecond * count ~/ fps;
    await _tester.pump(Duration(microseconds: now - last));
    count++;
    await _tester.runAsync(() async {
      final render = _boundary.currentContext!.findRenderObject()!;
      final image = await (render as RenderRepaintBoundary).toImage(
        pixelRatio: scale,
      );
      final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
      image.dispose();
      _ffmpeg.stdin.add(data!.buffer.asUint8List());
      await _ffmpeg.stdin.flush();
    });
  }

  Future<void> run(int milliseconds) async {
    for (var left = milliseconds * fps ~/ 1000; left > 0; left--) {
      await frame();
    }
  }

  Future<void> stop() => _tester.runAsync(() async {
    await _ffmpeg.stdin.close();
    expect(await _ffmpeg.exitCode, 0);
  });
}
