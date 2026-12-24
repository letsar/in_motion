import 'package:material_ui/material_ui.dart';
import 'package:in_motion/in_motion.dart';

import '../widgets/demo_scaffold.dart';

const List<String> _tabs = ['Home', 'Notifications', 'Me', 'Settings'];

/// A highlight shared by several widgets: each selected item builds its own,
/// and the tag is all that links it to the previous one.
class TagsPage extends StatefulWidget {
  const TagsPage({super.key});

  @override
  State<TagsPage> createState() => _TagsPageState();
}

class _TagsPageState extends State<TagsPage> {
  int _tab = 0;
  int _avatar = 0;

  void _reset() {
    setState(() {
      _tab = 0;
      _avatar = 0;
    });
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return DemoScaffold(
      title: 'Tags',
      hint:
          'Tap a tab or an avatar. The highlight is a new widget each time: '
          'its tag makes it start from where the previous one was.',
      onReset: _reset,
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          Center(
            child: Wrap(
              alignment: WrapAlignment.center,
              children: [
                for (final (index, label) in _tabs.indexed)
                  GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => setState(() => _tab = index),
                    child: IntrinsicWidth(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 10,
                            ),
                            child: Text(
                              label,
                              style: TextStyle(
                                color: index == _tab
                                    ? scheme.primary
                                    : scheme.onSurface,
                              ),
                            ),
                          ),
                          SizedBox(
                            height: 3,
                            child: index == _tab
                                ? Motion(
                                    tag: 'tab-indicator',
                                    resize: MotionResize.stretch,
                                    child: ColoredBox(color: scheme.primary),
                                  )
                                : null,
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 48),
          Wrap(
            spacing: 20,
            runSpacing: 20,
            alignment: WrapAlignment.center,
            children: [
              for (var id = 0; id < 12; id++)
                GestureDetector(
                  onTap: () => setState(() => _avatar = id),
                  child: SizedBox.square(
                    dimension: 72,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        if (id == _avatar)
                          Positioned.fill(
                            child: Motion(
                              tag: 'avatar-ring',
                              spec: const MotionSpec.spring(bounce: 0.3),
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: scheme.primary,
                                    width: 4,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        CircleAvatar(
                          radius: 28,
                          backgroundColor: DemoTile.colorOf(id),
                          child: Text('$id'),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
