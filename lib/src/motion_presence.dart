part of '../in_motion.dart';

/// Lays out the children that are currently part of a [MotionPresence].
typedef MotionPresenceLayoutBuilder =
    Widget Function(BuildContext context, List<Widget> children);

/// Wraps a child of a [MotionPresence] with its enter and exit transition.
///
/// [animation] runs from 0 to 1 when the child enters and back to 0 when it
/// leaves.
typedef MotionPresenceTransitionBuilder =
    Widget Function(
      BuildContext context,
      Animation<double> animation,
      Widget child,
    );

/// Animates its children in when they are added and out when they are removed.
///
/// Flutter drops a widget the moment it leaves the tree, which leaves no time
/// for an exit animation. `MotionPresence` keeps a removed child alive, takes it
/// out of the layout so its siblings can close the gap at once, and paints it
/// where it was until its transition completes:
///
/// ```dart
/// MotionPresence(
///   builder: (context, children) => Wrap(children: children),
///   children: [
///     for (final item in items)
///       Motion(key: ValueKey(item.id), child: ItemTile(item)),
///   ],
/// )
/// ```
///
/// Every child needs a unique key. The state of a child is preserved when it
/// leaves, and a child added back before its exit completes returns to the
/// layout from where its transition stands.
///
/// The leaving children are stacked over what [builder] returns, at the place
/// they occupied when they were removed. When the children scroll, put the
/// `MotionPresence` inside the scroll view rather than around it, so that
/// leaving children scroll with the rest.
class MotionPresence extends StatefulWidget {
  /// Creates a widget that animates the arrival and departure of its children.
  const MotionPresence({
    super.key,
    required this.children,
    required this.builder,
    this.duration = const Duration(milliseconds: 300),
    this.reverseDuration,
    this.curve = Curves.easeOut,
    this.reverseCurve = Curves.easeIn,
    this.transitionBuilder = defaultTransitionBuilder,
    this.animateInitial = false,
  });

  /// Creates a widget that animates one optional child in and out: the
  /// counterpart of `if (visible) child` for a widget that should not just
  /// pop in and out.
  ///
  /// ```dart
  /// MotionPresence.single(child: hasError ? const ErrorBanner() : null)
  /// ```
  ///
  /// While the child leaves it takes no room, and is painted where it was.
  /// Giving another child (of another type, or with another key) makes the
  /// previous one leave while the new one enters.
  MotionPresence.single({
    super.key,
    Widget? child,
    this.duration = const Duration(milliseconds: 300),
    this.reverseDuration,
    this.curve = Curves.easeOut,
    this.reverseCurve = Curves.easeIn,
    this.transitionBuilder = defaultTransitionBuilder,
    this.animateInitial = false,
  }) : children = [
         if (child != null)
           KeyedSubtree(
             // The same child, as `Widget.canUpdate` sees it.
             key: ValueKey<(Type, Key?)>((child.runtimeType, child.key)),
             child: child,
           ),
       ],
       builder = _buildSingle;

  static Widget _buildSingle(BuildContext context, List<Widget> children) {
    return children.isEmpty ? const SizedBox.shrink() : children.single;
  }

  /// The children currently present. Each needs a unique key.
  ///
  /// A child is wrapped by [transitionBuilder] before it reaches [builder], so
  /// it cannot be a widget that configures its parent's layout (`Expanded`,
  /// `Positioned`…): wrap the whole `MotionPresence` child inside it instead.
  final List<Widget> children;

  /// Lays out the present children, in the order of [children].
  final MotionPresenceLayoutBuilder builder;

  /// How long a child takes to enter.
  final Duration duration;

  /// How long a child takes to leave. Defaults to [duration].
  final Duration? reverseDuration;

  /// The easing of the enter transition.
  final Curve curve;

  /// The easing of the exit transition.
  final Curve reverseCurve;

  /// Builds the transition of each child. Defaults to a fade and a scale.
  final MotionPresenceTransitionBuilder transitionBuilder;

  /// Whether the children present on the first build animate in.
  final bool animateInitial;

  /// The default [transitionBuilder]: fades and scales the child.
  static Widget defaultTransitionBuilder(
    BuildContext context,
    Animation<double> animation,
    Widget child,
  ) {
    return FadeTransition(
      opacity: animation,
      child: ScaleTransition(
        scale: Tween<double>(begin: 0.85, end: 1).animate(animation),
        child: child,
      ),
    );
  }

  @override
  State<MotionPresence> createState() => _MotionPresenceState();
}

