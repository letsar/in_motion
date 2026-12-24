part of '../in_motion.dart';

/// Sets how the `Motion` widgets below it travel, for those that do not say it
/// themselves.
///
/// What is left out comes from the [MotionDefaults] above, if any: one that
/// only sets the [path] keeps the [spec] of the app.
///
/// ```dart
/// MotionDefaults(
///   spec: const MotionSpec.spring(bounce: 0.2),
///   child: page,
/// )
/// ```
///
/// It changes nothing else: the elements below still fly to and from the rest
/// of the app. To keep tags apart, use a [MotionScope].
class MotionDefaults extends StatelessWidget {
  /// Creates a widget that sets how the motions below it travel.
  const MotionDefaults({
    super.key,
    this.spec,
    this.path,
    this.transitionOnUserGestures,
    this.respectReducedMotion,
    required this.child,
  });

  /// The spec of the motions below that do not set their own. Without any,
  /// they use [MotionSpec.standard].
  final MotionSpec? spec;

  /// The path of the motions below that do not set their own. Without any,
  /// they use [MotionPath.straight].
  final MotionPath? path;

  /// Whether the elements shared by two routes travel during a back gesture
  /// (the iOS edge swipe, Android's predictive back), for the motions below
  /// that do not set it themselves. Without any, they do not.
  ///
  /// When false, nothing travels while the gesture drags the route: each
  /// holder of the tag stays in its own page, and the one below takes the
  /// element back in place once the route is gone. When true, the element
  /// follows the gesture back to where it came from, as long as neither end of
  /// the tag sets it to false.
  final bool? transitionOnUserGestures;

  /// Whether the motions below follow the settings of the platform that turn
  /// animations off (`MediaQuery.disableAnimations`) or reduce them ("Reduce
  /// Motion" on iOS). Without any, they do.
  ///
  /// With either, motions go straight to their place. Children come and go at
  /// once with the first one, and fade without moving with the second one.
  final bool? respectReducedMotion;

  /// The widget below this widget in the tree.
  final Widget child;

  /// The defaults at [context], if any.
  static _InheritedDefaults? _of(BuildContext context) {
    return context.dependOnInheritedWidgetOfExactType<_InheritedDefaults>();
  }

  static bool _followsPlatform(BuildContext context) {
    return _of(context)?.respectReducedMotion ?? true;
  }

  /// Whether nothing should be animated at [context]: the platform asks for
  /// animations to be turned off, and the defaults do not ask to ignore it.
  static bool _turnsAnimationsOff(BuildContext context) {
    return _followsPlatform(context) &&
        (MediaQuery.maybeDisableAnimationsOf(context) ?? false);
  }

  /// Whether nothing should move at [context]. Fades are fine, unless
  /// [_turnsAnimationsOff].
  static bool _reducesMotion(BuildContext context) {
    return _turnsAnimationsOff(context) ||
        (_followsPlatform(context) && _ReduceMotionSetting.isOn);
  }

  @override
  Widget build(BuildContext context) {
    final above = _of(context);

    return _InheritedDefaults(
      spec: spec ?? above?.spec,
      path: path ?? above?.path,
      transitionOnUserGestures:
          transitionOnUserGestures ?? above?.transitionOnUserGestures,
      respectReducedMotion: respectReducedMotion ?? above?.respectReducedMotion,
      child: child,
    );
  }
}

/// The defaults of a [MotionDefaults], completed with those above it.
class _InheritedDefaults extends InheritedWidget {
  const _InheritedDefaults({
    required this.spec,
    required this.path,
    required this.transitionOnUserGestures,
    required this.respectReducedMotion,
    required super.child,
  });

  final MotionSpec? spec;
  final MotionPath? path;
  final bool? transitionOnUserGestures;
  final bool? respectReducedMotion;

  @override
  bool updateShouldNotify(_InheritedDefaults oldWidget) {
    return oldWidget.spec != spec ||
        oldWidget.path != path ||
        oldWidget.transitionOnUserGestures != transitionOnUserGestures ||
        oldWidget.respectReducedMotion != respectReducedMotion;
  }
}
