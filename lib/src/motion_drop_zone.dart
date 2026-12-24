part of '../in_motion.dart';

/// A place the items of the [MotionReorder] above can be dragged to, even when
/// it holds no item: the column of a board say.
///
/// An item takes the place of the one it is dragged to, which an empty place
/// does not have. A zone is as big as its child, and takes the items dragged
/// anywhere over it: after its last item, or when it has none, [onAppend] is
/// called. Everywhere else, [MotionReorder.onMove] still is.
///
/// ```dart
/// MotionDropZone<int>(
///   onAppend: (id) => setState(() {
///     for (final column in columns) {
///       column.remove(id);
///     }
///     columns[index].add(id);
///   }),
///   child: SizedBox(
///     width: 280,
///     height: double.infinity,
///     child: Column(children: cards),
///   ),
/// )
/// ```
///
/// Its child can be a sliver. It has to take some room even without items, so
/// show something there then: an empty `SliverList` cannot be dragged over.
class MotionDropZone<T extends Object> extends StatefulWidget {
  /// Creates a place items can be dragged to.
  const MotionDropZone({
    super.key,
    required this.onAppend,
    required this.child,
  });

  /// Called during a drag, with the [MotionDragHandle.id] of an item that
  /// comes from elsewhere: take it from where it is, add it after the last one
  /// here, and rebuild.
  ///
  /// To refuse an item, do nothing: it is not asked again until the item has
  /// left this zone.
  final ValueChanged<T> onAppend;

  /// The widget below this widget in the tree, which holds the items.
  final Widget child;

  @override
  State<MotionDropZone<T>> createState() => _MotionDropZoneState<T>();
}

class _MotionDropZoneState<T extends Object> extends State<MotionDropZone<T>> {
  _MotionReorderState<Object>? _reorder;

  void _append(Object id) => widget.onAppend(id as T);

  /// The place of this zone in the coordinate system of [top], or null when it
  /// is not on screen.
  Rect? _rectIn(RenderObject top) {
    final render = context.findRenderObject();

    if (render == null ||
        !render.attached ||
        (render is RenderBox && !render.hasSize) ||
        (render is RenderSliver && render.geometry == null)) {
      return null;
    }

    final transform = render.getTransformTo(top);
    final bounds = render is RenderBox
        ? Offset.zero & render.size
        : render.paintBounds;

    return transform.determinant() == 0 || bounds.isEmpty
        ? null
        : MatrixUtils.transformRect(transform, bounds);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reorder = context
        .dependOnInheritedWidgetOfExactType<_MotionReorderScope>()
        ?.state;
    assert(reorder != null, 'A MotionDropZone needs a MotionReorder above it.');
    _reorder = reorder?.._addZone(this);
  }

  @override
  void deactivate() {
    _reorder?._removeZone(this);
    super.deactivate();
  }

  @override
  Widget build(BuildContext context) {
    return _MotionDropZoneScope(state: this, child: widget.child);
  }
}

/// Lets the handles find the [MotionDropZone] they are in.
class _MotionDropZoneScope extends InheritedWidget {
  const _MotionDropZoneScope({required this.state, required super.child});

  final _MotionDropZoneState<Object> state;

  static _MotionDropZoneState<Object>? of(BuildContext context) {
    return context.getInheritedWidgetOfExactType<_MotionDropZoneScope>()?.state;
  }

  @override
  bool updateShouldNotify(_MotionDropZoneScope oldWidget) => false;
}
