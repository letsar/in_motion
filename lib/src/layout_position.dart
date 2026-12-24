part of '../in_motion.dart';

/// Where a render object sits according to layout alone, and what it was
/// measured from: the nearest enclosing scope or motion, or null for the
/// root of the tree.
typedef _LayoutPosition = ({RenderObject? origin, Offset position});

/// Where [target] sits according to layout alone.
///
/// An enclosing motion is an origin so that a motion nested in another one
/// only sees its own moves, not those its ancestor is already animating. With
/// [throughMotions], enclosing motions are not origins: the position is
/// measured from the nearest scope.
///
/// Only offsets assigned by layout are summed: the parent data of boxes, the
/// layout offset of sliver children and the scroll extent that precedes a
/// sliver. Whatever is applied at paint time is left out, so scrolling,
/// `Transform`, `SlideTransition` or a route transition never change the
/// result. That is what lets a motion tell "my layout changed" from "something
/// above me is moving".
///
/// The walk is [shared] with the others of the frame, which requires layout to
/// be final: pass false while building.
_LayoutPosition _computeLayoutPosition(
  RenderObject target, {
  bool throughMotions = false,
  bool shared = true,
}) {
  final frame = shared ? _FrameCache.active : null;
  final cache = throughMotions
      ? frame?.positionsThroughMotions
      : frame?.positions;
  // Only allocated once the walk misses the cache.
  List<(RenderObject, double, double)>? visited;
  var dx = 0.0;
  var dy = 0.0;
  var innermostSliverCounted = false;
  var child = target;
  var parent = child.parent;
  RenderObject? origin;

  while (parent != null) {
    final parentData = child.parentData;

    if (parentData is BoxParentData) {
      dx += parentData.offset.dx;
      dy += parentData.offset.dy;
    } else if (parentData is SliverLogicalParentData &&
        parent is RenderSliver &&
        child is RenderBox) {
      final layoutOffset = parentData.layoutOffset ?? 0.0;
      final crossAxisOffset = parentData is SliverGridParentData
          ? parentData.crossAxisOffset ?? 0.0
          : 0.0;

      switch (_growthAxisDirection(parent.constraints)) {
        case AxisDirection.down:
          dy += layoutOffset;
          dx += crossAxisOffset;
        case AxisDirection.up:
          dy -= layoutOffset + child.size.height;
          dx += crossAxisOffset;
        case AxisDirection.right:
          dx += layoutOffset;
          dy += crossAxisOffset;
        case AxisDirection.left:
          dx -= layoutOffset + child.size.width;
          dy += crossAxisOffset;
      }
    } else if (parentData is SliverPhysicalParentData) {
      // The main axis component of a physical paint offset follows the scroll
      // offset; only the cross axis one comes from layout.
      final axis = switch (parent) {
        RenderSliver() => parent.constraints.axis,
        RenderViewportBase() => parent.axis,
        _ => null,
      };

      switch (axis) {
        case Axis.vertical:
          dx += parentData.paintOffset.dx;
        case Axis.horizontal:
          dy += parentData.paintOffset.dy;
        case null:
          break;
      }
    }

    // Decided by layout too: a motion that leaves a presence is kept where it
    // was, and has not moved.
    if (child is _RenderStayPut) {
      final shift = child._shift;
      dx += shift.dx;
      dy += shift.dy;
    }

    if (parent is RenderSliver) {
      // `precedingScrollExtent` already accumulates the slivers that wrap this
      // one, so it is read once per viewport, on the innermost sliver.
      if (!innermostSliverCounted) {
        innermostSliverCounted = true;
        final preceding = parent.constraints.precedingScrollExtent;

        if (preceding.isFinite) {
          switch (_growthAxisDirection(parent.constraints)) {
            case AxisDirection.down:
              dy += preceding;
            case AxisDirection.up:
              dy -= preceding;
            case AxisDirection.right:
              dx += preceding;
            case AxisDirection.left:
              dx -= preceding;
          }
        }
      }
    } else if (parent is RenderAbstractViewport) {
      innermostSliverCounted = false;
    }

    if (parent is RenderMotionScope ||
        (parent is RenderMotion && !throughMotions)) {
      origin = parent;
      break;
    }

    // Between a sliver and its viewport, what remains to be added depends on
    // where the walk started: nothing there can be shared.
    if (cache != null && !innermostSliverCounted) {
      final known = cache[parent];

      if (known != null) {
        origin = known.origin;
        dx += known.position.dx;
        dy += known.position.dy;
        break;
      }

      (visited ??= []).add((parent, dx, dy));
    }

    child = parent;
    parent = child.parent;
  }

  if (cache != null && visited != null) {
    for (final (node, x, y) in visited) {
      cache[node] = (origin: origin, position: Offset(dx - x, dy - y));
    }
  }

  return (origin: origin, position: Offset(dx, dy));
}

