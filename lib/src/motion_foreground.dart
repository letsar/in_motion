part of '../in_motion.dart';

/// Keeps its child in front of the elements that fly, or that are dragged,
/// over it.
///
/// While they are on their way, those elements are painted above everything
/// their [MotionScope] contains, or above the whole app without one: above a
/// navigation bar, a floating button or a badge too. Put these in a
/// `MotionForeground`, where they are:
///
/// ```dart
/// Stack(
///   children: [
///     cart,
///     Positioned(
///       top: 0,
///       right: 0,
///       child: MotionForeground(child: Badge.count(count: count)),
///     ),
///   ],
/// )
/// ```
///
/// It only changes what is painted first, and only during a flight or a drag.
/// The child stays clipped and faded by what is above it in the tree, and stays
/// in its page: it does not show through a page that covers it. In an element
/// that flies itself, it goes along with that element.
class MotionForeground extends StatefulWidget {
  /// Creates a widget that stays in front of the elements that fly over it.
  const MotionForeground({super.key, required this.child});

  /// The widget below this widget in the tree.
  final Widget child;

  @override
  State<MotionForeground> createState() => _MotionForegroundState();
}

class _MotionForegroundState extends State<MotionForeground> {
  /// The route this widget is in, and the ones that one is in when navigators
  /// are nested.
  List<ModalRoute<Object?>> _routes = const [];

  OverlayState? _rootOverlay;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _rootOverlay = Overlay.maybeOf(context, rootOverlay: true);
    final routes = <ModalRoute<Object?>>[];
    var route = ModalRoute.of(context);

    while (route != null) {
      routes.add(route);
      final navigator = route.navigator;
      route = navigator == null ? null : ModalRoute.of(navigator.context);
    }

    _routes = routes;
  }

  /// The scope of the app, if some motions need it now: nothing flies above it
  /// otherwise.
  RenderMotionScope? _implicitScope() {
    return _ImplicitMotionScope._scopes[_rootOverlay]?.render;
  }

  /// Whether no page is above the one this widget is in, given the motions of
  /// the pages that are going away.
  bool _isOnTop(List<RenderMotion> leaving) {
    for (final route in _routes) {
      // Going away, it is still above the others.
      if (!route.isActive) {
        continue;
      }

      if (!route.isCurrent ||
          !(route.secondaryAnimation?.isDismissed ?? true) ||
          leaving.any((motion) => _isAbove(motion, route))) {
        return false;
      }
    }

    return true;
  }

  /// Whether [motion], which is going away with its page, is in a page above
  /// [route] rather than in one of a navigator in it.
  static bool _isAbove(RenderMotion motion, ModalRoute<Object?> route) {
    final page = route.subtreeContext?.findRenderObject();
    final pages = route.navigator?.overlay?.context.findRenderObject();

    for (RenderObject? node = motion; node != null; node = node.parent) {
      if (identical(node, page)) {
        return false;
      }

      if (identical(node, pages)) {
        return true;
      }
    }

    return false;
  }

  @override
  Widget build(BuildContext context) {
    return _ForegroundBox(
      isOnTop: _isOnTop,
      implicitScope: _implicitScope,
      child: widget.child,
    );
  }
}

class _ForegroundBox extends SingleChildRenderObjectWidget {
  const _ForegroundBox({
    required this.isOnTop,
    required this.implicitScope,
    super.child,
  });

  final bool Function(List<RenderMotion> leaving) isOnTop;
  final RenderMotionScope? Function() implicitScope;

  @override
  _RenderForeground createRenderObject(BuildContext context) {
    return _RenderForeground(isOnTop, implicitScope);
  }
}

class _RenderForeground extends RenderProxyBox {
  _RenderForeground(this.isOnTop, this.implicitScope);

  // Those of the state, which never change.
  final bool Function(List<RenderMotion> leaving) isOnTop;
  final RenderMotionScope? Function() implicitScope;

  @override
  bool get alwaysNeedsCompositing => child != null;

  @override
  void paint(PaintingContext context, Offset offset) {
    if (child == null) {
      layer = null;
      return;
    }

    RenderMotionScope? scope;

    for (var node = parent; node != null; node = node.parent) {
      if (node is RenderMotionScope) {
        scope = node;
        break;
      }
    }

    final foreground = (layer as _ForegroundLayer?) ?? _ForegroundLayer(this);
    foreground.scope = scope;
    layer = foreground;
    context.pushLayer(foreground, super.paint, offset);
  }
}

/// Paints its children in its place, or hands them to the overlay of its scope
/// for the scenes in which something flies there.
class _ForegroundLayer extends ContainerLayer {
  _ForegroundLayer(this.render);

  final _RenderForeground render;

  /// The scope above, if any.
  RenderMotionScope? scope;

  /// Null once [render] has left the tree: this layer is still asked whether it
  /// needs to be added to the scene as it is disposed of, when the scope of the
  /// app may be going away too and cannot be looked up.
  _MotionOverlayLayer? get _overlay {
    if (!render.attached) {
      return null;
    }

    return (scope ?? render.implicitScope())?._overlayLayer;
  }

  @override
  bool get alwaysNeedsAddToScene => _overlay?.isBusy ?? false;

  @override
  void addToScene(ui.SceneBuilder builder) {
    final overlay = _overlay;

    if (overlay != null &&
        overlay.attached &&
        overlay._expectsEntries &&
        !_isInFlight &&
        render.isOnTop(overlay.leaving)) {
      overlay.addForeground(this);
    } else {
      addChildrenToScene(builder);
    }
  }

  /// Whether this layer is in an element painted in the overlay itself.
  bool get _isInFlight {
    for (var above = parent; above != null; above = above.parent) {
      if (above is _MotionLayer && above.motion?._overlay != null) {
        return true;
      }
    }

    return false;
  }
}
