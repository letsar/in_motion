part of '../in_motion.dart';

/// Keeps the tags of the `Motion` widgets below it to themselves: they are only
/// linked to each other, not to those of the rest of the app.
///
/// It also bounds the area in which positions are compared, and paints above
/// its content, rather than above the whole app, the elements that fly and the
/// children that travel from one parent to another.
///
/// Motions with a tag that have no scope above them use the one of the app, in
/// its root `Overlay`, which links them across every route and paints their
/// flights above them all. An element does not fly between a page with a scope
/// of its own and another page: to only change how motions travel in a page,
/// use a [MotionDefaults].
///
/// A `Motion` works without a scope: its position is then measured from the
/// root of the render tree. Adding a scope makes everything that moves the
/// scope itself invisible to its descendants, which is what you want around a
/// region whose own position can change (a panel that slides in a `Row`, a
/// body pushed by the keyboard).
class MotionScope extends StatelessWidget {
  /// Creates a motion scope.
  const MotionScope({super.key, required this.child});

  /// The widget below this widget in the tree.
  final Widget child;

  @override
  Widget build(BuildContext context) => _MotionBoundary(child: child);
}

class _MotionBoundary extends SingleChildRenderObjectWidget {
  const _MotionBoundary({super.key, this.implicit = false, super.child});

  final bool implicit;

  @override
  RenderMotionScope createRenderObject(BuildContext context) {
    return RenderMotionScope._(isImplicit: implicit);
  }
}

/// The scope of the motions that need one, for their tag or to change parent,
/// and have no [MotionScope] above them, like the `HeroController` a `MaterialApp` gives its navigator.
///
/// It lives in an entry of the root `Overlay`, above every route: the
/// navigator rearranges its own entries below the ones it does not own. It
/// takes no pointers and has no semantics: it only hosts the tags and paints
/// the elements that fly.
///
/// The motions that use it hold it: it is created for the first one, and its
/// entry is removed and disposed once the last one is gone, at the end of a
/// frame in which none came back, so that a holder replaced by another in
/// the same frame keeps its tag.
class _ImplicitMotionScope {
  _ImplicitMotionScope._(this._overlay) {
    _insert();
  }

  /// The scope of each root overlay that has motions holding one. A scope is
  /// only here while motions hold it, and they are below its overlay: once
  /// the overlay is gone, so are they, and so is the scope.
  static final Map<OverlayState, _ImplicitMotionScope> _scopes = {};

  /// Holds the implicit scope of the root overlay of [context], creating it
  /// for the first motion that needs it. Null when there is no overlay. Each
  /// call is matched by a call to [release].
  static _ImplicitMotionScope? acquire(BuildContext context) {
    final overlay = Overlay.maybeOf(context, rootOverlay: true);

    if (overlay == null) {
      return null;
    }

    final scope = _scopes.putIfAbsent(
      overlay,
      () => _ImplicitMotionScope._(overlay),
    );
    scope._holders++;

    return scope;
  }

  final OverlayState _overlay;
  final GlobalKey _key = GlobalKey();
  OverlayEntry? _entry;
  int _holders = 0;
  bool _disposed = false;
  bool _releaseScheduled = false;

  /// The render object of the scope, once its entry is in the overlay.
  RenderMotionScope? get render {
    final render = _key.currentContext?.findRenderObject();

    return render is RenderMotionScope && render.attached ? render : null;
  }

  /// Lets go of the scope, for a motion that held it with [acquire].
  void release() {
    assert(_holders > 0);
    _holders--;

    if (_holders > 0 || _releaseScheduled || _disposed) {
      return;
    }

    // Not at once: in the same frame, another holder may take the place of
    // the last one, and needs the tags of the scope.
    _releaseScheduled = true;
    SchedulerBinding.instance
      ..addPostFrameCallback((_) {
        _releaseScheduled = false;

        if (_holders == 0) {
          _dispose();
        }
      })
      ..scheduleFrame();
  }

  void _dispose() {
    if (_disposed) {
      return;
    }

    _disposed = true;

    if (identical(_scopes[_overlay], this)) {
      _scopes.remove(_overlay);
    }

    final entry = _entry;
    _entry = null;

    // Removing an entry from an overlay that is gone only forgets it.
    entry
      ?..remove()
      ..dispose();
  }

  /// Puts the entry in the overlay, once the frame is built if it is being
  /// built: the overlay cannot change while its descendants build.
  void _insert() {
    void insert() {
      if (_entry != null || _disposed || _holders == 0 || !_overlay.mounted) {
        return;
      }

      final entry = _entry = OverlayEntry(
        builder: (context) {
          return IgnorePointer(
            child: ExcludeSemantics(
              child: _MotionBoundary(
                key: _key,
                implicit: true,
                child: const SizedBox.expand(),
              ),
            ),
          );
        },
      );
      _overlay.insert(entry);
    }

    if (SchedulerBinding.instance.schedulerPhase == SchedulerPhase.idle) {
      // Not at once either: widgets can be built outside a frame, as `runApp`
      // does, and the overlay cannot change then. Nor at the end of the next
      // frame, which would leave that frame without a scope.
      scheduleMicrotask(insert);
    } else {
      SchedulerBinding.instance.addPostFrameCallback((_) => insert());
    }
  }
}

