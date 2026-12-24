import 'package:material_ui/material_ui.dart';

import 'slow_motion.dart';

/// The frame shared by every demo page: a title, what the page shows, its
/// actions and a button that restores the initial state.
class DemoScaffold extends StatelessWidget {
  const DemoScaffold({
    super.key,
    required this.title,
    required this.hint,
    required this.onReset,
    this.actions = const [],
    required this.body,
  });

  final String title;
  final String hint;
  final VoidCallback onReset;
  final List<Widget> actions;
  final Widget body;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(title),
        actions: [
          ...actions,
          IconButton(
            tooltip: 'Reset',
            icon: const Icon(Icons.restart_alt),
            onPressed: onReset,
          ),
        ],
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            color: theme.colorScheme.surfaceContainerHighest,
            padding: const EdgeInsets.fromLTRB(16, 4, 12, 4),
            child: Row(
              spacing: 12,
              children: [
                Expanded(child: Text(hint, style: theme.textTheme.bodySmall)),
                const SlowMotionToggle(),
              ],
            ),
          ),
          Expanded(child: body),
        ],
      ),
    );
  }
}

/// A colored rounded tile identified by a number.
class DemoTile extends StatelessWidget {
  const DemoTile({
    super.key,
    required this.id,
    this.width = 72,
    this.height = 72,
    this.label,
    this.radius = 16,
    this.onTap,
  });

  final int id;
  final double? width;
  final double? height;
  final String? label;
  final double radius;
  final VoidCallback? onTap;

  static Color colorOf(int id) {
    return Colors.primaries[id % Colors.primaries.length];
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: width,
        height: height,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: colorOf(id),
          borderRadius: BorderRadius.circular(radius),
        ),
        child: Text(
          label ?? '$id',
          style: const TextStyle(color: Colors.white, fontSize: 18),
        ),
      ),
    );
  }
}
