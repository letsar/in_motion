part of '../in_motion.dart';

/// Lets the [Motion] it is in be pulled down to close the page, like a photo
/// shown full screen: it follows the finger and shrinks while the page goes
/// away behind it. Let go of far enough, or fast enough, it closes the page
/// and flies back to where it came from, with the velocity of the finger.
/// Otherwise, it goes back to its place in the page.
///
/// ```dart
/// Motion(
///   tag: photo.id,
///   child: MotionDismissHandle(child: Image(image: photo.image)),
/// )
/// ```
///
/// While the finger moves, it drives the transition of the route, as a back
/// gesture does: use one that fades the page to see the page below appear. A
/// route that cannot be popped, below a `PopScope(canPop: false)` say, or the
/// first one of its navigator, cannot be pulled down.
///
/// In a vertical scroll view, the element can only be pulled down when there
/// is nothing left to scroll that way. A drag that goes up or sideways is left
/// to what is around, a `PageView` of photos say.
class MotionDismissHandle extends StatefulWidget {
  /// Creates the part of an element that closes its page.
  const MotionDismissHandle({
    super.key,
    this.enabled = true,
    required this.child,
  });

  /// Whether the element can be pulled down: turn it off while a photo is
  /// zoomed in, for a finger to move it around.
  final bool enabled;

  /// The widget below this widget in the tree.
  final Widget child;

  @override
  State<MotionDismissHandle> createState() => _MotionDismissHandleState();
}

class _MotionDismissHandleState extends State<MotionDismissHandle> {
  /// How far down the finger has to go for the page to be as good as gone, and
  /// for the element to be at its smallest, relatively to the navigator.
  static const double _reach = 0.6;

  static const double _smallestScale = 0.6;

  /// What is left of the page then. Never nothing: the element is taken back
  /// while the page leaves.
  static const double _faintestPage = 0.2;

  /// How much of [_reach] closes the page, and how fast a flick does whatever
  /// the distance, in pixels per second.
  static const double _threshold = 0.25;
  static const double _flick = 700;

  ModalRoute<Object?>? _route;
  late final _PullDownRecognizer _recognizer = _PullDownRecognizer(
    debugOwner: this,
    canStart: _canStart,
  );

  /// What the finger pulls, while it does.
  _Pull? _pull;

  @override
  void initState() {
    super.initState();
    _recognizer
      ..onStart = ((details) => _tryStart(details.globalPosition))
      ..onUpdate = _onUpdate
      ..onEnd = ((details) => _onEnd(details.velocity.pixelsPerSecond))
      ..onCancel = _onCancel;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _route = ModalRoute.of(context);
  }

  @override
  void dispose() {
    _recognizer.dispose();
    final pull = _pull;
    _pull = null;

    if (pull != null) {
      // The navigator waits for the end of the gesture.
      WidgetsBinding.instance.addPostFrameCallback((_) => pull.abandon());
    }

    super.dispose();
  }

  RenderMotion? get _motion {
    return context.findAncestorRenderObjectOfType<RenderMotion>();
  }

  bool _canStart() {
    final route = _route;
    assert(
      _motion != null,
      'A MotionDismissHandle pulls the Motion it is in: put one above it.',
    );

    return mounted &&
        widget.enabled &&
        route != null &&
        route.isCurrent &&
        !route.isFirst &&
        !route.willHandlePopInternally &&
        route.popDisposition != RoutePopDisposition.doNotPop &&
        (route.animation?.isCompleted ?? false) &&
        !(route.navigator?.userGestureInProgress ?? true) &&
        !_canScrollDown();
  }

  /// Whether a finger that goes down would scroll something around.
  bool _canScrollDown() {
    for (
      var scrollable = context.findAncestorStateOfType<ScrollableState>();
      scrollable != null;
      scrollable = scrollable.context.findAncestorStateOfType<ScrollableState>()
    ) {
      final position = scrollable.position;

      if (!position.hasPixels || !position.hasContentDimensions) {
        continue;
      }

      final left = switch (scrollable.axisDirection) {
        AxisDirection.down => position.pixels - position.minScrollExtent,
        AxisDirection.up => position.maxScrollExtent - position.pixels,
        AxisDirection.left || AxisDirection.right => 0.0,
      };

      if (left > precisionErrorTolerance) {
        return true;
      }
    }

    return false;
  }

  void _tryStart(Offset pointer) {
    // Without another gesture around, the recognizer starts before the finger
    // goes anywhere.
    if (_pull != null || !_recognizer.isPulledDown || !_canStart()) {
      return;
    }

    final motion = _motion;
    final route = _route;
    final navigator = route?.navigator;

    if (motion == null || route == null || navigator == null) {
      return;
    }

    final height = (navigator.context.findRenderObject() as RenderBox?)?.size;

    if (height == null || !motion._startPull(pointer)) {
      return;
    }

    _pull = _Pull(
      motion: motion,
      route: route,
      navigator: navigator,
      reach: height.height * _reach,
      start: pointer,
    );
    route.handleStartBackGesture(progress: _pageLeft(0));
  }

  /// How much of the page there is once the finger is at [progress].
  double _pageLeft(double progress) {
    // At 1, the route would be at rest, and hide the page below.
    return math.min(0.999, 1 - (1 - _faintestPage) * progress);
  }

