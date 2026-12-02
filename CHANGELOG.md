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
