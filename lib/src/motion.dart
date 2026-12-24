part of '../in_motion.dart';

/// Animates its child to its new place whenever layout moves it.
///
/// Wrap anything whose position can change (an item of a `Column`, `Wrap`,
/// `Stack`, `ListView`…) and give it a key that follows the item:
///
/// ```dart
/// Wrap(
///   children: [
///     for (final item in items)
///       Motion(key: ValueKey(item.id), child: ItemTile(item)),
///   ],
/// )
/// ```
///
/// When a rebuild reorders, inserts or removes siblings, each `Motion` keeps
/// painting where it was and travels to where layout now puts it. Nothing has
/// to be computed, and no `GlobalKey` is needed as long as the item stays under
/// the same parent (use one to travel between parents).
///
/// Only layout moves the child: scrolling, transforms and route transitions
/// above it are ignored without any configuration. The travel itself is a
/// compositing-only transform, so the child is neither rebuilt, laid out nor
/// repainted while it runs.
class Motion extends StatefulWidget {
  /// Creates a widget that animates its child's layout changes.
  const Motion({
    super.key,
    this.tag,
    this.spec,
    this.path,
    this.transitionOnUserGestures,
    this.resize = MotionResize.morph,
    this.borderRadius = BorderRadius.zero,
    this.enabled = true,
    this.onEnd,
    this.flightShuttleBuilder,
    this.placeholderBuilder,
    required this.child,
  });

  /// Links this motion to the others that hold an equal tag, wherever they
  /// are in the tree: together they stand for one element, shown by one of
  /// them at a time.
  ///
  /// When a `Motion` with a tag appears, it starts where the one that held
  /// the tag was painted, as if it were the same widget. That one may have
  /// left the tree in the same frame (the highlight of a selected tab moving
  /// to another tab) or still be there (a thumbnail in a list, while its
  /// detail opens in a panel or in another route). In the second case it is
  /// hidden for as long as the newcomer is there, and takes the element back,
  /// from where the newcomer was, when the newcomer is removed or its route
  /// is popped.
  ///
  /// Unlike with a `GlobalKey`, the widgets are different ones and no state
  /// is shared. Nothing needs to be set up, even between routes: without a
  /// [MotionScope] above it, a motion uses the scope of the app, in its root
  /// `Overlay`. Below a [MotionScope], it is only linked to the motions of
  /// that scope.
  final Object? tag;

  /// How the child travels. Defaults to the one of the nearest
  /// [MotionDefaults], then to [MotionSpec.standard].
  final MotionSpec? spec;

  /// The way the child goes to its new place. Defaults to the one of
  /// the nearest [MotionDefaults], then to [MotionPath.straight].
  ///
  /// The path is followed whatever moves the child: layout, a change of
  /// parent, or taking over a tag. During a back gesture, the element goes
  /// back along it as far as the gesture is.
  final MotionPath? path;

  /// Whether the element of [tag] may travel while a back gesture (the iOS
  /// edge swipe, Android's predictive back) drags a route. Defaults to the
  /// choice of the nearest [MotionDefaults], then to false.
  ///
  /// As with a `Hero`, the element follows the gesture back to where it came
  /// from only when both ends agree: the motion in the route being dragged
  /// and the holder of the tag below it. Otherwise nothing travels during the
  /// gesture: each stays in its own page, and the one below takes the element
  /// back in place once the route is gone.
  final bool? transitionOnUserGestures;

  /// What happens when the size of the child changes, or when this motion
  /// takes over a tag from a motion of another size.
  final MotionResize resize;

  /// The corners of the frame the child is shown through while it morphs.
  ///
  /// Give it the radius the child draws itself with: with
  /// [MotionResize.morph], the frame then keeps round corners on the way, and
  /// goes from the radius of the previous holder of the tag to this one.
  final BorderRadius borderRadius;

  /// Whether layout changes are animated. When false the child jumps to its
  /// new place, and a motion already running finishes.
  ///
  /// Unlike a disabled [MotionMode] above it, a disabled motion keeps its
  /// [tag]: it is still linked to the other holders, only without travelling.
  final bool enabled;

  /// Called when the child comes to rest.
  final VoidCallback? onEnd;

