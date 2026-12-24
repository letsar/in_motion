part of '../in_motion.dart';

/// Holds the shuttle of a `Motion` while its element flies.
///
/// It takes the size of the content, as the child it stands for, but lays
/// the shuttle out at the size of the frame the motion shows its content
/// through, and paints it so that it fills that frame exactly: the shuttle is
/// neither scaled nor cropped by the frame, whatever the two sizes the
/// element goes between.
class _MotionShuttle extends SingleChildRenderObjectWidget {
  /// Creates the box of a shuttle.
  const _MotionShuttle({super.child});

  @override
  _RenderMotionShuttle createRenderObject(BuildContext context) {
    return _RenderMotionShuttle();
  }
}

/// The render object of a [_MotionShuttle].
class _RenderMotionShuttle extends RenderBox
    with RenderObjectWithChildMixin<RenderBox> {
  RenderMotion? _motion;

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);

    _motion = _motionAbove(this)?.._shuttle = this;
  }

  @override
  void detach() {
    final motion = _motion;

    if (motion != null && identical(motion._shuttle, this)) {
      motion._shuttle = null;
    }

    _motion = null;
    super.detach();
  }

  @override
  void setupParentData(RenderObject child) {
    if (child.parentData is! BoxParentData) {
      child.parentData = BoxParentData();
    }
  }

  @override
  bool get sizedByParent => true;

  @override
  Size computeDryLayout(BoxConstraints constraints) => constraints.biggest;

  @override
  void performLayout() {
    final child = this.child;
    final motion = _motion;

    if (child == null) {
      return;
    }

    final frame = motion?._shuttleFrame;
    _frame = frame != null && frame.isFinite && !frame.isEmpty ? frame : size;
    child.layout(BoxConstraints.tight(_frame));
  }

  /// The size the shuttle was last laid out at.
  Size _frame = Size.zero;

  Matrix4 get _transform {
    return _motion?._frameToContent(_frame, size) ?? Matrix4.identity();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final child = this.child;

    if (child == null) {
      return;
    }

    // Built ahead of a flight, the shuttle is only shown during it, decided
    // as each scene is built.
    layer = _pushGate(
      context,
      offset,
      layer,
      settledFirst: true,
      shows: () => _motion?._showsShuttleNow ?? false,
      painter: (context, offset) {
        _transformLayer.layer = context.pushTransform(
          true,
          offset,
          _transform,
          (context, offset) => context.paintChild(child, offset),
          oldLayer: _transformLayer.layer,
        );
      },
    );
  }

  final LayerHandle<TransformLayer> _transformLayer =
      LayerHandle<TransformLayer>();

  @override
  bool get alwaysNeedsCompositing => child != null;

  @override
  void dispose() {
    _transformLayer.layer = null;
    super.dispose();
  }

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    transform.multiply(_transform);
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    // A shuttle is shown during a flight only, and never takes pointers.
    return false;
  }
}

/// Connects a [RenderMotion] to the placeholder of its `Motion`, which is
/// laid out beside it.
class _MotionLink {
  /// The render object of the motion, while it is attached.
  RenderMotion? motion;

  /// Whether the motion has a placeholder, for its diagnostics.
  bool hasPlaceholder = false;
}

/// Holds the placeholder of a `Motion`: it is laid out and painted all the
/// time, but only shown in the scenes in which the motion leaves its place
/// empty, decided as the scene is built.
class _MotionPlaceholder extends SingleChildRenderObjectWidget {
  /// Creates the box of a placeholder.
  const _MotionPlaceholder({required this.link, super.child});

  /// Leads to the motion the placeholder stands in for.
  final _MotionLink link;

  @override
  _RenderMotionPlaceholder createRenderObject(BuildContext context) {
    return _RenderMotionPlaceholder(link);
  }
}

/// The render object of a [_MotionPlaceholder].
class _RenderMotionPlaceholder extends RenderProxyBox {
  /// Creates the box of a placeholder for the motion behind [link].
  _RenderMotionPlaceholder(this.link);

