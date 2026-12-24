import 'dart:math';

import 'package:material_ui/material_ui.dart';

/// What a [Scenery] shows.
enum Place { mountains, sea, city, forest, dunes }

/// A landscape drawn in code: a place, and the colours of its sky, from the top
/// to the horizon.
///
/// What matters is in the upper half, for a round thumbnail to show it.
class Scenery {
  const Scenery(
    this.place, {
    required this.sky,
    required this.ground,
    this.light = Colors.white,
    this.night = false,
    this.seed = 1,
  });

  final Place place;
  final List<Color> sky;

  /// The colour of what is closest.
  final Color ground;

  /// The colour of the sun or the moon.
  final Color light;

  /// Whether stars show.
  final bool night;

  /// Tells apart two landscapes of the same place.
  final int seed;
}

/// Draws a [Scenery] that changes slowly with [time], from 0 to 1: the sun goes
/// up, the relief drifts, windows light up.
class SceneryPainter extends CustomPainter {
  const SceneryPainter(this.scenery, {this.time = 0});

  final Scenery scenery;
  final double time;

  static const double _horizon = 0.42;

  @override
  void paint(Canvas canvas, Size size) {
    final random = Random(scenery.seed);
    final area = Offset.zero & size;
    final haze = scenery.sky.last;
    canvas
      ..save()
      ..clipRect(area)
      ..drawRect(
        area,
        Paint()
          ..shader =
              LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: scenery.sky,
              ).createShader(
                Rect.fromLTWH(0, 0, size.width, size.height * _horizon * 1.15),
              ),
      );

    if (scenery.night) {
      _paintStars(canvas, size, random);
    }

    final light = Offset(
      size.width * (0.3 + 0.4 * random.nextDouble()),
      size.height * (0.24 - 0.03 * time),
    );
    _paintLight(canvas, size, light);

    switch (scenery.place) {
      case Place.mountains:
        for (var layer = 0; layer < 4; layer++) {
          _paintRidge(canvas, size, layer, haze, jagged: true);
        }
      case Place.dunes:
        for (var layer = 0; layer < 4; layer++) {
          _paintRidge(canvas, size, layer, haze, jagged: false);
        }
      case Place.sea:
        _paintSea(canvas, size, light, haze);
      case Place.city:
        for (var layer = 0; layer < 3; layer++) {
          _paintBuildings(canvas, size, layer, haze);
        }
      case Place.forest:
        _paintRidge(canvas, size, 0, haze, jagged: true);

        for (var layer = 1; layer < 4; layer++) {
          _paintTrees(canvas, size, layer, haze);
        }
    }