class _MotionPresenceState extends State<MotionPresence>
    with TickerProviderStateMixin {
  final GlobalKey _stackKey = GlobalKey();
  final List<_PresenceEntry> _present = [];
  final List<_PresenceEntry> _leaving = [];

  @override
  void initState() {
    super.initState();
    assert(_debugChildrenHaveUniqueKeys());

    for (final child in widget.children) {
      _present.add(_enter(child, animate: widget.animateInitial));
    }
  }

  // Transitions are decoration: with animations turned off in the system
  // settings, children come and go at once.
  bool _reducesMotion = false;

  Duration get _duration => _reducesMotion ? Duration.zero : widget.duration;

  Duration? get _reverseDuration {
    return _reducesMotion ? Duration.zero : widget.reverseDuration;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reducesMotion = MotionDefaults._reducesMotion(context);

    for (final entry in [..._present, ..._leaving]) {
      entry.controller
        ..duration = _duration
        ..reverseDuration = _reverseDuration;
    }
  }

  @override
  void didUpdateWidget(MotionPresence oldWidget) {
    super.didUpdateWidget(oldWidget);
    assert(_debugChildrenHaveUniqueKeys());
    final known = <Key, _PresenceEntry>{
      for (final entry in _present) entry.key: entry,
      for (final entry in _leaving) entry.key: entry,
    };
    final next = <_PresenceEntry>[];

    for (final child in widget.children) {
      final entry = known.remove(child.key);

      if (entry == null) {
        next.add(_enter(child, animate: true));
        continue;
      }

      entry.widget = child;

      if (entry.leaving) {
        entry.leavingRect = null;
        _leaving.remove(entry);
        entry.controller.forward();
      }

      next.add(entry);
    }

    for (final entry in known.values) {
      if (!entry.leaving) {
        _leave(entry);
      }
    }

    _present
      ..clear()
      ..addAll(next);

    for (final entry in [..._present, ..._leaving]) {
      entry.controller
        ..duration = _duration
        ..reverseDuration = _reverseDuration;
      entry.animation
        ..curve = widget.curve
        ..reverseCurve = widget.reverseCurve;
    }
  }

  bool _debugChildrenHaveUniqueKeys() {
    final keys = <Key>{};

    for (final child in widget.children) {
      final key = _keyOf(child);
      assert(
        keys.add(key),
        'Two children of a MotionPresence share the key $key.',
      );
    }

    return true;
  }

  static Key _keyOf(Widget child) {
    final key = child.key;

    if (key == null) {
      throw FlutterError('Every child of a MotionPresence needs a key: $child');
    }

    return key;
  }

  _PresenceEntry _enter(Widget child, {required bool animate}) {
    final controller = AnimationController(
      vsync: this,
      duration: _duration,
      reverseDuration: _reverseDuration,
      value: animate ? 0 : 1,
    );

    if (animate) {
      controller.forward();
    }

    return _PresenceEntry(
      key: _keyOf(child),
      widget: child,
      controller: controller,
      animation: CurvedAnimation(
        parent: controller,
        curve: widget.curve,
        reverseCurve: widget.reverseCurve,
      ),
    );
  }

  void _leave(_PresenceEntry entry) {
    final rect = _layoutRectOf(entry);

    if (rect == null || entry.controller.value == 0) {
      entry.dispose();
      return;
    }

    entry
      ..leavingRect = rect
      ..stackPositionWhenLeft = _stackPosition();
    _leaving.add(entry);
    entry.controller.reverse().whenCompleteOrCancel(() {
      if (!mounted || !entry.leaving || !entry.controller.isDismissed) {
        return;
      }

      setState(() {
        _leaving.remove(entry);
      });
      entry.dispose();
    });
  }

  /// Where layout puts the stack, the transforms above it left out: in the
  /// motion that encloses it, if any, since the stack goes along with it.
  Offset _stackPosition() {
    final stack = _stackKey.currentContext?.findRenderObject();

    if (stack == null || !stack.attached) {
      return Offset.zero;
    }

    // Also asked for while building, when layout is not final.
    return _computeLayoutPosition(stack, shared: false).position;
  }

  /// The place [entry] occupies in the layout that is about to be replaced,
  /// in the coordinate system of the stack.
  Rect? _layoutRectOf(_PresenceEntry entry) {
    final box = entry.globalKey.currentContext?.findRenderObject();
    final stack = _stackKey.currentContext?.findRenderObject();

    if (box is! RenderBox || stack is! RenderBox) {
      return null;
    }

    if (!box.attached || !box.hasSize || !stack.attached) {
      return null;
    }

    return box.localToGlobal(Offset.zero, ancestor: stack) & box.size;
  }

  @override
  void dispose() {
    for (final entry in [..._present, ..._leaving]) {
      entry.dispose();
    }

    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      key: _stackKey,
      alignment: Alignment.topLeft,
      fit: StackFit.passthrough,
      clipBehavior: Clip.none,
      children: [
        widget.builder(context, [
          for (final entry in _present)
            _PresenceChild(entry, transitionBuilder: widget.transitionBuilder),
        ]),
        for (final entry in _leaving)
          if (entry.leavingRect case final rect?)
            Positioned.fromRect(
              key: ObjectKey(entry),
              rect: rect,
              child: IgnorePointer(
                child: ExcludeSemantics(
                  child: _StayPut(
                    stackPositionWhenLeft: entry.stackPositionWhenLeft,
                    stackPosition: _stackPosition,
                    child: _PresenceChild(
                      entry,
                      transitionBuilder: widget.transitionBuilder,
                    ),
                  ),
                ),
              ),
            ),
        // A list does not paint a child without any extent, which this one is
        // once its only child leaves.
        if (_leaving.isNotEmpty) const SizedBox.square(dimension: _leastExtent),
      ],
    );
  }
}

