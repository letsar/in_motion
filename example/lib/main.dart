import 'package:material_ui/material_ui.dart';

import 'pages/board_page.dart';
import 'pages/call_page.dart';
import 'pages/cards_page.dart';
import 'pages/cart_page.dart';
import 'pages/dashboard_page.dart';
import 'pages/detail_page.dart';
import 'pages/elements_page.dart';
import 'pages/filters_page.dart';
import 'pages/formations_page.dart';
import 'pages/game_page.dart';
import 'pages/grid_page.dart';
import 'pages/hero_page.dart';
import 'pages/inbox_page.dart';
import 'pages/lazy_list_page.dart';
import 'pages/pages_page.dart';
import 'pages/photos_page.dart';
import 'pages/player_page.dart';
import 'pages/reorder_page.dart';
import 'pages/reorder_slivers_page.dart';
import 'pages/resize_page.dart';
import 'pages/single_child_page.dart';
import 'pages/sorted_list_page.dart';
import 'pages/specs_page.dart';
import 'pages/stories_page.dart';
import 'pages/tags_page.dart';
import 'widgets/slow_motion.dart';

void main() {
  runApp(const MainApp());
}

typedef _UseCase = ({
  String title,
  String description,
  IconData icon,
  WidgetBuilder builder,
});

/// The demos, by theme.
final List<({String title, List<_UseCase> useCases})> _sections = [
  (
    title: 'Showcase',
    useCases: [
      (
        title: 'Formations',
        description: 'Hundreds of dots that take one shape after another.',
        icon: Icons.bubble_chart,
        builder: (context) => const FormationsPage(),
      ),
      (
        title: 'Elements',
        description: 'The periodic table in four shapes, and the atoms in it.',
        icon: Icons.science,
        builder: (context) => const ElementsPage(),
      ),
      (
        title: '2048',
        description: 'The game: tiles that slide, merge and appear.',
        icon: Icons.sports_esports,
        builder: (context) => const GamePage(),
      ),
      (
        title: 'Cards',
        description: 'Deal, sort and play cards that turn over on the way.',
        icon: Icons.style,
        builder: (context) => const CardsPage(),
      ),
      (
        title: 'Video call',
        description: 'People who share the room as they come and go.',
        icon: Icons.video_call,
        builder: (context) => const CallPage(),
      ),
    ],
  ),
  (
    title: 'Basics',
    useCases: [
      (
        title: 'Specs and interruption',
        description: 'Springs and curves, interrupted mid-flight.',
        icon: Icons.waves,
        builder: (context) => const SpecsPage(),
      ),
      (
        title: 'Resize modes',
        description: 'Four ways for a card to get to its new size.',
        icon: Icons.aspect_ratio,
        builder: (context) => const ResizePage(),
      ),
      (
        title: 'A single child',
        description:
            'A banner that comes and goes, a panel that replaces another.',
        icon: Icons.visibility,
        builder: (context) => const SingleChildPage(),
      ),
      (
        title: 'Tags',
        description:
            'A highlight shared by widgets that only have a tag in common.',
        icon: Icons.label,
        builder: (context) => const TagsPage(),
      ),
      (
        title: 'Detail in place',
        description: 'A tile opens into a panel over the page and closes back.',
        icon: Icons.open_in_full,
        builder: (context) => const DetailPage(),
      ),
    ],
  ),
  (
    title: 'Lists and grids',
    useCases: [
      (
        title: 'Live leaderboard',
        description: 'Rows that overtake one another as scores change.',
        icon: Icons.leaderboard,
        builder: (context) => const SortedListPage(),
      ),
      (
        title: 'Filters',
        description: 'Filters that change group, and results that make room.',
        icon: Icons.filter_list,
        builder: (context) => const FiltersPage(),
      ),
      (
        title: 'Grid',
        description: 'A grid whose number of columns changes.',
        icon: Icons.grid_view,
        builder: (context) => const GridPage(),
      ),
      (
        title: 'Lazy list',
        description: '500 rows built on demand, changed while scrolled.',
        icon: Icons.view_list,
        builder: (context) => const LazyListPage(),
      ),
      (
        title: 'Inbox (lazy presence)',
        description: '2,000 lazy rows that enter, leave and get filtered.',
        icon: Icons.inbox,
        builder: (context) => const InboxPage(),
      ),
    ],
  ),
  (
    title: 'Drag and drop',
    useCases: [
      (
        title: 'Reorder',
        description: 'Drag tiles or rows to another place.',
        icon: Icons.drag_indicator,
        builder: (context) => const ReorderPage(),
      ),
      (
        title: 'Reorder slivers',
        description: 'Drag items between a lazy grid and a lazy list.',
        icon: Icons.swipe_vertical,
        builder: (context) => const ReorderSliversPage(),
      ),
      (
        title: 'Board',
        description: 'Drag cards between columns, even to an empty one.',
        icon: Icons.view_kanban,
        builder: (context) => const BoardPage(),
      ),
      (
        title: 'Pages',
        description: 'Icons on the pages of a PageView, like a home screen.',
        icon: Icons.apps,
        builder: (context) => const PagesPage(),
      ),
      (
        title: 'Dashboard',
        description: 'Tiles of several sizes to move and resize.',
        icon: Icons.dashboard,
        builder: (context) => const DashboardPage(),
      ),
    ],
  ),
  (
    title: 'Flights',
    useCases: [
      (
        title: 'Between routes',
        description: 'A tile flies to the header of another page, and back.',
        icon: Icons.flight_takeoff,
        builder: (context) => const HeroPage(),
      ),
      (
        title: 'Photos',
        description: 'Open a photo, then pull it down to close it.',
        icon: Icons.photo_library,
        builder: (context) => const PhotosPage(),
      ),
      (
        title: 'Stories',
        description: 'Avatars that open into stories, which turn like a cube.',
        icon: Icons.amp_stories,
        builder: (context) => const StoriesPage(),
      ),
      (
        title: 'Music player',
        description: 'A mini player that opens, and closes when pulled down.',
        icon: Icons.music_note,
        builder: (context) => const PlayerPage(),
      ),
      (
        title: 'Cart',
        description: 'Products that fly to the cart when they are added.',
        icon: Icons.shopping_cart,
        builder: (context) => const CartPage(),
      ),
    ],
  ),
];

class MainApp extends StatelessWidget {
  const MainApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData(colorSchemeSeed: Colors.indigo),
      // No MotionScope: the motions of every route are linked by the scope
      // of the app, and flights between routes land with the pages.
      home: const HomePage(),
    );
  }
}

class HomePage extends StatelessWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('in_motion'),
        actions: const [
          Padding(
            padding: EdgeInsetsDirectional.only(end: 12),
            child: SlowMotionToggle(),
          ),
        ],
      ),
      body: ListView(
        children: [
          for (final section in _sections) ...[
            _SectionTitle(section.title),
            for (final useCase in section.useCases) _UseCaseTile(useCase),
          ],
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.title);

  final String title;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 24, 16, 8),
      child: Semantics(
        header: true,
        child: Text(
          title,
          style: theme.textTheme.titleSmall?.copyWith(
            color: theme.colorScheme.primary,
          ),
        ),
      ),
    );
  }
}

class _UseCaseTile extends StatelessWidget {
  const _UseCaseTile(this.useCase);

  final _UseCase useCase;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Icon(useCase.icon),
      title: Text(useCase.title),
      subtitle: Text(useCase.description),
      trailing: const Icon(Icons.chevron_right),
      onTap: () {
        Navigator.of(context)
            .push(MaterialPageRoute<void>(builder: useCase.builder));
      },
    );
  }
}