    canvas.restore();
  }

  /// The colour of a [layer], from 0, the furthest, lost in the haze, to 3.
  Color _colorOf(int layer, Color haze) {
    return Color.lerp(haze, scenery.ground, 0.42 + layer * 0.193)!;
  }

  /// What tells a [layer] apart: always the same, whatever the others draw as
  /// time goes by.
  Random _randomOf(int layer) => Random(scenery.seed * 31 + layer);

  void _paintStars(Canvas canvas, Size size, Random random) {
    for (var star = 0; star < 90; star++) {
      final at = Offset(
        random.nextDouble() * size.width,
        random.nextDouble() * size.height * _horizon,
      );
      final twinkle = sin((random.nextDouble() + time) * 2 * pi * 2);
      canvas.drawCircle(
        at,
        size.width * (0.001 + random.nextDouble() * 0.002),
        Paint()..color = Colors.white.withValues(alpha: 0.55 + twinkle * 0.35),
      );
    }
  }

  void _paintLight(Canvas canvas, Size size, Offset center) {
    final radius = size.width * 0.11;
    final glow = Rect.fromCircle(center: center, radius: radius * 4.5);
    canvas
      ..drawCircle(
        center,
        radius * 4.5,
        Paint()
          ..shader = RadialGradient(
            colors: [
              scenery.light.withValues(alpha: 0.5),
              scenery.light.withValues(alpha: 0),
            ],
          ).createShader(glow),
      )
      ..drawCircle(center, radius, Paint()..color = scenery.light);
  }

  void _paintRidge(
    Canvas canvas,
    Size size,
    int layer,
    Color haze, {
    required bool jagged,
  }) {
    final random = _randomOf(layer);
    final base = size.height * (_horizon - 0.06 + layer * 0.11);
    final height = size.height * (jagged ? 0.085 : 0.035);
    // The closest layers drift the most.
    final drift = time * 0.05 * (layer + 1);
    final waves = [
      for (var wave = 0; wave < (jagged ? 5 : 2); wave++)
        (
          length: (jagged ? 0.8 : 0.55) * pow(2.1, wave),
          phase: random.nextDouble(),
          height: pow(0.5, wave).toDouble(),
        ),
    ];

    double topAt(double x) {
      var top = 0.0;

      for (final wave in waves) {
        final at = (x + drift) * wave.length + wave.phase;
        // A triangle for a ridge, a sine for a dune.
        final value = jagged
            ? 1 - 4 * ((at % 1) - 0.5).abs()
            : sin(at * 2 * pi);
        top += value * wave.height;
      }

      return base - top * height;
    }

    final path = Path()..moveTo(0, size.height);

    for (var step = 0; step <= 160; step++) {
      path.lineTo(size.width * step / 160, topAt(step / 160));
    }

    path
      ..lineTo(size.width, size.height)
      ..close();
    final color = _colorOf(layer, haze);
    canvas.drawPath(
      path,
      Paint()
        ..shader =
            LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [color, Color.lerp(color, haze, 0.35)!],
            ).createShader(
              Rect.fromLTWH(0, base - height, size.width, size.height * 0.3),
            ),
    );
  }

  void _paintSea(Canvas canvas, Size size, Offset light, Color haze) {
    final top = size.height * _horizon;
    final sea = Rect.fromLTRB(0, top, size.width, size.height);
    canvas.drawRect(
      sea,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color.lerp(haze, scenery.ground, 0.35)!, scenery.ground],
        ).createShader(sea),
    );

    // The light on the water, wider and further apart as it comes closer.
    for (var line = 0; line < 26; line++) {
      final near = line / 26;
      final sway = sin((time * 3 + line * 0.37) * 2 * pi);
      final width = size.width * (0.1 + near * 0.32) * (1 + sway * 0.25);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset(
              light.dx + sway * size.width * 0.03,
              top + size.height * (0.008 + near * near * 0.42),
            ),
            width: width,
            height: size.height * (0.0015 + near * 0.005),
          ),
          const Radius.circular(8),
        ),
        Paint()
          ..color = scenery.light.withValues(alpha: 0.75 * (1 - near * 0.8)),
      );
    }

    // A boat, on its way.
    final unit = size.width * 0.1;
    final boat = Offset(
      size.width * (0.72 - 0.12 * time),
      top + size.height * 0.05,
    );
    final paint = Paint()
      ..color = Color.lerp(scenery.ground, Colors.black, .4)!;
    canvas
      ..drawPath(
        Path()
          ..moveTo(boat.dx - unit * 0.7, boat.dy)
          ..lineTo(boat.dx + unit * 0.7, boat.dy)
          ..lineTo(boat.dx + unit * 0.4, boat.dy + unit * 0.25)
          ..lineTo(boat.dx - unit * 0.45, boat.dy + unit * 0.25)
          ..close(),
        paint,
      )
      ..drawPath(
        Path()
          ..moveTo(boat.dx, boat.dy - unit * 1.4)
          ..lineTo(boat.dx, boat.dy - unit * 0.1)
          ..lineTo(boat.dx - unit * 0.65, boat.dy - unit * 0.1)
          ..close()
          ..moveTo(boat.dx + unit * 0.08, boat.dy - unit * 1.1)
          ..lineTo(boat.dx + unit * 0.08, boat.dy - unit * 0.1)
          ..lineTo(boat.dx + unit * 0.5, boat.dy - unit * 0.1)
          ..close(),
        Paint()..color = Colors.white.withValues(alpha: 0.92),
      );
  }

  void _paintBuildings(Canvas canvas, Size size, int layer, Color haze) {
    final random = _randomOf(layer);
    final base = size.height * (_horizon - 0.08 + layer * 0.12);
    final paint = Paint()..color = _colorOf(layer + 1, haze);
    final cell = size.width * (0.018 + layer * 0.006);
    var left = -size.width * (0.02 + time * 0.02 * (layer + 1));

    while (left < size.width) {
      final columns = 3 + random.nextInt(4);
      final width = cell * (columns * 2 + 1);
      final top = base - size.height * 0.13 * random.nextDouble();
      canvas.drawRect(
        Rect.fromLTRB(left, top, left + width + 0.5, size.height),
        paint,
      );

      for (var row = 0; row < 26; row++) {
        for (var column = 0; column < columns; column++) {
          // Each window has the time it is lit at.
          final lit = random.nextDouble();

          if (lit < 0.3 + time * 0.2) {
            canvas.drawRect(
              Rect.fromLTWH(
                left + cell * (column * 2 + 1),
                top + cell * (row * 2.4 + 1.5),
                cell,
                cell * 1.3,
              ),
              Paint()
                ..color = const Color(0xFFFFD98A)
                    .withValues(alpha: 0.35 + layer * 0.25),
            );
          }
        }
      }

      left += width + cell * random.nextInt(3);
    }
  }

  void _paintTrees(Canvas canvas, Size size, int layer, Color haze) {
    final random = _randomOf(layer);
    final base = size.height * (_horizon - 0.02 + layer * 0.13);
    final height = size.height * (0.05 + layer * 0.035);
    final paint = Paint()..color = _colorOf(layer, haze);
    final step = height * 0.3;
    final path = Path();
    canvas.drawRect(
      Rect.fromLTRB(0, base - height * 0.12, size.width, size.height),
      paint,
    );

    for (
      var x = -step - time * 0.03 * size.width * layer;
      x < size.width + step;
      x += step * (0.7 + random.nextDouble() * 0.6)
    ) {
      final top = base - height * (0.55 + random.nextDouble() * 0.6);
      final tall = base - top + height * 0.1;

      for (var branch = 0; branch < 4; branch++) {
        final from = top + tall * branch * 0.2;
        final half = tall * (0.09 + branch * 0.045);
        path
          ..moveTo(x, from)
          ..lineTo(x + half, from + tall * 0.4)
          ..lineTo(x - half, from + tall * 0.4)
          ..close();
      }
    }

    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(SceneryPainter oldDelegate) {
    return oldDelegate.scenery != scenery || oldDelegate.time != time;
  }
}
