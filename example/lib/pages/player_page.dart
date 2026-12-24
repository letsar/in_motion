import 'package:in_motion/in_motion.dart';
import 'package:material_ui/material_ui.dart';

import '../widgets/demo_scaffold.dart';

typedef _Track = ({String title, String artist, int color});

const List<_Track> _tracks = [
  (title: 'Slow Orbit', artist: 'The Perihelions', color: 4),
  (title: 'Paper Lanterns', artist: 'Mira Vale', color: 14),
  (title: 'Low Tide', artist: 'Harbour Kids', color: 8),
  (title: 'Second Sunrise', artist: 'Ocher', color: 12),
  (title: 'Velvet Static', artist: 'Night Bus', color: 2),
  (title: 'Fern', artist: 'Mira Vale', color: 9),
  (title: 'Long Way Round', artist: 'Coastal Drive', color: 0),
  (title: 'Glasshouse', artist: 'The Perihelions', color: 7),
];

/// What plays, shared by the mini player and the full screen one.
class _Player extends ChangeNotifier {
  int _index = 0;
  bool _playing = true;

  _Track get track => _tracks[_index];
  int get index => _index;
  bool get playing => _playing;

  /// Whether the track has just changed. The title is another one then: it
  /// takes its new size at once, and only travels between the two players.
  bool get changes => _changes;
  bool _changes = false;

  void play(int index) {
    _index = index % _tracks.length;
    _playing = true;
    _changes = true;
    notifyListeners();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (hasListeners) {
        _changes = false;
        notifyListeners();
      }
    });
  }

  void toggle() {
    _playing = !_playing;
    notifyListeners();
  }
}

/// A mini player that opens full screen, and closes when its cover is pulled
/// down. The cover also shrinks when the music pauses: only its padding
/// changes.
class PlayerPage extends StatefulWidget {
  const PlayerPage({super.key});

  @override
  State<PlayerPage> createState() => _PlayerPageState();
}

class _PlayerPageState extends State<PlayerPage> {
  final _Player _player = _Player();

  @override
  void dispose() {
    _player.dispose();
    super.dispose();
  }

