import 'dart:math' as math;

import 'package:in_motion/in_motion.dart';
import 'package:material_ui/material_ui.dart';

import '../widgets/color_mix.dart';
import '../widgets/demo_scaffold.dart';

typedef _Product = ({int id, String name, IconData icon, int price});

const List<_Product> _products = [
  (id: 0, name: 'Headphones', icon: Icons.headphones, price: 89),
  (id: 1, name: 'Camera', icon: Icons.photo_camera, price: 340),
  (id: 2, name: 'Watch', icon: Icons.watch, price: 129),
  (id: 3, name: 'Lamp', icon: Icons.light, price: 45),
  (id: 4, name: 'Chair', icon: Icons.chair, price: 160),
  (id: 5, name: 'Bicycle', icon: Icons.pedal_bike, price: 520),
  (id: 6, name: 'Guitar', icon: Icons.music_note, price: 210),
  (id: 7, name: 'Backpack', icon: Icons.backpack, price: 75),
];

/// One unit of a product: what tells its picture from the others.
typedef _Unit = ({int product, int number});

/// Pictures of products that fly to the cart. Each unit has its tag, first held
/// by the product, then by the cart. The product then holds the next unit.
///
/// They all land on one pile: a row of them would push those still on their way,
/// and hide the ones that land out of its bounds.
class CartPage extends StatefulWidget {
  const CartPage({super.key});

  @override
  State<CartPage> createState() => _CartPageState();
}

class _CartPageState extends State<CartPage> {
  /// The last one added comes last, on top.
  List<_Unit> _cart = [];

  /// The unit a product holds: the one after those in the cart. Only the last
  /// one added can be taken back, so that no two units get the same number.
  _Unit _nextUnitOf(_Product product) {
    final number = _cart.where((unit) => unit.product == product.id).length;

    return (product: product.id, number: number);
  }

  void _add(_Product product) {
    setState(() => _cart.add(_nextUnitOf(product)));
  }

  /// The product holds that unit again, which flies back to it.
  void _takeBack() {
    setState(() => _cart.removeLast());
  }

  @override
  Widget build(BuildContext context) {
    return DemoScaffold(
      title: 'Cart',
      hint: 'Tap products to add them, as quickly as you like.',
      onReset: () => setState(() => _cart = []),
      body: Column(
        children: [
          Expanded(
            child: GridView.extent(
              padding: const EdgeInsets.all(12),
              maxCrossAxisExtent: 200,
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              childAspectRatio: 0.95,
              children: [
                for (final product in _products)
                  _ProductCard(
                    product: product,
                    unit: _nextUnitOf(product),
                    onTap: () => _add(product),
                  ),
              ],
            ),
          ),
          _CartBar(cart: _cart, onTakeBack: _takeBack),
        ],
      ),
    );
  }
}

/// A picture on its way to the cart is thrown in an arc.
class _FlyingPicture extends StatelessWidget {
  const _FlyingPicture({super.key, required this.unit, required this.radius});

  final _Unit unit;
  final double radius;

  @override
  Widget build(BuildContext context) {
    return Motion(
      tag: unit,
      path: const MotionPath.arc(bend: -0.2),
      spec: const MotionSpec.spring(
        duration: Duration(milliseconds: 600),
        bounce: 0.1,
      ),
      borderRadius: BorderRadius.circular(radius),
      child: _Picture(product: _products[unit.product], radius: radius),
    );
  }
}

class _Picture extends StatelessWidget {
  const _Picture({required this.product, required this.radius});

  final _Product product;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final color = DemoTile.colorOf(product.id * 2 + 1);

    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [color.mix(Colors.white, 0.35), color],
        ),
      ),
      child: FractionallySizedBox(
        widthFactor: 0.55,
        heightFactor: 0.55,
        child: FittedBox(child: Icon(product.icon, color: Colors.white)),
      ),
    );
  }
}

class _ProductCard extends StatelessWidget {
  const _ProductCard({
    required this.product,
    required this.unit,
    required this.onTap,
  });

  final _Product product;
  final _Unit unit;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: SizedBox(
              width: double.infinity,
              // Another unit is another widget.
              child: Stack(
                fit: StackFit.expand,
                children: [
                  // Seen while a unit is on its way back.
                  _Picture(product: product, radius: 16),
                  _FlyingPicture(key: ValueKey(unit), unit: unit, radius: 16),
                ],
              ),
            ),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(child: Text(product.name, maxLines: 1)),
              Text(
                '€${product.price}',
                style: Theme.of(context).textTheme.titleSmall,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _CartBar extends StatelessWidget {
  const _CartBar({required this.cart, required this.onTakeBack});

  /// More than can be on their way at once: those below cannot be seen.
  static const int _pileSize = 12;

  final List<_Unit> cart;
  final VoidCallback onTakeBack;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final total = cart.fold(
      0,
      (total, unit) => total + _products[unit.product].price,
    );
    final pile = cart.skip(math.max(0, cart.length - _pileSize));

    return Material(
      color: theme.colorScheme.surfaceContainerHighest,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              SizedBox.square(
                dimension: 52,
                child: Stack(
                  fit: StackFit.expand,
                  clipBehavior: Clip.none,
                  children: [
                    DecoratedBox(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: theme.colorScheme.outlineVariant,
                        ),
                      ),
                      child: const Icon(Icons.shopping_cart_outlined),
                    ),
                    for (final unit in pile)
                      _FlyingPicture(
                        key: ValueKey(unit),
                        unit: unit,
                        radius: 12,
                      ),
                    if (cart.isNotEmpty)
                      Positioned(
                        top: -6,
                        right: -6,
                        // The pictures would hide it as they land.
                        child: MotionForeground(
                          child: Badge.count(count: cart.length),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              IconButton(
                tooltip: 'Take the last one back',
                icon: const Icon(Icons.undo),
                onPressed: cart.isEmpty ? null : onTakeBack,
              ),
              const Spacer(),
              TweenAnimationBuilder<double>(
                tween: Tween(end: total.toDouble()),
                duration: const Duration(milliseconds: 500),
                builder: (context, value, _) => Text(
                  '€${value.round()}',
                  style: theme.textTheme.titleLarge,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
