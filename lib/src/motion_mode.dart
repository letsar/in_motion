part of '../in_motion.dart';

/// Turns the `Motion` widgets below it on or off, like a `HeroMode` does for
/// heroes.
///
/// Below a `MotionMode(enabled: false)`, a `Motion` is a plain widget: its
/// child jumps to its new place, and its tag is ignored. It neither takes
/// the element of its tag nor hands it over, and is never hidden because
/// another motion shows that element. Use it on a subtree whose tags would
/// otherwise get in the way, such as a copy of a page shown in a preview.
///
/// The nearest `MotionMode` decides: one with `enabled: true` turns motions
/// back on below a disabled one. Without any, motions are on.
///
/// A motion under way when motions are turned off finishes its way, as with
/// `Motion.enabled`. The enter and exit transitions of `MotionPresence` are
/// not affected.
class MotionMode extends InheritedWidget {
  /// Creates a widget that turns the motions below it on or off.
  const MotionMode({super.key, this.enabled = true, required super.child});

  /// Whether the motions below take part in layout animations and tags.
  final bool enabled;

  /// Whether the motions at [context] are on: the choice of the nearest
  /// [MotionMode], or true when there is none.
  static bool _isEnabledOf(BuildContext context) {
    return context.dependOnInheritedWidgetOfExactType<MotionMode>()?.enabled ??
        true;
  }

  @override
  bool updateShouldNotify(MotionMode oldWidget) => oldWidget.enabled != enabled;
}
