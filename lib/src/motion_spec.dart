part of '../in_motion.dart';

/// Describes how a [Motion] travels from where it was to where it now is.
///
/// A spec only produces one-dimensional [Simulation]s: each animated component
/// (horizontal offset, vertical offset, horizontal scale, vertical scale) runs
/// its own simulation, so a motion interrupted mid-flight keeps its velocity on
/// every component.
@immutable
sealed class MotionSpec {
  /// Abstract const constructor.
  const MotionSpec();

  /// A spring that settles in roughly [duration], 400 milliseconds by default.
  ///
  /// A [bounce] of 0, the default, is critically damped (no overshoot), a
  /// positive value overshoots, and a negative one is over-damped.
  ///
  /// Springs keep the velocity of an interrupted motion, which makes them the
  /// natural choice for layouts that can change again before they settle.
  const factory MotionSpec.spring({Duration duration, double bounce}) =
      _SpringMotionSpec;

  /// A spring driven by an explicit [SpringDescription].
  const factory MotionSpec.springWith(SpringDescription description) =
      _SpringMotionSpec.withDescription;

  /// An animation of a fixed [duration], 300 milliseconds by default, eased by
  /// [curve], [Curves.easeInOutCubic] by default.
  ///
  /// An interrupted motion restarts from where it is with the full [duration]:
  /// its velocity is not carried over.
  const factory MotionSpec.curve({Duration duration, Curve curve}) =
      _CurveMotionSpec;

  /// Times the flight of a tag between two routes by the transition of the
  /// pages, like a `Hero`: it takes off and lands with it, eased by
  /// [curve], [Curves.fastOutSlowIn] by default. Every other motion, and an
  /// element shared within one page, travels with [otherwise], a
  /// [MotionSpec.spring] by default.
  ///
  /// A flight that cannot follow a transition (none is under way when it
  /// takes off) also travels with [otherwise].
  const factory MotionSpec.route({Curve curve, MotionSpec otherwise}) =
      _RouteMotionSpec;

  /// The spec used when neither the [Motion] nor a [MotionDefaults] provides one.
  ///
  /// Like a `Hero`, an element that flies between two routes takes off and
  /// lands with the transition of the pages; every other motion travels with
  /// a spring that settles in roughly 400 milliseconds. It is
  /// `MotionSpec.route()`.
  static const MotionSpec standard = _RouteMotionSpec();

  /// Creates the simulation that moves one component from [from] to [to],
  /// starting with [velocity] (in units per second).
  Simulation _createSimulation({
    required double from,
    required double to,
    required double velocity,
    required Tolerance tolerance,
  });
}

/// See [MotionSpec.spring] and [MotionSpec.springWith].
final class _SpringMotionSpec extends MotionSpec {
  /// Creates a spring that settles in roughly [duration].
  const _SpringMotionSpec({
    this.duration = const Duration(milliseconds: 400),
    this.bounce = 0,
  }) : description = null;

  /// Creates a spring from an explicit [SpringDescription].
  const _SpringMotionSpec.withDescription(SpringDescription this.description)
    : duration = Duration.zero,
      bounce = 0;

  /// The perceptual duration of the spring. Ignored when [description] is set.
  final Duration duration;

  /// How much the spring overshoots. Ignored when [description] is set.
  final double bounce;

  /// The explicit physical parameters, when provided.
  final SpringDescription? description;

  @override
  Simulation _createSimulation({
    required double from,
    required double to,
    required double velocity,
    required Tolerance tolerance,
  }) {
    final spring =
        description ??
        SpringDescription.withDurationAndBounce(
          duration: duration,
          bounce: bounce,
        );

    return SpringSimulation(
      spring,
      from,
      to,
      velocity,
      tolerance: tolerance,
      snapToEnd: true,
    );
  }

  @override
  bool operator ==(Object other) {
    return other is _SpringMotionSpec &&
        other.duration == duration &&
        other.bounce == bounce &&
        other.description == description;
  }

  @override
  int get hashCode => Object.hash(duration, bounce, description);

  @override
  String toString() => description == null
      ? 'MotionSpec.spring(duration: $duration, bounce: $bounce)'
      : 'MotionSpec.springWith($description)';
}

/// See [MotionSpec.curve].
final class _CurveMotionSpec extends MotionSpec {
  /// Creates a curve-based spec.
  const _CurveMotionSpec({
    this.duration = const Duration(milliseconds: 300),
    this.curve = Curves.easeInOutCubic,
  });

  /// How long the motion lasts.
  final Duration duration;

  /// The easing applied over [duration].
  final Curve curve;

  @override
  Simulation _createSimulation({
    required double from,
    required double to,
    required double velocity,
    required Tolerance tolerance,
  }) {
    return _CurveSimulation(
      from: from,
      to: to,
      seconds: duration.inMicroseconds / Duration.microsecondsPerSecond,
      curve: curve,
    );
  }

  @override
  bool operator ==(Object other) {
    return other is _CurveMotionSpec &&
        other.duration == duration &&
        other.curve == curve;
  }

  @override
  int get hashCode => Object.hash(duration, curve);

  @override
  String toString() => 'MotionSpec.curve(duration: $duration, curve: $curve)';
}

class _CurveSimulation extends Simulation {
  _CurveSimulation({
    required this.from,
    required this.to,
    required this.seconds,
    required this.curve,
  });

  final double from;
  final double to;
  final double seconds;
  final Curve curve;

  @override
  double x(double time) {
    if (seconds <= 0 || time >= seconds) {
      return to;
    }

    final progress = (time / seconds).clamp(0.0, 1.0);

    return from + (to - from) * curve.transform(progress);
  }

  @override
  double dx(double time) {
    if (isDone(time)) {
      return 0;
    }

    const step = 1e-3;

    return (x(time + step) - x(time - step)) / (2 * step);
  }

  @override
  bool isDone(double time) => seconds <= 0 || time >= seconds;
}

/// See [MotionSpec.route].
final class _RouteMotionSpec extends MotionSpec {
  /// Creates a spec that follows route transitions.
  const _RouteMotionSpec({
    this.curve = Curves.fastOutSlowIn,
    this.otherwise = const _SpringMotionSpec(),
  });

  /// The easing applied to the progress of the transition. It goes the same
  /// way whether the route is pushed or popped.
  final Curve curve;

  /// The spec of every motion that does not follow a route transition.
  final MotionSpec otherwise;

  @override
  Simulation _createSimulation({
    required double from,
    required double to,
    required double velocity,
    required Tolerance tolerance,
  }) {
    return otherwise._createSimulation(
      from: from,
      to: to,
      velocity: velocity,
      tolerance: tolerance,
    );
  }

  @override
  bool operator ==(Object other) {
    return other is _RouteMotionSpec &&
        other.curve == curve &&
        other.otherwise == otherwise;
  }

  @override
  int get hashCode => Object.hash(curve, otherwise);

  @override
  String toString() => 'MotionSpec.route(curve: $curve, otherwise: $otherwise)';
}
