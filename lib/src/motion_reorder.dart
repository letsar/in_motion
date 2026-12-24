part of '../in_motion.dart';

/// Called when the item [id] is dragged to the place of the item [targetId].
typedef MotionReorderCallback<T extends Object> =
    void Function(T id, T targetId);

/// Lets the `Motion` widgets below it be dragged to another place, in any
/// layout: a `Wrap`, a `Column`, a grid.
///
/// Each item is a [Motion] with a [MotionDragHandle] in it. The item follows
/// the pointer above the others, which make room as soon as [onMove]
/// changes their order, and travels to its place once let go of, with the
/// velocity of the pointer.
///
/// ```dart
/// MotionReorder<int>(
///   onMove: (id, targetId) {
///     setState(() => MotionReorder.move(ids, id, targetId));
///   },
///   child: Wrap(
///     children: [
///       for (final id in ids)
///         Motion(
///           key: ValueKey(id),
///           child: MotionDragHandle(id: id, child: Tile(id)),
///         ),
///     ],
///   ),
/// )
/// ```
///
/// To drag items to a place that may hold none, the columns of a board say,
/// put each one in a [MotionDropZone].
///
/// It works the same around a scroll view, or around any sliver of one, with
/// items built on demand: the content scrolls while an item is dragged near an
/// edge, and a [PageView] turns its pages. As for any `Motion` in a lazy list, give it a `findChildIndexCallback`,
/// [Motion.indexIn] say, or use a [LazyMotionPresence]: without it, items are
/// built anew at their new index, and jump there.
class MotionReorder<T extends Object> extends StatefulWidget {
  /// Creates a widget that lets the motions below it be reordered.
  const MotionReorder({
    super.key,
    required this.onMove,
    this.onDragStart,
    this.onDragEnd,
    this.onDragCancel,
    this.lift = const MotionLift(),
    required this.child,
  });

  /// Called during a drag, every time the dragged item reaches the place of
  /// another one, with the [MotionDragHandle.id] of both. It can be many times
  /// in one drag: save the new order in [onDragEnd].
  ///
  /// Move the first item to the index the second one has, and rebuild: [move]
  /// does it when both are in one list, [moveBetween] when they may be in
  /// different ones. When the order does not change, the dragged item goes back to its place in
  /// the end.
  final MotionReorderCallback<T> onMove;

  /// Called with the id of an item when it starts being dragged.
  final ValueChanged<T>? onDragStart;

  /// Called with the id of the dragged item when it is let go of, whether it
  /// has moved or not: the time to save the new order.
  ///
  /// A drag ends with either this or [onDragCancel]. When this widget is
  /// removed during a drag, it is this one, once the frame is over: check that
  /// your state is still `mounted` before calling `setState`.
  final ValueChanged<T>? onDragEnd;

  /// Called with the id of the dragged item when its drag is canceled: the
  /// system takes the pointer away, the escape key is pressed, or [cancel] is
  /// called.
  ///
  /// Go back to the order there was in [onDragStart], and rebuild: every
  /// item travels back to its place, the dragged one from where it is.
  ///
  /// ```dart
  /// onDragStart: (id) => before = [...ids],
  /// onDragCancel: (id) => setState(() => ids = before),
  /// ```
  ///
  /// Without it, there is no way back: a drag that is canceled ends where it
  /// is, with [onDragEnd].
  final ValueChanged<T>? onDragCancel;

  /// How an item shows that it can be dragged, once the
  /// [MotionDragHandle.delay] is over, and until it is let go of. By default,
  /// it grows a little and casts a shadow.
  final MotionLift lift;

  /// The widget below this widget in the tree, which holds the items.
  final Widget child;

  /// Moves [id] to the index [targetId] has in [ids], as [onMove] asks for.
  ///
  /// The list is changed in place: call it in `setState`. Nothing happens when
  /// one of the two is not in it.
  static void move<T>(List<T> ids, T id, T targetId) {
    final from = ids.indexOf(id);
    final to = ids.indexOf(targetId);

    if (from >= 0 && to >= 0 && from != to) {
      ids.insert(to, ids.removeAt(from));
    }
  }

  /// Moves [id] to the place of [targetId], as [onMove] asks for, when each can
  /// be in any of the [lists]: the columns of a board say.
  ///
  /// The lists are changed in place: call it in `setState`. Nothing happens
  /// when one of the two is in none of them.
  static void moveBetween<T>(Iterable<List<T>> lists, T id, T targetId) {
    List<T>? from;
    List<T>? to;

    for (final list in lists) {
      from ??= list.contains(id) ? list : null;
      to ??= list.contains(targetId) ? list : null;
    }

    if (from == null || to == null || id == targetId) {
      return;
    }

    // Read first: in one list, the item takes the index the other one had.
    final index = to.indexOf(targetId);
    from.remove(id);
    to.insert(index, id);
  }

