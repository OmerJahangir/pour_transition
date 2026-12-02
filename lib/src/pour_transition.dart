import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import 'render_pour.dart';

/// Signature of a page transition builder, as used by `CustomTransitionPage`
/// in go_router and by [PageRouteBuilder.transitionsBuilder].
typedef PourTransitionsBuilder = Widget Function(
  BuildContext context,
  Animation<double> animation,
  Animation<double> secondaryAnimation,
  Widget child,
);

/// Pours [child] in from [origin] as [animation] runs from 0 to 1, and drains
/// it back as the animation reverses.
///
/// This is the transition used by `PourPageRoute`, `PourPage` and
/// `PourPageTransitionsBuilder`. Use it directly with any route that gives you
/// an animation, for example go_router's `CustomTransitionPage`:
///
/// ```dart
/// CustomTransitionPage<void>(
///   key: state.pageKey,
///   child: const DetailScreen(),
///   transitionsBuilder: PourTransition.transitionsBuilder(
///     origin: state.extra as Offset?,
///   ),
/// )
/// ```
///
/// When [MediaQueryData.disableAnimations] is true the child fades in
/// instead.
class PourTransition extends StatefulWidget {
  /// Creates a pour transition.
  const PourTransition({
    super.key,
    required this.animation,
    required this.child,
    this.origin,
    this.color,
    this.curve = defaultCurve,
    this.reverseCurve,
    this.wobble = 1,
    this.linear = false,
    this.pull,
  });

  /// The curve used when no other curve is given.
  static const Curve defaultCurve = Cubic(0.45, 0.05, 0.2, 1.0);

  /// Drives the pour. 0 shows nothing, 1 shows [child] fully.
  final Animation<double> animation;

  /// The screen being poured in.
  final Widget child;

  /// Where the pour starts, in global (screen) coordinates, for example
  /// `TapDownDetails.globalPosition`. Null means the centre of the screen.
  final Offset? origin;

  /// Optional colour that leads the pour front before [child] shows through,
  /// such as the colour of the tapped item. Null pours [child] directly.
  final Color? color;

  /// Curve applied to [animation] while it runs forward.
  final Curve curve;

  /// Curve applied to [animation] while it runs in reverse. Defaults to
  /// [curve].
  final Curve? reverseCurve;

  /// How wobbly the liquid edge is. 0 gives a clean circle, 1 is the default
  /// and values up to 3 are allowed.
  final double wobble;

  /// Whether to ignore the curves and follow [animation] linearly. Routes
  /// set this during an interactive back swipe so the pour tracks the finger.
  final bool linear;

  /// The finger position during an interactive back swipe, in global
  /// coordinates. The pour leans toward it. Null when not dragging.
  final ValueListenable<Offset?>? pull;

  /// Returns a transitions builder that pours with the given settings.
  ///
  /// Use it where an API asks for a [PourTransitionsBuilder], such as
  /// go_router's `CustomTransitionPage.transitionsBuilder` or
  /// [PageRouteBuilder.transitionsBuilder]. These routes have no back swipe;
  /// use `PourPage` or `PourPageRoute` for that.
  static PourTransitionsBuilder transitionsBuilder({
    Offset? origin,
    Color? color,
    Curve curve = defaultCurve,
    Curve? reverseCurve,
    double wobble = 1,
  }) {
    return (context, animation, secondaryAnimation, child) => PourTransition(
      animation: animation,
      origin: origin,
      color: color,
      curve: curve,
      reverseCurve: reverseCurve,
      wobble: wobble,
      child: child,
    );
  }

  /// Returns the centre of the widget that owns [context], in global
  /// coordinates, to use as a pour [origin].
  ///
  /// Returns null if [context] has no laid-out render box yet.
  static Offset? originOf(BuildContext context) {
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.hasSize || !box.attached) {
      return null;
    }
    return box.localToGlobal(box.size.center(Offset.zero));
  }

  @override
  State<PourTransition> createState() => _PourTransitionState();
}

class _PourTransitionState extends State<PourTransition> {
  late CurvedAnimation _curved;

  @override
  void initState() {
    super.initState();
    _curved = _makeCurved();
  }

  @override
  void didUpdateWidget(PourTransition oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.animation != widget.animation ||
        oldWidget.curve != widget.curve ||
        oldWidget.reverseCurve != widget.reverseCurve) {
      _curved.dispose();
      _curved = _makeCurved();
    }
  }

  CurvedAnimation _makeCurved() => CurvedAnimation(
    parent: widget.animation,
    curve: widget.curve,
    reverseCurve: widget.reverseCurve ?? widget.curve,
  );

  @override
  void dispose() {
    _curved.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
      return FadeTransition(opacity: widget.animation, child: widget.child);
    }
    final Animation<double> progress = widget.linear
        ? widget.animation
        : _curved;
    final pull = widget.pull;
    return AnimatedBuilder(
      animation: pull == null
          ? progress
          : Listenable.merge(<Listenable>[progress, pull]),
      builder: (context, child) => _PourBox(
        progress: progress.value,
        origin: widget.origin,
        pull: pull?.value,
        color: widget.color,
        wobble: widget.wobble,
        child: child,
      ),
      child: widget.child,
    );
  }
}

class _PourBox extends SingleChildRenderObjectWidget {
  const _PourBox({
    required this.progress,
    required this.origin,
    required this.pull,
    required this.color,
    required this.wobble,
    super.child,
  });

  final double progress;
  final Offset? origin;
  final Offset? pull;
  final Color? color;
  final double wobble;

  @override
  RenderPour createRenderObject(BuildContext context) => RenderPour(
    progress: progress,
    origin: origin,
    pull: pull,
    color: color,
    wobble: wobble,
  );

  @override
  void updateRenderObject(BuildContext context, RenderPour renderObject) {
    renderObject
      ..progress = progress
      ..origin = origin
      ..pull = pull
      ..color = color
      ..wobble = wobble;
  }
}