/// The render object of a [MotionScope]: the origin from which its descendant
/// motions measure their layout position, and the host of the ones that are
/// painted above the rest while they change parent.
///
/// It is not part of the API: it is public for tests to find a scope, and
/// its state is shown in the diagnostics of the widget inspector.
@visibleForTesting
class RenderMotionScope extends RenderProxyBox {
  /// Creates the render object of a [MotionScope].
  RenderMotionScope._({bool isImplicit = false})
    : _isImplicit = isImplicit,
      super(null);

  /// Whether this is the scope of the motions that have none above them:
  /// they are not below it, and measure where they are from the root.
  final bool _isImplicit;

  final LayerHandle<_MotionOverlayLayer> _overlay =
      LayerHandle<_MotionOverlayLayer>();

  /// The motions of this scope that share a tag, by tag.
  final Map<Object, _MotionTagGroup> _tagGroups = {};

  /// How many times a motion of this scope took over a tag from an older
  /// holder: an element on its way back is below whatever took off since.
  int _flightCount = 0;

  /// How many scenes this scope has been part of. Two motions that arrive
  /// with the same count arrived in the same frame.
  int _sceneCount = 0;

  /// The layer that paints lifted motions, once this scope has painted.
  _MotionOverlayLayer? get _overlayLayer => _overlay.layer;

  @override
  bool get alwaysNeedsCompositing => true;

  @override
  void paint(PaintingContext context, Offset offset) {
    super.paint(context, offset);
    final overlay = _overlay.layer ??= _MotionOverlayLayer();
    overlay
      ..onScene = (() => _sceneCount++)
      ..scopeOrigin = offset;
    context.addLayer(overlay);
  }

  @override
  void dispose() {
    _overlay.layer = null;
    super.dispose();
  }

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(
        FlagProperty(
          'implicit',
          value: _isImplicit,
          ifTrue: 'the scope of the app',
        ),
      )
      ..add(IterableProperty<Object>('tags', _tagGroups.keys))
      ..add(IntProperty('flights', _flightCount));
  }
}

/// The motions that hold one tag in a scope. A single one of them is shown at
/// a time: the last to arrive that is not on its way out.
class _MotionTagGroup {
  /// The holders, in order of arrival.
  final List<RenderMotion> holders = [];

  /// The holder that was shown in the last scene.
  RenderMotion? shown;

  /// Where [shown] was painted, in the coordinate system of the scope.
  Offset? position;

  /// The size [shown] was painted at.
  Size? size;

  /// The size at which an element last came to rest.
  Size? restingSize;

  /// The corner radius [shown] was painted with.
  BorderRadius? radius;

  /// The holder [shown] took the element over from, and the scene in which
  /// it did. In that scene the previous holder still paints itself.
  RenderMotion? handedOverBy;

  /// See [handedOverBy].
  int handedOverScene = -1;

  /// The holder whose content [shown] was fading from, and how much of it
  /// was left: 1 when [shown] had just taken over, 0 once on its own.
  RenderMotion? blendedWith;

  /// See [blendedWith].
  double blend = 0;

  /// How opaque the content of [shown] was over the one of [blendedWith].
  double opacity = 1;

  /// The holder whose route a back gesture drags while it does not let the
  /// element travel, from the start of the gesture until its route is back
  /// in place or gone. Meanwhile it and the holder before it are both shown
  /// in their own pages, and the element is handed back without a flight.
  RenderMotion? gestureHolder;

  /// The holder that had the tag before [holder] and is still there.
  RenderMotion? holderBefore(RenderMotion holder) {
    final index = holders.indexOf(holder);

    for (var before = index - 1; before >= 0; before--) {
      if (holders[before].attached) {
        return holders[before];
      }
    }

    return null;
  }

  /// The holder to show in [scene]: the last to arrive that is on stage and
  /// not on its way out.
  ///
  /// A holder can be in the tree without being painted, in a tab that is not
  /// selected or in a page covered by another. It takes no part in the scenes
  /// then, and leaves the element to one that does.
  RenderMotion? currentIn(int scene) {
    RenderMotion? fallback;

    for (final holder in holders.reversed) {
      // It may have its turn in this scene after the holder that asks.
      if (!holder.attached || holder._scene < scene - 1) {
        continue;
      }

      if (!holder._departing) {
        return holder;
      }

      fallback ??= holder;
    }

    return fallback;
  }
}
