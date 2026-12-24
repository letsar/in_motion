/// Widgets in motion: they travel to their new place when layout moves them,
/// animate in and out of the tree, and fly from one widget or route to another
/// when they share a tag.
library;

import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

part 'src/layout_position.dart';
part 'src/lazy_motion_presence.dart';
part 'src/motion.dart';
part 'src/motion_body.dart';
part 'src/motion_defaults.dart';
part 'src/motion_dismiss.dart';
part 'src/motion_driver.dart';
part 'src/motion_drop_zone.dart';
part 'src/motion_flight.dart';
part 'src/motion_foreground.dart';
part 'src/motion_layer.dart';
part 'src/motion_lift.dart';
part 'src/motion_list_edge.dart';
part 'src/motion_mode.dart';
part 'src/motion_overlay.dart';
part 'src/motion_path.dart';
part 'src/motion_presence.dart';
part 'src/motion_presentation.dart';
part 'src/motion_reorder.dart';
part 'src/motion_reorder_scroll.dart';
part 'src/motion_resize.dart';
part 'src/motion_route.dart';
part 'src/motion_scope.dart';
part 'src/motion_spec.dart';
part 'src/motion_stand_ins.dart';
part 'src/reduce_motion.dart';
part 'src/render_motion.dart';
