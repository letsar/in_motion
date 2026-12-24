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
/// A child that goes to another parent in the same frame, thanks to a
/// `GlobalKey`, does not leave: it travels there. One that is already on its way
/// out cannot be used elsewhere until its exit completes.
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

  /// The default [transitionBuilder]: fades and scales the child, or only fades
  /// it when the platform asks to reduce motion.
  static Widget defaultTransitionBuilder(
    BuildContext context,
    Animation<double> animation,
    Widget child,
  ) {
    return FadeTransition(
      opacity: animation,
      child: ScaleTransition(
        scale: MotionDefaults._reducesMotion(context)
            ? kAlwaysCompleteAnimation
            : Tween<double>(begin: 0.85, end: 1).animate(animation),
        child: child,
      ),
    );
  }

  @override
  State<MotionPresence> createState() => _MotionPresenceState();
}

/// The controllers of the transitions of a presence.
///
/// Transitions are decoration: with animations turned off in the system
/// settings, children come and go at once.
mixin _PresenceTransitions<W extends StatefulWidget>
    on State<W>, TickerProviderStateMixin<W>, _ReduceMotionAware<W> {
  Duration get _enterDuration;
  Duration? get _exitDuration;

  /// Those of the children that have one.
  Iterable<AnimationController> get _controllers;

  /// Adds the children of the first build, now that the settings are known.
  void _addInitial();

  bool _areOff = false;
  bool _hasInitial = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _areOff = MotionDefaults._turnsAnimationsOff(context);

    if (_hasInitial) {
      _updateDurations();
    } else {
      _hasInitial = true;
      _addInitial();
    }
  }

  AnimationController _createController({double? value}) {
    final controller = AnimationController(
      vsync: this,
      value: value,
      // By default, it would run faster with animations turned off, even when
      // the defaults ask to ignore that setting.
      animationBehavior: AnimationBehavior.preserve,
    );
    _setDurations(controller);

    return controller;
  }

  void _updateDurations() => _controllers.forEach(_setDurations);

  void _setDurations(AnimationController controller) {
    controller
      ..duration = _areOff ? Duration.zero : _enterDuration
      ..reverseDuration = _areOff ? Duration.zero : _exitDuration;
  }
}

class _MotionPresenceState extends State<MotionPresence>
    with TickerProviderStateMixin, _ReduceMotionAware, _PresenceTransitions {
  final GlobalKey _stackKey = GlobalKey();
  final List<_PresenceEntry> _present = [];
  final List<_PresenceEntry> _leaving = [];

  @override
  void initState() {
    super.initState();
    assert(_debugChildrenHaveUniqueKeys());
  }

  @override
  Duration get _enterDuration => widget.duration;

  @override
  Duration? get _exitDuration => widget.reverseDuration;

  @override
  Iterable<AnimationController> get _controllers {
    return [..._present, ..._leaving].map((entry) => entry.controller);
  }

  @override
  void _addInitial() {
    for (final child in widget.children) {
      _present.add(_enter(child, animate: widget.animateInitial));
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
        entry
          ..leavingRect = null
          ..claim = null;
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

    _updateDurations();

    for (final entry in [..._present, ..._leaving]) {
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

  /// The global key that lets [child] go to another parent, if any.
  static GlobalKey? _globalKeyOf(Widget child) {
    final key = child.key;

    if (key is GlobalKey) {
      return key;
    }

    // As `MotionPresence.single` wraps it.
    return child is KeyedSubtree ? _globalKeyOf(child.child) : null;
  }

  _PresenceEntry _enter(Widget child, {required bool animate}) {
    // One that comes from another parent is there already: it travels.
    final appears = animate && _globalKeyOf(child)?.currentContext == null;
    final controller = _createController(value: appears ? 0 : 1);

    if (appears) {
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
      ..stackPositionWhenLeft = _stackPosition()
      ..claim = _Claim.on(_globalKeyOf(entry.widget));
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
                    child: _LeavingChild(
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

  /// Who has the child, when it can go to another parent as it leaves.
  _Claim? claim;

  void dispose() {
    animation.dispose();
    controller.dispose();
  }
}

/// Tells whether a child with a global key, which has just left its place, was
/// taken by another parent.
class _Claim {
  _Claim._(this._key, this._element, this._render);

  static _Claim? on(GlobalKey? key) {
    final element = key?.currentContext;

    return key == null || element == null
        ? null
        : _Claim._(key, element, element.findRenderObject());
  }

  final GlobalKey _key;
  final BuildContext _element;
  final RenderObject? _render;

  /// Only to be read once the tree is built, and before the child is built
  /// here again: nobody else has it if it is still out of the tree.
  late final bool isTaken =
      !identical(_key.currentContext, _element) || (_render?.attached ?? false);
}

/// The child of [entry] on its way out, unless another parent has it now.
class _LeavingChild extends StatelessWidget {
  const _LeavingChild(this.entry, {required this.transitionBuilder});

  final _PresenceEntry entry;
  final MotionPresenceTransitionBuilder transitionBuilder;

  @override
  Widget build(BuildContext context) {
    final child = _PresenceChild(entry, transitionBuilder: transitionBuilder);
    final claim = entry.claim;

    if (claim == null) {
      return child;
    }

    // Built during layout, once the other parents are: a global key can only
    // be in one place.
    return LayoutBuilder(
      builder: (context, _) => claim.isTaken ? const SizedBox.shrink() : child,
    );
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
