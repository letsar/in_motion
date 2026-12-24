import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in_motion/in_motion.dart';

import 'support/found.dart';

const _linear = MotionSpec.curve(
  duration: Duration(milliseconds: 200),
  curve: Curves.linear,
);

/// The value of the diagnostics property [name] of the render object of
/// [finder].
Object? _property(WidgetTester tester, Finder finder, String name) {
  // A motion with a placeholder is laid out beside it, in a stack: its own
  // render object is below.
  RenderMotion? motion;
  void visit(RenderObject render) {
    if (motion != null) {
      return;
    }

    if (render is RenderMotion) {
      motion = render;
      return;
    }

    render.visitChildren(visit);
  }

  visit(tester.renderObject(finder));

  return found(motion)
      .toDiagnosticsNode()
      .getProperties()
      .firstWhere((property) => property.name == name)
      .value;
}

Widget _scene({required bool second}) {
  Widget holder(String key) {
    return Motion(
      key: ValueKey(key),
      tag: 'element',
      placeholderBuilder: (context, size, child) => const SizedBox(),
      child: const SizedBox(width: 50, height: 50),
    );
  }

  return Directionality(
    textDirection: TextDirection.ltr,
    child: MotionScope(
      child: MotionDefaults(
        spec: _linear,
        child: Stack(
          children: [
            Align(alignment: Alignment.topLeft, child: holder('first')),
            if (second)
              Align(alignment: Alignment.bottomRight, child: holder('second')),
          ],
        ),
      ),
    ),
  );
}

void main() {
  testWidgets('a motion shows its state in its diagnostics', (tester) async {
    final first = find.byKey(const ValueKey('first'));
    final second = find.byKey(const ValueKey('second'));
    await tester.pumpWidget(_scene(second: false));

    expect(_property(tester, first, 'moving'), isFalse);
    expect(_property(tester, first, 'suppressed'), isFalse);
    expect(_property(tester, first, 'tag'), 'element');

    await tester.pumpWidget(_scene(second: true));
    await tester.pump(const Duration(milliseconds: 100));

    expect(_property(tester, first, 'suppressed'), isTrue);
    expect(_property(tester, first, 'placeholder'), isTrue);
    expect(_property(tester, second, 'moving'), isTrue);
    expect(_property(tester, second, 'shown'), '_Flight');

    await tester.pumpAndSettle();

    expect(_property(tester, second, 'moving'), isFalse);
    expect(_property(tester, second, 'placeholder'), isFalse);
  });

  testWidgets('a scope shows its tags in its diagnostics', (tester) async {
    await tester.pumpWidget(_scene(second: false));
    final scope = tester.allRenderObjects.firstWhere((render) {
      return render.toStringShort().startsWith('RenderMotionScope');
    });
    final properties = scope.toDiagnosticsNode().getProperties();

    expect(properties.firstWhere((property) => property.name == 'tags').value, [
      'element',
    ]);
    expect(
      properties.firstWhere((property) => property.name == 'implicit').value,
      isFalse,
    );
    expect(
      properties.firstWhere((property) => property.name == 'implicit').level,
      isNot(DiagnosticLevel.error),
    );
  });
}
