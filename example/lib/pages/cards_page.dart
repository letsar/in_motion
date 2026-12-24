import 'dart:math' as math;

import 'package:in_motion/in_motion.dart';
import 'package:material_ui/material_ui.dart';

import '../widgets/demo_scaffold.dart';
import '../widgets/slow_motion.dart';

const double _cardRatio = 0.7;

/// A card, by its number: its suit, then its rank.
extension type const _Card(int id) implements int {
  static const List<String> _ranks = ['A', 'K', 'Q', 'J', '10', '9', '8'];

  // Followed by a selector that keeps them from being shown as emojis.
  static const List<String> _suits = ['♠', '♥', '♣', '♦'];

  static List<_Card> get deck => [
    for (var id = 0; id < _ranks.length * _suits.length; id++) _Card(id),
  ];

  String get rank => _ranks[id % _ranks.length];
  int get suitIndex => id ~/ _ranks.length;
  String get suit => '${_suits[suitIndex]}\uFE0E';
  Color get color =>
      suitIndex.isOdd ? const Color(0xFFC62828) : const Color(0xFF212121);

  /// How askew it lies on the table, in turns.
  double get tilt => (id * 37 % 11 - 5) / 90;
}

/// Cards dealt from a deck to a hand, sorted, and played on the table. Each one
/// is a single `Motion` with a `GlobalKey`: it is only built somewhere else.
class CardsPage extends StatefulWidget {
  const CardsPage({super.key});

  @override
  State<CardsPage> createState() => _CardsPageState();
}

class _CardsPageState extends State<CardsPage> {
  static const int _handSize = 7;

  /// The seed makes the first deal the same every time.
  final math.Random _random = math.Random(4);

  /// The motion and the content of each card, which it keeps wherever it goes.
  final Map<_Card, ({GlobalKey motion, GlobalKey face})> _keys = {
    for (final card in _Card.deck)
      card: (motion: GlobalKey(), face: GlobalKey()),
  };

  late List<_Card> _deck = _Card.deck..shuffle(_random);
  List<_Card> _hand = [];
  List<_Card> _table = [];
  DemoTimer? _dealing;

  @override
  void dispose() {
    _dealing?.cancel();
    super.dispose();
  }

  void _draw() {
    if (_deck.isNotEmpty && _hand.length < _handSize) {
      setState(() => _hand.add(_deck.removeLast()));
    }
  }

  void _deal() {
    _dealing?.cancel();
    _draw();
    // One after the other: each flies while the next one takes off.
    _dealing = DemoTimer.periodic(const Duration(milliseconds: 110), (timer) {
      if (_deck.isEmpty || _hand.length >= _handSize) {
        timer.cancel();
      } else {
        _draw();
      }
    });
  }

  void _sort() => setState(() => _hand.sort((a, b) => a.id - b.id));

  void _collect() {
    _dealing?.cancel();
    setState(() {
      _deck = [..._deck, ..._table, ..._hand];
      _hand = [];
      _table = [];
    });
  }

  void _remove(_Card card) {
    _hand.remove(card);
    _table.remove(card);
  }

  void _play(_Card card) {
    setState(() {
      _remove(card);
      _table.add(card);
    });
  }

  void _take(_Card card) {
    setState(() {
      _remove(card);
      _hand.add(card);
    });
  }

  void _onMove(_Card card, _Card target) {
    // On the table, a card always goes on top.
    if (_table.contains(target)) {
      _play(card);
      return;
    }

    setState(() => MotionReorder.moveBetween([_hand, _table], card, target));
  }

