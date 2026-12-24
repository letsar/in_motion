part of '../in_motion.dart';

/// Applies the decisions of a [RenderMotion] to the scene.
class _MotionLayer extends ContainerLayer {
  RenderMotion? motion;

  /// Where the render object paints in the coordinate system of this layer's
  /// parent: the point the scale is anchored to.
  Offset origin = Offset.zero;

  /// The size of the child when it was last painted.
  Size paintedSize = Size.zero;

  Matrix4 _transform = Matrix4.identity();

  /// Whether the scene has to be told about this layer again.
  bool _needsScene = true;

  /// Whether what the scene last got from this layer is the child at rest in
  /// its place: what it would get again while nothing changes.
  bool _appliedAtRest = false;

  // Flutter keeps the layers that did not change from one scene to the next.
  // A motion at rest takes part in that; one that moves, hides or flies has
  // to be composited on every scene.
  @override
  bool get alwaysNeedsAddToScene => _needsScene;

  // Called on every layer before a scene is built: the one moment when a
  // change of layout position can be seen, since nothing marks this layer
  // dirty when an ancestor moves it.
  @override
  void updateSubtreeNeedsAddToScene() {
    final motion = this.motion;
    final changes = motion?._prepareScene(_appliedAtRest) ?? false;
    final hosts = attached && (motion?._gatherLeaving() ?? false);
    _needsScene = changes || hosts;
    super.updateSubtreeNeedsAddToScene();
  }

  /// Does the same for the content of this layer only, when it is not in the
  /// scene and a sibling of [motion] shows it.
  void updateContent() => super.updateSubtreeNeedsAddToScene();

  // A route transition may replace its page by a picture of it, taken once.
  // An element shared between routes, or one that is travelling, has to be
  // composited on every frame instead.
  @override
  bool supportsRasterization() {
    final motion = this.motion;

    if (motion != null && (motion._tag != null || motion.isMoving)) {
      return false;
    }

    return super.supportsRasterization();
  }

  @override
  void addToScene(ui.SceneBuilder builder) {
    final motion = this.motion;
    final before = motion?._leavingBefore ?? const [];
    final after = motion?._leavingAfter ?? const [];
    motion?._paintLeaving(builder, before, origin);
    _addChildToScene(builder);
    motion?._paintLeaving(builder, after, origin);

    // Once it has shown others, it has to be composited again without them.
    if (before.isNotEmpty || after.isNotEmpty) {
      _appliedAtRest = false;
    }
  }

  void _addChildToScene(ui.SceneBuilder builder) {
    final motion = this.motion;
    ui.RRect? clip;
    var lifted = 0;
    _appliedAtRest = false;

    if (motion == null || !motion.hasSize) {
      _transform = Matrix4.identity();
    } else {
      if (motion._shownAs is _Hidden) {
        engineLayer = null;
        return;
      }

      final overlay = motion._overlay;

      if (overlay != null) {
        engineLayer = null;
        motion._paintInOverlay(overlay, this, origin);
        return;
      }

      final frame = motion._frameAt(origin);
      _transform = motion._fit(frame, motion._contentSize, origin);
      clip = motion._clipOf(frame);
      lifted = motion._liftNow?.push(builder, frame, motion._radius) ?? 0;
      _appliedAtRest = motion._shownAs is _InPlace && motion._pose.isNeutral;
    }

    if (clip != null || lifted > 0) {
      engineLayer = null;
      var pushed = lifted + 1;

      if (clip != null) {
        builder.pushClipRRect(clip);
        pushed++;
      }

      builder.pushTransform(_transform.storage);
      addChildrenToScene(builder);

      for (; pushed > 0; pushed--) {
        builder.pop();
      }

      return;
    }

    final previous = engineLayer;
    engineLayer = builder.pushTransform(
      _transform.storage,
      oldLayer: previous is ui.TransformEngineLayer ? previous : null,
    );
    addChildrenToScene(builder);
    builder.pop();
  }

  @override
  bool findAnnotations<S extends Object>(
    AnnotationResult<S> result,
    Offset localPosition, {
    required bool onlyFirst,
  }) {
    // At rest, as most motions are, there is nothing to invert.
    if (_transform.isIdentity()) {
      return super.findAnnotations<S>(
        result,
        localPosition,
        onlyFirst: onlyFirst,
      );
    }

    final inverse = Matrix4.tryInvert(_transform);

    if (inverse == null) {
      return false;
    }

    return super.findAnnotations<S>(
      result,
      MatrixUtils.transformPoint(inverse, localPosition),
      onlyFirst: onlyFirst,
    );
  }

  @override
  void applyTransform(Layer? child, Matrix4 transform) {
    transform.multiply(_transform);
  }
}
