part of '../in_motion.dart';

/// Builds the widget of an item of a [LazyMotionPresence].
typedef MotionItemBuilder<T> = Widget Function(BuildContext context, T item);

/// Builds the lazy widget that shows the items of a [LazyMotionPresence].
typedef LazyMotionPresenceBuilder =
    Widget Function(BuildContext context, SliverChildDelegate delegate);

/// The lazy counterpart of [MotionPresence]: items travel when their order
/// changes and animate in and out when they are added and removed, while only
/// the ones near the viewport are built.
///
/// Hand it the current items; it works out what changed since the previous
/// build and gives [builder] a [SliverChildDelegate], which every lazy widget
/// accepts: `ListView.custom`, `GridView.custom`, `SliverList`, `SliverGrid`,
/// `SliverFixedExtentList`, and those of other packages.
///
/// ```dart
/// LazyMotionPresence<Message>(
///   items: messages,
///   idOf: (message) => message.id,
///   itemBuilder: (context, message) => MessageTile(message),
///   builder: (context, delegate) {
///     return ListView.custom(childrenDelegate: delegate);
///   },
/// )
/// ```
///
/// A removed item keeps being painted where it was, with its state, until its
/// exit transition completes. Where the layout lets an item have any extent
/// (`ListView.custom`, `SliverList`), it stops taking room at once and the
/// items after it close the gap while it fades. Where the layout imposes the
/// extent (grids, fixed extent lists), it keeps its slot until it is gone and
/// the gap closes then.
///
/// Every item is wrapped in a [Motion]; there is no key and no
/// `findChildIndexCallback` to provide.
class LazyMotionPresence<T> extends StatefulWidget {
  /// Creates a widget that animates the changes of a lazy list of [items].
  const LazyMotionPresence({
    super.key,
    required this.items,
    required this.idOf,
    required this.itemBuilder,
    required this.builder,
    this.spec,
    this.resize = MotionResize.morph,
    this.borderRadius = BorderRadius.zero,
    this.duration = const Duration(milliseconds: 300),
    this.reverseDuration,
    this.curve = Curves.easeOut,
    this.reverseCurve = Curves.easeIn,
    this.transitionBuilder = MotionPresence.defaultTransitionBuilder,
    this.animateInitial = false,
  });

  /// The items to show, in order.
  final List<T> items;

  /// What identifies an item across builds. Two items must not share an id.
  final Object Function(T item) idOf;

  /// Builds the widget of an item.
  final MotionItemBuilder<T> itemBuilder;

  /// Builds the lazy widget, from the delegate that provides the items.
  final LazyMotionPresenceBuilder builder;

  /// How items travel. Defaults to the spec of the nearest [MotionDefaults].
  final MotionSpec? spec;

  /// What happens when the size of an item changes. See [Motion.resize].
  final MotionResize resize;

  /// The corners of the frame an item is shown through while its size changes.
  /// See [Motion.borderRadius].
  final BorderRadius borderRadius;

  /// How long an item takes to enter.
  final Duration duration;

  /// How long an item takes to leave. Defaults to [duration].
  final Duration? reverseDuration;

  /// The easing of the enter transition.
  final Curve curve;

  /// The easing of the exit transition.
  final Curve reverseCurve;

  /// Builds the transition of each item. Defaults to a fade and a scale.
  final MotionPresenceTransitionBuilder transitionBuilder;

  /// Whether the items present on the first build animate in.
  final bool animateInitial;

  @override
  State<LazyMotionPresence<T>> createState() => _LazyMotionPresenceState<T>();
}

