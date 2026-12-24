import 'dart:async';

import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

/// Whether every animation of the app is slowed down, to look at it closely.
final ValueNotifier<bool> _isSlow = ValueNotifier(false);

const double _slowness = 5;

/// Slows down every animation of the app, or gives them back their speed. The
/// choice holds from one demo to the next.
class SlowMotionToggle extends StatelessWidget {
  const SlowMotionToggle({super.key});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return ValueListenableBuilder(
      valueListenable: _isSlow,
      builder: (context, isSlow, _) => FilterChip(
        tooltip: 'Slow the animations down',
        avatar: Icon(
          Icons.slow_motion_video,
          color: isSlow ? scheme.onPrimary : scheme.primary,
        ),
        label: const Text('Slow-mo'),
        labelStyle: TextStyle(
          color: isSlow ? scheme.onPrimary : scheme.onSurface,
        ),
        selectedColor: scheme.primary,
        showCheckmark: false,
        visualDensity: VisualDensity.compact,
        selected: isSlow,
        onSelected: (selected) {
          _isSlow.value = selected;
          timeDilation = selected ? _slowness : 1;
        },
      ),
    );
  }
}

/// A timer that slows down along with the animations.
class DemoTimer {
  DemoTimer(this._duration, VoidCallback onDone) {
    _timer = Timer(_duration * timeDilation, onDone);
  }

  DemoTimer.periodic(this._duration, void Function(DemoTimer timer) onTick) {
    _tickAfter(onTick);
  }

  final Duration _duration;
  late Timer _timer;
  bool _isCanceled = false;

  // One tick at a time: the speed may change between two of them.
  void _tickAfter(void Function(DemoTimer timer) onTick) {
    _timer = Timer(_duration * timeDilation, () {
      onTick(this);

      if (!_isCanceled) {
        _tickAfter(onTick);
      }
    });
  }

  void cancel() {
    _isCanceled = true;
    _timer.cancel();
  }
}
