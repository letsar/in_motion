part of '../in_motion.dart';

/// How a [MotionReorder] shows that an item is in the hand of a pointer: it
/// grows a little and casts a shadow, from the moment it can be dragged until
/// it is let go of.
///
/// Only what is around the item changes. To change the item itself, rebuild it
/// from [MotionReorder.onDragStart] and [MotionReorder.onDragEnd].
@immutable
class MotionLift {
  /// Creates a look for the items in hand.
  const MotionLift({
    this.scale = 1.05,
    this.opacity = 1,
    this.shadows = _defaultShadows,
    this.duration = const Duration(milliseconds: 180),
    this.curve = Curves.easeOut,
  });

  /// Leaves the items as they are.
  static const MotionLift none = MotionLift(
    scale: 1,
    shadows: [],
    duration: Duration.zero,
  );

  static const List<BoxShadow> _defaultShadows = [
    BoxShadow(color: Color(0x40000000), blurRadius: 18, offset: Offset(0, 8)),
    BoxShadow(color: Color(0x26000000), blurRadius: 4, offset: Offset(0, 1)),
  ];

  /// How big the item is in hand, compared with its size at rest.
  final double scale;

  /// How opaque the item is in hand.
  final double opacity;

  /// The shadows of the item in hand. They have the corners of its
  /// [Motion.borderRadius].
  final List<BoxShadow> shadows;

  /// How long the item takes to rise, and to come down again.
  final Duration duration;

  /// The easing of the rise.
  final Curve curve;

  @override
  bool operator ==(Object other) {
    return other is MotionLift &&
        other.scale == scale &&
        other.opacity == opacity &&
        listEquals(other.shadows, shadows) &&
        other.duration == duration &&
        other.curve == curve;
  }

  @override
  int get hashCode {
    return Object.hash(
      scale,
      opacity,
      Object.hashAll(shadows),
      duration,
      curve,
    );
  }
}

/// How far an item has risen, and how to paint it.
class _LiftEffect {
  _LiftEffect(this.style);

  final MotionLift style;

  /// From 0, at rest, to 1, in hand.
  double value = 0;

  ui.Picture? _shadows;
  Size? _size;
  BorderRadius? _radius;

  /// Opens the layers that paint an item shown in [frame], with corners of
  /// [radius], and adds its shadows. Returns how many there are to close once
  /// the item is added.
  int push(ui.SceneBuilder builder, Rect frame, BorderRadius radius) {
    final scale = ui.lerpDouble(1, style.scale, value)!;
    final center = frame.center;
    builder.pushTransform(
      (Matrix4.identity()
            ..setEntry(0, 0, scale)
            ..setEntry(1, 1, scale)
            ..setEntry(0, 3, center.dx * (1 - scale))
            ..setEntry(1, 3, center.dy * (1 - scale)))
          .storage,
    );
    var pushed = 1;

    if (style.opacity < 1) {
      builder.pushOpacity(_alpha(ui.lerpDouble(1, style.opacity, value)!));
      pushed++;
    }

    if (style.shadows.isNotEmpty) {
      builder
        ..pushOpacity(_alpha(value), offset: frame.topLeft)
        ..addPicture(Offset.zero, _shadowsFor(frame.size, radius))
        ..pop();
    }

    return pushed;
  }

  static int _alpha(double opacity) => (opacity.clamp(0, 1) * 255).round();

  /// The shadows only change with the size of the item: they are painted once
  /// for all the time it is in hand.
  ui.Picture _shadowsFor(Size size, BorderRadius radius) {
    final current = _shadows;

    if (current != null && size == _size && radius == _radius) {
      return current;
    }

    current?.dispose();
    _size = size;
    _radius = radius;
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);

    for (final shadow in style.shadows) {
      final box = (Offset.zero & size)
          .shift(shadow.offset)
          .inflate(shadow.spreadRadius);
      canvas.drawRRect(radius.toRRect(box), shadow.toPaint());
    }

    return _shadows = recorder.endRecording();
  }

  void dispose() {
    _shadows?.dispose();
    _shadows = null;
  }
}
