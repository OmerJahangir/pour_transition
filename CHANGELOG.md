## Unreleased

* The pour now opens out from the tap like a turning wheel instead of
  growing as a round blob. The lobed shape zooms up from the tap while it
  turns and unwinds, with a light spray of holes and droplets near the
  front, then comes to rest. The drain plays the same motion backwards.
* Removed the `color` option and the tint band that led the front. The
  new screen now shows through the edge directly.
* Default durations are now 1500 ms both ways, with a new smooth
  `PourTransition.defaultCurve`. The drain uses
  `PourTransition.defaultReverseCurve` unless `reverseCurve` is given.

## 0.1.0

* Initial release.
* `PourPageRoute` for `Navigator.push`, and `PourPage` for the pages API and
  go_router.
* `PourPageTransitionsBuilder` sets the pour app-wide through
  `PageTransitionsTheme`. Each page pours from the last tap.
* `PourTransition`, plus `PourTransition.transitionsBuilder` for
  go_router's `CustomTransitionPage`.
* `PourTapRegion`, `PourTransition.originOf` and `PourTapTracker` for the
  pour origin.
* A single fragment-shader mask with a noisy, viscous edge and an optional
  tint band that leads the front. Falls back to a circular clip from the same
  origin if the shader cannot load.
* Interactive edge swipe that drains the page as you drag, then settles open
  or closed. On by default on iOS and macOS.
* Plain fade when `MediaQuery.disableAnimationsOf` is true.
