part of '../in_motion.dart';

/// What a motion has to know about the route it is in, if any.
extension on ModalRoute<Object?>? {
  /// The render object of the content of the route, below its transitions.
  RenderObject? get anchor => this?.subtreeContext?.findRenderObject();

  /// Whether no other route is above this one.
  bool get isOnTop => this?.isCurrent ?? true;

  /// Whether the route is animating in or out, or the one above it is.
  bool get isMoving {
    return (this?.animation?.isAnimating ?? false) ||
        (this?.secondaryAnimation?.isAnimating ?? false);
  }

  /// The value of the animation of the route while it runs: from 0 to 1 as
  /// the route comes in, back to 0 as it goes away. Null when it is at rest.
  double? get progress {
    final animation = this?.animation;

    return animation != null && animation.isAnimating ? animation.value : null;
  }

  /// How far a back gesture has dragged the route, from 0 (not at all) to 1
  /// (gone). Null when no such gesture is under way.
  double? get gestureProgress {
    final route = this;
    final navigator = route?.navigator;

    if (route == null ||
        navigator == null ||
        !navigator.userGestureInProgress ||
        !route.isCurrent ||
        !route.isActive) {
      return null;
    }

    return (1.0 - (route.animation?.value ?? 1.0)).clamp(0.0, 1.0);
  }
}
