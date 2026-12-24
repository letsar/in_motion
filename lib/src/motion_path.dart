part of '../in_motion.dart';

/// The way a `Motion` goes from where it is painted to where layout puts it:
/// where its frame is, and at which size, at each step of the way.
///
/// [transform] gets the rectangle the child starts from and the one it goes
/// to, both in the coordinate system of the place layout gives the child (the
/// one it goes to is `Offset.zero & size`), and returns the rectangle it is
/// painted in at a given progress: `from` at 0, `to` at 1. Its position and
/// its size travel together.
///
/// The progress is driven by the motion's `MotionSpec`. A spring can carry it
/// past 1 before it settles, so a path needs to make sense a little beyond
/// its end.
///
/// Subclass it for paths of your own: only [transform] has to be written.
@immutable
abstract class MotionPath {
  /// Abstract const constructor.
  const MotionPath();

  /// A straight line, along which the size changes evenly. This is the
  /// default.
  ///
  /// Each of the position and the size runs a simulation of its own, so that
  /// a motion interrupted on the way keeps the velocity of every one.
  static const MotionPath straight = _StraightMotionPath();

  /// An arc followed by the centre of the child, which bulges away from the
  /// straight line by [bend] times the distance travelled, 0.5 by default. The
  /// size changes evenly on the way.
  ///
  /// The side it bulges to only depends on the two ends, not on the direction
  /// of travel: going back takes the same arc as coming. Looking down the
  /// screen from the higher end to the lower one (from left to right when
  /// both are at the same height), a positive [bend] bulges to the right, a
  /// negative one to the left. A [bend] of 0 is a straight line.
  const factory MotionPath.arc({double bend}) = _ArcMotionPath;

  /// The path a `Hero` takes in a `MaterialApp`: the one of
  /// `MaterialRectArcTween`, without depending on the material library.
  ///
  /// The two opposite corners whose diagonal is the closest to the direction
  /// of travel each follow an arc of a circle of at most 90 degrees, the one
  /// of `MaterialPointArcTween`, and the child is painted between them: its
  /// size changes along with them. Unlike [MotionPath.arc], going back does
  /// not take the same arc as coming.
  static const MotionPath materialArc = _MaterialArcMotionPath();

  /// The rectangle the child is painted in at [progress] of the way from
  /// [from] to [to].
  ///
  /// It returns [from] at 0 and [to] at 1.
  Rect transform(Rect from, Rect to, double progress);
}

/// The value at [t] of the way from [a] to [b]: what `lerpDouble` does, for
/// numbers that are never null.
double _lerp(double a, double b, double t) {
  return a == b ? a : a * (1 - t) + b * t;
}

class _StraightMotionPath extends MotionPath {
  const _StraightMotionPath();

  @override
  Rect transform(Rect from, Rect to, double progress) {
    return Rect.fromLTRB(
      _lerp(from.left, to.left, progress),
      _lerp(from.top, to.top, progress),
      _lerp(from.right, to.right, progress),
      _lerp(from.bottom, to.bottom, progress),
    );
  }

  @override
  String toString() => 'MotionPath.straight';
}

/// A [MotionPath] whose centre follows a quadratic Bézier curve. See
/// [MotionPath.arc].
final class _ArcMotionPath extends MotionPath {
  /// Creates an arc that bulges by [bend] times the distance travelled.
  const _ArcMotionPath({this.bend = 0.5});

  /// How far the arc bulges, as a fraction of the distance travelled, and to
  /// which side.
  final double bend;

  /// The point of the arc at [t] of the way from [a] to [b].
  Offset _along(Offset a, Offset b, double t) {
    // The chord, always taken from the higher end to the lower one, so that
    // the bulge stays on the same side whichever way the child travels.
    final delta = b - a;
    final goesDown = delta.dy > 0 || (delta.dy == 0 && delta.dx > 0);
    final chord = goesDown ? delta : -delta;

    // A quarter turn clockwise on screen, where y points down: to the right
    // of someone walking along the chord.
    final right = Offset(-chord.dy, chord.dx);
    final control = (a + b) / 2 + right * bend;
    final rest = 1 - t;

    return a * (rest * rest) + control * (2 * rest * t) + b * (t * t);
  }

