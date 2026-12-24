import 'package:material_ui/material_ui.dart';
import 'package:in_motion/in_motion.dart';

import '../widgets/demo_scaffold.dart';
import '../widgets/slow_motion.dart';

/// Items dragged within and between a lazy grid and a lazy list, in one scroll
/// view with a pinned app bar.
class ReorderSliversPage extends StatefulWidget {
  const ReorderSliversPage({super.key});

  @override
  State<ReorderSliversPage> createState() => _ReorderSliversPageState();
}

class _ReorderSliversPageState extends State<ReorderSliversPage> {
  static const int _favoriteCount = 8;
  static const int _count = 500;

  late List<int> _favorites;
  late List<int> _others;

  @override
  void initState() {
    super.initState();
    _fill();
  }

  void _fill() {
    _favorites = [for (var id = 0; id < _favoriteCount; id++) id];
    _others = [for (var id = _favoriteCount; id < _count; id++) id];
  }

  void _onMove(int id, int targetId) {
    setState(() {
      final to = _favorites.contains(targetId) ? _favorites : _others;
      final target = to.indexOf(targetId);
      _favorites.remove(id);
      _others.remove(id);
      to.insert(target, id);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: MotionReorder<int>(
        onMove: _onMove,
        child: CustomScrollView(
          slivers: [
            SliverAppBar(
              pinned: true,
              expandedHeight: 120,
              title: const Text('Reorder slivers'),
              actions: [
                const SlowMotionToggle(),
                IconButton(
                  tooltip: 'Reset',
                  icon: const Icon(Icons.restart_alt),
                  onPressed: () => setState(_fill),
                ),
              ],
            ),
            const _Title('A lazy grid: hold a tile, then drag it anywhere'),
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              sliver: SliverGrid.builder(
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 4,
                  mainAxisSpacing: 8,
                  crossAxisSpacing: 8,
                ),
                itemCount: _favorites.length,
                findChildIndexCallback: Motion.indexIn(_favorites),
                itemBuilder: (context, index) => Motion(
                  key: ValueKey(_favorites[index]),
                  // The content is laid out anew while a tile becomes a row.
                  resize: MotionResize.reflow,
                  borderRadius: BorderRadius.circular(16),
                  child: _Item(id: _favorites[index]),
                ),
              ),
            ),
            const _Title('A lazy list: keep an item near an edge to scroll'),
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              sliver: SliverList.builder(
                itemCount: _others.length,
                findChildIndexCallback: Motion.indexIn(_others),
                itemBuilder: (context, index) => Padding(
                  key: ValueKey(_others[index]),
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Motion(
                    resize: MotionResize.reflow,
                    borderRadius: BorderRadius.circular(16),
                    child: SizedBox(
                      height: 56,
                      child: _Item(id: _others[index]),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Item extends StatelessWidget {
  const _Item({required this.id});

  final int id;

  @override
  Widget build(BuildContext context) {
    return MotionDragHandle(
      id: id,
      delay: const Duration(milliseconds: 300),
      child: DemoTile(id: id, width: null, height: null),
    );
  }
}

class _Title extends StatelessWidget {
  const _Title(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Text(text, style: Theme.of(context).textTheme.titleSmall),
      ),
    );
  }
}