AxisDirection _growthAxisDirection(SliverConstraints constraints) {
  return applyGrowthDirectionToAxisDirection(
    constraints.axisDirection,
    constraints.growthDirection,
  );
}

/// The transform from [node] to [target], an ancestor or null for the root:
/// the same as [RenderObject.getTransformTo], with what siblings have in
/// common worked out once per frame.
Matrix4 _computeTransformTo(RenderObject node, RenderObject? target) {
  final frame = _FrameCache.active;

  return frame == null
      ? node.getTransformTo(target)
      : _sharedTransform(node, target, frame.transformsTo(target)).transform;
}

/// The transform from [node] to [target], and whether it holds for the whole
/// frame. Below a motion it does not: motions settle where they are painted
/// one after the other, while the scene is prepared.
({Matrix4 transform, bool settled}) _sharedTransform(
  RenderObject node,
  RenderObject? target,
  Map<RenderObject, Matrix4> known,
) {
  final path = [node];
  var settled = true;

  for (
    var above = node.parent;
    above != null && !identical(above, target);
    above = above.parent
  ) {
    path.add(above);
    settled = settled && above is! RenderMotion;

    // Siblings meet at the objects that have several children: only those
    // are worth remembering.
    if (above is! ContainerRenderObjectMixin) {
      continue;
    }

    var transform = known[above];

    if (transform == null) {
      final fromAbove = _sharedTransform(above, target, known);
      transform = fromAbove.transform;

      if (fromAbove.settled) {
        known[above] = transform;
      } else {
        settled = false;
      }
    }

    final result = transform.clone();

    for (var index = path.length - 1; index > 0; index--) {
      path[index].applyPaintTransform(path[index - 1], result);
    }

    return (transform: result, settled: settled);
  }

  return (transform: node.getTransformTo(target), settled: settled);
}

/// What has already been worked out during the frame being drawn.
///
/// The items of a list share all their ancestors but a few: remembering where
/// those ancestors are turns one walk up the whole tree per item into a walk
/// of a few steps.
class _FrameCache {
  _FrameCache._();

  static final _FrameCache _instance = _FrameCache._();
  static bool _clearsAfterEachFrame = false;

  /// The cache, while it can be trusted: layout is final for the frame being
  /// drawn, and it is emptied once the frame is done.
  static _FrameCache? get active {
    final scheduler = SchedulerBinding.instance;

    if (scheduler.schedulerPhase != SchedulerPhase.persistentCallbacks) {
      return null;
    }

    if (!_clearsAfterEachFrame) {
      _clearsAfterEachFrame = true;
      // Registered after the one that draws the frame, hence run after it.
      scheduler
        ..addPersistentFrameCallback((_) => _instance._clear())
        // It is only called from the next frame on: this one needs its own.
        ..addPostFrameCallback((_) => _instance._clear());
    }

    return _instance;
  }

  /// Layout positions, by render object.
  final Map<RenderObject, _LayoutPosition> positions = Map.identity();

  /// The same, enclosing motions not being origins.
  final Map<RenderObject, _LayoutPosition> positionsThroughMotions =
      Map.identity();

  final Map<RenderObject?, Map<RenderObject, Matrix4>> _transforms =
      Map.identity();

  /// The transforms to [target], by render object.
  Map<RenderObject, Matrix4> transformsTo(RenderObject? target) {
    return _transforms[target] ??= Map.identity();
  }

  void _clear() {
    positions.clear();
    positionsThroughMotions.clear();
    _transforms.clear();
  }
}