  /// Cancels the drag under way in the nearest [MotionReorder] above
  /// [context], as the escape key does. Returns whether there was one.
  static bool cancel(BuildContext context) {
    final reorder = context
        .getInheritedWidgetOfExactType<_MotionReorderScope>()
        ?.state;
    assert(reorder != null, 'There is no MotionReorder above this context.');

    return reorder?._cancelDrag() ?? false;
  }

  @override
  State<MotionReorder<T>> createState() => _MotionReorderState<T>();
}

/// Where layout puts an item, in the coordinate system of the [MotionReorder],
/// whatever its motion is doing.
typedef _Slot = ({RenderMotion motion, Matrix4 transform, Rect rect});

/// Where an item can go.
sealed class _Target {
  const _Target();
}

/// To the place of the item [id].
final class _ItemPlace extends _Target {
  const _ItemPlace(this.id);

  final Object id;
}

/// After the last item of [zone].
final class _ZoneEnd extends _Target {
  const _ZoneEnd(this.zone);

  final _MotionDropZoneState<Object> zone;
}

class _MotionReorderState<T extends Object> extends State<MotionReorder<T>>
    with TickerProviderStateMixin {
  final Set<_MotionDragHandleState> _handles = {};
  final Set<_MotionDropZoneState<Object>> _zones = {};
  _MotionReorderDrag? _drag;

  /// The zone asked to take the dragged item, until the pointer leaves it. It
  /// may have refused.
  _MotionDropZoneState<Object>? _askedZone;

  /// Whether the drag was canceled, and the dragged item is about to be let
  /// go of, once back where it comes from.
  bool _isCanceling = false;

  /// Whether [MotionReorder.onMove] was called and its effect on layout is
  /// still to come: it comes with the next scene.
  bool get _awaitsLayout => _awaitedScene == _SceneCounter.current;
  int _awaitedScene = -1;

  /// How many times in a row the dragged item took the place of each item it
  /// has not stopped reaching since.
  ///
  /// Once is not always enough: when layout moves the other item, the place
  /// before it can be nearer to the pointer than the one after it. Twice and
  /// still there, the two would keep trading places: the other one has to be
  /// left before it can be a target again.
  final Map<Object, int> _taken = {};

  /// The same since the pointer last moved, whether the items were left or
  /// not: what a pointer at rest asks for has an end.
  final Map<Object, int> _takenAtRest = {};

  static const int _maxTimes = 2;

  bool _semanticsScheduled = false;
  bool _seekScheduled = false;

  late final _ReorderScroller _scroller;

  @override
  void initState() {
    super.initState();
    _scroller = _ReorderScroller(this, onScrolled: _onScrolled);
    SemanticsBinding.instance.addSemanticsEnabledListener(_refreshSemantics);
  }

  @override
  void dispose() {
    SemanticsBinding.instance.removeSemanticsEnabledListener(_refreshSemantics);
    HardwareKeyboard.instance.removeHandler(_onKey);
    _abandonDrag();

    for (final lift in [..._lifts]) {
      lift.dispose();
    }

    _scroller.dispose();
    super.dispose();
  }

  /// Ends the drag under way, if any: this widget is being removed.
  void _abandonDrag() {
    final drag = _drag;

    if (drag == null) {
      return;
    }

    _drag = null;
    drag.dispose();
    // It was already told about a canceled drag.
    final onDragEnd = _isCanceling ? null : widget.onDragEnd;

    // The tree cannot change while widgets are removed from it.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      drag.motion._drop(Offset.zero);
      onDragEnd?.call(drag.id as T);
    });
  }

  void _add(_MotionDragHandleState handle) {
    _handles.add(handle);
    // A newcomer that stands for the dragged item is its successor, even while
    // the previous one is still there: a list may be updated before another.
    _handOver(newcomer: handle);
    _refreshSemantics();
  }

  void _remove(_MotionDragHandleState handle) {
    _handles.remove(handle);
    _handOver();
    _refreshSemantics();
  }

  void _addZone(_MotionDropZoneState<Object> zone) {
    _zones.add(zone);
    _refreshSemantics();
  }

  void _removeZone(_MotionDropZoneState<Object> zone) {
    _zones.remove(zone);
    _refreshSemantics();
  }

  bool _isDragging(_MotionDragHandleState handle) {
    return identical(_drag?.handle, handle);
  }

  /// Leaves the dragged item to the widgets that stand for it now, if those it
  /// was picked up with are gone, or stand for another item.
  ///
  /// A lazy list builds an item anew when it cannot tell its new index, and so
  /// does any parent when an item comes from another one without a global key.
  void _handOver({_MotionDragHandleState? newcomer}) {
    final drag = _drag;

    if (drag == null) {
      return;
    }

    final succeeds = newcomer != null && newcomer.widget.id == drag.id;

    if (!succeeds && _stands(drag.handle)) {
      return;
    }

    for (final handle in succeeds ? [newcomer] : _handles) {
      final motion = handle.widget.id == drag.id
          ? handle.context.findAncestorRenderObjectOfType<RenderMotion>()
          : null;

      if (motion != null) {
        if (!identical(motion, drag.motion)) {
          motion._holdFrom(drag.motion, drag.held);
          drag.motion._release();
          drag.lift.motion = motion;
        }

        drag
          ..handle = handle
          ..motion = motion;
        _scheduleSeek();
        return;
      }
    }

    // They may be built later in this frame. If not, the item was removed.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (identical(drag, _drag) && !_stands(drag.handle)) {
        // The callback was already called for a canceled drag.
        _isCanceling ? _letGo(drag, Offset.zero) : _end(drag, Offset.zero);
      }
    });
  }

  /// Whether [handle] is there and still that of the dragged item.
  bool _stands(_MotionDragHandleState handle) {
    return _handles.contains(handle) && handle.widget.id == _drag?.id;
  }

  void _onScrolled() {
    _takenAtRest.clear();
    _scheduleSeek();
  }

  /// Looks for a new place once layout is final.
  void _scheduleSeek() {
    if (_seekScheduled) {
      return;
    }

    _seekScheduled = true;
    WidgetsBinding.instance
      ..addPostFrameCallback((_) {
        _seekScheduled = false;

        if (mounted) {
          _seekTarget();
        }
      })
      ..scheduleFrame();
  }

  @override
  void didUpdateWidget(MotionReorder<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    _refreshSemantics();
  }

  /// The directions an item can be moved in depend on layout, which is only
  /// known once the frame is over, while the semantics can be asked for in the
  /// middle of it.
  void _refreshSemantics() {
    if (_semanticsScheduled || !SemanticsBinding.instance.semanticsEnabled) {
      return;
    }

    _semanticsScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _semanticsScheduled = false;

      if (!mounted) {
        return;
      }

      for (final handle in _handles) {
        final render = handle.context.findRenderObject();

        if (render is _RenderHandleSemantics) {
          render.actions = _semanticsActionsOf(handle);
        }
      }
    });
  }

  /// Whether the item of [handle] was removed, and is leaving a
  /// [MotionPresence] or a [LazyMotionPresence].
  static bool _isLeaving(_MotionDragHandleState handle) {
    for (
      var node = handle.context.findRenderObject();
      node != null && node is! RenderAbstractViewport;
      node = node.parent
    ) {
      if (node is _RenderStayPut ||
          (node is _RenderLeavingExtent && node._leaving)) {
        return true;
      }
    }

    return false;
  }

  /// The place of the item [handle] is in, or null when it has none: it is
  /// leaving, was never laid out, or is kept alive out of sight by a lazy
  /// list.
  _Slot? _slotOf(_MotionDragHandleState handle) {
    if (!mounted || !_handles.contains(handle)) {
      return null;
    }

    final top = context.findRenderObject();
    RenderMotion? motion;
    var inTree = false;

    for (
      var node = handle.context.findRenderObject();
      node != null;
      node = node.parent
    ) {
      if (node is _RenderStayPut ||
          (node is _RenderLeavingExtent && node._leaving)) {
        return null;
      }

      if (node is RenderMotion) {
        motion ??= node;
      }

      if (identical(node, top)) {
        inTree = true;
        break;
      }
    }

    if (!inTree || motion == null || !motion.attached || !motion.hasSize) {
      return null;
    }

    final transform = motion.getTransformTo(top);

    if (transform.determinant() == 0) {
      return null;
    }

    return (
      motion: motion,
      transform: transform,
      rect: MatrixUtils.transformRect(transform, Offset.zero & motion.size),
    );
  }

  /// Starts dragging the item of [handle], if no other one is.
  Drag? _start(_MotionDragHandleState handle, Offset pointer) {
    assert(
      handle.context.findAncestorRenderObjectOfType<RenderMotion>() != null,
      'A MotionDragHandle drags the Motion it is in: put one between it and '
      'the MotionReorder.',
    );
    final motion = _drag == null ? _slotOf(handle)?.motion : null;
    final held = motion?._hold(pointer);

    if (motion == null || held == null) {
      return null;
    }

    _taken.clear();
    _takenAtRest.clear();
    _askedZone = null;
    final drag = _drag = _MotionReorderDrag(
      this,
      handle,
      motion,
      pointer,
      held,
      _raise(motion),
    );
    _scroller
      ..start(pointer)
      ..follow(handle.context, pointer);
    HardwareKeyboard.instance.addHandler(_onKey);
    // Even if it is scrolled out of sight.
    handle._updateKeepAlive();
    widget.onDragStart?.call(handle.widget.id as T);

    return drag;
  }

  /// The items in hand, or that come down again.
  final Set<_ItemLift> _lifts = {};

  /// Shows that [motion] is in hand.
  _ItemLift _raise(RenderMotion motion) {
    // Caught again on its way down: it goes on from there.
    final from = motion._lift?.value ?? 0;

    for (final lift in [..._lifts]) {
      if (identical(lift.motion, motion)) {
        lift.dispose();
      }
    }

    final style = widget.lift;
    final lift = _ItemLift(
      motion,
      style,
      AnimationController(
        vsync: this,
        duration: MotionDefaults._reducesMotion(context)
            ? Duration.zero
            : style.duration,
        value: from,
        animationBehavior: AnimationBehavior.preserve,
      ),
      onDisposed: _lifts.remove,
    );
    _lifts.add(lift);

    return lift..controller.forward();
  }

  bool _onKey(KeyEvent event) {
    return event is KeyDownEvent &&
        event.logicalKey == LogicalKeyboardKey.escape &&
        _cancelDrag();
  }

  void _update(_MotionReorderDrag drag) {
    if (!identical(drag, _drag) || _isCanceling) {
      return;
    }

    drag.motion._dragTo(drag.pointer);

    if (_stands(drag.handle)) {
      _scroller.follow(drag.handle.context, drag.pointer);
    }

    _takenAtRest.clear();
    _seekTarget();
  }

  void _end(_MotionReorderDrag drag, Offset velocity) {
    if (!identical(drag, _drag) || _isCanceling) {
      return;
    }

    _letGo(drag, velocity);
    widget.onDragEnd?.call(drag.id as T);
  }

  bool _cancelDrag() {
    final drag = _drag;

    if (drag == null || _isCanceling) {
      return false;
    }

    _cancel(drag);

    return true;
  }

  void _cancel(_MotionReorderDrag drag) {
    if (!identical(drag, _drag) || _isCanceling) {
      return;
    }

    final onDragCancel = widget.onDragCancel;

    if (onDragCancel == null) {
      _end(drag, Offset.zero);
      return;
    }

    // Other widgets may stand for the item where it goes back to: it stays in
    // hand until they are there to take it over.
    _isCanceling = true;
    _scroller.stop();
    WidgetsBinding.instance
      ..addPostFrameCallback((_) {
        if (mounted && identical(drag, _drag)) {
          _letGo(drag, Offset.zero);
        }
      })
      ..scheduleFrame();
    onDragCancel(drag.id as T);
    _refreshSemantics();
  }

  void _letGo(_MotionReorderDrag drag, Offset velocity) {
    _drag = null;
    _isCanceling = false;
    HardwareKeyboard.instance.removeHandler(_onKey);
    _scroller.stop();
    drag
      ..motion._drop(velocity)
      ..lift.lower()
      ..dispose();

    // Not at once: at the end of a frame, a lazy list may still have to hear
    // that an item built in it was to be kept.
    scheduleMicrotask(() {
      if (drag.handle.mounted && _handles.contains(drag.handle)) {
        drag.handle._updateKeepAlive();
      }
    });
  }

  /// Gives the dragged item the place it has reached, if any.
  void _seekTarget() {
    final drag = _drag;

    if (drag == null || _awaitsLayout || _isCanceling) {
      return;
    }

    if (!_stands(drag.handle)) {
      return;
    }

    if (_isLeaving(drag.handle)) {
      _end(drag, Offset.zero);
      return;
    }

    _scroller.follow(drag.handle.context, drag.pointer);
    final target = _targetOf(drag);

    if (target == null) {
      return;
    }

    if (target case _ItemPlace(:final id)) {
      _taken.update(id, (times) => times + 1, ifAbsent: () => 1);
      _takenAtRest.update(id, (times) => times + 1, ifAbsent: () => 1);
    }

    _awaitedScene = _SceneCounter.current;
    // The item may have reached further than the place it has just taken.
    _scheduleSeek();
    _move(drag.id, target);
  }

  /// Asks for the item [id] to be moved to [target].
  void _move(Object id, _Target target) {
    switch (target) {
      case _ItemPlace(id: final targetId):
        widget.onMove(id as T, targetId as T);
      case _ZoneEnd(:final zone):
        zone._append(id);
    }

    _refreshSemantics();
  }

  /// The place the dragged item has reached, if any.
  ///
  /// Over a [MotionDropZone], only what is in it counts.
  _Target? _targetOf(_MotionReorderDrag drag) {
    final zone = _zoneAt(drag.pointer);

    if (!identical(zone, _askedZone)) {
      _askedZone = null;
    }

    if (zone == null ||
        identical(zone, _MotionDropZoneScope.of(drag.handle.context))) {
      final id = _itemReachedBy(drag, zone);

      return id == null ? null : _ItemPlace(id);
    }

    if (_askedZone != null) {
      return null;
    }

    _askedZone = zone;

    return _entryOf(zone, drag);
  }

  /// The zone under [pointer], in global coordinates: the smallest one when
  /// they are nested.
  _MotionDropZoneState<Object>? _zoneAt(Offset pointer) {
    if (_zones.isEmpty) {
      return null;
    }

    final top = context.findRenderObject();
    final fromGlobal = top == null
        ? null
        : Matrix4.tryInvert(top.getTransformTo(null));

    if (top == null || fromGlobal == null) {
      return null;
    }

    final position = MatrixUtils.transformPoint(fromGlobal, pointer);
    _MotionDropZoneState<Object>? found;
    var smallest = double.infinity;

    for (final zone in _zones) {
      final rect = zone._rectIn(top);

      if (rect != null &&
          rect.contains(position) &&
          rect.width * rect.height < smallest) {
        smallest = rect.width * rect.height;
        found = zone;
      }
    }

    return found;
  }

  /// Where the dragged item enters [zone]: at the place of the item nearest to
  /// the pointer, or after the last one when the pointer is past all of them.
  _Target _entryOf(_MotionDropZoneState<Object> zone, _MotionReorderDrag drag) {
    Object? nearest;
    var shortest = double.infinity;
    var isPastAll = true;

    for (final handle in _handles) {
      final motion = handle.widget.id != drag.id && _isIn(handle, zone)
          ? _slotOf(handle)?.motion
          : null;

      if (motion == null) {
        continue;
      }

      // Those out of sight count too: the last one shown is not the last one.
      isPastAll = isPastAll && _isPast(motion, drag.pointer);

      if (!_ReorderScroller.shows(motion)) {
        continue;
      }

      final center = motion.localToGlobal(motion.size.center(Offset.zero));
      final distance = (center - drag.pointer).distanceSquared;

      if (distance < shortest) {
        shortest = distance;
        nearest = handle.widget.id;
      }
    }

    return isPastAll || nearest == null ? _ZoneEnd(zone) : _ItemPlace(nearest);
  }

  bool _isIn(_MotionDragHandleState handle, _MotionDropZoneState<Object> zone) {
    return identical(_MotionDropZoneScope.of(handle.context), zone);
  }

  /// Whether [pointer] comes after [motion] in reading order, or in the
  /// direction the list it is in grows in.
  bool _isPast(RenderMotion motion, Offset pointer) {
    final position = motion.globalToLocal(pointer);
    final viewport = RenderAbstractViewport.maybeOf(motion);
    final direction = viewport is RenderViewportBase
        ? viewport.axisDirection
        : AxisDirection.down;
    final size = motion.size;
    final growsUp = direction == AxisDirection.up;
    final growsLeft =
        direction == AxisDirection.left ||
        (direction != AxisDirection.right &&
            Directionality.maybeOf(context) == TextDirection.rtl);
    final isBelow = position.dy > size.height;
    final isAbove = position.dy < 0;

    if (growsUp ? isAbove : isBelow) {
      return true;
    }

    return !isBelow &&
        !isAbove &&
        (growsLeft ? position.dx < 0 : position.dx > size.width);
  }

  /// The id of the item whose place the dragged one has reached, if any, among
  /// those of [zone] when there is one.
  Object? _itemReachedBy(
    _MotionReorderDrag drag,
    _MotionDropZoneState<Object>? zone,
  ) {
    final own = _slotOf(drag.handle);
    // Out of sight, scrolled away faster than it could follow: it joins the
    // item under the pointer.
    final center = own == null
        ? null
        : MatrixUtils.transformRect(
            own.transform,
            own.motion._pose.frameFor(own.motion.size),
          ).center;
    Object? target;
    var shortest = double.infinity;

    for (final handle in _handles) {
      final id = handle.widget.id;
      final slot = id == drag.id || (zone != null && !_isIn(handle, zone))
          ? null
          : _slotOf(handle);

      if (slot == null || !_ReorderScroller.shows(slot.motion)) {
        continue;
      }

      // An item in hand may still be changing size, or be shown bigger. What
      // it reaches depends on the size it has in layout.
      if (own != null &&
          center != null &&
          !_reaches(
            Rect.fromCenter(
              center: center,
              width: own.rect.width,
              height: own.rect.height,
            ),
            own.rect,
            slot.rect,
          )) {
        _taken.remove(id);
        continue;
      }

      final distance = center == null
          ? (slot.motion.localToGlobal(slot.motion.size.center(Offset.zero)) -
                    drag.pointer)
                .distanceSquared
          : (slot.rect.center - center).distanceSquared;

      if (distance < shortest &&
          (_taken[id] ?? 0) < _maxTimes &&
          (_takenAtRest[id] ?? 0) < _maxTimes) {
        shortest = distance;
        target = id;
      }
    }

    return target;
  }

  /// Whether an item whose place is [from], painted in [frame], has reached
  /// the place [to] of another one.
  ///
  /// On the axes that set the two places apart, its leading edge has to pass
  /// the middle of the other one. In a row or a column, going back takes the
  /// same way in the other direction, whatever the sizes of the two items.
  static bool _reaches(Rect frame, Rect from, Rect to) {
    return _reachesOn((frame.left, frame.right), (from.left, from.right), (
          to.left,
          to.right,
        )) &&
        _reachesOn((frame.top, frame.bottom), (from.top, from.bottom), (
          to.top,
          to.bottom,
        ));
  }

  static bool _reachesOn(
    (double, double) frame,
    (double, double) from,
    (double, double) to,
  ) {
    final middle = (to.$1 + to.$2) / 2;

    if (_isAfter(to, from)) {
      return frame.$2 > middle;
    }

    if (_isAfter(from, to)) {
      return frame.$1 < middle;
    }

    return frame.$2 > to.$1 && frame.$1 < to.$2;
  }

  /// Whether [other] starts where [one] ends, or further, give or take the
  /// rounding errors of layout.
  static bool _isAfter((double, double) other, (double, double) one) {
    return other.$1 > one.$2 - precisionErrorTolerance;
  }

  /// What a screen reader can do with the item of [handle]: take the place of
  /// the nearest item on each side.
  Map<CustomSemanticsAction, VoidCallback> _semanticsActionsOf(
    _MotionDragHandleState handle,
  ) {
    final own = _slotOf(handle)?.rect;
    final localizations =
        Localizations.of<WidgetsLocalizations>(context, WidgetsLocalizations) ??
        const DefaultWidgetsLocalizations();

    if (own == null) {
      return const {};
    }

    final labels = {
      AxisDirection.up: localizations.reorderItemUp,
      AxisDirection.down: localizations.reorderItemDown,
      AxisDirection.left: localizations.reorderItemLeft,
      AxisDirection.right: localizations.reorderItemRight,
    };

    return {
      for (final MapEntry(key: direction, value: label) in labels.entries)
        if (_nextTo(handle, own, direction) != null)
          CustomSemanticsAction(label: label): () => _step(handle, direction),
    };
  }

  /// Gives the item of [handle] the place of the next one in [direction].
  void _step(_MotionDragHandleState handle, AxisDirection direction) {
    final own = _slotOf(handle)?.rect;
    final target = own == null ? null : _nextTo(handle, own, direction);

    if (target == null || _drag != null) {
      return;
    }

    final id = handle.widget.id as T;
    widget.onDragStart?.call(id);
    _move(id, target);
    widget.onDragEnd?.call(id);
  }

  /// What is next to [own], the place of the item of [handle], in [direction]:
  /// another item, or a zone without any there.
  _Target? _nextTo(
    _MotionDragHandleState handle,
    Rect own,
    AxisDirection direction,
  ) {
    _MotionDragHandleState? item;
    var itemGap = 0.0;
    var shortest = double.infinity;

    for (final other in _handles) {
      final rect = other.widget.id == handle.widget.id
          ? null
          : _slotOf(other)?.rect;
      final gap = rect == null ? null : _gapTo(own, rect, direction);

      if (rect == null || gap == null) {
        continue;
      }

      final distance = (rect.center - own.center).distanceSquared;

      if (distance < shortest) {
        shortest = distance;
        itemGap = gap;
        item = other;
      }
    }

    final top = context.findRenderObject();
    _MotionDropZoneState<Object>? zone;
    var zoneGap = double.infinity;

    for (final other in _zones) {
      final rect = top == null || _isIn(handle, other)
          ? null
          : other._rectIn(top);
      final gap = rect == null ? null : _gapTo(own, rect, direction);

      if (gap != null && gap < zoneGap) {
        zoneGap = gap;
        zone = other;
      }
    }

    if (zone != null &&
        (item == null || (!_isIn(item, zone) && zoneGap < itemGap))) {
      return _ZoneEnd(zone);
    }

    return item == null ? null : _ItemPlace(item.widget.id);
  }

  /// How far [other] is from [own] in [direction], or null when it is not
  /// facing it on that side.
  static double? _gapTo(Rect own, Rect other, AxisDirection direction) {
    final horizontal = ((own.left, own.right), (other.left, other.right));
    final vertical = ((own.top, own.bottom), (other.top, other.bottom));
    final (along, across) = switch (direction) {
      AxisDirection.left || AxisDirection.right => (horizontal, vertical),
      AxisDirection.up || AxisDirection.down => (vertical, horizontal),
    };
    final isAhead = switch (direction) {
      AxisDirection.right || AxisDirection.down => _isAfter(along.$2, along.$1),
      AxisDirection.left || AxisDirection.up => _isAfter(along.$1, along.$2),
    };
    final isAside =
        _isAfter(across.$1, across.$2) || _isAfter(across.$2, across.$1);

    if (!isAhead || isAside) {
      return null;
    }

    return switch (direction) {
      AxisDirection.right || AxisDirection.down => along.$2.$1 - along.$1.$2,
      AxisDirection.left || AxisDirection.up => along.$1.$1 - along.$2.$2,
    };
  }

  @override
  Widget build(BuildContext context) {
    return _MotionReorderScope(state: this, child: widget.child);
  }
}

