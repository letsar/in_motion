part of '../in_motion.dart';

/// Which way an element travels between the holders of its tag.
enum MotionFlightDirection {
  /// To a holder that arrived after the one it leaves: a route pushed, a
  /// detail opened.
  forward,

  /// Back to a holder that arrived before the one it leaves: a route popped,
  /// or dragged away by a back gesture, a detail closed.
  reverse,
}

/// An element on its way from one holder of its tag to another, as a
/// [MotionFlightShuttleBuilder] sees it.
@immutable
class MotionFlight {
  /// Describes a flight.
  const MotionFlight({
    required this.animation,
    required this.direction,
    this.fromContext,
    required this.toContext,
  });

  /// How far the element is on its way, from 0 where it took off to 1 where
  /// it lands. It follows the motion's spec, or the route with
  /// `MotionSpec.route`, and may overshoot with a spring.
  final Animation<double> animation;

  /// Which way the element travels.
  final MotionFlightDirection direction;

  /// The context of the `Motion` the element leaves, whose `widget` is that
  /// `Motion`. Null when it is no longer in the tree: it may have been
  /// removed in the frame the element took off.
  final BuildContext? fromContext;

  /// The context of the `Motion` the element goes to. Its `widget` is that
  /// `Motion`.
  final BuildContext toContext;
}

/// Builds the widget shown in place of the child of a `Motion` while the
/// element of its tag travels to it.
///
/// [context] is below the `Motion` that shows the element on its way: the one it
/// goes to, or the one a back gesture drags it from.
typedef MotionFlightShuttleBuilder =
    Widget Function(BuildContext context, MotionFlight flight);

/// Builds what is shown in the place of a `Motion` while it is left empty:
/// another motion shows the element of its tag, or the element is on its way.
///
/// [size] is the size of the motion, and [child] its child.
typedef MotionPlaceholderBuilder =
    Widget Function(BuildContext context, Size size, Widget child);

/// The progress of a flight, set by the `Motion` that shows it.
class _MotionFlightAnimation extends Animation<double>
    with
        AnimationEagerListenerMixin,
        AnimationLocalListenersMixin,
        AnimationLocalStatusListenersMixin {
  double _value = 0;
  AnimationStatus _status = AnimationStatus.forward;

  @override
  double get value => _value;

  @override
  AnimationStatus get status => _status;

  /// Moves the flight to [value], and tells the listeners.
  void update(double value, {bool landed = false}) {
    final status = landed ? AnimationStatus.completed : AnimationStatus.forward;

    if (value != _value) {
      _value = value;
      notifyListeners();
    }

    if (status != _status) {
      _status = status;
      notifyStatusListeners(status);
    }
  }
}
