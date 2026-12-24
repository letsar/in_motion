part of '../in_motion.dart';

/// The "Reduce Motion" setting of iOS, which is not the one that turns
/// animations off (`MediaQuery.disableAnimations`).
///
/// It is read from the platform: `MediaQuery` does not have it in every version
/// of Flutter this package supports.
class _ReduceMotionSetting with WidgetsBindingObserver {
  _ReduceMotionSetting._();

  static final _ReduceMotionSetting _instance = _ReduceMotionSetting._();

  static bool get isOn {
    return WidgetsBinding
        .instance
        .platformDispatcher
        .accessibilityFeatures
        .reduceMotion;
  }

  final Set<_ReduceMotionAware> _states = {};
  bool _wasOn = false;

  void _add(_ReduceMotionAware state) {
    if (_states.isEmpty) {
      _wasOn = isOn;
      WidgetsBinding.instance.addObserver(this);
    }

    _states.add(state);
  }

  void _remove(_ReduceMotionAware state) {
    _states.remove(state);

    if (_states.isEmpty) {
      WidgetsBinding.instance.removeObserver(this);
    }
  }

  @override
  void didChangeAccessibilityFeatures() {
    if (_wasOn == isOn) {
      return;
    }

    _wasOn = isOn;

    for (final state in _states) {
      state._onReduceMotionChanged();
    }
  }
}

/// A state that is built again when the "Reduce Motion" setting changes.
mixin _ReduceMotionAware<W extends StatefulWidget> on State<W> {
  @override
  void initState() {
    super.initState();
    _ReduceMotionSetting._instance._add(this);
  }

  void _onReduceMotionChanged() => setState(() {});

  @override
  void dispose() {
    _ReduceMotionSetting._instance._remove(this);
    super.dispose();
  }
}
