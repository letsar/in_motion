// Measures what Motion costs on frames where nothing it wraps moves.
//
// Run with: flutter test benchmark/idle_motions_benchmark.dart
//
// The numbers come from a debug build on the test binding: only compare them
// with one another.
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in_motion/in_motion.dart';

const int _items = 1000;
const int _frames = 200;
const int _rounds = 9;

/// What is around each box.
enum _Wrapper {
  none('plain'),

  /// A layer per item, as a motion has: what no optimization can go below.
  layer('a layer each'),
  motion('Motion'),

  /// With a tag, each motion also takes part in the tags of its scope.
  tagged('tagged Motion'),

  /// In a route, as in an app: the tags use the scope of the app.
  taggedInRoute('tagged Motion in a route');

  const _Wrapper(this.label);

  final String label;
}

class _Item extends StatelessWidget {
  const _Item(this.index, {required this.wrapper});

  final int index;
  final _Wrapper wrapper;

  @override
  Widget build(BuildContext context) {
    const box = SizedBox(
      width: 20,
      height: 20,
      child: ColoredBox(color: Color(0xFF2196F3)),
    );

    return switch (wrapper) {
      _Wrapper.none => box,
      _Wrapper.layer => const RepaintBoundary(child: box),
      _Wrapper.motion => const Motion(child: box),
      _ => Motion(tag: 'item-$index', child: box),
    };
  }
}

/// A deep-ish page with [_items] boxes, and a spinner that repaints on every
/// frame so that frames keep being produced.
class _Page extends StatelessWidget {
  const _Page({required this.wrapper, required this.lazy});

  final _Wrapper wrapper;
  final bool lazy;

  @override
  Widget build(BuildContext context) {
    Widget content = lazy
        ? ListView.builder(
            itemCount: _items,
            itemExtent: 20,
            itemBuilder: (context, index) {
              return _Item(index, wrapper: wrapper);
            },
          )
        : SingleChildScrollView(
            child: Wrap(
              children: [
                for (var index = 0; index < _items; index++)
                  _Item(index, wrapper: wrapper),
              ],
            ),
          );

    // Some depth, as a real page has.
    for (var depth = 0; depth < 30; depth++) {
      content = Padding(padding: EdgeInsets.zero, child: content);
    }

    final page = Stack(
      children: [
        Positioned.fill(child: content),
        const Positioned(right: 0, bottom: 0, child: _Spinner()),
      ],
    );

    return Directionality(
      textDirection: TextDirection.ltr,
      child: wrapper == _Wrapper.taggedInRoute
          ? MediaQuery(
              data: const MediaQueryData(size: Size(800, 600)),
              child: Navigator(
                onGenerateRoute: (settings) => PageRouteBuilder<void>(
                  pageBuilder: (context, animation, secondaryAnimation) => page,
                ),
              ),
            )
          : MotionScope(child: page),
    );
  }
}

class _Spinner extends StatefulWidget {
  const _Spinner();

  @override
  State<_Spinner> createState() => _SpinnerState();
}

class _SpinnerState extends State<_Spinner>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 1),
  )..repeat();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: RotationTransition(
        turns: _controller,
        child: const SizedBox.square(
          dimension: 20,
          child: ColoredBox(color: Color(0xFFFF5722)),
        ),
      ),
    );
  }
}

Future<double> _microsecondsPerFrame(
  WidgetTester tester, {
  required _Wrapper wrapper,
  required bool lazy,
}) async {
  await tester.pumpWidget(_Page(wrapper: wrapper, lazy: lazy));

  for (var warmUp = 0; warmUp < 50; warmUp++) {
    await tester.pump(const Duration(milliseconds: 16));
  }

  final watch = Stopwatch()..start();

  for (var frame = 0; frame < _frames; frame++) {
    await tester.pump(const Duration(milliseconds: 16));
  }

  watch.stop();
  await tester.pumpWidget(const SizedBox());

  return watch.elapsedMicroseconds / _frames;
}

void main() {
  for (final lazy in [false, true]) {
    final name = lazy
        ? 'a lazy list (about 30 built)'
        : 'a wrap ($_items built)';

    testWidgets('idle motions in $name', (tester) async {
      final times = {
        for (final wrapper in _Wrapper.values) wrapper: <double>[],
      };

      // Taken in turns, for none to pay for the compilation of the others. The
      // first rounds are left out.
      for (var round = 0; round < _rounds; round++) {
        for (final MapEntry(key: wrapper, value: rounds) in times.entries) {
          final time = await _microsecondsPerFrame(
            tester,
            wrapper: wrapper,
            lazy: lazy,
          );

          if (round >= 2) {
            rounds.add(time);
          }
        }
      }

      for (final MapEntry(key: wrapper, value: rounds) in times.entries) {
        rounds.sort();
        final median = rounds[rounds.length ~/ 2].toStringAsFixed(0);
        debugPrint('BENCH $name, ${wrapper.label}: $median µs/frame');
      }
    });
  }
}