  /// Builds what is shown in place of the child while the element of [tag]
  /// flies to this motion, like the `flightShuttleBuilder` of a `Hero`.
  ///
  /// As with a `Hero`, the builder of the motion the element goes to is used,
  /// or else the one of the motion it leaves. Without any, the contents of
  /// the two fade into one another on the way.
  ///
  /// The shuttle is laid out at the size of the frame the element is shown
  /// through on its way, again on every frame, as with a `Hero`: it is
  /// neither scaled nor cropped. It is not clipped to the frame either, and
  /// draws its own shape: give it the corners you want, and it may paint
  /// past them, a shadow say. The child stays in the tree, invisible, and
  /// keeps its state. The shuttle does not receive pointer events.
  ///
  /// When the flight can be foreseen (this motion appears while another one
  /// shows the element, or it is hidden and will get the element back), the
  /// shuttle is built ahead of it and shown from the frame the element takes
  /// off. Otherwise it is built in the frame after. Its animation follows the
  /// element in the same frame.
  final MotionFlightShuttleBuilder? flightShuttleBuilder;

  /// Builds what is shown in the place of this motion while it is left
  /// empty, like the `placeholderBuilder` of a `Hero`: while the element of
  /// [tag] flies to or from it, and while another motion shows that element.
  /// Without one, the place is left empty.
  ///
  /// The placeholder is laid out at the size of this motion, does not take
  /// pointers and is left out of the semantics tree. It is built for as long
  /// as the motion has a tag, and only painted when needed: it shows up in
  /// the very frame the place is left.
  final MotionPlaceholderBuilder? placeholderBuilder;

  /// The widget below this widget in the tree.
  final Widget child;

  /// The `findChildIndexCallback` of a lazy list or grid whose children have
  /// a [ValueKey] of the [ids], in the same order.
  ///
  /// Such a list only knows its children by index. Without this callback, it
  /// builds anew those whose index has changed, and they jump to their place
  /// instead of travelling there.
  ///
  /// ```dart
  /// ListView.builder(
  ///   itemCount: items.length,
  ///   findChildIndexCallback: Motion.indexIn(items.map((item) => item.id)),
  ///   itemBuilder: (context, index) => Motion(
  ///     key: ValueKey(items[index].id),
  ///     child: ItemTile(items[index]),
  ///   ),
  /// )
  /// ```
  ///
  /// The key is that of the widget the `itemBuilder` returns, which may be
  /// around the `Motion`, a `Padding` say. An [ObjectKey] works too.
  ///
  /// Call it in `build`, for it to follow the changes of [ids]. In a
  /// `ListView.separated`, give it to `findItemIndexCallback`, which leaves the
  /// separators out. A [LazyMotionPresence] does not need it.
  static ChildIndexGetter indexIn(Iterable<Object?> ids) {
    // Only worked out if the list asks for it, once for all its children.
    Map<Object?, int>? indexes;

    return (key) {
      final Object? id;

      switch (key) {
        case ValueKey<Object?>(:final value) || ObjectKey(:final value):
          id = value;
        default:
          return null;
      }

      return (indexes ??= {
        for (final (index, id) in ids.indexed) id: index,
      })[id];
    };
  }

  @override
  State<Motion> createState() => _MotionState();
}

