part of '../in_motion.dart';

/// How a pointer holds a child: where it is on screen, and the point of the
/// child it took, whose size was [size] then.
typedef _Held = ({Offset pointer, Offset grip, Size size});

/// Counts the frames, so that a motion can tell whether it was part of the
/// previous one.
abstract final class _SceneCounter {
  static bool _listening = false;
  static int _current = 0;

  static int get current {
    if (!_listening) {
      _listening = true;
      // Called for every frame, once its scene is built.
      SchedulerBinding.instance.addPersistentFrameCallback((_) => _current++);

      // It is only called from the next frame on: the one being drawn, if any,
      // counts too.
      if (SchedulerBinding.instance.schedulerPhase ==
          SchedulerPhase.persistentCallbacks) {
        SchedulerBinding.instance.addPostFrameCallback((_) => _current++);
      }
    }

    return _current;
  }
}

/// The render object behind `Motion`.
///
/// Layout and painting are those of its child. The motion lives in a
/// compositing layer that reads the layout position every time a scene is
/// built: a move is seen even when no ancestor repaints this object (it sits
/// behind a repaint boundary, as every `ListView` item does), and travelling
/// only updates that layer's transform.
///
/// Every scene goes through two steps. [_prepareScene] runs first for all the
/// motions of the tree: it compares layout with the previous scene, settles
/// which holder of each tag shows the element, and decides where this motion
/// is painted. The layer then paints accordingly, or is left untouched when
/// this motion is at rest.
///
/// It is not part of the API: it is public for tests to inspect a motion,
/// and its state is shown in the diagnostics of the widget inspector.
@visibleForTesting
class RenderMotion extends RenderProxyBox {
  /// Creates the render object of a `Motion`.
  RenderMotion._(TickerProvider vsync) : super(null) {
    _driver = _MotionDriver(vsync, onTick: _onTick, onRest: _onRest);
  }

  static const double _minMoveSquared = 0.0001;

  late final _MotionDriver _driver;

  /// Links this motion to the others that hold an equal tag in its scope.
  Object? _tag;

  /// Whether this motion belongs to a route that is being removed, and
  /// should hand its tag back to a previous holder.
  bool _departing = false;

  /// The route this motion is in. Only one with a tag cares about it.
  ModalRoute<Object?>? _route;

  /// How the next motion travels. A motion already running keeps the spec it
  /// started with.
  MotionSpec _spec = MotionSpec.standard;

  /// The way the next motion travels. A motion already running keeps the
  /// path it started with.
  MotionPath get _path => _driver.path;
  set _path(MotionPath value) => _driver.path = value;

  /// Whether the element of the tag may travel while a back gesture drags
  /// the route this motion is in, or the route above it. It only does when
  /// both the motion in the dragged route and the one below agree.
  bool _transitionOnUserGestures = false;

  /// What happens when the size of the child changes.
  MotionResize _resize = MotionResize.morph;

  /// The corners of the frame the child is shown through while it morphs.
  BorderRadius _borderRadius = BorderRadius.zero;

  /// Whether layout changes are animated.
  bool _enabled = true;

  /// Called when the child comes to rest.
  VoidCallback? _onEnd;

  /// The context of the `Motion` this object belongs to.
  BuildContext? _motionContext;

  /// Called after every scene in which the element of the tag is on its way
  /// to this motion, and after the one in which it lands.
  VoidCallback? _onFlightChanged;

  /// Called with the progress of the flight, from 0 to 1, as soon as the
  /// element moves: before the frame is built, so that a shuttle that
  /// follows it is not a frame behind.
  void Function(double progress)? _onFlightProgress;

  /// The size the element is expected to take off with, for the shuttle to
  /// be laid out at it before the flight starts: the one of the holder that
  /// shows it now. Null when no flight is expected.
  Size? _expectedStartSize;

  /// Whether the child is replaced by a shuttle in this scene: the element
  /// flies and a shuttle is there. It is then shown alone, without fading
  /// from the previous holder, and not clipped to the frame.
  bool get _showsShuttleNow => _shuttle != null && _shownAs is _Flight;

  bool _wasHidden = false;

  bool _wasInFlight = false;

  /// The scope to use when there is no [RenderMotionScope] above: the
  /// implicit one of the app, once it is there.
  RenderMotionScope? Function()? _implicitScope;

  /// Lets the placeholder of the `Motion`, which is not below this object,
  /// find it.
  _MotionLink? _link;

  /// A `Motion` keeps the same link, and the same render object, for its
  /// whole life.
  void _setLink(_MotionLink value) {
    _link = value;

    if (attached) {
      value.motion = this;
    }
  }

  /// Whether the place of this motion is left empty: another motion shows
  /// the element of its tag, or the element is on its way. Its placeholder is
  /// shown there then.
  bool get _showsPlaceholder => _shownAs is _Hidden || _shownAs is _Flight;

