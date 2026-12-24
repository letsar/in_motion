import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in_motion/in_motion.dart';

class _Item {
  const _Item(this.id);

  final String id;
}

void main() {
  test('it finds the index of a key by its value', () {
    const items = [_Item('a'), _Item('b')];
    final byId = Motion.indexIn(items.map((item) => item.id));
    expect(byId(const ValueKey('b')), 1);
    expect(byId(const ValueKey<Object>('a')), 0);
    expect(byId(const ValueKey('c')), isNull);
    expect(byId(GlobalKey()), isNull);
    expect(byId(UniqueKey()), isNull);
    expect(Motion.indexIn(items)(ObjectKey(items[1])), 1);
  });

  // The first of these also checks that the very first motion of an app, in its
  // second frame, starts from where the first one left things: keep it the
  // first test of this file to pump a widget.
  for (final separated in [false, true]) {
    testWidgets('the items of a lazy list travel (separated: $separated)', (
      tester,
    ) async {
      var ids = [0, 1, 2];
      late StateSetter update;

      Widget item(int id) {
        return Padding(
          key: ValueKey(id),
          padding: EdgeInsets.zero,
          child: Motion(child: SizedBox(key: ValueKey('box $id'), height: 50)),
        );
      }

      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: StatefulBuilder(
            builder: (context, setState) {
              update = setState;

              return separated
                  ? ListView.separated(
                      itemCount: ids.length,
                      findItemIndexCallback: Motion.indexIn(ids),
                      separatorBuilder: (_, _) => const SizedBox(height: 10),
                      itemBuilder: (_, index) => item(ids[index]),
                    )
                  : ListView.builder(
                      itemCount: ids.length,
                      findChildIndexCallback: Motion.indexIn(ids),
                      itemBuilder: (_, index) => item(ids[index]),
                    );
            },
          ),
        ),
      );

      double top(int id) =>
          tester.getTopLeft(find.byKey(ValueKey('box $id'))).dy;
      final before = top(2);
      update(() => ids = [2, 0, 1]);
      await tester.pump();
      expect(top(2), before);
      await tester.pump(const Duration(milliseconds: 80));
      expect(top(2), inExclusiveRange(0, before));
      await tester.pumpAndSettle();
      expect(top(2), 0);
    });
  }
}
