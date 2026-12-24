part of '../in_motion.dart';

/// Scrolls the scroll views around a dragged item while the pointer is near
/// their edges, turns the pages of those that have some, and tells when any of them scrolls, for whatever reason.
class _ReorderScroller {
  _ReorderScroller(TickerProvider vsync, {required this.onScrolled}) {
    _ticker = vsync.createTicker(_onTick);
  }

  /// How far from an edge the pointer makes the content scroll, at most.
  static const double _zone = 64;

  /// How fast the content scrolls with the pointer at the edge or beyond, in
  /// pixels per second.
  static const double _maxSpeed = 1000;

  /// The same for a view that turns pages: narrower, for items to be dropped
  /// beside the edge.
  static const double _pageZone = 32;

  /// How long the pointer stays there before the page turns, and how long that
  /// takes.
  static const Duration _pageDelay = Duration(milliseconds: 500);
  static const Duration _pageDuration = Duration(milliseconds: 350);

  /// Called when one of the scroll views has scrolled, before layout.
  final VoidCallback onScrolled;

  late final Ticker _ticker;
  Duration _lastTick = Duration.zero;

  /// The view whose page is about to turn, in which direction, and for how
  /// long the pointer has asked for it.
  ScrollPosition? _turning;
  double _turningSide = 0;
  Duration _turningFor = Duration.zero;

  final Set<ScrollPosition> _positions = {};
  List<ScrollableState> _scrollables = const [];
  RenderObject? _item;
  Offset _start = Offset.zero;
  Offset _pointer = Offset.zero;

  /// Begins a drag with the pointer at [pointer].
  void start(Offset pointer) => _start = _pointer = pointer;

  /// Follows the item at [context], in the hand of a pointer at [pointer].
  void follow(BuildContext context, Offset pointer) {
    _pointer = pointer;
    _item = context.findRenderObject();
    final scrollables = <ScrollableState>[];
    var above = context.findAncestorStateOfType<ScrollableState>();

    while (above != null) {
      scrollables.add(above);
      above = above.context.findAncestorStateOfType<ScrollableState>();
    }

    _scrollables = scrollables;
    _listenTo({for (final scrollable in scrollables) scrollable.position});

    if (!_ticker.isActive && (_speeds().isNotEmpty || _pageToTurn() != null)) {
      _lastTick = Duration.zero;
      _ticker.start();
    }
  }

  void _listenTo(Set<ScrollPosition> positions) {
    for (final position in _positions.difference(positions)) {
      position.removeListener(onScrolled);
    }

    for (final position in positions.difference(_positions)) {
      position.addListener(onScrolled);
    }

    _positions
      ..clear()
      ..addAll(positions);
  }

  void stop() {
    _ticker.stop();
    _turning = null;
    _listenTo(const {});
    _scrollables = const [];
    _item = null;
  }

  void dispose() {
    stop();
    _ticker.dispose();
  }

  void _onTick(Duration elapsed) {
    final sinceLast = elapsed - _lastTick;
    final seconds = sinceLast.inMicroseconds / Duration.microsecondsPerSecond;
    _lastTick = elapsed;
    final speeds = _speeds();
    final page = _pageToTurn();
    _waitForPage(page, sinceLast);

    if (speeds.isEmpty && page == null) {
      _ticker.stop();
      return;
    }

    for (final MapEntry(key: position, value: speed) in speeds.entries) {
      if (seconds > 0) {
        position.pointerScroll(speed * seconds);
      }
    }
  }

  /// Turns [page] once the pointer has asked for it for long enough. It has
  /// to wait again for the next one.
  void _waitForPage(
    ({ScrollPosition position, double side})? page,
    Duration sinceLast,
  ) {
    // It may be turning already, under another finger say.
    if (page == null ||
        !identical(page.position, _turning) ||
        page.side != _turningSide ||
        page.position.isScrollingNotifier.value) {
      _turning = page?.position;
      _turningSide = page?.side ?? 0;
      _turningFor = Duration.zero;
      return;
    }

    _turningFor += sinceLast;

    if (_turningFor < _pageDelay) {
      return;
    }

    _turningFor = Duration.zero;
    final position = page.position;
    final metrics = position as PageMetrics;
    final current = metrics.page ?? 0;
    final next = page.side > 0
        ? (current + precisionErrorTolerance).floor() + 1
        : (current - precisionErrorTolerance).ceil() - 1;
    final extent = position.viewportDimension * metrics.viewportFraction;
    unawaited(
      position.animateTo(
        (position.pixels + (next - current) * extent).clamp(
          position.minScrollExtent,
          position.maxScrollExtent,
        ),
        duration: _pageDuration,
        curve: Curves.easeInOut,
      ),
    );
  }

  /// The nearest view whose page the pointer asks to turn, and to which side.
  ({ScrollPosition position, double side})? _pageToTurn() {
    for (final scrollable in _scrollables) {
      if (scrollable.mounted && scrollable.position is PageMetrics) {
        final pull = _pullOf(scrollable, _pageZone);

        if (pull != 0) {
          return (position: scrollable.position, side: pull.sign);
        }
      }
    }

    return null;
  }

