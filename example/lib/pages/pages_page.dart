import 'package:flutter/gestures.dart';
import 'package:in_motion/in_motion.dart';
import 'package:material_ui/material_ui.dart';

import '../widgets/demo_scaffold.dart';

/// Icons spread over the pages of a [PageView], as on the home screen of a
/// phone.
class PagesPage extends StatefulWidget {
  const PagesPage({super.key});

  @override
  State<PagesPage> createState() => _PagesPageState();
}

class _PagesPageState extends State<PagesPage> {
  List<List<int>> _pages = _initialPages();

  static List<List<int>> _initialPages() {
    return [
      [for (var id = 0; id < 12; id++) id],
      [for (var id = 12; id < 17; id++) id],
      [],
    ];
  }

  void _remove(int id) {
    for (final page in _pages) {
      page.remove(id);
    }
  }

  void _onMove(int id, int targetId) {
    setState(() => MotionReorder.moveBetween(_pages, id, targetId));
  }

  void _onAppend(int id, int page) {
    setState(() {
      _remove(id);
      _pages[page].add(id);
    });
  }

  @override
  Widget build(BuildContext context) {
    return DemoScaffold(
      title: 'Pages',
      hint: 'Hold an icon, then keep it at an edge to turn the page.',
      onReset: () => setState(() => _pages = _initialPages()),
      body: MotionReorder<int>(
        onMove: _onMove,
        child: PageView(
          children: [
            for (final (index, ids) in _pages.indexed)
              MotionDropZone<int>(
                onAppend: (id) => _onAppend(id, index),
                child: _IconGrid(ids: ids),
              ),
          ],
        ),
      ),
    );
  }
}

class _IconGrid extends StatelessWidget {
  const _IconGrid({required this.ids});

  final List<int> ids;

  @override
  Widget build(BuildContext context) {
    return GridView.count(
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.all(20),
      crossAxisCount: 4,
      mainAxisSpacing: 20,
      crossAxisSpacing: 20,
      children: [
        for (final id in ids)
          Motion(
            key: ValueKey(id),
            borderRadius: BorderRadius.circular(16),
            child: MotionDragHandle(
              id: id,
              delay: kLongPressTimeout,
              child: DemoTile(id: id),
            ),
          ),
      ],
    );
  }
}