  void _onUpdate(DragUpdateDetails details) {
    final pull = _pull;

    if (pull == null) {
      _tryStart(details.globalPosition);
      return;
    }

    pull.pointer += details.delta;
    final progress = pull.progress;
    pull.motion._pullTo(pull.pointer, 1 - (1 - _smallestScale) * progress);
    pull.route.handleUpdateBackGestureProgress(progress: _pageLeft(progress));
  }

  void _onEnd(Offset velocity) {
    final pull = _pull;
    _pull = null;

    if (pull == null) {
      return;
    }

    final closes =
        velocity.dy > _flick ||
        (velocity.dy > -_flick && pull.progress > _threshold);

    if (closes && pull.canClose) {
      pull.close(velocity);
    } else {
      pull.goBack(velocity);
    }
  }

  void _onCancel() {
    _pull?.goBack(Offset.zero);
    _pull = null;
  }

  void _onPointerDown(PointerDownEvent event) {
    _recognizer
      ..gestureSettings = MediaQuery.maybeGestureSettingsOf(context)
      ..addPointer(event);
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      behavior: HitTestBehavior.opaque,
      onPointerDown: _onPointerDown,
      child: widget.child,
    );
  }
}

/// An element pulled down by a finger, and the page it closes.
class _Pull {
  _Pull({
    required this.motion,
    required this.route,
    required this.navigator,
    required this.reach,
    required this.start,
  }) : pointer = start;

  final RenderMotion motion;
  final ModalRoute<Object?> route;
  final NavigatorState navigator;
  final double reach;
  final Offset start;
  Offset pointer;

  /// How far down the finger is, from 0 to 1.
  double get progress {
    return reach <= 0 ? 0 : ((pointer.dy - start.dy) / reach).clamp(0.0, 1.0);
  }

  bool get canClose {
    return route.isCurrent &&
        route.popDisposition != RoutePopDisposition.doNotPop;
  }

  /// Closes the page. The element stays where it is until the holder of its
  /// tag below takes it, in the next frame.
  void close(Offset velocity) {
    motion._throw(velocity);
    // Not `handleCommitBackGesture`: it brings the whole page back first.
    navigator.pop();
    _endWithRoute();
  }

  /// Puts the element and the page back.
  void goBack(Offset velocity) {
    if (!route.isActive) {
      // Closed by something else meanwhile: the holder below has the element.
      _endWithRoute();
      return;
    }

    motion._drop(velocity);
    _putPageBack();
  }

  /// Ends the gesture when the element was removed with the finger on it.
  void abandon() {
    if (route.isActive) {
      _putPageBack();
    } else if (navigator.mounted) {
      navigator.didStopUserGesture();
    }
  }

  void _putPageBack() {
    if (route.isCurrent) {
      route.handleCancelBackGesture();
      return;
    }

    // Another route was opened meanwhile: `handleCancelBackGesture` would leave
    // the page as the finger did, half gone, and it could not be pulled again.
    // Flutter's own Cupertino back gesture drives this controller too.
    // ignore: invalid_use_of_protected_member
    route.controller?.forward();
    navigator.didStopUserGesture();
  }

  /// Ends the gesture once the page is gone: until then, transitions follow
  /// the page as if a finger dragged it, and do not jump.
  void _endWithRoute() {
    final animation = route.animation;

    if (animation == null || !animation.isAnimating) {
      navigator.didStopUserGesture();
      return;
    }

    void onStatus(AnimationStatus status) {
      animation.removeStatusListener(onStatus);

      if (navigator.mounted) {
        navigator.didStopUserGesture();
      }
    }

    animation.addStatusListener(onStatus);
  }
}

/// Recognizes a finger that goes down rather than up or sideways, and then
/// follows it anywhere.
class _PullDownRecognizer extends PanGestureRecognizer {
  _PullDownRecognizer({super.debugOwner, required this.canStart})
    : super(
        // Two fingers on a trackpad scroll: they hold nothing.
        supportedDevices: {
          for (final kind in PointerDeviceKind.values)
            if (kind != PointerDeviceKind.trackpad) kind,
        },
      );

  final bool Function() canStart;

  /// The first pointer, and how far it has gone.
  int? _pointer;
  PointerDeviceKind _kind = PointerDeviceKind.touch;
  Offset _moved = Offset.zero;

  bool get isPulledDown {
    return _moved.dy > computeHitSlop(_kind, gestureSettings) &&
        _moved.dy > _moved.dx.abs();
  }

  @override
  void addAllowedPointer(PointerDownEvent event) {
    if (_pointer == null) {
      _pointer = event.pointer;
      _kind = event.kind;
      _moved = Offset.zero;
    }

    super.addAllowedPointer(event);
  }

  @override
  void handleEvent(PointerEvent event) {
    if (event is PointerMoveEvent && event.pointer == _pointer) {
      _moved += event.delta;
    }

    super.handleEvent(event);
  }

  @override
  void didStopTrackingLastPointer(int pointer) {
    _pointer = null;
    super.didStopTrackingLastPointer(pointer);
  }

  @override
  bool hasSufficientGlobalDistanceToAccept(
    PointerDeviceKind pointerDeviceKind,
    double? deviceTouchSlop,
  ) {
    return isPulledDown && canStart();
  }
}