  /// Whether a placeholder stands in the place of this motion now.
  bool get _placeholderShown =>
      _showsPlaceholder && (_link?.hasPlaceholder ?? false);

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _scopeSearched = false;
    _link?.motion = this;
    _joinListEdge();
  }

  @override
  void detach() {
    final link = _link;

    if (link != null && identical(link.motion, this)) {
      link.motion = null;
    }

    _scopeSearched = false;
    _leaveListEdge();
    super.detach();
  }

  /// The box the shuttle is laid out in, while there is one.
  _RenderMotionShuttle? _shuttle;
  bool _shuttleLayoutScheduled = false;

  /// The size of the frame the child is shown through.
  Size get _frameSize => _pose.frameFor(size).size;

  /// The size of the frame for the shuttle, kept up to date by this object:
  /// the shuttle is laid out below it and cannot read its size then.
  Size? _shuttleFrame;

  /// Kept up to date for as long as the element may fly, even before the
  /// shuttle is there: one that could not be built ahead of the flight is
  /// first laid out in the frame after the element takes off.
  ///
  /// Before a flight, it is the size the element is expected to take off
  /// with, so that a shuttle built ahead fits it in the scene it takes off.
  void _updateShuttleFrame() {
    if (hasSize) {
      _shuttleFrame = _shownAs is _Flight
          ? _frameSize
          : _startSize ?? _frameSize;
    }
  }

  /// The size the next flight to this motion is expected to take off with:
  /// the one of the holder that shows the element now.
  Size? get _startSize {
    final group = _group;

    if (group == null || group.shown == null || group.shown == this) {
      return _expectedStartSize;
    }

    return _resize == MotionResize.none ? null : group.size;
  }

  /// Has the shuttle that will bring the element back to the holder before
  /// this one laid out at the size the element has now, which may not be the
  /// one it had when that shuttle was built.
  void _prepareReturn() {
    final below = _group?.holderBefore(this);
    final shuttle = below?._shuttle;

    if (below != null && shuttle != null) {
      below._updateShuttleFrame();
      shuttle.markNeedsLayout();
    }
  }

  /// The transform that paints, in the coordinates of content of
  /// [contentSize], something laid out at [frameSize] so that it fills the
  /// frame exactly once [_fit] is applied. Null when it cannot be inverted.
  Matrix4? _frameToContent(Size frameSize, Size contentSize) {
    return Matrix4.tryInvert(
      _fit(Offset.zero & frameSize, contentSize, Offset.zero),
    );
  }

  void _reportProgress() {
    final flight = _flight;

    if (flight != null) {
      _onFlightProgress?.call(flight.progress);
    }
  }

  /// Has the shuttle of the motion the element comes from show it as it is now:
  /// that motion may take it back at any time, before it lands, and shows its
  /// shuttle in the very scene it does.
  void _keepSourceReady() {
    final source = _liveSource;
    final shuttle = source?._shuttle;
    final group = _group;

    if (source == null ||
        group == null ||
        shuttle == null ||
        source._shownAs is _Flight ||
        !identical(group.shown, this)) {
      return;
    }

    source._updateShuttleFrame();
    shuttle.markNeedsLayout();
    source._onFlightProgress?.call(group.blend);
  }

  /// Has the shuttle laid out again at the size of the frame once the scene
  /// is built, for a flight whose pose was set while preparing it.
  void _relayoutShuttleAfterFrame() {
    if (_shuttle == null || _shuttleLayoutScheduled) {
      return;
    }

    _shuttleLayoutScheduled = true;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      _shuttleLayoutScheduled = false;
      _shuttle?.markNeedsLayout();
    });
  }

  /// The element of the tag while this motion shows it on its way: the
  /// contexts of the motions it goes from and to, how far it is, from 0 to
  /// 1, and whether it goes back to an older holder. Null when this motion
  /// does not show it travelling.
  ({BuildContext? from, BuildContext? to, double progress, bool reverse})?
  get _flight {
    final shown = _shownAs;

    if (shown is! _Flight) {
      return null;
    }

    final source = shown.source;
    final other = source != null && source.attached
        ? source._motionContext
        : null;

    // Dragged by a back gesture, the element goes from this motion back to
    // the holder below, as far as the gesture is.
    if (shown.pacing is _ByGesture) {
      return (
        from: _motionContext,
        to: other,
        progress: _pose.blend,
        reverse: true,
      );
    }

    return (
      from: other,
      to: _motionContext,
      progress: 1 - _pose.blend,
      reverse: shown.returning,
    );
  }

  /// While a pointer holds the child: where the pointer is on screen, and
  /// which point of the child it holds.
  _Held? _held;

  /// How the child is shown while it is in hand, and until it has come down.
  _LiftEffect? _lift;

  /// The effect to paint the child with now, if any.
  _LiftEffect? get _liftNow {
    final lift = _lift;

    return lift != null && lift.value > 0 ? lift : null;
  }

  /// Whether this motion has a place on screen: an item of a lazy list kept
  /// alive out of sight has none.
  bool get _hasPlace {
    return attached && hasSize && getTransformTo(null).determinant() != 0;
  }

  /// Puts the child in the hand of a pointer at [pointer], in global
  /// coordinates: it stays under it, above the content of the scope, wherever
  /// layout puts this motion meanwhile. Returns null when there is nothing
  /// to hold: another motion shows the element.
  _Held? _hold(Offset pointer) {
    if (!attached || !hasSize || _shownAs is _Hidden) {
      return null;
    }

    final held = _held = (
      pointer: pointer,
      grip: globalToLocal(pointer) - _pose.translation,
      size: size,
    );
    _driver.hold();
    _pose
      ..scaleX = 1
      ..scaleY = 1
      ..blend = 0;
    _shownAs = const _Lifted();
    _endReflow();
    SchedulerBinding.instance.scheduleFrame();

    return held;
  }

  /// The size the child is shown at when it comes from the hand of the pointer
  /// in another `Motion`, until layout tells the one it has here.
  Size? _heldSizeBefore;

  /// The size the child is shown at, for when [size] cannot be read.
  Size get _currentSize => _shownSize(_driver.size);

  /// Puts the child in the hand of the pointer that held it in [other], which
  /// stood for the same item. It takes the size it has here on the way.
  void _holdFrom(RenderMotion other, _Held held) {
    _heldSizeBefore = other._currentSize;
    _held = held;
    _shownAs = const _Lifted();
    SchedulerBinding.instance.scheduleFrame();
  }

  /// Whether a finger that pulls the child down has hold of its route: the
  /// child does not follow the gesture as it does the one of the system. That
  /// lasts until the route is at rest again, or gone.
  bool _pullsRoute = false;

  /// Whether the child was taken from such a finger: the gesture lasts until
  /// the page is gone, and is no concern of this motion.
  bool _ignoresGesture = false;

  /// The velocity the child was thrown with to close its page, for the holder
  /// of its tag below to take it from there.
  Offset? _thrown;

  /// Has the child pulled down by a finger at [pointer]. Returns false when
  /// there is nothing to pull.
  bool _startPull(Offset pointer) {
    _pullsRoute = _hold(pointer) != null;
    _thrown = null;

    return _pullsRoute;
  }

  /// Moves the child along with the finger that pulls it, shown at [scale].
  void _pullTo(Offset pointer, double scale) {
    if (_held != null) {
      _pose
        ..scaleX = scale
        ..scaleY = scale;
      _dragTo(pointer);
    }
  }

  /// Leaves the child where the finger lets go of it, until the holder of its
  /// tag below takes it with this [velocity]. Without one, it stays there
  /// while its page goes away.
  void _throw(Offset velocity) {
    if (_held != null) {
      _thrown = velocity;
      SchedulerBinding.instance.scheduleFrame();
    }
  }

  /// Gives up the child to the `Motion` that stands for the same item now.
  void _release() {
    if (_held != null) {
      _held = null;
      _driver.snap();
    }
  }

  /// Moves the child along with the pointer that holds it.
  void _dragTo(Offset pointer) {
    final held = _held;

    if (held == null || !attached || !hasSize) {
      return;
    }

    _stayInHand(_held = (pointer: pointer, grip: held.grip, size: held.size));
    SchedulerBinding.instance.scheduleFrame();
  }

  /// Lets go of the child, which travels to its place from where it is, with
  /// the [velocity] of the pointer in global coordinates.
  void _drop(Offset velocity) {
    final held = _held;
    _held = null;

    if (held == null || !attached || !hasSize) {
      return;
    }

    if (_enabled && _hasPlace) {
      _driver.run(
        _spec,
        velocity:
            globalToLocal(held.pointer + velocity) -
            globalToLocal(held.pointer),
      );
    } else {
      _driver.snap();
      _onRest();
    }

    SchedulerBinding.instance.scheduleFrame();
  }

  /// Keeps the same point of the child under the pointer, even while the child
  /// changes size, a tile that becomes a row say.
  void _stayInHand(_Held held) {
    final (:pointer, :grip, size: heldSize) = held;
    final shown = _shownSize(size);
    _pose.translation =
        globalToLocal(pointer) -
        Offset(
          heldSize.width > 0 ? grip.dx * shown.width / heldSize.width : grip.dx,
          heldSize.height > 0
              ? grip.dy * shown.height / heldSize.height
              : grip.dy,
        );
  }

  int _arrivedScene = -1;

  /// How far the child is currently painted from its layout position.
  Offset get translation => _pose.translation;

  /// Whether the child is travelling.
  bool get isMoving => _isOnTheMove;

  /// Whether another motion currently shows the element this one shares its
  /// tag with. A suppressed motion keeps its place in the layout but is not
  /// painted, cannot be hit and is left out of the semantics tree.
  bool get isSuppressed => _presentation is _Hidden;

  _MotionPose get _pose => _driver.pose;

  _Presentation _presentation = const _InPlace();
  _Presentation get _shownAs => _presentation;
  set _shownAs(_Presentation value) {
    final wasHidden = _presentation is _Hidden;
    _presentation = value;

    if (wasHidden != value is _Hidden && attached) {
      markNeedsSemanticsUpdate();
    }
  }

  /// The size the child took the last time this box was laid out, and
  /// whether a layout to give it back its own size is on its way.
  Size? _naturalSize;
  bool _resettingReflow = false;

  /// Whether the child is laid out at another size than its own.
  bool _forcesBody = false;

  /// The last scene this motion was part of.
  int _lastScene = -2;

  /// The last scene in which a sibling showed this motion on its way out of a
  /// lazy list.
  int _lastHostedScene = -2;

  /// The last scene in which its layout position was read. One that comes back
  /// on screen after a while does not travel from where it was when it left.
  int _lastMeasuredScene = -2;

  // What layout said in the previous scene.
  Offset? _lastPosition;
  Size? _lastSize;
  RenderObject? _lastOrigin;
  RenderObject? _lastParent;

  // The tag this motion holds, and the scope it holds it in.
  RenderMotionScope? _tagScope;
  Object? _heldTag;
  _MotionTagGroup? _group;

  /// The scene count of the tag scope while the scene being built was
  /// prepared.
  int _scene = -1;

  /// The overlay this motion is painted in for the scene being built.
  _MotionOverlayLayer? _overlay;

  @override
  bool get alwaysNeedsCompositing => child != null;

  // ---------------------------------------------------------------------------
  // Layout.

  _RenderMotionBody? get _body {
    final child = this.child;

    return child is _RenderMotionBody ? child : null;
  }

  /// The size the child is shown at right now.
  Size _shownSize(Size natural) {
    final width = natural.width * _pose.scaleX;
    final height = natural.height * _pose.scaleY;

    return Size(width < 0 ? 0 : width, height < 0 ? 0 : height);
  }

  /// Whether the child is to be laid out at the size it is shown at, rather
  /// than at the one it takes in its parent.
  bool get _reflows {
    return _resize == MotionResize.reflow &&
        _isOnTheMove &&
        // Pulled down, it shrinks as a whole.
        !_pullsRoute &&
        (_pose.scaleX != 1 || _pose.scaleY != 1);
  }

  @override
  void performLayout() {
    final body = _body;

    if (body == null) {
      super.performLayout();
      _driver.size = size;
      return;
    }

    // The shuttle is laid out along with the child: the size it takes off with
    // has to be known before, the first time as well.
    if (_tag != null && _shownAs is! _Flight) {
      _shuttleFrame = _startSize ?? _shuttleFrame;
    }

    // The size the child takes in its parent: the one its neighbours see.
    body.forcedSize = null;
    _forcesBody = false;
    body.layout(constraints, parentUsesSize: true);
    final natural = body.size;
    final previous = _heldSizeBefore ?? _naturalSize;
    _heldSizeBefore = null;
    size = natural;
    _naturalSize = natural;
    _driver.size = natural;

    if (_tag != null) {
      _updateShuttleFrame();
    }

    final inHand = _held != null && _resize != MotionResize.none;

    if (_resize != MotionResize.reflow && !inHand) {
      return;
    }

    // A change of size is known here, unlike a change of position: the child
    // can be laid out at its previous size in this very pass.
    if (previous != null &&
        previous != natural &&
        !previous._isNothing &&
        !natural._isNothing &&
        _enabled &&
        !_followsRoute &&
        _shownAs is! _Hidden) {
      _pose.keepSize(previous, natural);

      // Only its size changes on its own in hand.
      if (inHand) {
        _pose.translation = Offset.zero;
      }

      _driver.run(_spec);
    }

    if (_reflows) {
      _forcesBody = true;
      body
        ..naturalSize = natural
        ..forcedSize = _shownSize(natural)
        ..layout(
          _ForcedConstraints(natural, _shownSize(natural)),
          parentUsesSize: true,
        );
    }
  }

  /// Lays the child out at the size the pose has just reached.
  void _onTick() {
    final held = _held;

    if (held != null && attached && hasSize) {
      _stayInHand(held);
    }

    // Only an element of a tag flies, with a shuttle.
    if (_tag != null) {
      _updateShuttleFrame();
      _shuttle?.markNeedsLayout();
      _reportProgress();
      _keepSourceReady();
    }

    final body = _body;
    final natural = _naturalSize;

    if (body == null || natural == null || !attached || !_reflows) {
      return;
    }

    _forcesBody = true;
    body
      ..naturalSize = natural
      ..forcedSize = _shownSize(natural)
      ..markNeedsLayout();
  }

  /// Gives the child back the size it takes in its parent.
  void _endReflow() {
    final body = _body;

    if (!_forcesBody || body == null || !attached) {
      return;
    }

    _forcesBody = false;
    body
      ..forcedSize = null
      ..markNeedsLayout();
    markNeedsLayout();
  }

  /// Does [_endReflow] once the frame is over, for a motion that stopped
  /// while a scene was being prepared: layout cannot be asked for then.
  void _endReflowAfterFrame() {
    if (_resettingReflow || _reflows) {
      return;
    }

    _resettingReflow = true;
    // Called while a scene is prepared: the callback runs at the end of
    // this frame, and asks for a layout, hence for another frame.
    SchedulerBinding.instance.addPostFrameCallback((_) {
      _resettingReflow = false;

      if (!_reflows) {
        _endReflow();
      }
    });
  }

  // ---------------------------------------------------------------------------
  // Preparing a scene.

  /// Brings this motion up to date with layout and with the other holders of
  /// its tag. Returns whether its layer has to be composited again.
  ///
  /// Called by the layer before anything is added to the scene, once layout
  /// is final for the whole tree.
  bool _prepareScene(bool appliedAtRest) {
    if (!attached || !hasSize) {
      return false;
    }

    final newSize = size;
    final change = _measure();
    _lastScene = _SceneCounter.current;
    final group = _joinTagGroup();
    _scene = _tagScope?._sceneCount ?? -1;
    final tookOver = group != null && _settleTag(group);

    // Its element went to another motion, or came back from one.
    if (tookOver || _shownAs is _Hidden) {
      _held = null;
    }

    final held = _held;

    if (held != null) {
      final before = _heldSizeBefore;
      _heldSizeBefore = null;

      // Taken once laid out: the size it comes with was not seen by layout.
      if (before != null &&
          before != newSize &&
          _enabled &&
          _resize != MotionResize.none &&
          !before._isNothing &&
          !newSize._isNothing) {
        _pose.placeOn(Offset.zero & before, newSize);
        _driver.run(_spec);
      }

      _stayInHand(held);
    } else if (!tookOver &&
        !_followsRoute &&
        change != null &&
        _enabled &&
        _shownAs is! _Hidden) {
      _followLayout(
        moved: change.moved,
        from: change.from,
        sameParent: change.sameParent,
      );
    }

    if (group != null) {
      _followBackGesture(group);
      _followRoute();
      _publish(group);
    }

    _land();

    if (_forcesBody) {
      _endReflowAfterFrame();
    }

    _overlay = _findOverlay();
    _overlay?.expectEntries(leaving: _leavingSource);

    final inFlight = _shownAs is _Flight;
    final hidden = _shownAs is _Hidden;

    // A hidden motion builds the shuttle of the flight that will bring the
    // element back, ahead of it.
    if (inFlight || _wasInFlight || hidden != _wasHidden) {
      _onFlightChanged?.call();
    }

    _wasHidden = hidden;

    if (inFlight) {
      final laidOutFrame = _shuttleFrame;
      _updateShuttleFrame();

      // Only when needed: it asks for another frame, which would ask for the
      // next one in turn, for as long as a finger holds the flight still.
      if (_shuttleFrame != laidOutFrame) {
        _relayoutShuttleAfterFrame();
      }
    }

    _wasInFlight = inFlight;

    return !(appliedAtRest && _shownAs is _InPlace && _pose.isNeutral);
  }

  /// Reads where layout puts this motion, and tells what changed since the
  /// previous scene. Null when there is nothing to compare it with.
  ({Offset moved, Size from, bool sameParent})? _measure() {
    // Before anything is remembered: it looks at how the siblings moved.
    final correction = _listEdge?.correctionInScene() ?? Offset.zero;
    final (:origin, :position) = _computeLayoutPosition(this);
    final lastPosition = _lastPosition;
    final lastSize = _lastSize;
    final comparable =
        _SceneCounter.current - _lastMeasuredScene <= 1 &&
        identical(origin, _lastOrigin);
    final sameParent = identical(parent, _lastParent);
    _lastPosition = position;
    _lastSize = size;
    _lastOrigin = origin;
    _lastParent = parent;
    _lastMeasuredScene = _SceneCounter.current;

    if (!comparable || lastPosition == null || lastSize == null) {
      return null;
    }

    return (
      moved: position - lastPosition - correction,
      from: lastSize,
      sameParent: sameParent,
    );
  }

  /// How far layout moved this motion since the previous scene, before
  /// [_measure] is called in this one. Null when there is nothing to compare its
  /// place with.
  Offset? get _shiftSinceLastScene {
    final lastPosition = _lastPosition;

    if (!attached ||
        !hasSize ||
        lastPosition == null ||
        _SceneCounter.current - _lastMeasuredScene > 1) {
      return null;
    }

    final (:origin, :position) = _computeLayoutPosition(this);

    return identical(origin, _lastOrigin) ? position - lastPosition : null;
  }

  /// Starts travelling from where layout had this child in the previous
  /// scene.
  void _followLayout({
    required Offset moved,
    required Size from,
    required bool sameParent,
  }) {
    final to = size;
    var changed = false;

    if (moved.distanceSquared > _minMoveSquared) {
      _pose.translation -= moved;
      changed = true;
    }

    // With `reflow`, a change of size was already seen during layout.
    if (_resize != MotionResize.none &&
        _resize != MotionResize.reflow &&
        to != from &&
        !to._isNothing &&
        !from._isNothing) {
      _pose.keepSize(from, to);
      changed = true;
    }

    if (!changed) {
      return;
    }

    if (!sameParent && _shownAs is _InPlace) {
      _shownAs = const _Lifted();
    }

    _driver.run(_spec);
  }

  // ---------------------------------------------------------------------------
  // Edges of lazy lists.

  /// The lazy list this motion is in an item of, unless another motion of the
  /// item is around this one, and the item.
  _ListEdge? _listEdge;
  RenderObject? _listItem;

  void _joinListEdge() {
    RenderObject item = this;

    for (var node = parent; node != null; node = node.parent) {
      if (node is RenderSliverMultiBoxAdaptor) {
        _listItem = item;
        _listEdge = _ListEdge.of(node)..motions.add(this);
        return;
      }

      if (node is RenderMotion || node is RenderAbstractViewport) {
        return;
      }

      item = node;
    }
  }

  void _leaveListEdge() {
    _listEdge?.remove(this);
    _listEdge = null;
    _listItem = null;
  }

  int get _listIndex {
    final itemData = _listItem?.parentData;

    return itemData is SliverMultiBoxAdaptorParentData
        ? itemData.index ?? 0
        : 0;
  }

  /// Once per scene and per list, brings the motions the list does not paint
  /// up to date. Returns whether this motion shows some of them, on their way
  /// out.
  bool _gatherLeaving() {
    final edge = _listEdge;

    if (edge == null) {
      return false;
    }

    // A picture of the scene can also be taken between two frames: it shows what
    // the last one did.
    final inFrame =
        SchedulerBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks;

    if (inFrame && edge.scene != _SceneCounter.current) {
      edge
        ..scene = _SceneCounter.current
        ..before.clear()
        ..after.clear();
      var first = this;
      var last = this;
      final leaving = <RenderMotion>[];

      for (final motion in edge.motions) {
        // Painting is over: a layer that is not attached is not in the scene.
        if (motion.layer?.attached ?? false) {
          first = motion._listIndex < first._listIndex ? motion : first;
          last = motion._listIndex > last._listIndex ? motion : last;
        } else if (motion._prepareUnpainted()) {
          leaving.add(motion);
        }
      }

      edge
        ..first = first
        ..last = last;

      for (final motion in leaving) {
        (motion._listIndex < first._listIndex ? edge.before : edge.after).add(
          motion,
        );
      }
    }

    return _leavingBefore.isNotEmpty || _leavingAfter.isNotEmpty;
  }

  /// The motions this one shows on their way out in the scene being built,
  /// behind and in front of itself.
  List<RenderMotion> get _leavingBefore {
    final edge = _listEdge;

    return edge != null && identical(edge.first, this) ? edge.before : const [];
  }

  List<RenderMotion> get _leavingAfter {
    final edge = _listEdge;

    return edge != null && identical(edge.last, this) ? edge.after : const [];
  }

  /// Does the part of [_prepareScene] that matters to a motion its list lays
  /// out but does not paint. Returns whether it is to be shown all the same.
  bool _prepareUnpainted() {
    final itemData = _listItem?.parentData;

    // Kept alive out of the list, it has no place.
    if (!attached ||
        !hasSize ||
        itemData is! KeepAliveParentDataMixin ||
        itemData.keptAlive) {
      return false;
    }

    // Measured even when it is not shown, to travel from there if it is
    // painted in the next scene.
    final change = _measure();
    final scene = _SceneCounter.current;
    final wasShown = scene - _lastScene <= 1 || scene - _lastHostedScene <= 1;
    final layer = this.layer;
    final group = _group;

    if (!wasShown ||
        !_enabled ||
        _held != null ||
        _shownAs is! _InPlace ||
        layer is! _MotionLayer ||
        (group != null && !identical(group.shown, this))) {
      return false;
    }

    if (change != null && change.sameParent) {
      _followLayout(moved: change.moved, from: change.from, sameParent: true);
    }

    if (!_driver.isRunning) {
      return false;
    }

    _lastHostedScene = scene;
    layer.updateContent();

    return true;
  }

  /// Paints the siblings that are [leaving] the list, this motion being painted
  /// at [origin].
  void _paintLeaving(
    ui.SceneBuilder builder,
    List<RenderMotion> leaving,
    Offset origin,
  ) {
    final edge = _listEdge;

    if (edge == null || leaving.isEmpty) {
      return;
    }

    final fromList = Matrix4.tryInvert(getTransformTo(edge.list));

    if (fromList == null) {
      return;
    }

    for (final motion in leaving) {
      final layer = motion.layer;

      // Never painted: there is no picture of it to show.
      if (layer is! _MotionLayer) {
        continue;
      }

      final frame = motion._frameAt(Offset.zero);
      final clip = motion._clipOf(frame);
      final place = Matrix4.translationValues(origin.dx, origin.dy, 0)
        ..multiply(fromList)
        ..multiply(motion.getTransformTo(edge.list));
      builder.pushTransform(place.storage);

      if (clip != null) {
        builder.pushClipRRect(clip);
      }

      // It keeps the picture it had when it was last painted, whose size may
      // not be the one it has now.
      builder.pushTransform(
        motion._fit(frame, layer.paintedSize, layer.origin).storage,
      );
      layer.addChildrenToScene(builder);
      builder.pop();

      if (clip != null) {
        builder.pop();
      }

      builder.pop();
    }
  }

  // ---------------------------------------------------------------------------
  // Settling the tag.

  /// Decides whether this motion shows the element of its tag, and takes it
  /// over from the previous holder when it has just become the one that
  /// does. Returns whether it took off.
  bool _settleTag(_MotionTagGroup group) {
    final current = group.currentIn(_scene);

    if (_staysInPageDuringGesture(group, current)) {
      return false;
    }

    if (!identical(current, this)) {
      _checkOnStage(current);

      // In the scene it is taken over, the previous holder still paints
      // itself: the newcomer only shows it from the next one. Until the
      // newcomer has taken it, it keeps showing it too: the newcomer may
      // not be in the scene yet, in a page that has just come back on
      // screen.
      final handingOver =
          (identical(group.handedOverBy, this) &&
              group.handedOverScene == _scene) ||
          identical(group.shown, this);

      if (!handingOver && _shownAs is! _Hidden) {
        _driver.snap();
        _shownAs = const _Hidden();
      }

      return false;
    }

    if (identical(group.shown, this)) {
      return false;
    }

    final previous = group.shown;
    final tookOff = _enabled && _takeOver(group);

    if (!tookOff && _shownAs is _Hidden) {
      _shownAs = const _InPlace();
    }

    group
      ..shown = this
      ..handedOverBy = previous
      ..handedOverScene = _scene;

    // The previous holder may not prepare a scene for a while, a page below
    // a pushed one say: it is told at once, to get ready to take the element
    // back.
    previous?._onFlightChanged?.call();

    return tookOff;
  }

  /// Asks for another scene if [current], which shows the element instead of
  /// this motion, turns out not to be part of this one: it is this motion's
  /// turn again.
  void _checkOnStage(RenderMotion? current) {
    final scene = _scene;

    if (current == null || current._scene >= scene) {
      return;
    }

    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (attached && current._scene < scene) {
        SchedulerBinding.instance.scheduleFrame();
      }
    });
  }

  /// While a back gesture drags a route without letting the element travel,
  /// shows the holder in that route and the one before it in their own pages,
  /// and hands the element over between them without a flight. Returns
  /// whether this motion is one of those two.
  bool _staysInPageDuringGesture(_MotionTagGroup group, RenderMotion? current) {
    final gestureHolder = group.gestureHolder;

    if (gestureHolder != null && !gestureHolder.attached) {
      group.gestureHolder = null;
      return false;
    }

    if (gestureHolder == null ||
        !(identical(gestureHolder, this) ||
            identical(group.holderBefore(gestureHolder), this))) {
      return false;
    }

    if (_shownAs is! _InPlace) {
      _driver.snap();
      _shownAs = const _InPlace();
    }

    if (identical(current, this) && !identical(group.shown, this)) {
      group
        ..shown = this
        ..handedOverBy = null
        ..blendedWith = null
        ..blend = 0;
    }

    return true;
  }

  /// Starts from where the previous holder of the tag was painted. Returns
  /// false when there is none.
  bool _takeOver(_MotionTagGroup group) {
    final previous = group.shown;
    final from = group.position;
    final fromSize = group.size;
    final scope = _tagScope;

    if (previous == null || from == null || fromSize == null || scope == null) {
      return false;
    }

    // Out of sight for a while, in a page covered by this one say: nobody saw
    // the element leave from there. It is the next photo of a viewer, not one
    // that opens.
    if (_SceneCounter.current - previous._lastScene > 1) {
      return false;
    }

    // Pulled down to close its page, the element leaves the finger as fast as
    // the finger went, whatever the page does.
    final pulled = previous._pullsRoute && previous._held != null;
    _ignoresGesture = pulled;
    final left = previous._shownAs;
    final dragged = left is _Flight && left.dragged;

    _pose.placeOn(_startFrom(from - _placeInScope(), fromSize), size);

    // The previous holder may already have been fading into this one: carry
    // on from the mix it had reached.
    final takenBack = identical(group.blendedWith, this);
    _pose.blend = takenBack ? 1 - group.blend : 1;
    final returning =
        group.holders.indexOf(previous) > group.holders.indexOf(this);
    final flight = _Flight(
      source: previous.attached ? previous : null,
      fromRadius: group.radius ?? BorderRadius.zero,
      returning: returning,
      // Elements that go back together do not open anything over each other.
      number: returning ? scope._flightCount : ++scope._flightCount,
      startedScene: _scene,
      fadeStart: 1 - _pose.blend,
      fadeFrom: takenBack ? 1 - group.opacity : 0,
    );
    _shownAs = flight;

    final spec = _spec;
    final transition = spec is _RouteMotionSpec && !pulled
        ? _transitionFrom(previous)
        : null;
    final progress = transition?.progress();

    if (spec is _RouteMotionSpec &&
        transition != null &&
        progress != null &&
        progress < 1) {
      _driver.hold();
      final pacing = flight.pacing = _ByRoute(
        progress: transition.progress,
        from: from,
        fromSize: fromSize,
        startProgress: progress,
        startBlend: _pose.blend,
        // Let go by a back gesture, the element goes on with the page, which
        // eases on its own: easing it again would stop it first.
        curve: dragged ? Curves.linear : spec.curve,
      );
      _tickWith(transition.animation, flight, () {
        final progress = pacing.progress();

        if (progress == null) {
          _endRoutePacing(flight);
          _onRest();
        } else {
          _placeOnRoute(pacing, progress);
          _onTick();
        }
      });
    } else {
      final thrown = pulled ? previous._thrown : null;
      _driver.run(
        spec,
        velocity: thrown == null
            ? Offset.zero
            : globalToLocal(thrown) - globalToLocal(Offset.zero),
      );
    }

    return true;
  }

  /// While a back gesture drags the route this motion is in, puts the child
  /// as far on its way to the previous holder of its tag as the gesture is,
  /// and lets it travel on its own again once the gesture is over.
  void _followBackGesture(_MotionTagGroup group) {
    if (_pullsRoute || _ignoresGesture) {
      if (_held != null || _route.gestureProgress != null) {
        return;
      }

      _pullsRoute = false;
      _ignoresGesture = false;
    }

    // As with a `Hero`, both ends have to agree.
    final below = _transitionOnUserGestures ? group.holderBefore(this) : null;
    final travels =
        _transitionOnUserGestures &&
        (below == null || below._transitionOnUserGestures);

    if (!travels) {
      _stayDuringBackGesture(group);
      return;
    }

    final shown = _shownAs;
    final canFollow = shown is! _Hidden && !_departing && _enabled;
    final progress = canFollow ? _route.gestureProgress : null;
    final home = progress == null ? null : below;

    if (progress == null || home == null || !home.hasSize) {
      if (shown is _Flight && shown.pacing is _ByGesture) {
        shown.pacing = const _ByTime();

        // Released without leaving: back to its own place. When it leaves
        // instead, the previous holder takes over from where it stands.
        if (!_departing) {
          _driver.run(_spec);
        }
      }

      return;
    }

    _driver.hold();
    _placeUnderGesture(home, progress);

    if (shown is! _Flight || shown.pacing is! _ByGesture) {
      final flight = _shownAs = _Flight(
        source: home,
        fromRadius: home._borderRadius,
        returning: false,
        number: _tagScope?._flightCount ?? -1,
        startedScene: -1,
        pacing: const _ByGesture(),
      );
      _tickWith(_route?.animation, flight, () {
        final progress = _route.gestureProgress;

        if (progress != null && home.attached && home.hasSize) {
          _placeUnderGesture(home, progress);
          _onTick();
        }
      });
    }
  }

  /// Puts the child as far on its way to [home] as the gesture is, back along
  /// the path the element came by.
  void _placeUnderGesture(RenderMotion home, double progress) {
    final offset = home._placeInScope() - _placeInScope();
    _placeAlong(_startFrom(offset, home.size), 1 - progress);
    _pose.blend = progress;
  }

  /// Marks the group as dragged by a back gesture that does not let the
  /// element travel, from the start of the gesture until the route is back
  /// in place. A route that leaves keeps the mark until it is gone.
  void _stayDuringBackGesture(_MotionTagGroup group) {
    final dragged = _route.gestureProgress != null;

    if (dragged && identical(group.shown, this) && _shownAs is! _Hidden) {
      group.gestureHolder = this;
    } else if (identical(group.gestureHolder, this) &&
        !dragged &&
        !_departing &&
        !_route.isMoving) {
      group.gestureHolder = null;
    }
  }

  /// The transition that hands the element over from [previous]: its
  /// animation, and how far it has gone, from 0 to 1, read again in every
  /// scene. Null when no route is on the move.
  ///
  /// Holders in the same route never follow it. The route of this motion
  /// comes in when it is pushed. When the route of [previous] is popped, its
  /// animation is the one to follow: the page below does not always hear
  /// about it.
  ({Animation<double>? animation, double? Function() progress})?
  _transitionFrom(RenderMotion previous) {
    // Two holders in one route hand the element over within a page, even
    // while that page comes in: that is no flight between routes.
    final route = _route.anchor;

    if (route != null && identical(route, previous._route.anchor)) {
      return null;
    }

    if (_route.progress != null) {
      return (animation: _route?.animation, progress: () => _route.progress);
    }

    if (!previous._departing || previous._route.progress == null) {
      return null;
    }

    return (
      animation: previous._route?.animation,
      progress: () {
        final value = previous.attached ? previous._route.progress : null;

        return value == null ? null : 1 - value;
      },
    );
  }

  /// Puts the child as far on its way as the transition of its route is,
  /// for a flight timed by it, and lands it when the transition is over.
  void _followRoute() {
    final shown = _shownAs;

    if (shown is! _Flight) {
      return;
    }

    final pacing = shown.pacing;

    if (pacing is! _ByRoute) {
      return;
    }

    final progress = pacing.progress();

    if (progress == null) {
      _endRoutePacing(shown);
      _restAfterFrame();
      return;
    }

    // Measured again in every scene: the place can move during the flight.
    _placeOnRoute(pacing, progress);
  }

  /// Puts the child as far on its way as the transition is at [progress].
  void _placeOnRoute(_ByRoute pacing, double progress) {
    final along = pacing.at(progress);
    _placeAlong(
      _startFrom(pacing.from - _placeInScope(), pacing.fromSize),
      along,
    );
    _pose.blend = pacing.blendAt(along);
  }

  /// Puts the child at its place: the transition [flight] followed is over.
  void _endRoutePacing(_Flight flight) {
    flight.pacing = const _ByTime();
    _pose.reset();
  }

  /// The frame the element starts from, relatively to the place of this
  /// motion, when it was painted at [offset] from there at [startSize].
  ///
  /// Without a change of size, it keeps the size of this motion and starts
  /// where the centre of the other one was.
  Rect _startFrom(Offset offset, Size startSize) {
    if (_resize != MotionResize.none &&
        !size._isNothing &&
        !startSize._isNothing) {
      return offset & startSize;
    }

    final center = (offset & startSize).center;

    return Rect.fromCenter(
      center: center,
      width: size.width,
      height: size.height,
    );
  }

  /// Sets the pose to where [_path] puts the frame [along] the way from
  /// [from] to the place of this motion.
  void _placeAlong(Rect from, double along) {
    _pose.placeOn(_path.transform(from, Offset.zero & size, along), size);
  }

  /// Calls [move] every time [animation] ticks, for as long as [flight] keeps
  /// its pacing. That is before the frame is built and laid out, as when the
  /// driver ticks: the child and the shuttle are laid out at the size of this
  /// frame.
  void _tickWith(
    Animation<double>? animation,
    _Flight flight,
    VoidCallback move,
  ) {
    if (animation == null) {
      return;
    }

    final pacing = flight.pacing;

    void listener() {
      if (!identical(_shownAs, flight) || !identical(flight.pacing, pacing)) {
        animation.removeListener(listener);
      } else if (attached && hasSize) {
        move();
      }
    }

    animation.addListener(listener);
  }

  /// Calls [_onRest] once the scene is built: it can change the tree.
  void _restAfterFrame() {
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (attached) {
        _onRest();
      }
    });
  }

  /// Whether a flight is timed by the transition of a route.
  bool get _followsRoute {
    final shown = _shownAs;

    return shown is _Flight && shown.pacing is _ByRoute;
  }

  /// Tells the other holders of the tag where this one shows the element.
  void _publish(_MotionTagGroup group) {
    if (!identical(group.shown, this) || _shownAs is _Hidden) {
      return;
    }

    // At rest at another size: that is what the element leaves with if this
    // motion is removed, which nothing announces.
    if (!_isOnTheMove && group.restingSize != size) {
      group.restingSize = size;
      SchedulerBinding.instance.addPostFrameCallback((_) => _prepareReturn());
    }

    // In hand, it is where the finger is, even when its page slides away.
    final frame = _pullsRoute && _held != null
        ? _paintedFrame()
        : (_placeInScope() + _pose.translation) & _frameSize;
    group
      ..position = frame.topLeft
      ..size = frame.size
      ..radius = _radius
      ..blend = _pose.blend.clamp(0.0, 1.0)
      ..opacity = _opacities.own
      ..blendedWith = _liveSource;
  }

  /// The frame the child is painted in, in the coordinate system of the tag
  /// scope, the transition of its route included.
  Rect _paintedFrame() {
    final scope = _tagScope;
    final isBelow = scope != null && !scope._isImplicit;
    final frame = MatrixUtils.transformRect(
      _computeTransformTo(this, isBelow ? scope : null),
      _pose.frameFor(size),
    );

    return isBelow || scope == null || !scope.attached
        ? frame
        : frame.shift(-scope.localToGlobal(Offset.zero));
  }

  /// Puts this motion back in the tree once what kept it above it is over.
  void _land() {
    final shown = _shownAs;

    if (_driver.isRunning || _held != null || _liftNow != null) {
      return;
    }

    if (shown is _Lifted) {
      _shownAs = const _InPlace();
    } else if (shown is _Flight && shown.pacing is _ByTime) {
      // Landing while its route is still on the move would hand the element
      // back to a page that slides or fades.
      if (!_route.isMoving) {
        _shownAs = const _InPlace();
      }
    }
  }

  /// Whether a holder that stays will take the element from this one, whose
  /// route is going away.
  bool get _isAwaited {
    return _group?.holders.any((holder) {
          return holder.attached && !holder._departing;
        }) ??
        false;
  }

  /// The motion the element is taken over from, if its page is going away.
  RenderMotion? get _leavingSource {
    final source = _liveSource;

    return source != null && source._departing ? source : null;
  }

  /// The overlay to paint in instead of this object's own place in the tree.
  _MotionOverlayLayer? _findOverlay() {
    final shown = _shownAs;

    // The route this motion is in is going away: whatever it shows leaves
    // with it, painted in its page rather than above every page. Unless
    // another page is about to take the element: it waits where it is.
    if (_departing && !_isAwaited) {
      return null;
    }

    if (shown is _Flight) {
      // An element on its way back to where it came from belongs below
      // whatever was opened in the meantime: another element taking off, or
      // a route pushed over its own. It finishes its way in the tree.
      if (shown.returning && !shown.grounded) {
        final overtaken = _tagScope?._flightCount != shown.number;
        final covered = !_route.isOnTop;
        shown.grounded = overtaken || covered;
      }

      if (shown.grounded) {
        return null;
      }
    } else if (shown is! _Lifted) {
      return null;
    }

    final overlay =
        (_tagScope ?? _nearestScope() ?? _implicitScope?.call())?._overlayLayer;

    return overlay != null && overlay.attached ? overlay : null;
  }

  void _onRest() {
    _endReflow();

    if (attached) {
      // The semantics geometry was captured while the child was displaced.
      markNeedsSemanticsUpdate();
    }

    // The child has taken its size, but is still in hand.
    if (_held != null) {
      return;
    }

    _onEnd?.call();
  }

  // ---------------------------------------------------------------------------
  // Tags.

  /// The nearest scope above, looked for once per attachment: the
  /// ancestors only change through a detach and an attach.
  RenderMotionScope? _nearestScope() {
    if (!_scopeSearched) {
      _scopeSearched = true;
      _scopeAbove = null;

      for (var node = parent; node != null; node = node.parent) {
        if (node is RenderMotionScope) {
          _scopeAbove = node;
          break;
        }
      }
    }

    return _scopeAbove;
  }

  RenderMotionScope? _scopeAbove;
  bool _scopeSearched = false;

  /// The group of the motions that share this one's tag, once this one has
  /// joined it.
  _MotionTagGroup? _joinTagGroup() {
    final tag = _tag;
    final scope = tag == null
        ? null
        : _nearestScope() ?? _implicitScope?.call();

    if (!identical(scope, _tagScope) || tag != _heldTag) {
      _forgetTag();
    }

    if (scope == null || tag == null || _tagScope != null) {
      return _group;
    }

    _tagScope = scope;
    _heldTag = tag;
    _arrivedScene = scope._sceneCount;
    final group = scope._tagGroups.putIfAbsent(tag, _MotionTagGroup.new);
    final hasTwin = group.holders.any((holder) {
      return holder.attached && holder._arrivedScene == _arrivedScene;
    });

    // Two motions that show up together with one tag are two elements, not
    // one that moved: the second keeps to itself.
    if (hasTwin) {
      assert(_debugReportTwin(tag));
      return null;
    }

    final above = group.holders.indexWhere(_isBelow);

    if (above < 0) {
      group.holders.add(this);
    } else {
      group.holders.insert(above, this);
    }

    return _group = group;
  }

  /// Whether this motion, which joins the holders of its tag, is in a page
  /// below the one of [other]. Such a page may be painted for the first time
  /// long after the one above it, when an app opens on several pages at once:
  /// its holder does not take the element over for all that.
  bool _isBelow(RenderMotion other) {
    if (!other.attached || identical(_route.anchor, other._route.anchor)) {
      return false;
    }

    // A page that leaves uncovers this one, unless this one replaces it.
    return other._departing
        ? _route.progress == null
        : !_route.isOnTop && other._route.isOnTop;
  }

  static final Set<Object> _debugReportedTwins = {};

  bool _debugReportTwin(Object tag) {
    if (_debugReportedTwins.add(tag)) {
      debugPrint(
        'in_motion: two Motion widgets appeared in the same frame with '
        'the tag $tag. A tag stands for one element shown by one widget at a '
        'time, so the second one is not linked to it. Give them different '
        'tags, or show only one of them.',
      );
    }

    return true;
  }

  void _forgetTag() {
    final group = _group;
    final scope = _tagScope;
    final tag = _heldTag;

    if (group != null) {
      group.holders.remove(this);

      if (identical(group.shown, this)) {
        group
          ..shown = null
          ..position = null
          ..size = null
          ..radius = null
          ..blendedWith = null;
      }

      if (group.holders.isEmpty && scope != null && tag != null) {
        if (identical(scope._tagGroups[tag], group)) {
          scope._tagGroups.remove(tag);
        }
      }

      // The others only see it gone in the next scene, which nothing else
      // may ask for: one of them may have to show the element again.
      if (group.holders.isNotEmpty) {
        SchedulerBinding.instance.scheduleFrame();
      }
    }

    _group = null;
    _tagScope = null;
    _heldTag = null;

    if (_shownAs is _Hidden || _shownAs is _Flight) {
      _shownAs = const _InPlace();
    }

    // What set the pace of the flight, a route or a gesture, does not any
    // more: the child finishes its way on its own.
    if (attached && !_pose.isNeutral && !_driver.isRunning && _held == null) {
      _driver.run(_spec);
    }
  }

  /// Where this object rests in the coordinate system of its tag scope, its
  /// own motion left out.
  ///
  /// Inside the content of its route, this follows scrolling and transforms:
  /// two holders of a tag may sit in differently scrolled parts of the scope.
  /// The transition of the route itself is left out, so that an element
  /// flying between two routes goes straight from one resting place to the
  /// other while the pages slide or fade around it.
  Offset _placeInScope() {
    final scope = _tagScope;

    // The implicit scope is not above this object: both are measured from
    // the root.
    if (scope != null && scope._isImplicit) {
      final scopeFromRoot = scope.attached
          ? _computeLayoutPosition(scope, throughMotions: true).position
          : Offset.zero;

      return _placeFrom(null) - scopeFromRoot;
    }

    return _placeFrom(scope);
  }

  /// Where this object is in the coordinate system of [scope], an ancestor,
  /// or of the root when it is null.
  Offset _placeFrom(RenderObject? scope) {
    final anchor = _route.anchor;

    if (anchor != null && anchor.attached && !identical(anchor, this)) {
      final (:origin, :position) = _computeLayoutPosition(
        anchor,
        throughMotions: true,
      );

      if (identical(origin, scope)) {
        final inRoute = MatrixUtils.transformPoint(
          _computeTransformTo(this, anchor),
          Offset.zero,
        );

        return position + inRoute;
      }
    }

    return MatrixUtils.transformPoint(
      _computeTransformTo(this, scope),
      Offset.zero,
    );
  }

  // ---------------------------------------------------------------------------
  // Painting.

  /// The motion the element is being taken over from, while its content can
  /// still be shown.
  RenderMotion? get _liveSource {
    final shown = _shownAs;
    final source = shown is _Flight ? shown.source : null;

    return source != null && source.attached && source.hasSize ? source : null;
  }

  bool get _isOnTheMove {
    final shown = _shownAs;

    return _driver.isRunning ||
        _held != null ||
        (shown is _Flight && shown.pacing is! _ByTime);
  }

  /// The size the child is laid out at, which `reflow` makes differ from
  /// the size of this box.
  Size get _contentSize => _body?.contentSize ?? size;

  bool get _isMorphing {
    final usesFrame =
        _resize == MotionResize.morph || _resize == MotionResize.reflow;

    return usesFrame &&
        _isOnTheMove &&
        (_pose.scaleX != 1 || _pose.scaleY != 1 || _liveSource != null);
  }

  /// The corners of the frame right now.
  BorderRadius get _radius {
    final shown = _shownAs;
    final blend = _pose.blend.clamp(0.0, 1.0);

    if (shown is! _Flight || blend == 0) {
      return _borderRadius;
    }

    return _borderRadius * (1 - blend) + shown.fromRadius * blend;
  }

  /// The frame the child is shown through, for a child whose layout box
  /// starts at [base].
  Rect _frameAt(Offset base) {
    return _pose.frameFor(size).shift(base);
  }

  /// The transform that paints, in [frame], content of [contentSize] painted
  /// at [contentOrigin]: scaled as a whole to fill the frame and aligned to
  /// its top centre when morphing, scaled on each axis to fit it otherwise.
  Matrix4 _fit(Rect frame, Size contentSize, Offset contentOrigin) {
    // A box with no extent on an axis has nothing to scale on it.
    var scaleX = contentSize.width > precisionErrorTolerance
        ? frame.width / contentSize.width
        : 1.0;
    var scaleY = contentSize.height > precisionErrorTolerance
        ? frame.height / contentSize.height
        : 1.0;
    var left = frame.left;

    // A shuttle undoes this to fill the frame exactly, and is painted before
    // the flight is known: it always gets the simplest of the two.
    if (_isMorphing && !_showsShuttleNow) {
      scaleX = scaleY = scaleX > scaleY ? scaleX : scaleY;
      left += (frame.width - contentSize.width * scaleX) / 2;
    }

    return Matrix4.identity()
      ..setEntry(0, 0, scaleX)
      ..setEntry(1, 1, scaleY)
      ..setEntry(0, 3, left - contentOrigin.dx * scaleX)
      ..setEntry(1, 3, frame.top - contentOrigin.dy * scaleY);
  }

  /// How opaque this child and the previous holder of its tag are while one
  /// fades into the other.
  ///
  /// A shuttle stands in for both: it is shown alone, from the start.
  ({double own, double source}) get _opacities {
    if (!_isMorphing || _liveSource == null || _showsShuttleNow) {
      return (own: 1, source: 0);
    }

    final flight = _shownAs;
    final (start, from) = flight is _Flight
        ? (flight.fadeStart, flight.fadeFrom)
        : (0.0, 0.0);
    final progress = 1 - _pose.blend.clamp(0.0, 1.0);
    final rest = 1 - start;
    final along = rest <= 0 ? 1.0 : ((progress - start) / rest).clamp(0.0, 1.0);

    // The source stays opaque until this child covers it, so that the frame
    // never lets what is behind it show through.
    return (
      own: from + (1 - from) * (along / 0.6).clamp(0.0, 1.0),
      source: 1 - ((along - 0.6) / 0.4).clamp(0.0, 1.0),
    );
  }

  ui.RRect? _clipOf(Rect frame) {
    // A shuttle is laid out at the size of the frame and draws its own
    // shape: like the one of a `Hero`, it may paint past it, a shadow say.
    return _isMorphing && !_showsShuttleNow ? _radius.toRRect(frame) : null;
  }

  /// Hands this child, and the previous holder of its tag while they fade
  /// into one another, to [overlay] for the scene being built.
  void _paintInOverlay(
    _MotionOverlayLayer overlay,
    ContainerLayer layer,
    Offset origin,
  ) {
    final shown = _shownAs;
    final placed = shown is _Flight;
    final frame = _frameAt(
      placed ? overlay.scopeOrigin + _placeInScope() : origin,
    );
    final clip = _clipOf(frame);
    final opacities = _opacities;
    final source = _liveSource;
    final sourceLayer = source?.layer;

    final takingOff = shown is _Flight && shown.startedScene == _scene;
    // A route transition may paint the page the source is in as a picture
    // of it: the source is not in the scene, and has nothing to fade from.
    final sourceShown =
        !takingOff &&
        opacities.source > 0 &&
        shown is _Flight &&
        source != null &&
        sourceLayer is _MotionLayer &&
        sourceLayer.attached;

    if (sourceShown) {
      overlay.add(
        _MotionOverlayEntry(
          layer: sourceLayer,
          content: _fit(frame, source._contentSize, sourceLayer.origin),
          placed: true,
          clip: clip,
          opacity: opacities.source,
        ),
      );
    }

    overlay.add(
      _MotionOverlayEntry(
        layer: layer,
        content: _fit(frame, _contentSize, origin),
        placed: placed,
        clip: clip,
        lift: _liftNow,
        frame: frame,
        radius: _radius,
        // In the scene it takes off, the previous holder still paints
        // itself. Afterwards, only a source on screen can show through.
        opacity: takingOff || sourceShown ? opacities.own : 1,
      ),
    );
  }

  /// The transform from the child's coordinates to this box's.
  Matrix4 get _childTransform {
    return _fit(_frameAt(Offset.zero), _contentSize, Offset.zero);
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    if (child == null) {
      layer = null;
      return;
    }

    final motionLayer = (layer as _MotionLayer?) ?? _MotionLayer();
    motionLayer
      ..motion = this
      ..origin = offset
      ..paintedSize = _contentSize;
    layer = motionLayer;
    context.pushLayer(motionLayer, super.paint, offset);
  }

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    if (!_pose.isNeutral) {
      transform.multiply(_childTransform);
    }
  }

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    final edge = _listEdge;

    return edge == null
        ? _hitTestShown(result, position: position)
        : edge.hitTest(result, this, position: position);
  }

  /// Hits the child where this motion shows it.
  bool _hitTestShown(BoxHitTestResult result, {required Offset position}) {
    if (_shownAs is _Hidden) {
      return false;
    }

    // Like RenderTransform, the child is hit where it is painted, whatever the
    // layout box says.
    return hitTestChildren(result, position: position);
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    return result.addWithPaintTransform(
      transform: _pose.isNeutral ? null : _childTransform,
      position: position,
      hitTest: (result, position) {
        return super.hitTestChildren(result, position: position);
      },
    );
  }

  @override
  void visitChildrenForSemantics(RenderObjectVisitor visitor) {
    if (_shownAs is _Hidden) {
      return;
    }

    super.visitChildrenForSemantics(visitor);
  }

  @override
  void dispose() {
    (layer as _MotionLayer?)?.motion = null;
    _forgetTag();
    _driver.dispose();
    super.dispose();
  }

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(DiagnosticsProperty<Object?>('tag', _tag, defaultValue: null))
      ..add(DiagnosticsProperty<MotionSpec>('spec', _spec))
      ..add(EnumProperty<MotionResize>('resize', _resize))
      ..add(DiagnosticsProperty<MotionPath>('path', _path))
      ..add(DiagnosticsProperty<Offset>('translation', _pose.translation))
      ..add(DoubleProperty('scaleX', _pose.scaleX, defaultValue: 1.0))
      ..add(DoubleProperty('scaleY', _pose.scaleY, defaultValue: 1.0))
      ..add(StringProperty('shown', _shownAs.runtimeType.toString()))
      ..add(FlagProperty('moving', value: isMoving, ifTrue: 'moving'))
      ..add(FlagProperty('held', value: _held != null, ifTrue: 'held'))
      ..add(
        FlagProperty('suppressed', value: isSuppressed, ifTrue: 'suppressed'),
      )
      ..add(FlagProperty('departing', value: _departing, ifTrue: 'departing'))
      ..add(
        FlagProperty(
          'shuttle',
          value: _showsShuttleNow,
          ifTrue: 'showing its shuttle',
        ),
      )
      ..add(
        FlagProperty(
          'placeholder',
          value: _placeholderShown,
          ifTrue: 'showing its placeholder',
        ),
      )
      ..add(FlagProperty('enabled', value: _enabled, ifFalse: 'disabled'));
  }
}