/// Lets the handles find the [MotionReorder] above them, and the motions know
/// that they may be dragged.
class _MotionReorderScope extends InheritedWidget {
  const _MotionReorderScope({required this.state, required super.child});

  final _MotionReorderState<Object> state;

  static bool isAbove(BuildContext context) {
    return context.getInheritedWidgetOfExactType<_MotionReorderScope>() != null;
  }

  @override
  bool updateShouldNotify(_MotionReorderScope oldWidget) {
    return !identical(oldWidget.state, state);
  }
}

/// Makes an item rise as it is picked up, and come down once let go of.
class _ItemLift {
  _ItemLift(
    this._motion,
    MotionLift style,
    this.controller, {
    required this.onDisposed,
  }) : effect = _LiftEffect(style) {
    controller.addListener(_apply);
    _motion._lift = effect;
    _apply();
  }

  final _LiftEffect effect;
  final AnimationController controller;
  final void Function(_ItemLift lift) onDisposed;
  bool _disposed = false;

  RenderMotion _motion;
  RenderMotion get motion => _motion;

  /// Another widget stands for the item from now on.
  set motion(RenderMotion value) {
    _motion._lift = null;
    _motion = value.._lift = effect;
  }

  void _apply() {
    effect.value = effect.style.curve.transform(controller.value);
    SchedulerBinding.instance.scheduleFrame();
  }

