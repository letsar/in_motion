part of '../in_motion.dart';

/// Where a motion is painted for the scene being built.
sealed class _Presentation {
  const _Presentation();
}

/// By its own layer, at its place in the tree.
final class _InPlace extends _Presentation {
  const _InPlace();
}

/// Nowhere: another motion shows the element this one shares its tag with.
final class _Hidden extends _Presentation {
  const _Hidden();
}

/// Above the content of its scope, where its ancestors put it, while it
/// travels to a new parent. That parent already paints it, and may be
/// painted below the one it comes from.
final class _Lifted extends _Presentation {
  const _Lifted();
}

/// Above the content of its scope, at its own place in that scope whatever
/// its ancestors are doing, while it takes a tagged element over from
/// another motion.
final class _Flight extends _Presentation {
  _Flight({
    required this.source,
    required this.fromRadius,
    required this.returning,
    required this.number,
    required this.startedScene,
    this.pacing = const _ByTime(),
    this.fadeStart = 0,
    this.fadeFrom = 0,
  }) : dragged = pacing is _ByGesture;

  /// The motion the element is taken over from, whose content fades into
  /// this one's for as long as it is there.
  final RenderMotion? source;

  /// The corners the element had when it was taken over.
  final BorderRadius fromRadius;

  /// Whether the element comes back to an older holder of its tag.
  final bool returning;

  /// Which take-off of the scope this is.
  final int number;

  /// The scene in which the element was taken over. In that scene the
  /// previous holder still paints itself.
  final int startedScene;

  /// Whether the element took off under a back gesture. It stays true once
  /// the gesture has let go of it.
  final bool dragged;

  /// What sets how far the element is on its way.
  _Pacing pacing;

  /// How far the contents had already faded into one another when the element
  /// took off: 0, unless it was taken back on its way.
  final double fadeStart;

  /// How opaque the content of this motion was over the other one then.
  final double fadeFrom;

  /// Whether the flight carries on in the tree, below what was opened since
  /// it took off.
  bool grounded = false;
}

/// What sets how far a flying element is on its way.
sealed class _Pacing {
  const _Pacing();
}

/// The simulations of the motion's own driver.
final class _ByTime extends _Pacing {
  const _ByTime();
}

/// The back gesture that drags the route of the motion.
final class _ByGesture extends _Pacing {
  const _ByGesture();
}

/// The transition of a route. See [MotionSpec.route].
final class _ByRoute extends _Pacing {
  _ByRoute({
    required this.progress,
    required this.from,
    required this.fromSize,
    required this.startProgress,
    required this.startBlend,
    required this.curve,
  });

  /// How far the transition has gone, from 0 to 1, or null once it is over.
  final double? Function() progress;

  /// Where the element took off from, in the coordinate system of the scope.
  final Offset from;

  /// The size it was painted at then.
  final Size fromSize;

  /// How far the transition had gone when it took off.
  final double startProgress;

  /// How much of the previous holder was left in it then.
  final double startBlend;

  /// The easing applied to the rest of the transition.
  final Curve curve;

  /// How far along its way the element is when the transition is at
  /// [progress], once eased.
  double at(double progress) {
    final rest = 1 - startProgress;
    final t = rest <= 0
        ? 1.0
        : ((progress - startProgress) / rest).clamp(0.0, 1.0);

    return curve.transform(t);
  }

  /// How much of the previous holder is left in the element [along] its
  /// way.
  double blendAt(double along) => startBlend * (1 - along);
}