class _LazyMotionPresenceState<T> extends State<LazyMotionPresence<T>>
    with TickerProviderStateMixin, _ReduceMotionAware, _PresenceTransitions {
  /// The items in display order, the leaving ones included.
  List<_ListEntry<T>> _entries = [];
  Map<Object, int>? _indexById;

  @override
  Duration get _enterDuration => widget.duration;

  @override
  Duration? get _exitDuration => widget.reverseDuration;

  @override
  Iterable<AnimationController> get _controllers {
    return _entries.map((entry) => entry.controller).nonNulls;
  }

  @override
  void _addInitial() {
    if (widget.animateInitial) {
      _onChange();
    }

    for (final item in widget.items) {
      _entries.add(_newEntry(item));
    }

    assert(_debugIdsAreUnique());
  }

  /// Whether the items built in this frame come from a change of the list
  /// rather than from scrolling.
  bool get _changes => _changedScene == _SceneCounter.current;
  int _changedScene = -1;

  // Called while building, or from an animation: before this frame is laid
  // out, which is when a lazy list builds its items.
  void _onChange() => _changedScene = _SceneCounter.current;

  _ListEntry<T> _newEntry(T item) {
    return _ListEntry<T>(
      widget.idOf(item),
      item,
      addedScene: _SceneCounter.current,
    );
  }

  /// Called when [entry] is built in [context] while it was not before. An
  /// item that a change brings on screen comes in like one that is added.
  ///
  /// Only then does an item enter: most of those added to a long list are not
  /// built, and need no controller.
  void _onBuilt(_ListEntry<T> entry, BuildContext context) {
    entry.isBuilt = true;

    if (!_changes || entry.controller != null) {
      return;
    }

    final position = context
        .findAncestorStateOfType<ScrollableState>()
        ?.position;
    final isNew = entry.addedScene == _SceneCounter.current;

    if (isNew || position == null || !position.isScrollingNotifier.value) {
      _enter(entry);
    }
  }

  @override
  void didUpdateWidget(LazyMotionPresence<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    _onChange();
    final known = {for (final entry in _entries) entry.id: entry};
    final next = <_ListEntry<T>>[];
    final kept = <_ListEntry<T>>{};

    for (final item in widget.items) {
      final id = widget.idOf(item);
      var entry = known[id];

      if (entry == null) {
        entry = _newEntry(item);
      } else {
        entry.item = item;

        if (entry.leaving) {
          entry.leaving = false;
          _enter(entry);
        }
      }

      next.add(entry);
      kept.add(entry);
    }

    assert(kept.length == widget.items.length, 'Two items share an id.');

    // A leaving item stays right after the item that preceded it.
    _ListEntry<T>? anchor;
    var afterAnchor = 0;

    for (final entry in _entries) {
      if (kept.contains(entry)) {
        anchor = entry;
        afterAnchor = 0;
        continue;
      }

      if (!entry.leaving && !_leave(entry)) {
        continue;
      }

      final anchorIndex = anchor == null ? -1 : next.indexOf(anchor);
      afterAnchor++;
      next.insert(anchorIndex + afterAnchor, entry);
    }

    _entries = next;
    _indexById = null;

    _updateDurations();

    for (final entry in _entries) {
      entry.curved
        ?..curve = widget.curve
        ..reverseCurve = widget.reverseCurve;
    }
  }

  bool _debugIdsAreUnique() {
    final ids = {for (final entry in _entries) entry.id};
    assert(ids.length == _entries.length, 'Two items share an id.');

    return true;
  }

  AnimationController _controllerOf(_ListEntry<T> entry, {double? value}) {
    final existing = entry.controller;

    if (existing != null) {
      return existing;
    }

    final controller = _createController(value: value);
    entry
      ..controller = controller
      ..curved = CurvedAnimation(
        parent: controller,
        curve: widget.curve,
        reverseCurve: widget.reverseCurve,
      );

    return controller;
  }

  void _enter(_ListEntry<T> entry) {
    final controller = _controllerOf(entry, value: 0);

    controller.forward().whenCompleteOrCancel(() {
      if (!mounted || entry.leaving || !controller.isCompleted) {
        return;
      }

      // A settled item needs no controller: a long list keeps none.
      setState(entry.release);
    });
  }

  /// Starts the exit of [entry]. Returns false when there is nothing to play.
  bool _leave(_ListEntry<T> entry) {
    if (!entry.isBuilt) {
      entry.release();
      return false;
    }

    final controller = _controllerOf(entry, value: 1);

    if (controller.value == 0) {
      entry.release();
      return false;
    }

    entry.leaving = true;
    controller.reverse().whenCompleteOrCancel(() {
      if (!mounted || !entry.leaving || !controller.isDismissed) {
        return;
      }

      _onChange();
      setState(() {
        _entries.remove(entry);
        _indexById = null;
      });
      entry.release();
    });

    return true;
  }

  int? _indexOf(Key key) {
    if (key is! ValueKey<Object>) {
      return null;
    }

    final indexById = _indexById ??= {
      for (final (index, entry) in _entries.indexed) entry.id: index,
    };

    return indexById[key.value];
  }

  @override
  void dispose() {
    for (final entry in _entries) {
      entry.release();
    }

    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return widget.builder(
      context,
      SliverChildBuilderDelegate(
        (context, index) {
          final entry = _entries[index];

          return Motion(
            key: ValueKey<Object>(entry.id),
            spec: widget.spec,
            resize: widget.resize,
            borderRadius: widget.borderRadius,
            child: _LeavingExtent(
              leaving: entry.leaving,
              child: IgnorePointer(
                ignoring: entry.leaving,
                child: _PresenceState(
                  leaving:
                      entry.leaving || _PresenceState._isLeavingOf(context),
                  child: _ListItem<T>(presence: this, entry: entry),
                ),
              ),
            ),
          );
        },
        childCount: _entries.length,
        findChildIndexCallback: _indexOf,
      ),
    );
  }
}