class _MotionState extends State<Motion>
    with SingleTickerProviderStateMixin, _ReduceMotionAware {
  ModalRoute<Object?>? _route;
  Animation<double>? _routeAnimation;
  bool _departing = false;

  /// Whether this motion is in a child that is leaving a presence.
  bool _presenceLeaves = false;

  /// The flight shown by a shuttle, and its progress.
  MotionFlightShuttleBuilder? _shuttleBuilder;
  MotionFlight? _flight;
  _MotionFlightAnimation? _flightAnimation;

  /// Whether [_flight] is only expected: the shuttle is built ahead of it,
  /// and shown once the element takes off.
  bool _expected = false;

  /// The size the expected flight takes off with.
  Size? _expectedStartSize;
  bool _syncScheduled = false;

  /// Lets the placeholder find the render object of this motion.
  final _MotionLink _link = _MotionLink();

  /// Keeps the render object of this motion, and its child's state, when a
  /// placeholder comes or goes around it.
  final GlobalKey _motionKey = GlobalKey();

  /// The tag this motion holds: none below a disabled [MotionMode].
  Object? get _tag => MotionMode._isEnabledOf(context) ? widget.tag : null;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _watchRoute();
    _findImplicitScope();
  }

  /// The scope of the app, for a motion that needs one and has no
  /// [MotionScope] above it.
  _ImplicitMotionScope? _implicit;

  /// The scope above this motion, if any.
  RenderMotionScope? _scopeAbove;

  /// Finds the scope above this motion, and holds the scope of the app
  /// while this motion needs it instead.
  void _findImplicitScope() {
    _scopeAbove = context.findAncestorRenderObjectOfType<RenderMotionScope>();
    // One links the holders of a tag, and paints above the rest a child that
    // changes parent, which takes a global key, or that is dragged.
    final needsOne =
        _scopeAbove == null &&
        (_tag != null ||
            widget.key is GlobalKey ||
            _MotionReorderScope.isAbove(context));

    if (needsOne == (_implicit != null)) {
      return;
    }

    _implicit?.release();
    _implicit = needsOne ? _ImplicitMotionScope.acquire(context) : null;
  }

  RenderMotionScope? _implicitScope() => _implicit?.render;

  /// The scope this motion links its tag in.
  RenderMotionScope? _scope() => _scopeAbove ?? _implicitScope();

  /// Whether this motion travels at all: it is enabled, motions are on
  /// below the nearest [MotionMode], and the platform does not ask for
  /// animations to be turned off or reduced.
  bool get _animates {
    return widget.enabled &&
        MotionMode._isEnabledOf(context) &&
        !MotionDefaults._reducesMotion(context);
  }

  @override
  void didUpdateWidget(Motion oldWidget) {
    super.didUpdateWidget(oldWidget);
    _watchRoute();

    // The scope above only changes along with the dependencies.
    if (widget.tag != oldWidget.tag) {
      _findImplicitScope();
    }
  }

  /// A popped route keeps painting while it animates out, and so does a child
  /// removed from a [MotionPresence]. A tagged motion inside has to know at
  /// once that it is leaving, to hand its tag back to the holder that stays.
  void _watchRoute() {
    final route = _tag == null ? null : ModalRoute.of(context);
    final animation = route?.animation;

    if (!identical(animation, _routeAnimation)) {
      _routeAnimation?.removeStatusListener(_onRouteStatusChanged);
      animation?.addStatusListener(_onRouteStatusChanged);
      _routeAnimation = animation;
    }

    _route = route;
    _presenceLeaves = _tag != null && _PresenceState._isLeavingOf(context);
    _departing = _leaves;
  }

  bool get _leaves {
    final route = _route;

    return _presenceLeaves || (route != null && !route.isActive);
  }

  void _onRouteStatusChanged(AnimationStatus status) {
    final departing = _leaves;

    if (departing != _departing) {
      if (departing) {
        _link.motion?._prepareReturn();
      }

      setState(() => _departing = departing);
    }
  }

  /// Called by the render object while the element flies: the shuttle is
  /// updated once the scene is built, since that changes the tree.
  void _onFlightChanged() {
    if (_syncScheduled) {
      return;
    }

    _syncScheduled = true;
    // Always called while a frame is drawn: the callback runs at its end.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _syncScheduled = false;

      if (mounted) {
        _syncShuttle();
      }
    });
  }

  void _syncShuttle() {
    final flight = _link.motion?._flight;

    if (flight == null) {
      if (_flight != null && !_expected) {
        _flightAnimation?.update(1, landed: true);
      }

      _expectFlight();
      return;
    }

    final current = _flight;
    final to = flight.to;
    // The motion the element leaves may be gone before it lands, a page
    // popped before the end of a long flight: the flight keeps the builder
    // and the context it started with.
    final from = flight.from ?? current?.fromContext;
    final builder =
        _builderOf(to) ??
        _builderOf(from) ??
        (current != null ? _shuttleBuilder : null);

    if (builder == null || to == null) {
      _setShuttle(null, null);
      return;
    }

    final animation = _flightAnimation ??= _MotionFlightAnimation();
    animation.update(flight.progress);
    _setShuttle(
      builder,
      MotionFlight(
        animation: animation,
        direction: flight.reverse
            ? MotionFlightDirection.reverse
            : MotionFlightDirection.forward,
        fromContext: from,
        toContext: to,
      ),
    );
  }

  /// The shuttle builder of the `Motion` of [context].
  static MotionFlightShuttleBuilder? _builderOf(BuildContext? context) {
    final widget = context != null && context.mounted ? context.widget : null;

    return widget is Motion ? widget.flightShuttleBuilder : null;
  }

  /// Shows the shuttle of [builder] for [flight], or none, rebuilding only
  /// when they change.
  void _setShuttle(
    MotionFlightShuttleBuilder? builder,
    MotionFlight? flight, {
    bool expected = false,
    Size? startSize,
  }) {
    if (identical(builder, _shuttleBuilder) &&
        _isSameFlight(flight, _flight) &&
        expected == _expected &&
        startSize == _expectedStartSize) {
      return;
    }

    setState(() => _applyShuttle(builder, flight, expected, startSize));
  }

  static bool _isSameFlight(MotionFlight? one, MotionFlight? other) {
    if (one == null || other == null) {
      return one == null && other == null;
    }

    return one.direction == other.direction &&
        identical(one.fromContext, other.fromContext) &&
        identical(one.toContext, other.toContext);
  }

  void _applyShuttle(
    MotionFlightShuttleBuilder? builder,
    MotionFlight? flight,
    bool expected,
    Size? startSize,
  ) {
    _shuttleBuilder = flight == null ? null : builder;
    _flight = flight;
    _expected = flight != null && expected;
    _expectedStartSize = _expected ? startSize : null;
  }

  /// Builds the shuttle of the flight this motion is about to take, if it
  /// can be told: the element is shown by another holder of the tag, and
  /// either this motion has just appeared and will take it over, or it is
  /// hidden and will get it back. A wrong guess does no harm: the shuttle is
  /// only shown during a flight, and replaced once it is known.
  void _expectFlight() {
    final expected = _expectedFlight();

    if (expected == null) {
      _setShuttle(null, null);
      return;
    }

    _setShuttle(
      expected.builder,
      expected.flight,
      expected: true,
      startSize: expected.startSize,
    );
  }

  ({MotionFlightShuttleBuilder builder, MotionFlight flight, Size? startSize})?
  _expectedFlight() {
    final tag = _tag;

    if (tag == null || !_animates) {
      return null;
    }

    final scope = _scope();
    final group = scope?._tagGroups[tag];
    final shown = group?.shown;
    final me = _link.motion;

    if (group == null ||
        shown == null ||
        identical(shown, me) ||
        !shown.attached) {
      return null;
    }

    final from = shown._motionContext;
    final builder = widget.flightShuttleBuilder ?? _builderOf(from);

    if (from == null || !from.mounted || builder == null) {
      return null;
    }

    // A newcomer takes the element over; a holder that came before the one
    // that shows it gets it back.
    final mine = me == null ? -1 : group.holders.indexOf(me);
    final reverse = mine >= 0 && mine < group.holders.indexOf(shown);
    final animation = _flightAnimation ??= _MotionFlightAnimation();
    // Taken back before it has landed, the element is already on its way.
    animation.update(
      me != null && identical(group.blendedWith, me) ? group.blend : 0,
    );

    return (
      builder: builder,
      flight: MotionFlight(
        animation: animation,
        direction: reverse
            ? MotionFlightDirection.reverse
            : MotionFlightDirection.forward,
        fromContext: from,
        toContext: context,
      ),
      startSize: widget.resize == MotionResize.none ? null : group.size,
    );
  }

  /// Called with the progress of the flight before the frame is built.
  void _onFlightProgress(double progress) {
    if (_flight != null) {
      _flightAnimation?.update(progress);
    }
  }

  @override
  void dispose() {
    _routeAnimation?.removeStatusListener(_onRouteStatusChanged);
    _flightAnimation?.dispose();
    _implicit?.release();
    _implicit = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tag = _tag;

    // A newcomer that will take the element over at once builds its shuttle
    // in its very first frame.
    if (_link.motion == null && _flight == null) {
      final expected = _expectedFlight();

      if (expected != null) {
        _applyShuttle(
          expected.builder,
          expected.flight,
          true,
          expected.startSize,
        );
      }
    }

    assert(
      tag == null ||
          !widget.enabled ||
          _implicit != null ||
          _scopeAbove != null,
      'A Motion with a tag needs a MotionScope above it, or an Overlay, such '
      'as the one of a MaterialApp, CupertinoApp or WidgetsApp, to put one '
      'in: the scope is what links it to the other motions that share its '
      'tag.',
    );

    final defaults = MotionDefaults._of(context);
    final motion = _MotionRenderObjectWidget(
      key: _motionKey,
      link: _link,
      vsync: this,
      tag: tag,
      departing: _departing,
      route: _route,
      spec: widget.spec ?? defaults?.spec ?? MotionSpec.standard,
      path: widget.path ?? defaults?.path ?? MotionPath.straight,
      transitionOnUserGestures:
          widget.transitionOnUserGestures ??
          defaults?.transitionOnUserGestures ??
          false,
      resize: widget.resize,
      borderRadius: widget.borderRadius,
      // Travelling is decoration: with animations turned off in the system
      // settings, the child goes straight to its place.
      enabled: _animates,
      onEnd: widget.onEnd,
      motionContext: context,
      onFlightChanged: tag == null ? null : _onFlightChanged,
      onFlightProgress: tag == null ? null : _onFlightProgress,
      expectedStartSize: _expectedStartSize,
      implicitScope: _implicit == null ? null : _implicitScope,
      child: _MotionBody(
        child: tag == null
            ? widget.child
            : _ShuttleHost(
                flight: _flight,
                shuttleBuilder: _shuttleBuilder,
                child: widget.child,
              ),
      ),
    );

    final placeholderBuilder = widget.placeholderBuilder;

    if (tag == null || placeholderBuilder == null) {
      return motion;
    }

    // The placeholder is beside the motion rather than below it: the motion
    // hides its own layer when it leaves its place.
    return Stack(
      fit: StackFit.passthrough,
      clipBehavior: Clip.none,
      children: [
        Positioned.fill(
          child: ExcludeSemantics(
            child: _MotionPlaceholder(
              link: _link,
              child: LayoutBuilder(
                builder: (context, constraints) {
                  return placeholderBuilder(
                    context,
                    constraints.biggest,
                    widget.child,
                  );
                },
              ),
            ),
          ),
        ),
        motion,
      ],
    );
  }
}