  void lower() {
    controller.reverse().whenCompleteOrCancel(dispose);
  }

  void dispose() {
    if (_disposed) {
      return;
    }

    _disposed = true;

    if (identical(_motion._lift, effect)) {
      _motion._lift = null;
    }

    onDisposed(this);
    controller.dispose();
    effect.dispose();
    SchedulerBinding.instance.scheduleFrame();
  }
}

/// An item on its way in the hand of a pointer.
class _MotionReorderDrag extends Drag {
  _MotionReorderDrag(
    this.reorder,
    this.handle,
    this.motion,
    this.pointer,
    this._start,
    this.lift,
  ) : id = handle.widget.id,
      _recognizer = handle._recognizer;

  final _MotionReorderState<Object> reorder;
  final Object id;

  /// The widgets that stand for the item. Others can take over on the way.
  _MotionDragHandleState handle;
  RenderMotion motion;

  /// What shows that the item is in hand.
  final _ItemLift lift;

  /// How the pointer took the item.
  final _Held _start;

  /// How the pointer holds it now.
  _Held get held => (pointer: pointer, grip: _start.grip, size: _start.size);

  /// What follows the pointer. It belongs to the handle the item was picked up
  /// with, or to this drag once that handle is gone.
  final MultiDragGestureRecognizer? _recognizer;
  bool _ownsRecognizer = false;

