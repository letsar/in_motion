part of '../in_motion.dart';

/// The extent of what takes no room but has to be painted: at its leading
/// edge, a list does not paint an item without any extent. It is so small that
/// adding it to an offset changes nothing.
const double _leastExtent = 1e-300;

extension on Size {
  /// Whether this has no extent on an axis, or only [_leastExtent]: there is
  /// nothing to scale then.
  bool get _isNothing {
    return width <= precisionErrorTolerance ||
        height <= precisionErrorTolerance;
  }
}

/// The motions in the items of a lazy list or grid.
///
/// Such a list lays out a few items past its edges but does not paint them.
/// One that layout pushes out of the viewport would vanish at once, instead of
/// travelling there: the sibling that is painted closest to it shows it on its
/// way.
class _ListEdge {
  _ListEdge._(this.list);

  static final Expando<_ListEdge> _edges = Expando();

  static _ListEdge of(RenderSliverMultiBoxAdaptor list) {
    return _edges[list] ??= _ListEdge._(list);
  }

  final RenderSliverMultiBoxAdaptor list;

  /// The outermost motions of the items, whether they are painted or not.
  final Set<RenderMotion> motions = {};

  /// The last scene this was brought up to date for.
  int scene = -1;

  /// The motions on their way to before the first item painted in this scene,
  /// which [first] shows behind itself.
  final List<RenderMotion> before = [];
  RenderMotion? first;

  /// The motions on their way to after the last item painted in this scene,
  /// which [last] shows in front of itself, as the list would.
  final List<RenderMotion> after = [];
  RenderMotion? last;

  void remove(RenderMotion motion) {
    motions.remove(motion);
    before.remove(motion);
    after.remove(motion);
  }
}
