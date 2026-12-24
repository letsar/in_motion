# in_motion example

One page per use of the package: lists and grids that reorder, children that
come and go, cards that change size, elements shared within a page or between
routes. It runs on iOS, Android and macOS:

```sh
flutter run
```

To check on a phone, in "Between routes":

- iOS: open a tile and swipe back from the left edge, slowly, then let go
  halfway. The element follows the finger both ways.
- Android 13 or later, with gesture navigation: the same with the predictive
  back gesture. Android 13 and 14 may ask for predictive back animations to be
  turned on in the developer options.
- `flutter run --profile` shows how smooth motions really are.
