part of '../in_motion.dart';

/// Sits between a `Motion` and its child, to lay the child out at another
/// size than the one the motion takes in its parent.
class _MotionBody extends SingleChildRenderObjectWidget {
  /// Creates the body of a `Motion`.
  const _MotionBody({super.child});

  @override
  _RenderMotionBody createRenderObject(BuildContext context) {
    return _RenderMotionBody();
  }
}

/// The constraints of a child laid out at the size [forced] instead of
/// its own. They differ from tight ones of that size, which its
/// parent may already have laid it out with in the same pass: the second
/// layout would be skipped.
class _ForcedConstraints extends BoxConstraints {
  _ForcedConstraints(super.size, this.forced) : super.tight();

  final Size forced;

  @override
  bool operator ==(Object other) {
    return super == other &&
        other is _ForcedConstraints &&
        other.forced == forced;
  }

  @override
  int get hashCode => Object.hash(super.hashCode, forced);
}

/// The render object of a [_MotionBody].
///
/// While [forcedSize] is set, the child is laid out at that size and this
/// box keeps [naturalSize]. The motion then gives it tight constraints, which
/// keeps each of those layouts from reaching the motion's parent.
class _RenderMotionBody extends RenderProxyBox {
  /// The size to lay the child out at, when it is not the one it would take.
  ///
  /// Set by the motion, which marks this box for layout when it can.
  Size? forcedSize;

  /// The size the child takes when it is left to choose.
  Size? naturalSize;

  /// The size the child is currently laid out at.
  Size get contentSize => child?.size ?? size;

  @override
  void performLayout() {
    final child = this.child;
    final forced = forcedSize;

    if (child == null) {
      size = constraints.smallest;
      return;
    }

    if (forced == null) {
      child.layout(constraints, parentUsesSize: true);
      size = child.size;
      return;
    }

    child.layout(BoxConstraints.tight(forced), parentUsesSize: true);
    size = constraints.constrain(naturalSize ?? forced);
  }
}
