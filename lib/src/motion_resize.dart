part of '../in_motion.dart';

/// What a `Motion` does when the size of its child changes, or when it takes
/// over a tag from a motion of another size.
enum MotionResize {
  /// The child is laid out at its new size and shown through a frame that
  /// grows or shrinks from the previous size. The content keeps its
  /// proportions: it is scaled as a whole so that it always fills the frame,
  /// and what overflows is clipped.
  ///
  /// When a tag is taken over from a motion that is still there, both
  /// contents are shown in the frame and fade into one another, and the
  /// corners of the frame go from one `Motion.borderRadius` to the other:
  /// a container transform.
  morph,

  /// The child is laid out again at every size on the way from the previous
  /// one to the new one: text wraps anew, content adapts. Its neighbours still
  /// see the new size at once.
  ///
  /// This costs a layout and a repaint of the child on every frame of the
  /// motion, and the child has to cope with every size in between: content
  /// that only fits the two ends will overflow on the way. When it does not,
  /// prefer [morph].
  ///
  /// In the first frame after a tag is taken over, when the size on the way is
  /// not known in time for layout, the child is shown as with [morph].
  reflow,

  /// The child is laid out at its new size and scaled, on each axis, from
  /// the previous one. Its content is stretched on the way, which suits plain
  /// surfaces (a background, a highlight) and nothing with text or pictures.
  stretch,

  /// The child takes its new size at once.
  none,
}
