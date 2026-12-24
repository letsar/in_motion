## 0.1.1

- Reorganizes the README, and fixes its images and links on pub.dev.

## 0.1.0

- `Motion`: animates a child to its new place when layout moves it, and
  links the widgets that share a `tag`, in one page or between routes.
- A tag shared between routes stays in each page during a back gesture, like
  a `Hero`, or follows it with `transitionOnUserGestures: true`.
- `MotionPath`: the way the frame of a motion travels, its position and its
  size together: straight lines, arcs, the path of Material's `Hero`
  (`MotionPath.materialArc`) or paths of your own.
- `MotionResize`: morph through a clipped frame, reflow at every size on the
  way, stretch or jump; morphing between two holders of a tag is a container
  transform.
- `Motion.indexIn`: the `findChildIndexCallback` that lets the items of a lazy
  list travel when their index changes.
- Items that a lazy list lays out just past its edges slide in and out of the
  viewport instead of appearing and vanishing.
- `MotionPresence`: animates children in and out of the tree, or one optional
  child with `MotionPresence.single`. A tagged motion in a child that leaves
  hands its tag back at once.
- `LazyMotionPresence`: the same for lazy lists and grids, through a
  `SliverChildDelegate`.
- `MotionReorder` and `MotionDragHandle`: items dragged to another place in any
  layout, lazy slivers included, scrolling near the edges and turning the pages
  of a `PageView`.
- `MotionDropZone`: a place items can be dragged to even when it holds none, the
  column of a board say.
- `MotionReorder.move` and `MotionReorder.moveBetween`: move an item to the place
  of another one, in one list or between several, as `onMove` asks for.
- `MotionReorder.onDragCancel` and `MotionReorder.cancel`: a drag that is
  interrupted, or canceled with the escape key, can go back to where it started.
- `MotionDismissHandle`: an element pulled down to close its page follows the
  finger, and flies back to where it came from with its velocity.
- `MotionForeground`: keeps a widget, a badge or a navigation bar say, in front
  of the elements that fly over it.
- `MotionLift`: how an item shows that it can be dragged.
- No setup for tags: without a `MotionScope`, motions use the scope of the
  app, in its root `Overlay`, and fly above every route, like heroes.
- `MotionDefaults`: how the motions of the app, or of a part of it, travel.
- `MotionScope`: a boundary for the tags below it, and for measurement.
- `MotionMode`: turns the motions of a subtree off, like a `HeroMode`.
- `Motion.placeholderBuilder`: shows something in the place a motion leaves
  empty, like the one of a `Hero`.
- `Motion.flightShuttleBuilder`: shows another widget while the element of a
  tag flies, like the one of a `Hero`.
- `MotionSpec`: spring and curve based motions, and `MotionSpec.route`, which
  times the flights between routes by the transition of the pages. It is the
  default, like for heroes: other motions travel with a spring.
- Follows the platform settings that turn animations off, or reduce motion on iOS.
