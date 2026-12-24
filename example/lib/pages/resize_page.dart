import 'package:material_ui/material_ui.dart';
import 'package:in_motion/in_motion.dart';

import '../widgets/demo_scaffold.dart';

const String _text =
    'A paragraph long enough to wrap on several lines. Change the width of '
    'the card and watch what happens to it on the way: with reflow the words '
    'move from one line to the next, with morph the finished paragraph is '
    'shown through a frame that changes size.';

/// A card of text whose width changes: the case where laying the content out
/// again at every size on the way makes a difference.
class ResizePage extends StatefulWidget {
  const ResizePage({super.key});

  @override
  State<ResizePage> createState() => _ResizePageState();
}

class _ResizePageState extends State<ResizePage> {
  MotionResize _resize = MotionResize.reflow;
  bool _wide = false;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return DemoScaffold(
      title: 'Resize modes',
      hint:
          'Tap the card to change its width, and compare the ways it gets '
          'to its new size.',
      onReset: () {
        setState(() {
          _resize = MotionResize.reflow;
          _wide = false;
        });
      },
      body: ListView(
        padding: const EdgeInsets.only(bottom: 16),
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            alignment: Alignment.centerLeft,
            child: SegmentedButton<MotionResize>(
              segments: [
                for (final resize in MotionResize.values)
                  ButtonSegment(value: resize, label: Text(resize.name)),
              ],
              selected: {_resize},
              onSelectionChanged: (selection) {
                setState(() => _resize = selection.first);
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 12,
              children: [
                Motion(
                  resize: _resize,
                  spec: const MotionSpec.spring(
                    duration: Duration(milliseconds: 700),
                  ),
                  borderRadius: const BorderRadius.all(Radius.circular(16)),
                  child: GestureDetector(
                    onTap: () => setState(() => _wide = !_wide),
                    child: Container(
                      width: _wide ? 520 : 260,
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: scheme.primaryContainer,
                        borderRadius: const BorderRadius.all(
                          Radius.circular(16),
                        ),
                      ),
                      child: Text(
                        _text,
                        style: TextStyle(color: scheme.onPrimaryContainer),
                      ),
                    ),
                  ),
                ),
                Motion(
                  child: Container(
                    width: 260,
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: scheme.surfaceContainerHighest,
                      borderRadius: const BorderRadius.all(Radius.circular(16)),
                    ),
                    child: const Text(
                      'A neighbour: it sees the new size of the card at once '
                      'and travels to its place.',
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
