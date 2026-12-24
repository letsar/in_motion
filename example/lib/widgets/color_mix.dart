import 'package:flutter/painting.dart';

extension ColorMix on Color {
  /// This colour mixed with [other]: this one at 0, [other] at 1.
  Color mix(Color other, double amount) {
    // Only null when both colours are, which cannot be here.
    return Color.lerp(this, other, amount) ?? this;
  }
}
