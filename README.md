# pour_transition

A page transition where the next screen pours in like liquid. Tap a colour and
it opens out from your finger like a turning wheel with a soft, lobed edge. Swipe back and it
drains toward where it came from, following your finger, then snaps open or
closed when you let go.

<p>
  <img src="https://raw.githubusercontent.com/OmerJahangir/pour_transition/main/screenshots/01_grid.png" width="200" alt="A grid of colour swatches">
  <img src="https://raw.githubusercontent.com/OmerJahangir/pour_transition/main/screenshots/02_pour_start.png" width="200" alt="Jade pouring out from the tapped swatch">
  <img src="https://raw.githubusercontent.com/OmerJahangir/pour_transition/main/screenshots/03_pour_mid.png" width="200" alt="The pour halfway across the screen with a wobbly edge">
  <img src="https://raw.githubusercontent.com/OmerJahangir/pour_transition/main/screenshots/04_detail.png" width="200" alt="The Jade detail screen at rest">
</p>

## Install

```yaml
dependencies:
  pour_transition: ^0.1.0
```

## Pour a route

```dart
import 'package:pour_transition/pour_transition.dart';

PourTapRegion(
  onTap: (origin) => Navigator.of(context).push(
    PourPageRoute<void>(
      origin: origin,          // where the user tapped
      builder: (context) => DetailScreen(swatch),
    ),
  ),
  child: SwatchTile(swatch),
)
```

`origin` is in global coordinates and defaults to the centre of the screen.
`PourTapRegion` reports the tap position; for keyboard and screen-reader
activation it reports the centre of the child. You can also pass
`TapDownDetails.globalPosition` yourself, or `PourTransition.originOf(context)`
for the centre of any widget.

## App-wide

```dart
void main() {
  PourTapTracker.ensureInitialized(); // remembers the last tap
  runApp(const MyApp());
}

MaterialApp(
  theme: ThemeData(
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: {
        TargetPlatform.android: PourPageTransitionsBuilder(),
        TargetPlatform.iOS: PourPageTransitionsBuilder(),
      },
    ),
  ),
)
```

Every `MaterialPageRoute` now pours from the tap that pushed it, or from the
centre when there was no recent tap.

## go_router

Use `PourPage` in `pageBuilder` and pass the tap position through `extra`:

```dart
GoRoute(
  path: '/colour/:hex',
  pageBuilder: (context, state) => PourPage<void>(
    key: state.pageKey,
    origin: state.extra as Offset?,
    child: DetailScreen(hex: state.pathParameters['hex']!),
  ),
)

// When navigating:
PourTapRegion(
  onTap: (origin) => context.push('/colour/1B998B', extra: origin),
  child: tile,
)
```

`CustomTransitionPage` works too, but it has no back swipe:

```dart
CustomTransitionPage<void>(
  key: state.pageKey,
  transitionDuration: kPourDuration,
  reverseTransitionDuration: kPourReverseDuration,
  transitionsBuilder: PourTransition.transitionsBuilder(origin: origin),
  child: const AboutScreen(),
)
```

## Options

| Option | Default | Meaning |
| --- | --- | --- |
| `origin` | screen centre | Where the pour starts, global coordinates |
| `duration` | 1500 ms | Pour time on push |
| `reverseDuration` | 1500 ms | Drain time on pop |
| `curve` / `reverseCurve` | `PourTransition.defaultCurve` / `defaultReverseCurve` | Easing; ignored while a finger drives it |
| `wobble` | 1 | How ragged the edge is and how much it sprays, 0 (clean circle) to 3 |
| `allowBackGesture` | iOS and macOS | Edge swipe that drains the page |

`PourPageRoute`, `PourPage` and `PourPageTransitionsBuilder` all take these.

## Back swipe

Drag from the leading edge (20 px, or the safe-area inset if wider) to drain
the page. The pour follows your finger, and the liquid leans a little toward
it. Let go past halfway, or fling, and it drains away. Otherwise it flows back.
It is on by default on iOS and macOS. Android uses its own system back, which
runs the normal drain. Set `allowBackGesture: true` to have the swipe on every
platform.

## Accessibility

When `MediaQuery.disableAnimationsOf(context)` is true (Reduce Motion on iOS,
Remove animations on Android) the page fades instead of pouring.

## How it renders

- **One shader program.** `shaders/pour_mask.frag` draws a lobed front whose
  shape is measured relative to its radius, so it zooms up from the tap
  instead of growing new detail. The pattern turns and unwinds as it opens
  and rounds out as it lands, and a spray of small streaks breaks up the
  front: holes just behind it and droplets just ahead.
- **Mask, no blur.** The incoming screen is drawn into a `ShaderMaskLayer` with
  `BlendMode.dstIn`. Nothing samples a texture, so there is no texture orientation to get
  wrong on OpenGL ES.
- **Free at rest.** At progress 0 and 1 the page is painted directly, with no
  layer.
- **Fallback.** If the shader can't load (it is loaded once, when the first
  route is installed, or call `PourShader.load()` in `main`) the page is
  revealed with a circular clip from the same origin.

## Platform status

Checked on the Android emulator (Pixel 9, API 36, Impeller on OpenGL ES) and
the iOS simulator (Impeller, Metal): the pour starts at the tap with no
coordinate or texture flip, and on iOS the back swipe
drains and pops the page. Widget tests cover push and pop, the pages API, reduced motion, the
shader fallback, back-swipe progress and a pixel check that the front is
centred on the origin. Not yet measured on physical low-end devices.

## Credits

Inspired by Ed Sanchez's LinkedIn post (November 2026) showing a Skia-shader
screen transition for React Native, from his library
[react-native-screen-transitions](https://github.com/eds2002/react-native-screen-transitions).
This package shares no code with it. The shader and the Flutter
implementation were written from scratch.

## License

MIT. See [LICENSE](LICENSE).
