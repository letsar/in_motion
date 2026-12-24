import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// [value], which the test cannot go on without: fails when there is none.
T found<T extends Object>(T? value) {
  if (value == null) {
    fail('Expected a $T, found none.');
  }

  return value;
}

extension FoundState<T extends State> on GlobalKey<T> {
  /// The state of the widget with this key, which has to be in the tree.
  T get state => found(currentState);
}

/// The render object of the `RepaintBoundary` with this [key].
RenderRepaintBoundary boundaryOf(GlobalKey key) {
  return found(key.currentContext?.findRenderObject()) as RenderRepaintBoundary;
}