  void _open() {
    Navigator.of(context).push(
      PageRouteBuilder<void>(
        transitionDuration: const Duration(milliseconds: 400),
        reverseTransitionDuration: const Duration(milliseconds: 350),
        pageBuilder: (context, _, _) => _FullPlayer(player: _player),
        transitionsBuilder: (context, animation, _, child) =>
            FadeTransition(opacity: animation, child: child),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return DemoScaffold(
      title: 'Music player',
      hint: 'Tap the bar at the bottom, then pull the cover down.',
      onReset: () => _player.play(0),
      body: ListenableBuilder(
        listenable: _player,
        builder: (context, _) => Column(
          children: [
            Expanded(
              child: ListView.builder(
                itemCount: _tracks.length,
                itemBuilder: (context, index) => ListTile(
                  leading: SizedBox.square(
                    dimension: 44,
                    child: _Cover(track: _tracks[index], radius: 8),
                  ),
                  title: Text(_tracks[index].title),
                  subtitle: Text(_tracks[index].artist),
                  selected: index == _player.index,
                  onTap: () => _player.play(index),
                ),
              ),
            ),
            _MiniPlayer(player: _player, onTap: _open),
          ],
        ),
      ),
    );
  }
}

class _MiniPlayer extends StatelessWidget {
  const _MiniPlayer({required this.player, required this.onTap});

  final _Player player;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final track = player.track;

    return Material(
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      child: InkWell(
        onTap: onTap,
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Row(
              children: [
                SizedBox.square(
                  dimension: 52,
                  child: Motion(
                    tag: 'player cover',
                    borderRadius: BorderRadius.circular(10),
                    child: _Cover(track: track, radius: 10),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Motion(
                      tag: 'player title',
                      transitionOnUserGestures: true,
                      enabled: !player.changes,
                      child: Text(
                        track.title,
                        maxLines: 1,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ),
                  ),
                ),
                _PlayButton(player: player, size: 32),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A text that fades into the next one, and has the size of the last.
class _FadingText extends StatelessWidget {
  const _FadingText(this.text, {this.style});

  final String text;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 300),
      layoutBuilder: (current, previous) {
        return Stack(
          alignment: Alignment.center,
          clipBehavior: Clip.none,
          children: [
            for (final child in previous)
              Positioned.fill(
                child: OverflowBox(maxWidth: double.infinity, child: child),
              ),
            ?current,
          ],
        );
      },
      child: Text(text, key: ValueKey(text), maxLines: 1, style: style),
    );
  }
}

class _FullPlayer extends StatelessWidget {
  const _FullPlayer({required this.player});

  final _Player player;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: player,
      builder: (context, _) {
        final track = player.track;
        final color = DemoTile.colorOf(track.color);

        return Theme(
          data: ThemeData.dark(),
          child: Scaffold(
            body: AnimatedContainer(
              duration: const Duration(milliseconds: 400),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Color.lerp(color, Colors.black, 0.35)!,
                    Colors.black,
                  ],
                ),
              ),
              child: SafeArea(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    children: [
                      Align(
                        alignment: Alignment.centerLeft,
                        child: IconButton(
                          tooltip: 'Close',
                          icon: const Icon(Icons.keyboard_arrow_down),
                          onPressed: () => Navigator.of(context).pop(),
                        ),
                      ),
                      Expanded(
                        child: Center(
                          child: AspectRatio(
                            aspectRatio: 1,
                            child: Padding(
                              padding: EdgeInsets.all(player.playing ? 0 : 36),
                              child: Motion(
                                tag: 'player cover',
                                spec: const MotionSpec.route(
                                  otherwise: MotionSpec.spring(bounce: 0.3),
                                ),
                                borderRadius: BorderRadius.circular(20),
                                child: MotionDismissHandle(
                                  child: _Cover(track: track, radius: 20),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 24),
                      Motion(
                        tag: 'player title',
                        transitionOnUserGestures: true,
                        enabled: !player.changes,
                        child: _FadingText(
                          track.title,
                          style: Theme.of(context).textTheme.headlineMedium
                              ?.copyWith(color: Colors.white),
                        ),
                      ),
                      const SizedBox(height: 4),
                      _FadingText(track.artist),
                      const SizedBox(height: 16),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          IconButton(
                            tooltip: 'Previous',
                            iconSize: 40,
                            icon: const Icon(Icons.skip_previous),
                            onPressed: () => player.play(player.index - 1),
                          ),
                          _PlayButton(player: player, size: 72),
                          IconButton(
                            tooltip: 'Next',
                            iconSize: 40,
                            icon: const Icon(Icons.skip_next),
                            onPressed: () => player.play(player.index + 1),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _PlayButton extends StatelessWidget {
  const _PlayButton({required this.player, required this.size});

  final _Player player;
  final double size;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: player.playing ? 'Pause' : 'Play',
      iconSize: size,
      icon: Icon(player.playing ? Icons.pause : Icons.play_arrow),
      onPressed: player.toggle,
    );
  }
}

class _Cover extends StatelessWidget {
  const _Cover({required this.track, required this.radius});

  final _Track track;
  final double radius;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 300),
        child: CustomPaint(
          key: ValueKey(track.color),
          painter: _CoverPainter(track.color),
          child: const SizedBox.expand(),
        ),
      ),
    );
  }
}

/// Rings around a sun, in the colours of the track.
class _CoverPainter extends CustomPainter {
  const _CoverPainter(this.color);

  final int color;

  @override
  void paint(Canvas canvas, Size size) {
    final base = DemoTile.colorOf(color);
    final other = DemoTile.colorOf(color + 3);
    final area = Offset.zero & size;
    final center = Offset(size.width * 0.68, size.height * 0.36);
    canvas
      ..save()
      ..clipRect(area)
      ..drawRect(
        area,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [base, Color.lerp(other, Colors.black, 0.3)!],
          ).createShader(area),
      );

    for (var ring = 6; ring > 0; ring--) {
      canvas.drawCircle(
        center,
        size.width * 0.13 * ring,
        Paint()..color = Colors.white.withValues(alpha: 0.1),
      );
    }

    canvas
      ..drawCircle(center, size.width * 0.1, Paint()..color = Colors.white)
      ..restore();
  }

  @override
  bool shouldRepaint(_CoverPainter oldDelegate) => oldDelegate.color != color;
}