  @override
  Rect transform(Rect from, Rect to, double progress) {
    return Rect.fromCenter(
      center: _along(from.center, to.center, progress),
      width: _lerp(from.width, to.width, progress),
      height: _lerp(from.height, to.height, progress),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is _ArcMotionPath && other.bend == bend;

  @override
  int get hashCode => bend.hashCode;

  @override
  String toString() => 'MotionPath.arc(bend: $bend)';
}

// The path below is adapted from `MaterialPointArcTween` and
// `MaterialRectArcTween`, in packages/flutter/lib/src/material/arc.dart of
// the Flutter SDK:
//
// Copyright 2014 The Flutter Authors. All rights reserved.
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file of this package, which reproduces it.

/// A port of `MaterialRectArcTween`.
class _MaterialArcMotionPath extends MotionPath {
  const _MaterialArcMotionPath();

  @override
  Rect transform(Rect from, Rect to, double progress) {
    if (progress == 0) {
      return from;
    }

    if (progress == 1) {
      return to;
    }

    final centers = to.center - from.center;

    // The diagonal that goes the most the way the child travels: the first
    // one, in the order `MaterialRectArcTween` tries them, on a tie.
    var best = _diagonals.first;
    double? bestSupport;

    for (final diagonal in _diagonals) {
      final delta = diagonal.$2(from) - diagonal.$1(from);
      final length = delta.distance;
      final support = length == 0
          ? 0.0
          : (centers.dx * delta.dx + centers.dy * delta.dy) / length;

      if (bestSupport == null || support > bestSupport) {
        best = diagonal;
        bestSupport = support;
      }
    }

    final (leading, trailing) = best;

    return Rect.fromPoints(
      _pointArc(leading(from), leading(to), progress),
      _pointArc(trailing(from), trailing(to), progress),
    );
  }

  @override
  String toString() => 'MotionPath.materialArc';
}

typedef _Corner = Offset Function(Rect rect);

Offset _topLeft(Rect rect) => rect.topLeft;
Offset _topRight(Rect rect) => rect.topRight;
Offset _bottomLeft(Rect rect) => rect.bottomLeft;
Offset _bottomRight(Rect rect) => rect.bottomRight;

/// The diagonals of a rectangle, from the corner that leads to the one that
/// trails, in the order `MaterialRectArcTween` tries them.
const List<(_Corner, _Corner)> _diagonals = [
  (_topLeft, _bottomRight),
  (_bottomRight, _topLeft),
  (_topRight, _bottomLeft),
  (_bottomLeft, _topRight),
];

/// How close the two ends must be to an axis to be considered aligned.
const double _onAxisDelta = 2.0;

/// The point of the arc of `MaterialPointArcTween` at [t] of the way from
/// [begin] to [end]: an arc of a circle of at most 90 degrees, or a straight
/// line when the two ends are aligned on an axis.
Offset _pointArc(Offset begin, Offset end, double t) {
  final delta = end - begin;
  final deltaX = delta.dx.abs();
  final deltaY = delta.dy.abs();

  if (deltaX <= _onAxisDelta || deltaY <= _onAxisDelta) {
    return Offset(_lerp(begin.dx, end.dx, t), _lerp(begin.dy, end.dy, t));
  }

  final distance = delta.distance;
  final corner = Offset(end.dx, begin.dy);
  final double radius;
  final Offset center;
  final double beginAngle;
  final double endAngle;

  if (deltaX < deltaY) {
    radius = distance * distance / (corner - begin).distance / 2.0;
    center = Offset(end.dx + radius * (begin.dx - end.dx).sign, end.dy);
    final sweep = 2.0 * math.asin(distance / (2.0 * radius));

    if (begin.dx < end.dx) {
      beginAngle = sweep * (begin.dy - end.dy).sign;
      endAngle = 0.0;
    } else {
      beginAngle = math.pi + sweep * (end.dy - begin.dy).sign;
      endAngle = math.pi;
    }
  } else {
    radius = distance * distance / (corner - end).distance / 2.0;
    center = Offset(begin.dx, begin.dy + (end.dy - begin.dy).sign * radius);
    final sweep = 2.0 * math.asin(distance / (2.0 * radius));

    if (begin.dy < end.dy) {
      beginAngle = -math.pi / 2.0;
      endAngle = beginAngle + sweep * (end.dx - begin.dx).sign;
    } else {
      beginAngle = math.pi / 2.0;
      endAngle = beginAngle + sweep * (begin.dx - end.dx).sign;
    }
  }

  final angle = beginAngle + (endAngle - beginAngle) * t;

  return center + Offset(math.cos(angle) * radius, math.sin(angle) * radius);
}