  /// Takes [recognizer] from a handle that goes away, if this drag needs it.
  bool keeps(MultiDragGestureRecognizer? recognizer) {
    if (recognizer == null || !identical(recognizer, _recognizer)) {
      return false;
    }

    return _ownsRecognizer = true;
  }

  void dispose() {
    if (_ownsRecognizer) {
      _ownsRecognizer = false;
      _recognizer?.dispose();
    }
  }

  /// Where the pointer is, in global coordinates.
  Offset pointer;

  @override
  void update(DragUpdateDetails details) {
    // The first one covers what the pointer did before the gesture was
    // recognized, and gives the position it had then.
    pointer += details.delta;
    reorder._update(this);
  }

  @override
  void end(DragEndDetails details) {
    reorder._end(this, details.velocity.pixelsPerSecond);
  }

  @override
  void cancel() => reorder._cancel(this);
}

/// The part of an item that drags it: the [Motion] it is in follows the
/// pointer, and takes the place of the other items of the [MotionReorder]
/// above as it reaches them.
///
/// Wrap the whole content of the item, or only a part of it, a grip say.
///
/// Screen readers offer to move the item one place up, down, left or right.
/// For that, what is in the handle is read as a single element: in an item
/// with several buttons, wrap only a grip.
class MotionDragHandle extends StatefulWidget {
  /// Creates the part of an item that drags it.
  const MotionDragHandle({
    super.key,
    required this.id,
    this.enabled = true,
    this.delay = Duration.zero,
    this.enableFeedback = true,
    required this.child,
  });