class _PresenceEntry {
  _PresenceEntry({
    required this.key,
    required this.widget,
    required this.controller,
    required this.animation,
  });

  final Key key;
  final AnimationController controller;
  final CurvedAnimation animation;

  /// Moves the child between the layout and the stack of leaving children
  /// without losing its state.
  final GlobalKey globalKey = GlobalKey();

  Widget widget;

  /// Where the child was when it left, while it is leaving.
  Rect? leavingRect;
  bool get leaving => leavingRect != null;
  Offset stackPositionWhenLeft = Offset.zero;

  void dispose() {
    animation.dispose();
    controller.dispose();
  }
}

/// The child of [entry] in its transition. It keeps its state as it goes from
/// the layout to the stack of leaving children and back.
class _PresenceChild extends StatelessWidget {
  _PresenceChild(this.entry, {required this.transitionBuilder})
    : super(key: entry.globalKey);

  final _PresenceEntry entry;
  final MotionPresenceTransitionBuilder transitionBuilder;

  @override
  Widget build(BuildContext context) {
    return _PresenceState(
      leaving: entry.leaving || _PresenceState._isLeavingOf(context),
      child: transitionBuilder(context, entry.animation, entry.widget),
    );
  }
}

/// Tells the motions below whether the child of a presence they are in is
/// leaving, or in a child that is.
class _PresenceState extends InheritedWidget {
  const _PresenceState({required this.leaving, required super.child});

  final bool leaving;

  static bool _isLeavingOf(BuildContext context) {
    final state = context.dependOnInheritedWidgetOfExactType<_PresenceState>();

    return state != null && state.leaving;
  }

  @override
  bool updateShouldNotify(_PresenceState oldWidget) {
    return leaving != oldWidget.leaving;
  }
}

/// Keeps a leaving child where it was on screen when the stack that holds it
/// is moved by layout: once the child no longer takes room, the stack may
/// shrink, and be centred or pushed elsewhere by its parent.
class _StayPut extends SingleChildRenderObjectWidget {
  const _StayPut({
    required this.stackPositionWhenLeft,
    required this.stackPosition,
    super.child,
  });

  final Offset stackPositionWhenLeft;
  final Offset Function() stackPosition;

  @override
  _RenderStayPut createRenderObject(BuildContext context) {
    return _RenderStayPut(
      stackPositionWhenLeft: stackPositionWhenLeft,
      stackPosition: stackPosition,
    );
  }

  @override
  void updateRenderObject(BuildContext context, _RenderStayPut renderObject) {
    renderObject
      ..stackPositionWhenLeft = stackPositionWhenLeft
      ..stackPosition = stackPosition;
  }
}

class _RenderStayPut extends RenderProxyBox {
  _RenderStayPut({
    required this.stackPositionWhenLeft,
    required this.stackPosition,
  });

  Offset stackPositionWhenLeft;
  Offset Function() stackPosition;

  // The position of the stack is only final once its ancestors are laid out,
  // hence read when painting.
  Offset get _shift => stackPositionWhenLeft - stackPosition();

  @override
  void paint(PaintingContext context, Offset offset) {
    super.paint(context, offset + _shift);
  }

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    final shift = _shift;
    transform.multiply(Matrix4.translationValues(shift.dx, shift.dy, 0));
  }
}
