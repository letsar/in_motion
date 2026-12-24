part of '../in_motion.dart';

/// What to paint in a [_MotionOverlayLayer] for one scene: the children of a
/// layer, moved, and possibly clipped and faded.
class _MotionOverlayEntry {
  /// Creates an entry.
  _MotionOverlayEntry({
    required this.layer,
    required this.content,
    required this.placed,
    this.clip,
    this.opacity = 1,
    this.lift,
    this.frame = Rect.zero,
    this.radius = BorderRadius.zero,
  });

  /// The layer whose children are painted.
  final ContainerLayer layer;

  /// The transform applied to the children.
  final Matrix4 content;

  /// Whether [content] and [clip] are expressed in the coordinate system of
  /// the overlay. Otherwise they are expressed in that of [layer]'s parent,
  /// and the children stay where the ancestors of [layer] put them.
  final bool placed;

  /// What the children are clipped to.
  final ui.RRect? clip;

  /// How opaque the children are.
  final double opacity;

  /// What shows that a pointer holds the children, if any does, given the
  /// [frame] they are shown through and its corners.
  final _LiftEffect? lift;
  final Rect frame;
  final BorderRadius radius;
}

/// Paints, above everything a scope contains, the content of the layers that
/// asked for it for the current scene.
///
/// A widget that travels to another parent is already painted by its new
/// parent, so whatever is painted after that parent (its old one, for
/// instance) would cover it on the way. Such a layer hands its children to
/// this one instead, which the scope adds last.
class _MotionOverlayLayer extends ContainerLayer {
  final List<_MotionOverlayEntry> _entries = [];

  /// The layers to paint above the entries, in their own place.
  final List<_ForegroundLayer> _foregrounds = [];

  /// For the scene being built, the motions of the pages going away from which
  /// others take an element over.
  final List<RenderMotion> leaving = [];

  /// Where the scope paints, in the coordinate system of this layer's parent.
  Offset scopeOrigin = Offset.zero;

  /// Called once for every scene this layer is part of, after the motions of
  /// the scope have prepared it.
  void Function()? onScene;

  bool _expectsEntries = false;
  bool _hadEntries = false;

  /// Whether something is painted here in the scene being built, or was in the
  /// previous one.
  bool get isBusy => _expectsEntries || _hadEntries;

  /// Announces, while a scene is prepared, that entries will be added to it.
  void expectEntries({RenderMotion? leaving}) {
    _expectsEntries = true;

    if (leaving != null) {
      this.leaving.add(leaving);
    }
  }

  /// Paints the children of [layer] above all the entries of the scene being
  /// built.
  void addForeground(_ForegroundLayer layer) => _foregrounds.add(layer);

  /// Paints [entry] for the scene being built, above the entries added
  /// before it.
  void add(_MotionOverlayEntry entry) => _entries.add(entry);

  // What is painted here changes from one scene to the next without this
  // layer being marked dirty. It has nothing to say while nothing flies, and
  // has to be composited once more after the last flight to become empty.
  @override
  bool get alwaysNeedsAddToScene => isBusy;

  @override
  void updateSubtreeNeedsAddToScene() {
    super.updateSubtreeNeedsAddToScene();
    onScene?.call();
  }

