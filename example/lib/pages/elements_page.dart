import 'dart:math' as math;

import 'package:in_motion/in_motion.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../widgets/color_mix.dart';
import '../widgets/demo_scaffold.dart';

enum _Family {
  alkali('Alkali metals', Color(0xFFFF5A5F)),
  alkaline('Alkaline earth metals', Color(0xFFFF9F45)),
  transition('Transition metals', Color(0xFF4C7DFF)),
  post('Post-transition metals', Color(0xFF1FB8A0)),
  metalloid('Metalloids', Color(0xFF8BCB4A)),
  nonmetal('Reactive nonmetals', Color(0xFF22B8E0)),
  noble('Noble gases', Color(0xFFA45BFF)),
  lanthanide('Lanthanides', Color(0xFFF0509A)),
  actinide('Actinides', Color(0xFFC98352)),
  unknown('Unknown properties', Color(0xFF7E8CA6));

  const _Family(this.label, this.color);

  final String label;
  final Color color;

  static _Family of(int number) {
    return switch (number) {
      1 || 6 || 7 || 8 || 9 || 15 || 16 || 17 || 34 || 35 || 53 => nonmetal,
      2 || 10 || 18 || 36 || 54 || 86 => noble,
      3 || 11 || 19 || 37 || 55 || 87 => alkali,
      4 || 12 || 20 || 38 || 56 || 88 => alkaline,
      5 || 14 || 32 || 33 || 51 || 52 => metalloid,
      13 || 31 || 49 || 50 || 81 || 82 || 83 || 84 || 85 => post,
      >= 57 && <= 71 => lanthanide,
      >= 89 && <= 103 => actinide,
      >= 109 => unknown,
      _ => transition,
    };
  }
}

typedef _Element = ({int number, String symbol, String name, _Family family});

const String _names =
    'H Hydrogen,He Helium,Li Lithium,Be Beryllium,B Boron,C Carbon,N Nitrogen,'
    'O Oxygen,F Fluorine,Ne Neon,Na Sodium,Mg Magnesium,Al Aluminium,'
    'Si Silicon,P Phosphorus,S Sulfur,Cl Chlorine,Ar Argon,K Potassium,'
    'Ca Calcium,Sc Scandium,Ti Titanium,V Vanadium,Cr Chromium,Mn Manganese,'
    'Fe Iron,Co Cobalt,Ni Nickel,Cu Copper,Zn Zinc,Ga Gallium,Ge Germanium,'
    'As Arsenic,Se Selenium,Br Bromine,Kr Krypton,Rb Rubidium,Sr Strontium,'
    'Y Yttrium,Zr Zirconium,Nb Niobium,Mo Molybdenum,Tc Technetium,'
    'Ru Ruthenium,Rh Rhodium,Pd Palladium,Ag Silver,Cd Cadmium,In Indium,'
    'Sn Tin,Sb Antimony,Te Tellurium,I Iodine,Xe Xenon,Cs Caesium,Ba Barium,'
    'La Lanthanum,Ce Cerium,Pr Praseodymium,Nd Neodymium,Pm Promethium,'
    'Sm Samarium,Eu Europium,Gd Gadolinium,Tb Terbium,Dy Dysprosium,'
    'Ho Holmium,Er Erbium,Tm Thulium,Yb Ytterbium,Lu Lutetium,Hf Hafnium,'
    'Ta Tantalum,W Tungsten,Re Rhenium,Os Osmium,Ir Iridium,Pt Platinum,'
    'Au Gold,Hg Mercury,Tl Thallium,Pb Lead,Bi Bismuth,Po Polonium,'
    'At Astatine,Rn Radon,Fr Francium,Ra Radium,Ac Actinium,Th Thorium,'
    'Pa Protactinium,U Uranium,Np Neptunium,Pu Plutonium,Am Americium,'
    'Cm Curium,Bk Berkelium,Cf Californium,Es Einsteinium,Fm Fermium,'
    'Md Mendelevium,No Nobelium,Lr Lawrencium,Rf Rutherfordium,Db Dubnium,'
    'Sg Seaborgium,Bh Bohrium,Hs Hassium,Mt Meitnerium,Ds Darmstadtium,'
    'Rg Roentgenium,Cn Copernicium,Nh Nihonium,Fl Flerovium,Mc Moscovium,'
    'Lv Livermorium,Ts Tennessine,Og Oganesson';

