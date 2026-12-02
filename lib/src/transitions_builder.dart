import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import 'back_gesture.dart';
import 'pour_route.dart';
import 'pour_shader.dart';
import 'pour_transition.dart';
import 'tap.dart';

/// A [PageTransitionsBuilder] that pours every page in, for use app-wide via
/// `ThemeData.pageTransitionsTheme`:
///
/// ```dart
/// ThemeData(
///   pageTransitionsTheme: const PageTransitionsTheme(
///     builders: {
///       TargetPlatform.android: PourPageTransitionsBuilder(),
///       TargetPlatform.iOS: PourPageTransitionsBuilder(),
///     },
///   ),
/// )
/// ```
///
/// Each route pours from the last tap (see [PourTapTracker]) if it happened
/// just before the push, otherwise from the centre of the screen. Call
/// [PourTapTracker.ensureInitialized] in `main` so the first push knows the
/// tap too.
class PourPageTransitionsBuilder extends PageTransitionsBuilder {
  /// Creates the builder.
  const PourPageTransitionsBuilder({
    this.color,
    this.duration = kPourDuration,
    this.reverseDuration = kPourReverseDuration,
    this.curve = PourTransition.defaultCurve,
    this.reverseCurve,
    this.wobble = 1,
    this.allowBackGesture,
    this.followTaps = true,
  });

  /// Optional colour that leads every pour front.
  final Color? color;

  /// How long a pour takes when a page is pushed.
  final Duration duration;

  /// How long the drain takes when a page is popped.
  final Duration reverseDuration;

  /// Curve of the pour.
  final Curve curve;

  /// Curve of the drain. Defaults to [curve].
  final Curve? reverseCurve;

  /// How wobbly the liquid edge is, 0 to 3.
  final double wobble;

  /// Whether an edge swipe drains the page interactively. Null enables it on
  /// iOS and macOS only.
  final bool? allowBackGesture;

  /// Whether to pour from the last tap. When false, or when there was no
  /// recent tap, pages pour from the centre of the screen.
  final bool followTaps;

  static final Expando<_RouteState> _states = Expando<_RouteState>('pour');

  @override
  Duration get transitionDuration => duration;

  @override
  Duration get reverseTransitionDuration => reverseDuration;

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    if (followTaps) {
      PourTapTracker.ensureInitialized();
    }
    PourShader.load();
    // The origin is fixed the first time the route builds, so later taps do
    // not move a pour that is already running.
    final state = _states[route] ??= _RouteState(
      followTaps ? PourTapTracker.recentTap : null,
    );
    return buildPourTransition<T>(
      route: route,
      animation: animation,
      child: child,
      // The framework's own Cupertino transition reaches the controller the
      // same way; it is protected only to stop routes being driven by
      // accident, and a back swipe is exactly what it is for.
      // ignore: invalid_use_of_protected_member
      controller: () => route.controller,
      pull: state.pull,
      allowBackGesture:
          allowBackGesture ?? pourBackGestureDefault(defaultTargetPlatform),
      origin: state.origin,
      color: color,
      curve: curve,
      reverseCurve: reverseCurve,
      wobble: wobble,
    );
  }
}

class _RouteState {
  _RouteState(this.origin);

  final Offset? origin;
  final ValueNotifier<Offset?> pull = ValueNotifier<Offset?>(null);
}