  @override
  void addToScene(ui.SceneBuilder builder) {
    engineLayer = null;
    _hadEntries = _entries.isNotEmpty || _foregrounds.isNotEmpty;
    _expectsEntries = false;
    leaving.clear();

    if (!_hadEntries) {
      return;
    }

    // Only the entries that are not placed need it: most often, none.
    Matrix4? toHere;
    var toHereKnown = false;

    // The content of an entry may hold another element on its way, a picture
    // in a card say, which adds its own entry when that content is added to
    // the scene. The list grows meanwhile, and the element is painted above
    // what it is in.
    for (var index = 0; index < _entries.length; index++) {
      final entry = _entries[index];
      // Even when nothing of it shows yet, the elements in it do.
      final alpha = (entry.opacity.clamp(0.0, 1.0) * 255).round();

      if (!entry.layer.attached) {
        continue;
      }

      var pushed = 0;

      if (!entry.placed) {
        if (!toHereKnown) {
          toHere = Matrix4.tryInvert(_transformFromRoot(this));
          toHereKnown = true;
        }

        if (toHere == null) {
          continue;
        }

        final outer = toHere.clone()..multiply(_transformFromRoot(entry.layer));
        builder.pushTransform(outer.storage);
        pushed++;
      }

      pushed += entry.lift?.push(builder, entry.frame, entry.radius) ?? 0;
      final clip = entry.clip;

      if (clip != null) {
        builder.pushClipRRect(clip);
        pushed++;
      }

      if (alpha < 255) {
        builder.pushOpacity(alpha);
        pushed++;
      }

      builder.pushTransform(entry.content.storage);
      pushed++;
      entry.layer.addChildrenToScene(builder);

      for (; pushed > 0; pushed--) {
        builder.pop();
      }
    }

    _entries.clear();

    for (final foreground in _foregrounds) {
      if (foreground.attached) {
        _paintForeground(builder, foreground);
      }
    }

    _foregrounds.clear();
  }

  /// Paints the children of [layer] where they are, clipped and faded by the
  /// ancestors they do not share with this layer.
  void _paintForeground(ui.SceneBuilder builder, ContainerLayer layer) {
    final own = {..._ancestorsOf(this)};
    final path = <ContainerLayer>[layer];

    for (final ancestor in _ancestorsOf(layer)) {
      if (own.contains(ancestor)) {
        break;
      }

      path.add(ancestor);
    }

    // From here to the ancestor they share.
    final shared = path.last.parent;
    final toHere = <ContainerLayer>[
      this,
      ..._ancestorsOf(this).takeWhile((above) => !identical(above, shared)),
    ];
    final fromShared = Matrix4.identity();

    for (var index = toHere.length - 1; index > 0; index--) {
      toHere[index].applyTransform(toHere[index - 1], fromShared);
    }

    final toShared = Matrix4.tryInvert(fromShared);

    if (toShared == null) {
      return;
    }

    var transform = toShared;
    var pushed = 0;

    void pushTransform() {
      builder.pushTransform(transform.storage);
      transform = Matrix4.identity();
      pushed++;
    }

    for (var index = path.length - 1; index > 0; index--) {
      final above = path[index];

      switch (above) {
        case ClipRectLayer(:final clipRect?, :final clipBehavior):
          pushTransform();
          builder.pushClipRect(clipRect, clipBehavior: clipBehavior);
          pushed++;
        case ClipRRectLayer(:final clipRRect?, :final clipBehavior):
          pushTransform();
          builder.pushClipRRect(clipRRect, clipBehavior: clipBehavior);
          pushed++;
        case ClipPathLayer(:final clipPath?, :final clipBehavior):
          pushTransform();
          builder.pushClipPath(clipPath, clipBehavior: clipBehavior);
          pushed++;
        case OpacityLayer(:final alpha?) when alpha < 255:
          builder.pushOpacity(alpha);
          pushed++;
        default:
      }

      above.applyTransform(path[index - 1], transform);
    }

    pushTransform();
    layer.addChildrenToScene(builder);

    for (; pushed > 0; pushed--) {
      builder.pop();
    }
  }

  static Iterable<ContainerLayer> _ancestorsOf(Layer layer) sync* {
    for (var above = layer.parent; above != null; above = above.parent) {
      yield above;
    }
  }

  /// The transform the ancestors of [layer] apply to it.
  static Matrix4 _transformFromRoot(Layer layer) {
    final ancestors = <ContainerLayer>[];

    for (var parent = layer.parent; parent != null; parent = parent.parent) {
      ancestors.add(parent);
    }

    final transform = Matrix4.identity();

    for (var index = ancestors.length - 1; index >= 0; index--) {
      final child = index == 0 ? layer : ancestors[index - 1];
      ancestors[index].applyTransform(child, transform);
    }

    return transform;
  }
}