  /// How fast each scroll view has to scroll now, for those that do.
  Map<ScrollPosition, double> _speeds() {
    return {
      for (final scrollable in _scrollables)
        if (_speedOf(scrollable) case final speed when speed != 0)
          scrollable.position: speed,
    };
  }

  double _speedOf(ScrollableState scrollable) {
    // Pages do not stop halfway.
    return scrollable.mounted && scrollable.position is! PageMetrics
        ? _maxSpeed * _pullOf(scrollable, _zone)
        : 0;
  }

  /// How much the pointer asks [scrollable] to scroll, from -1 to 1: it is
  /// less than [reach] away from one of its edges.
  double _pullOf(ScrollableState scrollable, double reach) {
    final position = scrollable.position;
    final box = scrollable.context.findRenderObject();

    if (box is! RenderBox ||
        !box.attached ||
        !box.hasSize ||
        !position.hasPixels ||
        !position.hasContentDimensions ||
        !position.physics.shouldAcceptUserOffset(position)) {
      return 0;
    }

    final isVertical =
        axisDirectionToAxis(scrollable.axisDirection) == Axis.vertical;
    final isReversed = axisDirectionIsReversed(scrollable.axisDirection);
    final pointer = box.globalToLocal(_pointer);
    final moved = pointer - box.globalToLocal(_start);
    final across = isVertical ? pointer.dx : pointer.dy;
    final breadth = isVertical ? box.size.width : box.size.height;

    // Over something else, another list say.
    if (across < -reach || across > breadth + reach) {
      return 0;
    }

    final extent = isVertical ? box.size.height : box.size.width;
    final fromStart = isVertical ? pointer.dy : pointer.dx;
    // All in the direction the content scrolls in from here on.
    final along = isReversed ? extent - fromStart : fromStart;
    final movedAlong =
        (isVertical ? moved.dy : moved.dx) * (isReversed ? -1 : 1);
    final top = _coveredExtentOf(_item, box);
    final zone = math.min(reach, (extent - top) / 4);

    if (zone <= 0) {
      return 0;
    }

    // An item picked up near an edge does not run away: it has to be dragged
    // towards that edge first.
    if (along < top + zone && movedAlong < -kTouchSlop / 2) {
      return position.pixels > position.minScrollExtent
          ? -math.min(1.0, (top + zone - along) / zone)
          : 0;
    }

    if (along > extent - zone && movedAlong > kTouchSlop / 2) {
      return position.pixels < position.maxScrollExtent
          ? math.min(1.0, (along - extent + zone) / zone)
          : 0;
    }

    return 0;
  }

  /// How much of the start of the scroll view [box], where [item] is, pinned
  /// slivers cover: an app bar say.
  static double _coveredExtentOf(RenderObject? item, RenderObject box) {
    var covered = 0.0;

    for (
      var node = item;
      node != null && !identical(node, box);
      node = node.parent
    ) {
      final viewport = node.parent;

      // The last one found is the viewport of that very scroll view.
      if (node is RenderSliver && viewport is RenderViewportBase) {
        covered = math.max(0, node.constraints.overlap);
        var pinned = 0.0;

        for (
          RenderSliver? before = viewport.childBefore(node);
          before != null;
          before = viewport.childBefore(before)
        ) {
          pinned += before.geometry?.maxScrollObstructionExtent ?? 0;
        }

        covered = math.max(covered, pinned);
      }
    }

    return covered;
  }

  /// Whether the centre of [motion] can be seen in the scroll view it is in,
  /// if any, rather than being built ahead or below a pinned app bar.
  static bool shows(RenderMotion motion) {
    final viewport = RenderAbstractViewport.maybeOf(motion);

    if (viewport is! RenderBox) {
      return true;
    }

    final box = viewport as RenderBox;
    final center = MatrixUtils.transformPoint(
      motion.getTransformTo(box),
      motion.size.center(Offset.zero),
    );
    var visible = Offset.zero & box.size;

    if (viewport is RenderViewportBase) {
      final covered = _coveredExtentOf(motion, box);
      visible = switch (viewport.axisDirection) {
        AxisDirection.down => Rect.fromLTRB(
          visible.left,
          visible.top + covered,
          visible.right,
          visible.bottom,
        ),
        AxisDirection.up => Rect.fromLTRB(
          visible.left,
          visible.top,
          visible.right,
          visible.bottom - covered,
        ),
        AxisDirection.right => Rect.fromLTRB(
          visible.left + covered,
          visible.top,
          visible.right,
          visible.bottom,
        ),
        AxisDirection.left => Rect.fromLTRB(
          visible.left,
          visible.top,
          visible.right - covered,
          visible.bottom,
        ),
      };
    }

    return visible.contains(center);
  }
}
