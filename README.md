# in_motion

![The same tiles shuffled, resized and wrapped anew: they jump without Motion, and travel with it](https://raw.githubusercontent.com/letsar/in_motion/main/doc/comparison.gif)

[![Pub version](https://img.shields.io/pub/v/in_motion?color=2A9D8F)](https://pub.dev/packages/in_motion) [![Sponsor](https://img.shields.io/badge/sponsor-%E2%9D%A4-E76F51)][sponsor]

**Wrap a widget in `Motion`, and it travels to its new place whenever the layout moves it.** Change your state, rebuild, done: there is no controller, nothing to compute and nothing to trigger.

| Rearrange | Drag | Open and close | Send flying |
| :---: | :---: | :---: | :---: |
| ![A grid is shuffled, then becomes a list](https://raw.githubusercontent.com/letsar/in_motion/main/doc/rearrange.gif) | ![A row is dragged to another place](https://raw.githubusercontent.com/letsar/in_motion/main/doc/drag.gif) | ![A tile opens into a page, then is pulled closed](https://raw.githubusercontent.com/letsar/in_motion/main/doc/open.gif) | ![Tiles fly into a cart](https://raw.githubusercontent.com/letsar/in_motion/main/doc/fly.gif) |

- **Works in any layout**: `Row`, `Wrap`, grids, slivers, lazy lists, and between pages.
- **Interruptible**: a change during a motion redirects it from where the widget is, and springs keep their velocity.
- **Cheap**: the widget is not rebuilt, laid out or repainted while it travels, unless you ask for `MotionResize.reflow`.
- **No surprise**: scrolling, transforms and page transitions never start a motion.
- **Accessible**: it follows the system settings that turn animations off or reduce motion.

## Installation

```shell
flutter pub add in_motion
```

## Quick start

Wrap each item in a `Motion`, with a key that follows the item:

```dart
Wrap(
  children: [
    for (final item in items)
      Motion(key: ValueKey(item.id), child: ItemTile(item)),
  ],
)
```

Shuffle `items` in a `setState`: every tile glides to its new place. To also animate the tiles you add and remove, put them in a `MotionPresence`:

```dart
MotionPresence(
  builder: (context, children) => Wrap(children: children),
  children: [
    for (final item in items)
      Motion(key: ValueKey(item.id), child: ItemTile(item)),
  ],
)
```

## Pick the right widget

| You want to animate | Use |
| --- | --- |
| Widgets that change place or size | [`Motion`](#move-and-resize) |
| Widgets that come and go | [`MotionPresence`](#come-and-go) |
| The items of a long list or grid | [`LazyMotionPresence`](#long-lists) |
| An element shared by two widgets or two pages | [`Motion` with a `tag`](#share-an-element) |
| Items the user drags to reorder | [`MotionReorder`](#drag-to-reorder) |
| A photo pulled down to close its page | [`MotionDismissHandle`](#pull-down-to-close) |

## Move and resize

```dart
Motion(
  key: ValueKey(item.id),
  spec: const MotionSpec.spring(bounce: 0.3),
  path: const MotionPath.arc(bend: 0.3),
  resize: MotionResize.reflow,
  child: ItemTile(item),
)
```

- `spec` sets the pace: a spring, or a duration and a curve with `MotionSpec.curve`.
- `path` sets the way: a straight line by default, an arc, or [a path of your own](https://github.com/letsar/in_motion/blob/main/doc/guide.md#paths).
- `resize` sets how a new size is reached:

| `MotionResize` | On the way | Good for |
| --- | --- | --- |
| `morph` (default) | The content is clipped by a frame that grows or shrinks. | Cards, images |
| `reflow` | The content is laid out at every size. | Text |
| `stretch` | The content is scaled, and distorted. | Plain surfaces |
| `none` | The size jumps. | |

A regular key is enough while a widget stays under the same parent. To let it travel from one parent to another, use a `GlobalKey`.

## Come and go

`MotionPresence` keeps a removed child on screen until its exit transition is over, while its siblings close the gap. Each child needs a unique key. The default transition fades and scales; change it with `transitionBuilder`.

For one optional widget, use `MotionPresence.single`:

```dart
MotionPresence.single(child: hasError ? const ErrorBanner() : null)
```

## Long lists

`LazyMotionPresence` only builds the items near the viewport. Give it your items; it works out what was added, moved or removed. It adds the keys and the `Motion`s for you.

```dart
LazyMotionPresence<Message>(
  items: messages,
  idOf: (message) => message.id,
  itemBuilder: (context, message) => MessageTile(message),
  builder: (context, delegate) =>
      ListView.custom(childrenDelegate: delegate),
)
```

The delegate also works with `GridView.custom`, `SliverList` and `SliverGrid`.

If you use `Motion` in your own `ListView.builder`, pass `findChildIndexCallback: Motion.indexIn(ids)`. Without it, a reordered item is rebuilt as a new one and does not travel.

## Share an element

Give the same `tag` to two widgets, and one flies into the other. It works in one page, and between two pages like a `Hero`:

```dart
// In the list.
Motion(tag: photo.id, child: Thumbnail(photo))
```

```dart
// In the page it opens.
Motion(tag: photo.id, child: FullPhoto(photo))
```

The two widgets do not have to look alike: their contents fade into one another while the frame grows. To show something else on the way, use `flightShuttleBuilder`. To fill the empty place, use `placeholderBuilder`.

Tags are shared by the whole app. If several tabs use the same ones, put a `MotionScope` around each tab. [More about tags](https://github.com/letsar/in_motion/blob/main/doc/guide.md#tags).

## Drag to reorder

Put the items in a `MotionReorder`, and a `MotionDragHandle` in the `Motion` of each one:

```dart
MotionReorder<int>(
  onMove: (id, targetId) {
    setState(() => MotionReorder.move(ids, id, targetId));
  },
  onDragEnd: (id) => save(ids),
  child: Wrap(
    children: [
      for (final id in ids)
        Motion(
          key: ValueKey(id),
          child: MotionDragHandle(id: id, child: Tile(id)),
        ),
    ],
  ),
)
```

`onMove` is called each time the item reaches a new place, so save the order in `onDragEnd`. Auto-scroll near the edges and screen readers are handled for you. In a scroll view, give the handles a `delay` so that short drags still scroll.

For a board with several columns, see [`MotionDropZone`](https://github.com/letsar/in_motion/blob/main/doc/guide.md#motionreorder).

## Pull down to close

Put a `MotionDismissHandle` in the shared element of the page that opens. It follows the finger, then flies back to where it came from:

```dart
Motion(
  tag: photo.id,
  child: MotionDismissHandle(child: FullPhoto(photo)),
)
```

## Settings for the whole app

| Widget | What it does for the motions below it |
| --- | --- |
| `MotionDefaults` | Sets their default `spec`, `path` and back gesture behavior, and whether they respect reduced motion. |
| `MotionMode` | Turns them on or off. |
| `MotionScope` | Keeps their tags apart from the rest of the app. |

And to keep a badge or a navigation bar in front of the elements that fly, wrap it in a `MotionForeground`.

```dart
MotionDefaults(
  spec: const MotionSpec.route(otherwise: MotionSpec.spring(bounce: 0.2)),
  child: MaterialApp(home: const HomePage()),
)
```

## Go further

- [The complete guide](https://github.com/letsar/in_motion/blob/main/doc/guide.md): every widget in detail, performance and accessibility.
- [Known limitations](https://github.com/letsar/in_motion/blob/main/doc/guide.md#limitations), worth a look if something does not move as you expect.
- Coming from [`Hero` or `OpenContainer`](https://github.com/letsar/in_motion/blob/main/doc/guide.md#coming-from-hero-and-opencontainer), or from [`local_hero`](https://github.com/letsar/in_motion/blob/main/doc/guide.md#coming-from-local_hero)?
- [The example app](https://github.com/letsar/in_motion/tree/main/example), with one page per use.

How far can it go? Here are 400 dots, each one in its own `Motion`:

<img src="https://raw.githubusercontent.com/letsar/in_motion/main/doc/formations_small.gif" width="320" alt="400 dots that form a sphere, a heart, a galaxy, a flower, a wave and a grid in turn">

## Support this package

I'm [Romain](https://github.com/letsar), and I maintain this package in my free time. If it saves time for you or your company, you can [sponsor me on GitHub][sponsor] or [buy me a coffee](https://www.buymeacoffee.com/romainrastel). It gives me more time to answer issues, review pull requests and keep up with new Flutter versions.

You may also like my other packages: [flutter_staggered_grid_view](https://pub.dev/packages/flutter_staggered_grid_view) (masonry, quilted and other grids), [flutter_slidable](https://pub.dev/packages/flutter_slidable) (swipe actions for list items), [flutter_sticky_header](https://pub.dev/packages/flutter_sticky_header) (sticky headers for slivers), [gap](https://pub.dev/packages/gap) (space between widgets), [overflow_view](https://pub.dev/packages/overflow_view) (show what fits, count the rest).

## Contributing

Found a bug or missing a feature? [Open an issue](https://github.com/letsar/in_motion/issues). [Pull requests](https://github.com/letsar/in_motion/pulls) are welcome too.

[sponsor]: https://github.com/sponsors/letsar
