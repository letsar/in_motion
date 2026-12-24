import 'package:flutter/painting.dart';

/// The colours of the images of the README, shared with the other packages.
abstract final class Palette {
  static const night = Color(0xFF16272F);
  static const cream = Color(0xFFF7F3EA);
  static const teal = Color(0xFF2A9D8F);
  static const blue = Color(0xFF264653);
  static const yellow = Color(0xFFE9C46A);
  static const orange = Color(0xFFF4A261);
  static const red = Color(0xFFE76F51);

  /// The board on which the widgets move.
  static const board = BoxDecoration(
    color: cream,
    borderRadius: BorderRadius.all(Radius.circular(16)),
  );
}