  /// Leads to the motion the placeholder stands in for.
  final _MotionLink link;

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    link.hasPlaceholder = true;
  }

  @override
  void detach() {
    link.hasPlaceholder = false;
    super.detach();
  }

  @override
  bool get alwaysNeedsCompositing => child != null;

  @override
  void paint(PaintingContext context, Offset offset) {
    if (child == null) {
      layer = null;
      return;
    }

    // Painted before its motion, which only decides as it is brought up to
    // date: it is added to every scene.
    layer = _pushGate(
      context,
      offset,
      layer,
      settledFirst: false,
      shows: () => link.motion?._showsPlaceholder ?? false,
      painter: super.paint,
    );
  }

  // Shown or not, a placeholder never takes pointers.
  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) => false;
}

/// The nearest motion above [node].
RenderMotion? _motionAbove(RenderObject node) {
  for (var above = node.parent; above != null; above = above.parent) {
    if (above is RenderMotion) {
      return above;
    }
  }

  return null;
}

/// Pushes the gate layer [current] (or a new one) on [context] at
/// [offset], so that what [painter] paints is only added to the scenes in
/// which [shows] says so. Returns the gate, to keep as the layer of the
/// render object.
_GateLayer _pushGate(
  PaintingContext context,
  Offset offset,
  Layer? current, {
  required bool settledFirst,
  required bool Function() shows,
  required PaintingContextCallback painter,
}) {
  final gate =
      (current as _GateLayer?) ?? _GateLayer(settledFirst: settledFirst);
  gate.shows = shows;
  context.pushLayer(gate, painter, offset);

  return gate;
}

/// Adds its children to the scenes in which [shows] says so. By the time
/// it is asked, the motion it depends on has made up its mind for the scene:
/// every layer is brought up to date before any is added.
class _GateLayer extends ContainerLayer {
  /// Creates a gate. [settledFirst] says whether what it depends on has
  /// made up its mind by the time this layer is brought up to date: true
  /// below the layer of a motion, which prepares the scene before its
  /// children. Otherwise, the gate is added to every scene.
  _GateLayer({required this.settledFirst});

  final bool settledFirst;

  bool Function() shows = _always;
  static bool _always() => true;

  /// Whether the children were added to the last scene, and whether that
  /// changes in this one.
  bool? _added;
  bool _changed = true;

  // Unchanged, the gate lets the layers above it be kept from one scene to
  // the next, as a motion at rest does.
  @override
  bool get alwaysNeedsAddToScene => !settledFirst || _changed;

  @override
  void updateSubtreeNeedsAddToScene() {
    if (settledFirst) {
      _changed = shows() != _added;
    }

    super.updateSubtreeNeedsAddToScene();
  }

  @override
  void addToScene(ui.SceneBuilder builder) {
    final shown = shows();
    _added = shown;
    _changed = false;

    if (!shown) {
      engineLayer = null;
      return;
    }

    addChildrenToScene(builder);
  }
}

/// Holds the child of a `Motion` that can have a shuttle: the child is laid
/// out all the time, but hidden in the scenes in which the shuttle stands in
/// for it, decided as each scene is built.
class _MotionContent extends SingleChildRenderObjectWidget {
  /// Creates the box of the child.
  const _MotionContent({super.child});

  @override
  _RenderMotionContent createRenderObject(BuildContext context) {
    return _RenderMotionContent();
  }
}

/// The render object of a [_MotionContent].
class _RenderMotionContent extends RenderProxyBox {
  RenderMotion? _motion;

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);

    _motion = _motionAbove(this);
  }

  @override
  void detach() {
    _motion = null;
    super.detach();
  }

  @override
  bool get alwaysNeedsCompositing => child != null;

  @override
  void paint(PaintingContext context, Offset offset) {
    if (child == null) {
      layer = null;
      return;
    }

    layer = _pushGate(
      context,
      offset,
      layer,
      settledFirst: true,
      shows: () => !(_motion?._showsShuttleNow ?? false),
      painter: super.paint,
    );
  }

  // Behind its shuttle, the child is out of reach.
  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    if (_motion?._showsShuttleNow ?? false) {
      return false;
    }

    return super.hitTest(result, position: position);
  }
}