  /// Tells the item from the others of the [MotionReorder] above.
  final Object id;

  /// Whether the item takes part in the [MotionReorder] above. When false, it
  /// is as if there was no handle: the item cannot be dragged, and the others
  /// do not take its place. A drag of this item under way ends.
  final bool enabled;

  /// How long the pointer has to stay down before the item can be dragged.
  ///
  /// By default, the item is dragged as soon as the pointer moves. When items
  /// fill a scroll view, that keeps a finger from scrolling it: use
  /// [kLongPressTimeout] there.
  final Duration delay;

  /// Whether the device vibrates when the [delay] is over, as for a long press
  /// on the platforms that do, to tell that the item can be dragged. There is
  /// nothing to tell without a delay.
  final bool enableFeedback;

  /// The widget below this widget in the tree.
  final Widget child;

  @override
  State<MotionDragHandle> createState() => _MotionDragHandleState();
}

class _MotionDragHandleState extends State<MotionDragHandle>
    with AutomaticKeepAliveClientMixin {
  _MotionReorderState<Object>? _reorder;
  MultiDragGestureRecognizer? _recognizer;

  // A lazy list disposes of what is scrolled away.
  @override
  bool get wantKeepAlive => _reorder?._isDragging(this) ?? false;

  void _updateKeepAlive() => updateKeepAlive();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reorder = context
        .dependOnInheritedWidgetOfExactType<_MotionReorderScope>()
        ?.state;
    assert(
      reorder != null,
      'A MotionDragHandle needs a MotionReorder above it.',
    );

    // Already removed from the previous one, if any.
    _reorder = reorder;

    if (widget.enabled) {
      reorder?._add(this);
    }
  }

  @override
  void didUpdateWidget(MotionDragHandle oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (widget.delay != oldWidget.delay) {
      _disposeRecognizer();
    }

    if (widget.enabled != oldWidget.enabled) {
      widget.enabled ? _reorder?._add(this) : _reorder?._remove(this);
    }

    if (widget.id != oldWidget.id) {
      _reorder?._handOver();
      updateKeepAlive();
    }

    _reorder?._refreshSemantics();
  }

  // It may only be moving to another parent, still in the hand of the
  // pointer: it is then added again as its dependencies change.
  @override
  void deactivate() {
    _reorder?._remove(this);
    super.deactivate();
  }

  @override
  void dispose() {
    _disposeRecognizer();
    super.dispose();
  }

  void _disposeRecognizer() {
    if (!(_reorder?._drag?.keeps(_recognizer) ?? false)) {
      _recognizer?.dispose();
    }

    _recognizer = null;
  }

  Drag? _onStart(Offset position) {
    final drag = _reorder?._start(this, position);

    if (drag != null && widget.enableFeedback && widget.delay > Duration.zero) {
      Feedback.forLongPress(context);
    }

    return drag;
  }

  void _onPointerDown(PointerDownEvent event) {
    final recognizer = _recognizer ??= widget.delay == Duration.zero
        ? ImmediateMultiDragGestureRecognizer(debugOwner: this)
        : DelayedMultiDragGestureRecognizer(
            delay: widget.delay,
            debugOwner: this,
          );
    recognizer
      ..gestureSettings = MediaQuery.maybeGestureSettingsOf(context)
      ..onStart = _onStart
      ..addPointer(event);
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);

    return _HandleSemantics(
      enabled: widget.enabled,
      child: Listener(
        behavior: widget.enabled
            ? HitTestBehavior.opaque
            : HitTestBehavior.deferToChild,
        onPointerDown: widget.enabled ? _onPointerDown : null,
        child: widget.child,
      ),
    );
  }
}