/// The child of a `Motion` with a tag, and the shuttle shown in its place
/// while it flies, if any. The structure stays the same with or without a
/// shuttle, so that the child keeps its state.
class _ShuttleHost extends StatelessWidget {
  const _ShuttleHost({
    required this.flight,
    required this.shuttleBuilder,
    required this.child,
  });

  final MotionFlight? flight;
  final MotionFlightShuttleBuilder? shuttleBuilder;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final flight = this.flight;
    final shuttleBuilder = this.shuttleBuilder;

    return Stack(
      fit: StackFit.passthrough,
      clipBehavior: Clip.none,
      children: [
        // Hidden only in the scenes the shuttle is shown in.
        _MotionContent(child: child),
        if (flight != null && shuttleBuilder != null)
          Positioned.fill(
            child: IgnorePointer(
              child: ExcludeSemantics(
                child: _MotionShuttle(child: shuttleBuilder(context, flight)),
              ),
            ),
          ),
      ],
    );
  }
}

class _MotionRenderObjectWidget extends SingleChildRenderObjectWidget {
  const _MotionRenderObjectWidget({
    super.key,
    required this.link,
    required this.vsync,
    required this.tag,
    required this.departing,
    required this.route,
    required this.spec,
    required this.path,
    required this.transitionOnUserGestures,
    required this.resize,
    required this.borderRadius,
    required this.enabled,
    required this.onEnd,
    required this.motionContext,
    required this.onFlightChanged,
    required this.onFlightProgress,
    required this.expectedStartSize,
    required this.implicitScope,
    super.child,
  });