final List<_Element> _elements = [
  for (final (index, entry) in _names.split(',').indexed)
    (
      number: index + 1,
      symbol: entry.split(' ').first,
      name: entry.split(' ').last,
      family: _Family.of(index + 1),
    ),
];

/// The standard atomic weights, abridged; the mass number of the most stable
/// isotope known, in brackets, for the elements that have none.
const String _masses =
    '1.008,4.003,6.94,9.012,10.81,12.011,14.007,15.999,18.998,20.180,22.990,'
    '24.305,26.982,28.085,30.974,32.06,35.45,39.95,39.098,40.078,44.956,47.867,'
    '50.942,51.996,54.938,55.845,58.933,58.693,63.546,65.38,69.723,72.630,'
    '74.922,78.971,79.904,83.798,85.468,87.62,88.906,91.224,92.906,95.95,[97],'
    '101.07,102.91,106.42,107.87,112.41,114.82,118.71,121.76,127.60,126.90,'
    '131.29,132.91,137.33,138.91,140.12,140.91,144.24,[145],150.36,151.96,'
    '157.25,158.93,162.50,164.93,167.26,168.93,173.05,174.97,178.49,180.95,'
    '183.84,186.21,190.23,192.22,195.08,196.97,200.59,204.38,207.2,208.98,'
    '[209],[210],[222],[223],[226],[227],232.04,231.04,238.03,[237],[244],'
    '[243],[247],[247],[251],[252],[257],[258],[259],[262],[267],[268],[269],'
    '[270],[269],[278],[281],[282],[285],[286],[289],[290],[293],[294],[294]';

final List<String> _massOf = _masses.split(',');

/// The number of the last element of each period.
const List<int> _periodEnds = [2, 10, 18, 36, 54, 86, 118];

/// The period of the element [number], from 0.
int _periodOf(int number) => _periodEnds.indexWhere((end) => number <= end);

/// The number of electrons in each shell of the element [number].
List<int> _shellsOf(int number) {
  // The subshells in the order they fill up: their shell and what they hold.
  const subshells = [
    ...[(1, 2), (2, 2), (2, 6), (3, 2), (3, 6), (4, 2), (3, 10), (4, 6)],
    ...[(5, 2), (4, 10), (5, 6), (6, 2), (4, 14), (5, 10), (6, 6), (7, 2)],
    ...[(5, 14), (6, 10), (7, 6)],
  ];
  final shells = List.filled(7, 0);
  var left = number;

  for (final (shell, capacity) in subshells) {
    final count = math.min(left, capacity);
    shells[shell - 1] += count;
    left -= count;
  }

  // Those that do not follow the rule: electrons go from a shell to another.
  final (from, to, count) = switch (number) {
    24 || 29 => (4, 3, 1),
    41 || 42 || 44 || 45 || 47 => (5, 4, 1),
    46 => (5, 4, 2),
    57 || 58 || 64 => (4, 5, 1),
    78 || 79 => (6, 5, 1),
    89 || 91 || 92 || 93 || 96 => (5, 6, 1),
    90 => (5, 6, 2),
    103 => (6, 7, 1),
    _ => (1, 1, 0),
  };
  shells[from - 1] -= count;
  shells[to - 1] += count;

  return shells.sublist(0, shells.lastIndexWhere((count) => count > 0) + 1);
}

enum _Order {
  table('Table'),
  rings('Rings'),
  family('Families'),
  name('A–Z');

  const _Order(this.label);

  final String label;
}

/// The 118 elements, arranged in several ways, each of which opens into a card
/// with its atom.
class ElementsPage extends StatefulWidget {
  const ElementsPage({super.key});

  @override
  State<ElementsPage> createState() => _ElementsPageState();
}