/// Offers to screen readers the actions the [MotionReorder] gives it, once
/// layout tells which ones there are.
class _HandleSemantics extends SingleChildRenderObjectWidget {
  const _HandleSemantics({required this.enabled, super.child});

  final bool enabled;

  @override
  _RenderHandleSemantics createRenderObject(BuildContext context) {
    return _RenderHandleSemantics(enabled: enabled);
  }

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderHandleSemantics renderObject,
  ) {
    renderObject.enabled = enabled;
  }
}

class _RenderHandleSemantics extends RenderProxyBox {
  _RenderHandleSemantics({required bool enabled}) : _enabled = enabled;

  bool _enabled;
  set enabled(bool value) {
    if (value != _enabled) {
      _enabled = value;
      markNeedsSemanticsUpdate();
    }
  }

  Map<CustomSemanticsAction, VoidCallback> _actions = const {};

  // The callbacks look for their target when they are called: only what is
  // offered matters.
  set actions(Map<CustomSemanticsAction, VoidCallback> value) {
    if (!setEquals(value.keys.toSet(), _actions.keys.toSet())) {
      _actions = value;
      markNeedsSemanticsUpdate();
    }
  }

  @override
  void describeSemanticsConfiguration(SemanticsConfiguration config) {
    super.describeSemanticsConfiguration(config);

    if (!_enabled) {
      return;
    }

    config
      ..isSemanticBoundary = true
      ..isMergingSemanticsOfDescendants = true;

    if (_actions.isNotEmpty) {
      config.customSemanticsActions = _actions;
    }
  }
}
