part of '../in_motion.dart';

/// How a child is currently shown compared with how layout wants it: at rest
/// every value is neutral.
class _MotionPose {
  /// How far the child is painted from its layout position.
  Offset translation = Offset.zero;

  /// The width it is painted at, as a fraction of its layout width.
  double scaleX = 1;

  /// The height it is painted at, as a fraction of its layout height.
  double scaleY = 1;

  /// How much of the previous holder of its tag is left in it: 1 when it has
  /// just taken over, 0 once on its own.
  double blend = 0;

  /// Whether the child is shown exactly as layout wants it.
  bool get isNeutral =>
      translation == Offset.zero && scaleX == 1 && scaleY == 1 && blend == 0;

  /// Puts the child back exactly as layout wants it.
  void reset() {
    translation = Offset.zero;
    scaleX = 1;
    scaleY = 1;
    blend = 0;
  }

  /// The frame a child of [size] is painted in, relatively to its place.
  Rect frameFor(Size size) {
    return translation & Size(size.width * scaleX, size.height * scaleY);
  }

  /// Paints at the same size as before a child that went from [before] to
  /// [after].
  void keepSize(Size before, Size after) {
    scaleX *= before.width / after.width;
    scaleY *= before.height / after.height;
  }

  /// Paints a child of [size] in [frame], relatively to its place.
  void placeOn(Rect frame, Size size) {
    translation = frame.topLeft;
    scaleX = size.width > precisionErrorTolerance
        ? frame.width / size.width
        : 1;
    scaleY = size.height > precisionErrorTolerance
        ? frame.height / size.height
        : 1;
  }
}

/// Brings a [_MotionPose] back to neutral over time.
///
/// Each value runs its own simulation, so that a pose changed while it is
/// still moving keeps the velocity of every value. The frame of the child
/// follows a [MotionPath]: along a straight line, its position on each axis
/// and its scale on each axis have their own simulations; along any other
/// path, one simulation drives the progress on it, and the path says where
/// the frame is and how big.
class _MotionDriver {
  /// Creates a driver whose ticker comes from [vsync]. [onTick] is called
  /// every time a run changes the pose, [onRest] when it reaches neutral on
  /// its own.
  _MotionDriver(this._vsync, {required this.onTick, required this.onRest});

  static const Tolerance _offsetTolerance = Tolerance(
    distance: 0.01,
    velocity: 0.01,
  );
  static const Tolerance _ratioTolerance = Tolerance(
    distance: 0.0001,
    velocity: 0.0001,
  );

  final TickerProvider _vsync;

  /// Called every time a run changes the pose.
  final VoidCallback onTick;

  /// Called when a run reaches neutral on its own.
  final VoidCallback onRest;

  /// The pose being driven.
  final _MotionPose pose = _MotionPose();

  /// The way the frame goes back to the place of the child in the next run.
  /// A run already under way keeps the path it started with.
  MotionPath path = MotionPath.straight;

  /// The size of the child, which the scale of the pose is relative to.
  Size size = Size.zero;

  Ticker? _ticker;
  _Travel? _travel;
  Simulation? _blend;
  double _elapsedSeconds = 0;

  /// Whether the pose is on its way to neutral.
  bool get isRunning => _travel != null;

  /// Starts, or restarts, the way to neutral from the current pose.
  ///
  /// It keeps the velocity it has, or takes [velocity], in pixels per second,
  /// when something else was moving the translation.
  ///
  /// When tickers are muted there is no way to get there over time: the pose
  /// is made neutral at once.
  void run(MotionSpec spec, {Offset velocity = Offset.zero}) {
    final time = _elapsedSeconds;
    var rates = _travel?.rates(time) ?? _Rates.zero;

    if (velocity != Offset.zero) {
      rates = _Rates(velocity.dx, velocity.dy, rates.scaleX, rates.scaleY);
    }

    final blendVelocity = _blend?.dx(time) ?? 0;
    final ticker = _ticker ??= _vsync.createTicker(_onTick);

    if (ticker.muted) {
      snap();
      return;
    }

    Simulation towards(
      double from,
      double to,
      double velocity,
      Tolerance tolerance,
    ) {
      return spec._createSimulation(
        from: from,
        to: to,
        velocity: velocity,
        tolerance: tolerance,
      );
    }

    final size = this.size;
    final start = pose.translation;

    if (path == MotionPath.straight || size._isNothing) {
      _travel = _StraightTravel(
        towards(start.dx, 0, rates.dx, _offsetTolerance),
        towards(start.dy, 0, rates.dy, _offsetTolerance),
        towards(pose.scaleX, 1, rates.scaleX, _ratioTolerance),
        towards(pose.scaleY, 1, rates.scaleY, _ratioTolerance),
      );
    } else {
      final from = pose.frameFor(size);
      final to = Offset.zero & size;

      // The new path can only be entered along its own direction: the part
      // of the velocity that goes that way is kept, the rest is lost. Both
      // are taken on the left, top, width and height of the frame.
      // From rest, as most runs start, there is no velocity to keep.
      var progressVelocity = 0.0;

      if (!identical(rates, _Rates.zero)) {
        final tangent = _PathTravel.rateOn(path, from, to, size, 0);
        final squared = tangent.dot(tangent);

        if (squared != 0) {
          progressVelocity = rates.inPixels(size).dot(tangent) / squared;
        }
      }
      final length =
          start.distance +
          (from.width - to.width).abs() +
          (from.height - to.height).abs();

      _travel = _PathTravel(
        path,
        from,
        to,
        size,
        towards(
          0,
          1,
          progressVelocity,
          length == 0
              ? _ratioTolerance
              : Tolerance(
                  distance: _offsetTolerance.distance / length,
                  velocity: _offsetTolerance.velocity / length,
                ),
        ),
      );
    }

    _blend = towards(pose.blend, 0, blendVelocity, _ratioTolerance);
    _elapsedSeconds = 0;
    ticker
      ..stop()
      ..start();
  }