class _ElementsPageState extends State<ElementsPage> {
  static final ThemeData _theme = ThemeData(
    colorScheme: ColorScheme.fromSeed(
      seedColor: const Color(0xFF5B7CFA),
      brightness: Brightness.dark,
    ),
    scaffoldBackgroundColor: const Color(0xFF0A0D18),
    appBarTheme: const AppBarTheme(
      backgroundColor: Color(0xFF0A0D18),
      scrolledUnderElevation: 0,
    ),
  );

  _Order _order = _Order.table;

  /// The only family that is lit, if any.
  _Family? _family;
  _Element? _open;

  /// Whether the last thing asked for was another arrangement: elements take
  /// their time then, one after the other. A card goes back at once.
  bool _rearranges = false;

  /// The element whose card stays, or null once they all go back.
  final ValueNotifier<_Element?> _current = ValueNotifier(null);

  /// Whether the last card was replaced by the one of a neighbour: it fades
  /// away where it is then, instead of going back below the new one.
  bool _steps = false;

  @override
  void dispose() {
    _current.dispose();
    super.dispose();
  }

  void _show(_Element? element, {bool steps = false}) {
    _current.value = element;
    setState(() {
      _rearranges = false;
      _steps = steps;
      _open = element;
    });
  }

  void _step(int by) {
    final open = _open;

    if (open != null) {
      _show(_elements[(open.number - 1 + by) % _elements.length], steps: true);
    }
  }