  final _MotionLink link;
  final TickerProvider vsync;
  final Object? tag;
  final bool departing;
  final ModalRoute<Object?>? route;
  final MotionSpec spec;
  final MotionPath path;
  final bool transitionOnUserGestures;
  final MotionResize resize;
  final BorderRadius borderRadius;
  final bool enabled;
  final VoidCallback? onEnd;
  final BuildContext motionContext;
  final VoidCallback? onFlightChanged;
  final void Function(double progress)? onFlightProgress;
  final Size? expectedStartSize;
  final RenderMotionScope? Function()? implicitScope;

  @override
  RenderMotion createRenderObject(BuildContext context) {
    final render = RenderMotion._(vsync);
    updateRenderObject(context, render);

    return render;
  }

  @override
  void updateRenderObject(BuildContext context, RenderMotion renderObject) {
    renderObject
      .._tag = tag
      .._departing = departing
      .._route = route
      .._spec = spec
      .._path = path
      .._transitionOnUserGestures = transitionOnUserGestures
      .._resize = resize
      .._borderRadius = borderRadius
      .._enabled = enabled
      .._onEnd = onEnd
      .._motionContext = motionContext
      .._onFlightChanged = onFlightChanged
      .._onFlightProgress = onFlightProgress
      .._expectedStartSize = expectedStartSize
      .._implicitScope = implicitScope
      .._setLink(link);
  }
}
