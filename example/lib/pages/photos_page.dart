import 'package:in_motion/in_motion.dart';
import 'package:material_ui/material_ui.dart';

import '../widgets/color_mix.dart';
import '../widgets/demo_scaffold.dart';

/// Photos that open full screen, turn like pages, and are pulled down to go
/// back to their place in the grid.
class PhotosPage extends StatelessWidget {
  const PhotosPage({super.key});

  static const int _count = 24;

  void _open(BuildContext context, int id) {
    Navigator.of(context).push(
      PageRouteBuilder<void>(
        pageBuilder: (context, _, _) => _Viewer(initial: id),
        // The page only fades: the photo travels on its own above it.
        transitionsBuilder: (context, animation, _, child) =>
            FadeTransition(opacity: animation, child: child),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return DemoScaffold(
      title: 'Photos',
      hint: 'Tap a photo, swipe to the next ones, then pull one down.',
      onReset: () => Navigator.of(context).popUntil((route) => route.isFirst),
      body: GridView.builder(
        padding: const EdgeInsets.all(4),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 3,
          mainAxisSpacing: 4,
          crossAxisSpacing: 4,
        ),
        itemCount: _count,
        itemBuilder: (context, id) => GestureDetector(
          onTap: () => _open(context, id),
          child: Motion(
            tag: 'photo-$id',
            borderRadius: BorderRadius.circular(8),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: _Photo(id: id),
            ),
          ),
        ),
      ),
    );
  }
}

class _Viewer extends StatefulWidget {
  const _Viewer({required this.initial});

  final int initial;

  @override
  State<_Viewer> createState() => _ViewerState();
}

class _ViewerState extends State<_Viewer> {
  late final PageController _controller = PageController(
    initialPage: widget.initial,
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        foregroundColor: Colors.white,
      ),
      extendBodyBehindAppBar: true,
      body: PageView.builder(
        controller: _controller,
        itemCount: PhotosPage._count,
        itemBuilder: (context, id) => Center(
          child: AspectRatio(
            aspectRatio: 3 / 4,
            child: Motion(
              tag: 'photo-$id',
              child: MotionDismissHandle(child: _Photo(id: id)),
            ),
          ),
        ),
      ),
    );
  }
}

/// A landscape painted in the colours of [id].
class _Photo extends StatelessWidget {
  const _Photo({required this.id});

  final int id;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _LandscapePainter(id),
      child: const SizedBox.expand(),
    );
  }
}

class _LandscapePainter extends CustomPainter {
  const _LandscapePainter(this.id);

  final int id;

  @override
  void paint(Canvas canvas, Size size) {
    final color = DemoTile.colorOf(id);
    final sky = Offset.zero & size;
    canvas
      ..save()
      ..clipRect(sky)
      ..drawRect(
        sky,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              color.mix(Colors.black, 0.3),
              color.mix(Colors.white, 0.6),
            ],
          ).createShader(sky),
      )
      ..drawCircle(
        Offset(size.width * (0.25 + (id % 4) * 0.17), size.height * 0.4),
        size.width * 0.1,
        Paint()..color = Colors.white.withValues(alpha: 0.9),
      );

    for (final (index, height) in const [0.55, 0.68, 0.8].indexed) {
      final top = size.height * height;
      final swell = size.height * 0.1 * ((id + index).isEven ? 1 : -1);
      canvas.drawPath(
        Path()
          ..moveTo(0, top)
          ..cubicTo(
            size.width * 0.3,
            top - swell,
            size.width * 0.7,
            top + swell,
            size.width,
            top,
          )
          ..lineTo(size.width, size.height)
          ..lineTo(0, size.height)
          ..close(),
        Paint()..color = color.mix(Colors.black, 0.35 + index * 0.18),
      );
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(_LandscapePainter oldDelegate) => oldDelegate.id != id;
}
