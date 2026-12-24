# in_motion guide

Everything about each widget. New to the package? Start with the [README](../README.md).

- [Motion](#motion)
- [MotionPresence](#motionpresence)
- [LazyMotionPresence](#lazymotionpresence)
- [MotionReorder](#motionreorder)
- [MotionDismissHandle](#motiondismisshandle)
- [MotionForeground](#motionforeground)
- [MotionDefaults](#motiondefaults)
- [MotionScope](#motionscope)
- [Accessibility](#accessibility)
- [Performance](#performance)
- [Coming from local_hero](#coming-from-local_hero)
- [Coming from Hero and OpenContainer](#coming-from-hero-and-opencontainer)
- [Limitations](#limitations)

## Motion

`Motion` keeps painting its child where it was and lets it travel to where
layout now puts it. There is nothing to compute and nothing to trigger: change
your state, rebuild, done.

- **No `GlobalKey`.** A regular key that follows the item is enough while it
  stays under the same parent. Use a `GlobalKey` only to travel from one parent
  to another.
- **Only layout moves the child.** Scrolling, `Transform`, `SlideTransition`
  and route transitions above it are ignored, with no controller to share and
  no boundary to place.
- **Works in lazy lists and grids**, and behind repaint boundaries.
- **Only what is on screen travels.** An item that comes into view, as a list
  scrolls or a tab is shown, is at its place.
- **Interruptible.** A layout change during a motion redirects it from where
  the child is on screen. Springs also keep their velocity.
- **Cheap.** A motion is a compositing-only transform: the child is not
  rebuilt, laid out or repainted while it travels.
- **Tappable where it is painted.**

```dart
Motion(
  key: ValueKey(item.id),
  spec: const MotionSpec.spring(bounce: 0.3), // or MotionSpec.curve(...)
  resize: MotionResize.morph,
  borderRadius: BorderRadius.circular(16),
  onEnd: () {},
  child: ItemTile(item),
)
```

### Changes of size

The child is always laid out at its new size at once. `resize` says how it
gets there on screen:

- `MotionResize.morph` (the default): it is shown through a frame that grows
  or shrinks from the previous size. The content keeps its proportions, fills
  the frame and is clipped by it. `borderRadius` rounds the corners of that
  frame.
- `MotionResize.reflow`: it is laid out again at every size on the way, so
  that text wraps anew and content adapts. This costs a layout of the child
  per frame, and the child has to cope with every size in between: content
  that only fits the two ends overflows on the way. Its parent and its
  neighbours are not laid out again.
- `MotionResize.stretch`: it is scaled from its previous size on each axis.
  Its content is distorted on the way, which only suits plain surfaces.
- `MotionResize.none`: it jumps.

### Paths

A motion goes in a straight line by default, and its size changes evenly on
the way. `path` makes it take another way, whatever moves it: layout, a change
of parent or a tag. A path says where the frame of the child is and how big at
each step, so that its position and its size travel together.

```dart
Motion(path: const MotionPath.arc(bend: 0.3), child: ItemTile(item))
```

- `MotionPath.arc`: the centre of the child follows an arc, which bulges on
  the same side whichever way it is travelled, so an element goes back the
  way it came.
- `MotionPath.materialArc`: the path a `Hero` takes in a `MaterialApp`
  (`MaterialRectArcTween`), without depending on the material library. Two
  opposite corners follow arcs and the child is painted between them, so its
  size changes with them. Going back takes another arc.

`MotionDefaults(path: ...)` sets it for the motions below. For a path
of your own, subclass `MotionPath` and write `transform`, which gets the
rectangle the child starts from and the one it goes to, and returns the one
it is painted in at each step of the way:

```dart
class GrowThenMove extends MotionPath {
  const GrowThenMove();

  @override
  Rect transform(Rect from, Rect to, double progress) {
    // Takes its new size in the first half, then travels.
    if (progress < 0.5) {
      final growth = to.size - from.size as Offset;

      return from.topLeft & (from.size + growth * (progress * 2));
    }

    final way = to.topLeft - from.topLeft;

    return (from.topLeft + way * (progress * 2 - 1)) & to.size;
  }
}
```

### Tags

A `GlobalKey` moves one widget, with its state, to another place. A `tag`
links different widgets instead: the motions that hold equal tags stand for
one element, shown by one of them at a time.

When a `Motion` with a tag appears, it starts where the holder of that tag was
painted. That holder may have left the tree in the same frame:

```dart
SizedBox(
  height: 3,
  child: tab == selected
      ? Motion(tag: 'indicator', resize: MotionResize.stretch, child: indicator)
      : null,
)
```

or still be there. It is then hidden for as long as the newcomer is around,
and takes the element back, from where the newcomer is, when the newcomer is
removed. This is how a thumbnail opens into a detail panel and closes back.

It also works between routes, like a `Hero`: give the same tag to a widget
of each page, there is nothing else to set up. The element flies from one
resting place to the other when a route is pushed, and back as soon as it is
popped, whatever transition the pages play.

By default, like a `Hero`, it takes off and lands with the transition of the
pages, eased by `Curves.fastOutSlowIn`, while every other motion travels with
a spring: the default spec is `MotionSpec.route()`. Its `curve` and the spec
of the other motions (`otherwise`) can be changed, and any other spec makes
flights between routes travel at their own pace. An element travels with the
spec of the motion it goes to: give the two ends of a tag different curves for
the way in and the way back.

```dart
Motion(
  tag: 'avatar',
  spec: const MotionSpec.route(otherwise: MotionSpec.spring(bounce: 0.2)),
  child: avatar,
)
```

During a back gesture (the iOS edge swipe, Android's predictive back), like a
`Hero`, it does not travel by default: each holder stays in its own page while
the route is dragged, and the one below takes the element back in place once
the route is gone. With `transitionOnUserGestures: true` on both ends (set on
each `Motion`, or once on a `MotionDefaults`), it follows the gesture instead: it is as far on its way back as the route is, and finishes on its own
when the gesture ends, towards the page below or back to its place.

With `MotionResize.morph`, taking over a tag from a holder that is still
there is a container transform: the frame goes from the place, size and
`borderRadius` of one to those of the other, and their two contents fade into
one another inside it. A thumbnail and the page it opens need not look alike.
In one page, keep the detail in a `MotionPresence.single` with a
`transitionBuilder` that returns its child: closed, it hands its tag back at
once, and stays long enough for its content to fade into the thumbnail.

This works with `push` and `pop`, back gestures, `pushReplacement`,
`popUntil` over several routes, nested navigators and the `pages` of a
declarative `Navigator`, the API routing packages build on.

Tagged elements can be nested: a picture in a card that opens into a page flies
to its own place, above the card, while the card grows.

Tags are linked in a scope. Without a `MotionScope` above them, motions use
the one of the app, which lives in its root `Overlay`: tags are shared by the
whole app, and flying elements are painted above every route, dialogs
included. A `MotionScope` keeps the tags below it to themselves, and paints
their flights above its own content. Two motions that show up in the same
frame with one tag are treated as two separate elements, and reported in the
console in debug mode.

### Shuttles

By default, the element shows the contents of both holders on the way, one
fading into the other. Like a `Hero`, a `Motion` can show another widget
instead while the element flies to it:

```dart
Motion(
  tag: 'avatar-${user.id}',
  flightShuttleBuilder: (context, flight) {
    return FadeTransition(opacity: flight.animation, child: Avatar(user));
  },
  child: Avatar(user),
)
```

The builder of the motion the element goes to is used, or else the one of the
motion it leaves. `flight.animation` runs from 0 to 1 on the way,
`flight.direction` says whether the element goes to a newer holder or back to
an older one, and `fromContext` and `toContext` are those of the two `Motion`
widgets. Like the shuttle of a `Hero`, it is laid out again on every frame at
the size of the frame the element travels in, so that it is neither scaled
nor cropped, whatever the shapes of the two holders. It is not clipped to the
frame either: it draws its own shape, and may paint past it, a shadow say. The
child stays in the tree, invisible, and keeps its state.

The shuttle is built ahead of the flights that can be foreseen, a motion that
appears while another one shows the element, or one that is hidden and will
get it back, and shown from the frame the element takes off. Its animation
follows the element in the same frame.

### Placeholders

While another motion shows the element of its tag, or while the element flies
to or from it, a motion leaves its place empty. Like a `Hero`, it can show a
placeholder there instead:

```dart
Motion(
  tag: 'photo-${photo.id}',
  placeholderBuilder: (context, size, child) {
    return Opacity(opacity: 0.3, child: child);
  },
  child: Thumbnail(photo),
)
```

The placeholder gets the size and the child of its motion. It does not take
pointers, is left out of the semantics tree, and shows up in the very frame
the place is left.

### MotionMode

`MotionMode(enabled: false)` turns off the motions below it, like a
`HeroMode`: their children jump to their new place, and their tags are
ignored, so that they neither take an element nor are hidden because another
motion shows it. A nested `MotionMode(enabled: true)` turns them back on.

## MotionPresence

Flutter drops a widget the moment it leaves the tree. `MotionPresence` keeps a
removed child alive, takes it out of the layout so that its siblings close the
gap at once, and paints it where it was until its exit transition completes.

- Every child needs a unique key.
- A removed child keeps its state while it leaves.
- A child added back before its exit completes returns to the layout.
- `transitionBuilder` receives an animation running from 0 to 1 on enter and
  back to 0 on exit. The default fades and scales.

For one optional widget, the counterpart of `if (visible) child`:

```dart
MotionPresence.single(child: hasError ? const ErrorBanner() : null)
```

Giving another child, of another type or with another key, makes the previous
one leave while the new one enters.

## LazyMotionPresence

The lazy counterpart of `MotionPresence`, for long lists. Hand it the current
items; it works out what changed and gives you a `SliverChildDelegate`, which
every lazy widget accepts: `ListView.custom`, `GridView.custom`, `SliverList`,
`SliverGrid`, `SliverFixedExtentList`, and those of other packages.

```dart
LazyMotionPresence<Message>(
  items: messages,
  idOf: (message) => message.id,
  itemBuilder: (context, message) => MessageTile(message),
  builder: (context, delegate) {
    return ListView.custom(childrenDelegate: delegate);
  },
)
```

- Only the items near the viewport are built.
- Items travel when their order changes, fade in when added and fade out
  where they were when removed. Those a change brings on screen fade in too;
  those scrolling brings are there at once.
- No key, no `Motion` and no `findChildIndexCallback` to provide: `spec`,
  `resize` and `borderRadius` are those of the `Motion` it puts around each item.
- Where an item can have any extent (`ListView.custom`, `SliverList`), a
  removed item stops taking room at once and the others close the gap while it
  fades. Where the layout imposes the extent (grids, fixed extent lists), it
  keeps its slot until it is gone and the gap closes then.

## MotionReorder

Lets items be dragged to another place, in any layout: a `Wrap`, a `Column`, a
grid, or the slivers of a `CustomScrollView`, lazy or not. Put a `MotionDragHandle` in the `Motion` of each item, around all of it
or only a grip:

```dart
MotionReorder<int>(
  onMove: (id, targetId) {
    setState(() => MotionReorder.move(ids, id, targetId));
  },
  onDragStart: (id) => before = [...ids],
  onDragEnd: (id) => save(ids),
  onDragCancel: (id) => setState(() => ids = before),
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

- The item follows the pointer above the others, which make room on the way:
  `onMove` is called every time it reaches the place of another one, often many
  times in one drag: save the new order in `onDragEnd`.
- Let go of, it travels to its place with the velocity of the pointer.
- In a lazy list or grid, pass `findChildIndexCallback: Motion.indexIn(ids)`:
  without it, the other items jump to their place instead of travelling there.
- In a scroll view, a `delay` on the handles, `kLongPressTimeout` say, leaves
  short drags to scrolling.
- As soon as it can be dragged, the item rises: it grows a little, casts a
  shadow with the corners of its `Motion.borderRadius`, and the device vibrates
  if there was a delay. Change it with `lift: MotionLift(...)`, or turn it off
  with `MotionLift.none` and `MotionDragHandle(enableFeedback: false)`.
- Going from a grid to a list, a tile becomes a row in hand, as soon as it takes
  a place there, the way `Motion.resize` says.
- The content scrolls while an item is dragged near an edge, in every scroll
  view around it. A `PageView` turns to the next page once the item has stayed
  there for half a second.
- Items can go from one parent to another, a grid and a list in one scroll view
  say. They keep their state on the way with a `GlobalKey` on each `Motion`.
- Screen readers offer to move an item one place at a time.
- `MotionDragHandle(enabled: false)` leaves an item out: it cannot be dragged, and
  the others do not take its place.
- A drag is canceled when the system interrupts it, with the escape key, or with
  `MotionReorder.cancel(context)`. `onDragCancel` is then called instead of
  `onDragEnd`: bring the previous order back, and everything travels to where
  it was. Without that callback, the item stays where it has got to.

An item is dropped on the place of another one, which an empty column does not
have. Put each column in a `MotionDropZone` to drag items anywhere over it:

```dart
MotionDropZone<int>(
  onAppend: (id) {
    setState(() {
      for (final column in columns) {
        column.remove(id);
      }
      columns[index].add(id);
    });
  },
  child: SizedBox(width: 280, child: ListView(children: cards)),
)
```

`onAppend` is called when an item is dragged past the last one of the zone, or
when the zone has none; `onMove` is still called everywhere else. With items
in several lists, `MotionReorder.moveBetween` does what it asks for:

```dart
onMove: (id, targetId) {
  setState(() => MotionReorder.moveBetween(columns, id, targetId));
},
```

## MotionDismissHandle

Lets an element be pulled down to close its page, like a photo shown full
screen. Put it in the `Motion` of the page that opens:

```dart
Motion(
  tag: photo.id,
  child: MotionDismissHandle(child: Image(image: photo.image)),
)
```

- The element follows the finger and shrinks, while the page goes away behind it.
- Let go of far enough, or with a flick, it closes the page and flies back to
  the holder of its tag below, with the velocity of the finger. Otherwise it goes
  back to its place.
- The finger drives the transition of the route, whatever it is. One that fades
  the page suits it best, a `PageRouteBuilder` with a `FadeTransition` say.
- It leaves the other gestures alone: a `PageView` still turns, and in a scroll
  view the element is only pulled once there is nothing left to scroll. Turn it
  off with `enabled: false` while a photo is zoomed in.
- A route below a `PopScope(canPop: false)` stays.

## MotionForeground

An element that flies, or that is dragged, is painted above everything else. Put
what has to stay in front of it, a navigation bar, a floating button or a badge,
in a `MotionForeground`, where it is:

```dart
MotionForeground(child: Badge.count(count: count))
```

It changes nothing else: its child keeps its place, its clips and its opacity,
and does not show through a page opened above its own.

## MotionDefaults

Sets the `spec`, the `path` and the `transitionOnUserGestures` of the motions
below it that do not set their own, in the whole app or a part of it. With
`respectReducedMotion: false`, they ignore the system settings that turn
animations off or reduce them:

```dart
MotionDefaults(
  spec: const MotionSpec.route(otherwise: MotionSpec.spring(bounce: 0.2)),
  child: MaterialApp(home: const HomePage()),
)
```

What it leaves out comes from the `MotionDefaults` above it, if any. It changes
nothing else: elements still fly between a page with defaults of its own and
the others.

## MotionScope

Optional. Keeps the tags of the motions below it to themselves, and makes
whatever moves the scope itself invisible to them. Without one, motions with
a tag, or with a `GlobalKey`, use the scope of the app, in its root `Overlay`.

An element does not fly between a page with a scope of its own and another page:
to change how the motions of a page travel, use a `MotionDefaults`.

A scope is also what lets a child that changes parent, thanks to the
`GlobalKey` of its `Motion`, travel above everything else. Its new parent
already paints it, so anything painted after that parent (the one it comes
from, for instance) would cover it on the way. Such a child is painted on top of
the scope's content until it comes to rest, outside any clip. Motions that
stay under the same parent are not affected.

## Accessibility

When the platform asks for animations to be turned off
(`MediaQuery.disableAnimations`, "Remove animations" on Android), motions go
straight to their place and children come and go at once. With "Reduce Motion" on
iOS, motions go straight to their place too, and children fade in and out without
changing size; a `transitionBuilder` of your own runs as it is.
`MotionDefaults(respectReducedMotion: false)` ignores both settings for the
motions below it.

A holder of a tag that is hidden because another one shows the element is
left out of the semantics tree: the element is read once.

## Performance

A motion is a compositing-only transform: its child is neither rebuilt, laid
out nor repainted while it travels (`MotionResize.reflow` aside, which lays
the child out on every frame of a change of size). A motion at rest lets Flutter keep its
layers from one frame to the next, and what it costs per frame is a look at
where layout put it, shared between the items of a same list.
`benchmark/idle_motions_benchmark.dart` measures that cost.

A motion with a tag, or one that is travelling, keeps the route it is in from
being replaced by a picture of itself during a page transition.

## Coming from local_hero

| local_hero | in_motion |
| --- | --- |
| `LocalHeroScope` | `MotionScope` |
| `LocalHero(tag: ...)` | `Motion(tag: ...)` |
| `duration`, `curve` | `spec: MotionSpec.curve(duration: ..., curve: ...)` |
| `enabled` | `enabled` |
| `onlyAnimateRemount` | not needed: scrolling never starts a motion |

The widget in flight is the real child, so it reflects its latest state; a
`flightShuttleBuilder` can show something else on the way. Its trajectory is a `path`
(`MotionPath.materialArc`, `MotionPath.arc` or one of your own) rather than a
`createRectTween`. Like a hero, it flies above every route, in the root
`Overlay`; with a `MotionScope`, it is painted above the content of the scope
instead. A change of size is a clipped frame by default; `resize` can also
scale the child or lay it out at every size.

## Coming from Hero and OpenContainer

| Flutter | in_motion |
| --- | --- |
| `Hero(tag: ...)` on two routes | `Motion(tag: ...)` on two routes |
| `HeroController` | not needed; a `MotionDefaults` sets defaults for the app or a part of it |
| `placeholderBuilder` | `placeholderBuilder`, also shown while another holder shows the element in the same page |
| `HeroMode(enabled: false)` | `MotionMode(enabled: false)`; `enabled: false` turns a single motion off |
| flight timed by the route transition, `curve` | the default, `MotionSpec.route(curve: ...)` |
| `reverseCurve` | the `curve` of the motion the element goes back to |
| `transitionOnUserGestures` (false by default) | `transitionOnUserGestures` on `Motion` or `MotionDefaults` (false by default) |
| `flightShuttleBuilder` | `flightShuttleBuilder`, given a `MotionFlight` (animation, direction, both contexts); without one, both contents fade into one another |
| `createRectTween` (`MaterialRectArcTween` by default) | `path: MotionPath.materialArc`, `MotionPath.arc()` or a `MotionPath` of your own |
| `OpenContainer(closedBuilder, openBuilder)` | the same tag on the closed widget and on the page it opens, with `resize: MotionResize.morph` |
| `closedShape`, `openShape` | `borderRadius` on each of the two |

Unlike `OpenContainer`, pushing the route is up to you, and neither a scrim
nor an elevation is animated.

## Limitations

- In a `ListView.builder`, or any lazy list or grid, pass
  `findChildIndexCallback: Motion.indexIn(ids)`, where `ids` are the values of
  the `ValueKey` of the items, so that a reordered item keeps its element.
  Without it the item is rebuilt as a new one and does not travel.
- An item of such a list slides in and out of the viewport when its other place
  is just past the edge, among the items the list lays out ahead
  (`scrollCacheExtent`). One that goes further away, or comes from there,
  leaves or appears at once, as does one no other `Motion` of the list is on
  screen with. On its way out, it keeps the picture it had when it left.
- Put `MotionPresence` inside the scroll view, not around it: leaving children
  are stacked over what `builder` returns and would not scroll otherwise.
- In a reversed list, an item leaving a `LazyMotionPresence` slides towards
  its trailing edge while it fades instead of staying still.
- An item of a lazy list on its way can be tapped where it is painted as long as
  another `Motion` of the list is laid out there: not in the empty space after the
  last item.
- A child of `MotionPresence` that is fading out cannot be used elsewhere with
  its `GlobalKey` until it is gone. Moving it to another parent in one go works.
- A child of `MotionPresence` is wrapped by its transition before it reaches
  `builder`, so it cannot be an `Expanded` or a `Positioned`.
- A motion that changes parent, or takes over a tag, is painted above the
  whole content of its scope while it travels. A highlight that should slide
  behind its siblings (a pill under tab labels) is better served by a single
  `Motion` placed below them than by a tag.
- Unlike a `Hero`, which only flies between pages, an element also flies into
  a dialog or a bottom sheet that holds its tag, and the holder of the page
  below is hidden while it is open. Wrap one of them in
  `MotionMode(enabled: false)` to keep both on screen.
- In a `MotionReorder`, an item is dropped on the place of another one: an empty
  column takes none without a `MotionDropZone`. In a `Wrap` of uneven items, a
  new order also changes the rows, and an item may land some way from the
  pointer.
- In a lazy list, a dragged item is painted by the list: when `onMove` leaves
  it where it was and its place is scrolled out of sight, so is the item.
- Layouts that position their children at paint time (`Flow`) are not seen.
- Tags are shared by the whole app: when two tabs hold the same tag, the element
  flies from one to the other as the tab changes. Put a `MotionScope` around
  each tab to keep them apart.
- In an `AnimatedSwitcher`, an element that lands before the child it is in has
  finished fading in takes the opacity of that child at once. Make the flight
  last as long as the switch, with `MotionSpec.curve` and the same `duration`.
- In a `PageView`, an element flies as soon as the other page shows, at its
  own pace: it does not follow the finger. `animateToPage` suits it, but a page
  dragged halfway takes the element with it, off the screen maybe, until the
  drag is over. With pages kept alive, it comes back to an earlier page only
  once the later one is off the screen.
- An element is painted by the page it is in. While a route transition keeps
  that page fully transparent, the element cannot be shown: it takes off once
  the page starts to appear. Before Flutter's newer predictive back
  transitions, `PredictiveBackPageTransitionsBuilder` hid the page that is
  dragged past a third of the gesture, and with it an element that follows the
  gesture (`transitionOnUserGestures: true`).
- With `MotionResize.reflow`, an element that has just taken off is shown for a
  frame as with `MotionResize.morph`: its size is not known in time for layout.
- A shuttle is a frame late when it could not be built ahead of the flight.
- During a back gesture that the element does not follow, both holders are on
  screen, as with a `Hero`, and screen readers find the element twice.