/// The item of [entry] in its transition, for as long as the lazy list keeps
/// it built.
class _ListItem<T> extends StatefulWidget {
  const _ListItem({required this.presence, required this.entry});

  final _LazyMotionPresenceState<T> presence;
  final _ListEntry<T> entry;

  @override
  State<_ListItem<T>> createState() => _ListItemState<T>();
}

class _ListItemState<T> extends State<_ListItem<T>> {
  @override
  void initState() {
    super.initState();
    widget.presence._onBuilt(widget.entry, context);
  }

  @override
  void didUpdateWidget(_ListItem<T> oldWidget) {
    super.didUpdateWidget(oldWidget);

    // Removed and added again under the same id while this one was built.
    if (!identical(widget.entry, oldWidget.entry)) {
      oldWidget.entry.isBuilt = false;
      widget.presence._onBuilt(widget.entry, context);
    }
  }

  @override
  void dispose() {
    widget.entry.isBuilt = false;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final presence = widget.presence.widget;
    final entry = widget.entry;

    return presence.transitionBuilder(
      context,
      entry.curved ?? kAlwaysCompleteAnimation,
      presence.itemBuilder(context, entry.item),
    );
  }
}

class _ListEntry<T> {
  _ListEntry(this.id, this.item, {required this.addedScene});

  final Object id;

  /// The scene this item was added to the list in.
  final int addedScene;
  T item;
  bool leaving = false;

  /// Whether the lazy list has built this item.
  bool isBuilt = false;
  AnimationController? controller;
  CurvedAnimation? curved;

  void release() {
    curved?.dispose();
    controller?.dispose();
    curved = null;
    controller = null;
  }
}

/// Takes as little room as its parent allows along the scroll axis while
/// [leaving], and keeps painting its child at the size it had.
class _LeavingExtent extends SingleChildRenderObjectWidget {
  const _LeavingExtent({required this.leaving, super.child});

  final bool leaving;

  @override
  _RenderLeavingExtent createRenderObject(BuildContext context) {
    return _RenderLeavingExtent(leaving: leaving);
  }

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderLeavingExtent renderObject,
  ) {
    renderObject.leaving = leaving;
  }
}

class _RenderLeavingExtent extends RenderShiftedBox {
  _RenderLeavingExtent({required bool leaving})
    : _leaving = leaving,
      super(null);

  bool _leaving;
  set leaving(bool value) {
    if (value == _leaving) {
      return;
    }

    _leaving = value;
    markNeedsLayout();
  }

  Size? _presentSize;

  Axis get _axis {
    for (var node = parent; node != null; node = node.parent) {
      if (node is RenderSliver) {
        return node.constraints.axis;
      }
    }

    return Axis.vertical;
  }

  @override
  void performLayout() {
    final child = this.child;

    if (child == null) {
      size = constraints.smallest;
      return;
    }

    final presentSize = _presentSize;

    if (!_leaving || presentSize == null) {
      child.layout(constraints, parentUsesSize: true);
      _presentSize = child.size;
      size = child.size;
      return;
    }

    child.layout(BoxConstraints.tight(presentSize));
    // Not nothing at all: at its leading edge, a list does not paint an item
    // without any extent.
    size = constraints.constrain(switch (_axis) {
      Axis.vertical => Size(presentSize.width, _leastExtent),
      Axis.horizontal => Size(_leastExtent, presentSize.height),
    });
  }
}