  /// Stops where the pose is, for something else to set it.
  void hold() {
    _ticker?.stop();
    _travel = null;
    _blend = null;
    _elapsedSeconds = 0;
  }

  /// Stops and makes the pose neutral at once.
  void snap() {
    hold();
    pose.reset();
  }

  void _onTick(Duration elapsed) {
    final travel = _travel;
    final blend = _blend;

    if (travel == null || blend == null) {
      return;
    }

    final time = elapsed.inMicroseconds / Duration.microsecondsPerSecond;
    _elapsedSeconds = time;

    if (travel.isDone(time) && blend.isDone(time)) {
      snap();
      onRest();
      return;
    }

    travel.apply(pose, time);
    pose.blend = blend.x(time);
    onTick();
  }

  /// Releases the ticker.
  void dispose() {
    _ticker?.dispose();
    _ticker = null;
    _travel = null;
    _blend = null;
  }
}

/// How fast the translation and the scale of a pose change, per second.
class _Rates {
  const _Rates(this.dx, this.dy, this.scaleX, this.scaleY);

  static const zero = _Rates(0, 0, 0, 0);

  final double dx;
  final double dy;
  final double scaleX;
  final double scaleY;

  /// The same, on the left, top, width and height of a frame for a child of
  /// [size].
  _Vector inPixels(Size size) {
    return _Vector(dx, dy, scaleX * size.width, scaleY * size.height);
  }
}

/// A change of the left, top, width and height of a frame.
class _Vector {
  const _Vector(this.left, this.top, this.width, this.height);

  final double left;
  final double top;
  final double width;
  final double height;

  double dot(_Vector other) {
    return left * other.left +
        top * other.top +
        width * other.width +
        height * other.height;
  }

  _Vector operator *(double factor) {
    return _Vector(
      left * factor,
      top * factor,
      width * factor,
      height * factor,
    );
  }
}

/// How the frame of a pose goes back to the place of the child.
sealed class _Travel {
  void apply(_MotionPose pose, double time);
  _Rates rates(double time);
  bool isDone(double time);
}

/// Each value on its own: the velocity of every one is kept when
/// interrupted.
class _StraightTravel implements _Travel {
  _StraightTravel(this.horizontal, this.vertical, this.scaleX, this.scaleY);

  final Simulation horizontal;
  final Simulation vertical;
  final Simulation scaleX;
  final Simulation scaleY;

  @override
  void apply(_MotionPose pose, double time) {
    pose
      ..translation = Offset(horizontal.x(time), vertical.x(time))
      ..scaleX = scaleX.x(time)
      ..scaleY = scaleY.x(time);
  }

  @override
  _Rates rates(double time) {
    return _Rates(
      horizontal.dx(time),
      vertical.dx(time),
      scaleX.dx(time),
      scaleY.dx(time),
    );
  }

  @override
  bool isDone(double time) {
    return horizontal.isDone(time) &&
        vertical.isDone(time) &&
        scaleX.isDone(time) &&
        scaleY.isDone(time);
  }
}

/// Along a [MotionPath], as far as one simulation of the progress says.
class _PathTravel implements _Travel {
  _PathTravel(this.path, this.from, this.to, this.size, this.progress);

  final MotionPath path;
  final Rect from;
  final Rect to;
  final Size size;
  final Simulation progress;

  /// How fast the frame changes with the progress on [path], at [at].
  static _Vector rateOn(
    MotionPath path,
    Rect from,
    Rect to,
    Size size,
    double at,
  ) {
    const step = 1e-4;
    final after = path.transform(from, to, at + step);
    final before = path.transform(from, to, at - step);

    return _Vector(
          after.left - before.left,
          after.top - before.top,
          after.width - before.width,
          after.height - before.height,
        ) *
        (1 / (2 * step));
  }

  @override
  void apply(_MotionPose pose, double time) {
    pose.placeOn(path.transform(from, to, progress.x(time)), size);
  }

  @override
  _Rates rates(double time) {
    final rate =
        rateOn(path, from, to, size, progress.x(time)) * progress.dx(time);

    return _Rates(
      rate.left,
      rate.top,
      rate.width / size.width,
      rate.height / size.height,
    );
  }

  @override
  bool isDone(double time) => progress.isDone(time);
}
