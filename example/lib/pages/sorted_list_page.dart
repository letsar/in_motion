import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:in_motion/in_motion.dart';

import '../widgets/demo_scaffold.dart';
import '../widgets/slow_motion.dart';

typedef _Player = ({int id, String name, int score});

const List<String> _names = [
  'Ada',
  'Brice',
  'Chloé',
  'Dorian',
  'Elsa',
  'Farid',
  'Gaëlle',
  'Hugo',
  'Inès',
  'Jules',
];

/// A leaderboard whose scores keep changing: its rows overtake one another, even
/// when they are already on the move.
class SortedListPage extends StatefulWidget {
  const SortedListPage({super.key});

  @override
  State<SortedListPage> createState() => _SortedListPageState();
}

class _SortedListPageState extends State<SortedListPage> {
  static const int _initialCount = 8;

  final Random _random = Random(1);
  late List<_Player> _players;
  int _nextId = 0;
  bool _byScore = true;

  /// Runs while the scores change on their own.
  DemoTimer? _live;

  @override
  void initState() {
    super.initState();
    _reset();
    _start();
  }

  @override
  void dispose() {
    _live?.cancel();
    super.dispose();
  }

  void _start() {
    // Shorter than a travel: rows are caught on their way.
    _live = DemoTimer.periodic(const Duration(milliseconds: 400), (_) {
      if (_players.isNotEmpty) {
        _score(_players[_random.nextInt(_players.length)]);
      }
    });
  }

  void _toggleLive() {
    setState(() {
      if (_live == null) {
        _start();
      } else {
        _live?.cancel();
        _live = null;
      }
    });
  }

  _Player _newPlayer() {
    final id = _nextId++;

    return (
      id: id,
      name: _names[id % _names.length],
      score: 10 + _random.nextInt(90),
    );
  }

  void _reset() {
    setState(() {
      _nextId = 0;
      _byScore = true;
      _players = [for (var i = 0; i < _initialCount; i++) _newPlayer()];
    });
  }

  void _score(_Player player) {
    setState(() {
      final index = _players.indexOf(player);
      _players[index] = (
        id: player.id,
        name: player.name,
        score: player.score + 5 + _random.nextInt(25),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final sorted = [..._players]
      ..sort((a, b) {
        return _byScore ? b.score - a.score : a.name.compareTo(b.name);
      });

    return DemoScaffold(
      title: 'Live leaderboard',
      hint:
          'Scores change on their own. Tap a row to raise its score, '
          'long-press to remove it.',
      onReset: _reset,
      actions: [
        IconButton(
          tooltip: _live == null ? 'Play' : 'Pause',
          icon: Icon(_live == null ? Icons.play_arrow : Icons.pause),
          onPressed: _toggleLive,
        ),
        IconButton(
          tooltip: _byScore ? 'Sort by name' : 'Sort by score',
          icon: Icon(_byScore ? Icons.sort_by_alpha : Icons.leaderboard),
          onPressed: () => setState(() => _byScore = !_byScore),
        ),
        IconButton(
          tooltip: 'Add',
          icon: const Icon(Icons.add),
          onPressed: () => setState(() => _players.add(_newPlayer())),
        ),
      ],
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: MotionPresence(
          builder: (context, children) {
            return Column(spacing: 8, children: children);
          },
          children: [
            for (final player in sorted)
              Motion(
                key: ValueKey(player.id),
                child: Card(
                  margin: EdgeInsets.zero,
                  child: ListTile(
                    leading: CircleAvatar(
                      backgroundColor: DemoTile.colorOf(player.id),
                      child: Text(player.name[0]),
                    ),
                    title: Text(player.name),
                    trailing: TweenAnimationBuilder<double>(
                      tween: Tween(end: player.score.toDouble()),
                      duration: const Duration(milliseconds: 400),
                      builder: (context, score, _) => Text(
                        '${score.round()}',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ),
                    onTap: () => _score(player),
                    onLongPress: () {
                      setState(() => _players.remove(player));
                    },
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
