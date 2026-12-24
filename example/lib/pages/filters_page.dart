import 'package:in_motion/in_motion.dart';
import 'package:material_ui/material_ui.dart';

import '../widgets/demo_scaffold.dart';

enum _Filter {
  vegetarian('Vegetarian', Icons.eco),
  quick('Quick', Icons.timer),
  spicy('Spicy', Icons.local_fire_department),
  sweet('Sweet', Icons.cake),
  cheap('Cheap', Icons.savings);

  const _Filter(this.label, this.icon);

  final String label;
  final IconData icon;
}

typedef _Dish = ({int id, String name, String emoji, Set<_Filter> filters});

const List<_Dish> _dishes = [
  (id: 0, name: 'Ramen', emoji: '🍜', filters: {_Filter.spicy, _Filter.cheap}),
  (
    id: 1,
    name: 'Salad',
    emoji: '🥗',
    filters: {_Filter.vegetarian, _Filter.quick},
  ),
  (id: 2, name: 'Pizza', emoji: '🍕', filters: {_Filter.cheap}),
  (
    id: 3,
    name: 'Tacos',
    emoji: '🌮',
    filters: {_Filter.spicy, _Filter.quick, _Filter.cheap},
  ),
  (
    id: 4,
    name: 'Pancakes',
    emoji: '🥞',
    filters: {_Filter.vegetarian, _Filter.sweet, _Filter.quick},
  ),
  (
    id: 5,
    name: 'Curry',
    emoji: '🍛',
    filters: {_Filter.vegetarian, _Filter.spicy},
  ),
  (id: 6, name: 'Sushi', emoji: '🍣', filters: {_Filter.quick}),
  (
    id: 7,
    name: 'Ice cream',
    emoji: '🍨',
    filters: {_Filter.vegetarian, _Filter.sweet, _Filter.quick, _Filter.cheap},
  ),
  (id: 8, name: 'Burger', emoji: '🍔', filters: {_Filter.cheap}),
  (
    id: 9,
    name: 'Avocado',
    emoji: '🥑',
    filters: {_Filter.vegetarian, _Filter.quick},
  ),
  (id: 10, name: 'Pie', emoji: '🥧', filters: {_Filter.sweet}),
  (id: 11, name: 'Paella', emoji: '🥘', filters: {_Filter.spicy}),
];

/// Filters that go from the ones on offer to the ones in use, while the results
/// come, go and close the gaps.
class FiltersPage extends StatefulWidget {
  const FiltersPage({super.key});

  @override
  State<FiltersPage> createState() => _FiltersPageState();
}

class _FiltersPageState extends State<FiltersPage> {
  /// In the order they were turned on.
  List<_Filter> _active = [];

  /// Lets each filter go from one parent to the other.
  final Map<_Filter, GlobalKey> _keys = {
    for (final filter in _Filter.values) filter: GlobalKey(),
  };

  void _toggle(_Filter filter) {
    setState(() {
      if (!_active.remove(filter)) {
        _active.add(filter);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final results = [
      for (final dish in _dishes)
        if (dish.filters.containsAll(_active)) dish,
    ];

    return DemoScaffold(
      title: 'Filters',
      hint: 'Tap filters to turn them on and off.',
      onReset: () => setState(() => _active = []),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _FilterGroup(
              title: 'In use',
              children: [
                for (final filter in _active)
                  _FilterChip(
                    motionKey: _keys[filter]!,
                    filter: filter,
                    active: true,
                    onTap: () => _toggle(filter),
                  ),
              ],
            ),
            Motion(
              // Only its place matters: its filters travel on their own, and
              // would be clipped to a frame that changes size.
              resize: MotionResize.none,
              child: _FilterGroup(
                title: 'Available',
                children: [
                  for (final filter in _Filter.values)
                    if (!_active.contains(filter))
                      _FilterChip(
                        motionKey: _keys[filter]!,
                        filter: filter,
                        active: false,
                        onTap: () => _toggle(filter),
                      ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            MotionPresence(
              builder: (context, children) {
                return Wrap(spacing: 12, runSpacing: 12, children: children);
              },
              children: [
                for (final dish in results)
                  Motion(
                    key: ValueKey(dish.id),
                    child: _DishTile(dish: dish),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _FilterGroup extends StatelessWidget {
  const _FilterGroup({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: Theme.of(context).textTheme.labelLarge),
        const SizedBox(height: 8),
        ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 40),
          child: Wrap(spacing: 8, runSpacing: 8, children: children),
        ),
        const SizedBox(height: 16),
      ],
    );
  }
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({
    required this.motionKey,
    required this.filter,
    required this.active,
    required this.onTap,
  });

  final GlobalKey motionKey;
  final _Filter filter;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final foreground = active ? colors.onPrimary : colors.onSurface;

    return Motion(
      key: motionKey,
      child: GestureDetector(
        onTap: onTap,
        child: TweenAnimationBuilder<Color?>(
          tween: ColorTween(end: foreground),
          duration: const Duration(milliseconds: 250),
          builder: (context, foreground, _) => AnimatedContainer(
            duration: const Duration(milliseconds: 250),
            height: 40,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(
              color: active ? colors.primary : colors.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(filter.icon, size: 18, color: foreground),
                const SizedBox(width: 6),
                Text(filter.label, style: TextStyle(color: foreground)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DishTile extends StatelessWidget {
  const _DishTile({required this.dish});

  final _Dish dish;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 104,
      height: 104,
      decoration: BoxDecoration(
        color: DemoTile.colorOf(dish.id).withValues(alpha: 0.2),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(dish.emoji, style: const TextStyle(fontSize: 40)),
          Text(dish.name),
        ],
      ),
    );
  }
}
