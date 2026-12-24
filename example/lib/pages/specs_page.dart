import 'package:material_ui/material_ui.dart';
import 'package:in_motion/in_motion.dart';

import '../widgets/demo_scaffold.dart';

enum _Spec {
  spring('Spring', MotionSpec.spring()),
  bouncy('Bouncy', MotionSpec.spring(bounce: 0.4)),
  slow('Slow', MotionSpec.spring(duration: Duration(milliseconds: 1200))),
  curve('Curve', MotionSpec.curve(duration: Duration(milliseconds: 600)));

  const _Spec(this.label, this.spec);

  final String label;
  final MotionSpec spec;
}

/// A ball sent to wherever the pointer taps, to compare specs and to
/// interrupt a motion before it settles.
class SpecsPage extends StatefulWidget {
  const SpecsPage({super.key});

  @override
  State<SpecsPage> createState() => _SpecsPageState();
}

class _SpecsPageState extends State<SpecsPage> {
  _Spec _spec = _Spec.spring;
  Alignment _alignment = Alignment.center;

  void _reset() {
    setState(() {
      _spec = _Spec.spring;
      _alignment = Alignment.center;
    });
  }

  @override
  Widget build(BuildContext context) {
    return DemoScaffold(
      title: 'Specs and interruption',
      hint:
          'Tap anywhere to send the ball there. Tap again before it settles: '
          'springs keep their velocity, the curve restarts.',
      onReset: _reset,
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: SegmentedButton<_Spec>(
              segments: [
                for (final spec in _Spec.values)
                  ButtonSegment(value: spec, label: Text(spec.label)),
              ],
              selected: {_spec},
              onSelectionChanged: (selection) {
                setState(() => _spec = selection.first);
              },
            ),
          ),
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) {
                return GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTapDown: (details) {
                    final size = constraints.biggest;
                    setState(() {
                      _alignment = Alignment(
                        details.localPosition.dx / size.width * 2 - 1,
                        details.localPosition.dy / size.height * 2 - 1,
                      );
                    });
                  },
                  child: Padding(
                    padding: const EdgeInsets.all(36),
                    child: Align(
                      alignment: _alignment,
                      child: Motion(
                        spec: _spec.spec,
                        child: const DemoTile(id: 5, label: ''),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
