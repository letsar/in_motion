import 'package:material_ui/material_ui.dart';
import 'package:in_motion/in_motion.dart';

import '../widgets/demo_scaffold.dart';

/// One optional widget that comes and goes: the animated counterpart of
/// `if (visible) child`.
class SingleChildPage extends StatefulWidget {
  const SingleChildPage({super.key});

  @override
  State<SingleChildPage> createState() => _SingleChildPageState();
}

class _SingleChildPageState extends State<SingleChildPage> {
  bool _offline = false;
  int _step = 0;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return DemoScaffold(
      title: 'A single child',
      hint:
          'Toggle the banner: it fades in and out while the content below '
          'makes room. Change the step: one panel replaces the other.',
      onReset: () {
        setState(() {
          _offline = false;
          _step = 0;
        });
      },
      actions: [
        IconButton(
          tooltip: 'Toggle the banner',
          icon: Icon(_offline ? Icons.wifi : Icons.wifi_off),
          onPressed: () => setState(() => _offline = !_offline),
        ),
        IconButton(
          tooltip: 'Next step',
          icon: const Icon(Icons.skip_next),
          onPressed: () => setState(() => _step = (_step + 1) % 3),
        ),
      ],
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          MotionPresence.single(
            child: _offline
                ? Padding(
                    padding: const EdgeInsets.only(bottom: 16),
                    child: Material(
                      color: scheme.errorContainer,
                      borderRadius: BorderRadius.circular(12),
                      child: const ListTile(
                        leading: Icon(Icons.wifi_off),
                        title: Text('You are offline'),
                      ),
                    ),
                  )
                : null,
          ),
          Motion(
            child: Card(
              margin: EdgeInsets.zero,
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 12,
                  children: [
                    Text(
                      'Content below',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    MotionPresence.single(
                      child: Text(key: ValueKey(_step), switch (_step) {
                        0 => 'Step 1: pick a plan.',
                        1 => 'Step 2: tell us where to send it.',
                        _ => 'Step 3: check everything and confirm.',
                      }),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
