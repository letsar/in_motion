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

  ViewportOffset? _offset;
  double? _pixels;
  int _measuredScene = -1;
  Offset _correction = Offset.zero;

  /// How far the list moved its items in this scene without moving them on
  /// screen.
  ///
  /// A `SliverList` only knows where an item is once it has laid out those
  /// before it. When it finds out, scrolling back, that they are not as big as
  /// they were, it moves all its items and the scroll offset by as much. That
  /// is not a change of layout to follow.
  Offset correctionInScene() {
    if (_measuredScene != _SceneCounter.current) {
      _measuredScene = _SceneCounter.current;
      _correction = _findCorrection();
    }

    return _correction;
  }

  Offset _findCorrection() {
    final viewport = RenderAbstractViewport.maybeOf(list);
    final offset = viewport is RenderViewportBase ? viewport.offset : null;

    if (!identical(offset, _offset)) {
      _offset?.removeListener(_onScrolled);
      _offset = offset?..addListener(_onScrolled);
      _pixels = null;
    }

    if (viewport is! RenderViewportBase ||
        offset == null ||
        !offset.hasPixels) {
      return Offset.zero;
    }

    final known = _pixels;
    final pixels = _pixels = offset.pixels;

    if (known == null || (pixels - known).abs() <= precisionErrorTolerance) {
      return Offset.zero;
    }

    final scrolled = switch (viewport.axisDirection) {
      AxisDirection.down => Offset(0, pixels - known),
      AxisDirection.up => Offset(0, known - pixels),
      AxisDirection.right => Offset(pixels - known, 0),
      AxisDirection.left => Offset(known - pixels, 0),
    };
    Offset? shift;

    // The offset is also adjusted when the content gets shorter: only a
    // correction moves all the items, the same way. It may not be by as much as
    // the offset when the list runs out of items.
    for (final motion in motions) {
      final moved = motion._shiftSinceLastScene;

      if (moved == null) {
        continue;
      }

      shift ??= moved;

      if ((moved - shift).distance > precisionErrorTolerance) {
        return Offset.zero;
      }
    }

    final isSameWay =
        shift != null && shift.dx * scrolled.dx + shift.dy * scrolled.dy > 0;

    return isSameWay ? shift : Offset.zero;
  }

  // Not called for a correction, which only layout makes.
  void _onScrolled() {
    final offset = _offset;
    _pixels = offset != null && offset.hasPixels ? offset.pixels : null;
  }

  /// Hits the motions of the list that are on their way and painted at
  /// [position], in the coordinates of [host], from the one in front to the one
  /// at the back.
  ///
  /// A list only looks for what is hit in the item laid out there: the one
  /// [host] is in stands in for the others.
  bool hitTest(
    BoxHitTestResult result,
    RenderMotion host, {
    required Offset position,
  }) {
    final candidates = [
      host,
      for (final motion in motions)
        if (motion._listIndex != host._listIndex &&
            motion.isMoving &&
            motion._hasPlace)
          motion,
    ]..sort((one, other) => other._listIndex.compareTo(one._listIndex));

    if (candidates.length == 1) {
      return host._hitTestShown(result, position: position);
    }

    final fromHost = host.getTransformTo(list);

    for (final motion in candidates) {
      if (identical(motion, host)) {
        if (host._hitTestShown(result, position: position)) {
          return true;
        }

        continue;
      }

      final toMotion = Matrix4.tryInvert(motion.getTransformTo(list));

      if (toMotion == null) {
        continue;
      }

      final isHit = result.addWithRawTransform(
        transform: toMotion..multiply(fromHost),
        position: position,
        hitTest: (result, position) {
          return motion._hitTestShown(result, position: position);
        },
      );

      if (isHit) {
        return true;
      }
    }

    return false;
  }

  void remove(RenderMotion motion) {
    motions.remove(motion);

    if (motions.isEmpty) {
      _offset?.removeListener(_onScrolled);
      _offset = null;
      _pixels = null;
    }

    before.remove(motion);
    after.remove(motion);
  }
}