  /// The transition of a card: it comes in at once, and fades away.
  static Widget _fadeOut(
    BuildContext context,
    Animation<double> animation,
    Widget child,
  ) {
    return AnimatedBuilder(
      animation: animation,
      child: child,
      builder: (context, child) => Opacity(
        opacity: animation.status == AnimationStatus.reverse
            ? animation.value
            : 1,
        child: child,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final open = _open;

    return Theme(
      data: _theme,
      child: DemoScaffold(
        title: 'Elements',
        hint: 'Arrange the elements, light a family, or tap one to open it.',
        onReset: () => setState(() {
          _rearranges = true;
          _order = _Order.table;
          _family = null;
          _open = null;
          _current.value = null;
          _steps = false;
        }),
        body: Stack(
          fit: StackFit.expand,
          children: [
            SafeArea(
              top: false,
              child: Column(
                children: [
                  const SizedBox(height: 12),
                  SegmentedButton<_Order>(
                    showSelectedIcon: false,
                    segments: [
                      for (final order in _Order.values)
                        ButtonSegment(value: order, label: Text(order.label)),
                    ],
                    selected: {_order},
                    onSelectionChanged: (orders) {
                      setState(() {
                        _rearranges = true;
                        _steps = false;
                        _order = orders.single;
                      });
                    },
                  ),
                  Expanded(
                    child: _Arrangement(
                      order: _order,
                      lit: _family,
                      staggered: _rearranges,
                      travels: !_steps,
                      onTap: _show,
                    ),
                  ),
                  _Legend(
                    selected: _family,
                    onSelected: (family) {
                      setState(() {
                        _family = _family == family ? null : family;
                      });
                    },
                  ),
                ],
              ),
            ),
            IgnorePointer(
              ignoring: open == null,
              child: GestureDetector(
                onTap: () => _show(null),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 300),
                  color: Colors.black.withValues(alpha: open == null ? 0 : 0.7),
                ),
              ),
            ),
            // Keeps the card while its element goes back to the table: what it
            // shows fades into the tile on the way.
            MotionPresence.single(
              duration: const Duration(milliseconds: 400),
              transitionBuilder: (context, animation, child) =>
                  FadeTransition(opacity: animation, child: child),
              child: open == null
                  ? null
                  : Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          spacing: 16,
                          children: [
                            Flexible(
                              child: ConstrainedBox(
                                constraints: const BoxConstraints(
                                  maxWidth: 330,
                                  maxHeight: 500,
                                ),
                                child: MotionPresence.single(
                                  duration: const Duration(milliseconds: 400),
                                  transitionBuilder: _fadeOut,
                                  child: GestureDetector(
                                    key: ValueKey(open),
                                    onTap: () => _show(null),
                                    child: _TravellingCard(
                                      element: open,
                                      current: _current,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              spacing: 24,
                              children: [
                                IconButton.filledTonal(
                                  tooltip: 'Previous element',
                                  icon: const Icon(Icons.arrow_back),
                                  onPressed: () => _step(-1),
                                ),
                                IconButton.filledTonal(
                                  tooltip: 'Next element',
                                  icon: const Icon(Icons.arrow_forward),
                                  onPressed: () => _step(1),
                                ),
                              ],
                            ),
                          ],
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

/// The families, to light one of them.
class _Legend extends StatelessWidget {
  const _Legend({required this.selected, required this.onSelected});

  final _Family? selected;
  final ValueChanged<_Family> onSelected;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 56,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: _Family.values.length,
        separatorBuilder: (context, _) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final family = _Family.values[index];

          return Center(
            child: ChoiceChip(
              showCheckmark: false,
              avatar: CircleAvatar(backgroundColor: family.color, radius: 6),
              label: Text(family.label),
              selected: family == selected,
              onSelected: (_) => onSelected(family),
            ),
          );
        },
      ),
    );
  }
}

/// Works out where each element goes. They find their way there on their own.
class _Arrangement extends StatelessWidget {
  const _Arrangement({
    required this.order,
    required this.lit,
    required this.staggered,
    required this.travels,
    required this.onTap,
  });

  static const EdgeInsets _padding = EdgeInsets.fromLTRB(12, 12, 12, 4);
  static const double _labelHeight = 22;

  final _Order order;
  final _Family? lit;

  /// Whether the first elements lead the way.
  final bool staggered;

  /// Whether elements go back to their place from a card.
  final bool travels;
  final ValueChanged<_Element> onTap;

  /// The cell of [number] in the table: its group, then its period. The
  /// lanthanides and the actinides are set apart, after a gap.
  static (int, double) _cellOf(int number) {
    if (number >= 57 && number <= 71) {
      return (number - 57 + 2, 7.3);
    }

    if (number >= 89 && number <= 103) {
      return (number - 89 + 2, 8.3);
    }

    final period = _periodOf(number);
    final first = period == 0 ? 1 : _periodEnds[period - 1] + 1;
    final fromStart = number - first;
    final starts = period == 0 ? 1 : 2;

    return (
      fromStart < starts ? fromStart : 17 - (_periodEnds[period] - number),
      period.toDouble(),
    );
  }

  /// How many rows the families take, each on its own, in [columns].
  static int _familyRows(int columns) {
    final counts = <_Family, int>{};

    for (final element in _elements) {
      counts.update(element.family, (count) => count + 1, ifAbsent: () => 1);
    }

    return counts.values.fold(
      0,
      (rows, count) => rows + (count / columns).ceil(),
    );
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final area = _padding.deflateSize(constraints.biggest);
        final width = area.width;
        final places = <_Element, Rect>{};
        final labels = <_Family, double>{};
        var height = 0.0;

        void place(_Element element, Rect cell) {
          places[element] = cell.deflate(1.5);
          height = math.max(height, cell.bottom);
        }

        void flow(Iterable<_Element> elements, double top, Size cell) {
          final columns = (width / cell.width).round();

          for (final (index, element) in elements.indexed) {
            place(
              element,
              Offset(
                    index % columns * cell.width,
                    top + index ~/ columns * cell.height,
                  ) &
                  cell,
            );
          }
        }

        switch (order) {
          case _Order.table:
            // On its side when there is more room that way.
            final upright = area.height > width;
            const groups = 18;
            const periods = 9.3;
            final cell = upright
                ? Size(width / periods, area.height / groups)
                : Size(
                    width / groups,
                    (area.height / periods).clamp(
                      width / groups * 0.75,
                      width / groups * 1.2,
                    ),
                  );

            for (final element in _elements) {
              final (group, period) = _cellOf(element.number);
              place(
                element,
                (upright
                        ? Offset(period * cell.width, group * cell.height)
                        : Offset(group * cell.width, period * cell.height)) &
                    cell,
              );
            }
          case _Order.rings:
            // A ring for each period, the first one in the middle.
            final center = area.center(Offset.zero);
            final outer = area.shortestSide / 2;
            final gap = outer / 7.6;

            for (final element in _elements) {
              final period = _periodOf(element.number);
              final first = period == 0 ? 0 : _periodEnds[period - 1];
              final count = _periodEnds[period] - first;
              final angle =
                  2 * math.pi * (element.number - first - 1) / count -
                  math.pi / 2;
              final radius = gap * (period + 1.05);
              final side = math.min(gap, 2 * math.pi * radius / count) * 1.06;
              place(
                element,
                Rect.fromCenter(
                  center: center + Offset.fromDirection(angle, radius),
                  width: side,
                  height: side,
                ),
              );
            }
          case _Order.family:
            // The biggest squares that all fit on screen, unless they would be
            // too small to read.
            final room =
                area.height - _Family.values.length * (_labelHeight + 10);
            var columns = math.max(9, width ~/ 60);

            while (width / columns > 20 &&
                _familyRows(columns) * width / columns > room) {
              columns++;
            }

            for (final family in _Family.values) {
              labels[family] = height;
              flow(
                _elements.where((element) => element.family == family),
                height + _labelHeight,
                Size.square(width / columns),
              );
              height += 10;
            }
          case _Order.name:
            final columns = math.max(9, (width / 70).floor());
            final rows = (_elements.length / columns).ceil();
            flow(
              [..._elements]..sort((a, b) => a.name.compareTo(b.name)),
              0,
              Size(
                width / columns,
                math.min(area.height / rows, width / columns * 1.2),
              ),
            );
        }

        return SingleChildScrollView(
          padding: _padding,
          child: SizedBox(
            width: width,
            height: math.max(height, area.height),
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                for (final MapEntry(key: family, value: top) in labels.entries)
                  Positioned(
                    key: ValueKey(family),
                    left: 2,
                    top: top,
                    height: _labelHeight,
                    child: _FamilyLabel(family: family),
                  ),
                for (final element in _elements)
                  if (places[element] case final place?)
                    Positioned.fromRect(
                      key: ValueKey(element),
                      rect: place,
                      child: GestureDetector(
                        onTap: () => onTap(element),
                        child: Motion(
                          tag: element,
                          enabled: travels,
                          borderRadius: BorderRadius.circular(
                            _ElementTile.radius,
                          ),
                          // They swirl.
                          path: const MotionPath.arc(bend: 0.25),
                          spec: MotionSpec.spring(
                            duration: Duration(
                              milliseconds: staggered
                                  ? 450 + element.number * 4
                                  : 260,
                            ),
                          ),
                          child: _ElementTile(
                            element: element,
                            lit: lit == null || lit == element.family,
                          ),
                        ),
                      ),
                    ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _FamilyLabel extends StatelessWidget {
  const _FamilyLabel({required this.family});

  final _Family family;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 700),
      curve: const Interval(0.5, 1),
      builder: (context, opacity, child) =>
          Opacity(opacity: opacity, child: child),
      child: Text(
        family.label,
        style: Theme.of(context).textTheme.labelMedium
            ?.copyWith(color: family.color, fontWeight: FontWeight.w600),
      ),
    );
  }
}

/// The colours of a tile, and of the card it opens into.
Gradient _gradientOf(_Family family) {
  return LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [
      family.color.mix(Colors.white, 0.12),
      family.color.mix(const Color(0xFF0A0D18), 0.45),
    ],
  );
}

class _ElementTile extends StatelessWidget {
  const _ElementTile({required this.element, required this.lit});

  static const double radius = 7;

  final _Element element;
  final bool lit;

  @override
  Widget build(BuildContext context) {
    return AnimatedOpacity(
      opacity: lit ? 1 : 0.15,
      duration: const Duration(milliseconds: 250),
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: _gradientOf(element.family),
          borderRadius: BorderRadius.circular(radius),
        ),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final side = constraints.biggest.shortestSide;

            return Center(
              child: Text(
                element.symbol,
                textScaler: TextScaler.noScaling,
                style: TextStyle(
                  color: Colors.white,
                  fontSize: side * 0.52,
                  height: 1,
                  fontWeight: FontWeight.w700,
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

/// The card of [element], which comes from its tile and goes back to it, unless
/// another card is [current] by then.
class _TravellingCard extends StatelessWidget {
  const _TravellingCard({required this.element, required this.current});

  final _Element element;
  final ValueListenable<_Element?> current;

  @override
  Widget build(BuildContext context) {
    final card = _ElementCard(element: element);

    return ValueListenableBuilder(
      valueListenable: current,
      builder: (context, current, _) {
        return Motion(
          tag: current == null || current == element ? element : null,
          borderRadius: BorderRadius.circular(32),
          child: card,
        );
      },
    );
  }
}

class _ElementCard extends StatelessWidget {
  const _ElementCard({required this.element});

  final _Element element;

  @override
  Widget build(BuildContext context) {
    final shells = _shellsOf(element.number);

    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: _gradientOf(element.family),
        borderRadius: BorderRadius.circular(32),
      ),
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: DefaultTextStyle.merge(
          style: const TextStyle(color: Colors.white),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        FittedBox(
                          child: Text(
                            element.name,
                            style: const TextStyle(
                              fontSize: 28,
                              height: 1.1,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        Text(
                          element.family.label,
                          style: const TextStyle(color: Colors.white70),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Text(
                    '${element.number}',
                    style: const TextStyle(
                      fontSize: 28,
                      height: 1.1,
                      fontWeight: FontWeight.w300,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Expanded(
                child: Center(
                  child: AspectRatio(
                    aspectRatio: 1,
                    child: _Atom(symbol: element.symbol, shells: shells),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                spacing: 12,
                children: [
                  _Fact(label: 'Mass', value: _massOf[element.number - 1]),
                  _Fact(
                    label: 'Period',
                    value: '${_periodOf(element.number) + 1}',
                  ),
                  _Fact(label: 'Shells', value: shells.join(' '), flex: 2),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Fact extends StatelessWidget {
  const _Fact({required this.label, required this.value, this.flex = 1});

  final String label;
  final String value;
  final int flex;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      flex: flex,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(color: Colors.white60, fontSize: 12),
          ),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }
}

/// The electrons of an element going round its symbol, shell by shell.
class _Atom extends StatefulWidget {
  const _Atom({required this.symbol, required this.shells});

  final String symbol;
  final List<int> shells;

  @override
  State<_Atom> createState() => _AtomState();
}

class _AtomState extends State<_Atom> with SingleTickerProviderStateMixin {
  late final AnimationController _time = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 60),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();

    if (MediaQuery.disableAnimationsOf(context)) {
      _time.stop();
    } else if (!_time.isAnimating) {
      _time.repeat();
    }
  }

  @override
  void dispose() {
    _time.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: CustomPaint(
        painter: _AtomPainter(shells: widget.shells, time: _time),
        child: Center(
          child: FractionallySizedBox(
            widthFactor: 0.2,
            heightFactor: 0.2,
            child: FittedBox(
              child: Text(
                widget.symbol,
                style: const TextStyle(fontWeight: FontWeight.w900),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _AtomPainter extends CustomPainter {
  _AtomPainter({required this.shells, required this.time})
    : super(repaint: time);

  final List<int> shells;
  final Animation<double> time;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final outer = size.shortestSide / 2 - 4;
    final core = outer * 0.3;
    final orbit = Paint()
      ..style = PaintingStyle.stroke
      ..color = Colors.white24;
    final electron = Paint()..color = Colors.white;
    final glow = Paint()..color = Colors.white24;
    canvas.drawCircle(center, core, Paint()..color = Colors.white12);

    for (final (index, count) in shells.indexed) {
      // Always as far from one another: the fewer the shells, the smaller.
      final radius = core + (outer - core) * (index + 1) / 7;
      canvas.drawCircle(center, radius, orbit);
      // A whole number of turns, the closest being the fastest.
      final turns = (8 - index) * (index.isEven ? 1 : -1);

      for (var number = 0; number < count; number++) {
        final at =
            center +
            Offset.fromDirection(
              2 * math.pi * (number / count + time.value * turns),
              radius,
            );
        canvas
          ..drawCircle(at, 4.5, glow)
          ..drawCircle(at, 2.3, electron);
      }
    }
  }

  @override
  bool shouldRepaint(_AtomPainter oldDelegate) => oldDelegate.shells != shells;
}