  @override
  Widget build(BuildContext context) {
    return DemoScaffold(
      title: 'Cards',
      hint: 'Deal, sort, then drag or tap a card to play it.',
      onReset: _collect,
      body: ColoredBox(
        color: const Color(0xFF1B5E20),
        child: MotionReorder<_Card>(
          onMove: _onMove,
          // The cards are askew in their frame, a shadow around it would not be.
          lift: const MotionLift(scale: 1.12, shadows: []),
          child: Column(
            children: [
              Expanded(
                child: Row(
                  children: [
                    Expanded(
                      child: Center(
                        child: GestureDetector(
                          onTap: _draw,
                          child: _Pile(
                            cards: [
                              for (final (index, card) in _deck.indexed)
                                Padding(
                                  key: ValueKey(card.id),
                                  padding: EdgeInsets.only(bottom: index * 0.4),
                                  child: _MovingCard(
                                    card: card,
                                    keys: _keys[card]!,
                                    faceUp: false,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    Expanded(
                      child: MotionDropZone<_Card>(
                        onAppend: _play,
                        child: SizedBox.expand(
                          child: Center(
                            child: _Pile(
                              cards: [
                                for (final card in _table)
                                  _MovingCard(
                                    key: ValueKey(card.id),
                                    card: card,
                                    keys: _keys[card]!,
                                    turns: card.tilt,
                                    // Only the top one can be taken back.
                                    draggable: card == _table.last,
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Wrap(
                spacing: 12,
                children: [
                  FilledButton.tonal(
                    onPressed: _deal,
                    child: const Text('Deal'),
                  ),
                  FilledButton.tonal(
                    onPressed: _sort,
                    child: const Text('Sort'),
                  ),
                  FilledButton.tonal(
                    onPressed: _collect,
                    child: const Text('Collect'),
                  ),
                ],
              ),
              MotionDropZone<_Card>(
                onAppend: _take,
                child: _Hand(
                  cards: [
                    for (final (index, card) in _hand.indexed)
                      _MovingCard(
                        key: ValueKey(card.id),
                        card: card,
                        keys: _keys[card]!,
                        turns: _Hand.turnsAt(index, _hand.length),
                        draggable: true,
                        onTap: () => _play(card),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Cards on top of one another, or an empty place.
class _Pile extends StatelessWidget {
  const _Pile({required this.cards});

  static const double _width = 96;

  final List<Widget> cards;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: _width,
      height: _width / _cardRatio + 12,
      child: Stack(
        alignment: Alignment.bottomCenter,
        children: [
          AspectRatio(
            aspectRatio: _cardRatio,
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.white24, width: 2),
              ),
            ),
          ),
          ...cards,
        ],
      ),
    );
  }
}

/// Cards side by side on an arc.
class _Hand extends StatelessWidget {
  const _Hand({required this.cards});

  static const double _widest = 72;
  static const double _drop = 5;

  final List<Widget> cards;

  /// How far the card at [index] is from the middle of [count] ones.
  static double _fromMiddle(int index, int count) => index - (count - 1) / 2;

  static double turnsAt(int index, int count) {
    return _fromMiddle(index, count) * 0.012;
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = math.min(
          _widest,
          (constraints.maxWidth - 16) / _CardsPageState._handSize,
        );

        return SizedBox(
          width: constraints.maxWidth,
          height: _widest / _cardRatio + 70,
          child: Padding(
            padding: const EdgeInsets.only(top: 24),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final (index, card) in cards.indexed)
                  Container(
                    key: card.key,
                    width: width,
                    padding: EdgeInsets.fromLTRB(
                      2,
                      math.pow(_fromMiddle(index, cards.length), 2) * _drop / 2,
                      2,
                      0,
                    ),
                    child: card,
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// A card that travels to wherever it is built, and turns over on the way.
class _MovingCard extends StatelessWidget {
  const _MovingCard({
    super.key,
    required this.card,
    required this.keys,
    this.faceUp = true,
    this.turns = 0,
    this.draggable = false,
    this.onTap,
  });

  final _Card card;
  final ({GlobalKey motion, GlobalKey face}) keys;
  final bool faceUp;
  final double turns;
  final bool draggable;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final Widget face = _Face(
      key: keys.face,
      card: card,
      faceUp: faceUp,
      turns: turns,
      onTap: onTap,
    );

    return AspectRatio(
      aspectRatio: _cardRatio,
      child: Motion(
        key: keys.motion,
        spec: const MotionSpec.spring(
          duration: Duration(milliseconds: 550),
          bounce: 0.15,
        ),
        // A card keeps its proportions: it is only shown bigger or smaller.
        resize: MotionResize.stretch,
        child: MotionDragHandle(id: card, enabled: draggable, child: face),
      ),
    );
  }
}

class _Face extends StatelessWidget {
  const _Face({
    super.key,
    required this.card,
    required this.faceUp,
    required this.turns,
    required this.onTap,
  });

  final _Card card;
  final bool faceUp;
  final double turns;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedRotation(
        turns: turns,
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeOut,
        child: TweenAnimationBuilder<double>(
          tween: Tween(end: faceUp ? 1 : 0),
          duration: const Duration(milliseconds: 450),
          curve: Curves.easeInOut,
          builder: (context, open, _) {
            final showsFront = open > 0.5;

            return Transform(
              alignment: Alignment.center,
              transform: Matrix4.identity()
                ..setEntry(3, 2, 0.0015)
                ..rotateY(math.pi * (showsFront ? 1 - open : open)),
              // Drawn at one size and scaled as a whole: its border and its
              // corners do not change as soon as it leaves for a smaller place.
              child: FittedBox(
                child: SizedBox(
                  width: _Pile._width,
                  height: _Pile._width / _cardRatio,
                  child: showsFront ? _Front(card: card) : const _Back(),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _Front extends StatelessWidget {
  const _Front({required this.card});

  final _Card card;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.black26, width: 0.5),
      ),
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: FittedBox(
          child: Text(
            '${card.rank}\n${card.suit}',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: card.color,
              fontSize: 40,
              height: 1.05,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ),
    );
  }
}

class _Back extends StatelessWidget {
  const _Back();

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: const Color(0xFF283593),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.white, width: 3),
      ),
      child: const Center(
        child: FractionallySizedBox(
          widthFactor: 0.5,
          child: FittedBox(
            child: Icon(Icons.auto_awesome, color: Colors.white54),
          ),
        ),
      ),
    );
  }
}
