import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import 'back_gesture.dart';
import 'pour_shader.dart';
import 'pour_transition.dart';

/// Default forward duration of a pour.
const Duration kPourDuration = Duration(milliseconds: 650);

/// Default reverse (drain) duration of a pour.
const Duration kPourReverseDuration = Duration(milliseconds: 480);

/// Builds the pour transition, with the edge back swipe when [allowBackGesture]
/// is true, for any [PageRoute].
///
/// [controller] returns the route's animation controller when a swipe starts.
Widget buildPourTransition<T>({
  required PageRoute<T> route,
  required Animation<double> animation,
  required Widget child,
  required ValueGetter<AnimationController?> controller,
  required ValueNotifier<Offset?> pull,
  required bool allowBackGesture,
  Offset? origin,
  Color? color,
  Curve curve = PourTransition.defaultCurve,
  Curve? reverseCurve,
  double wobble = 1,
}) {
  Widget page = child;
  if (allowBackGesture && !route.fullscreenDialog) {
    page = PourBackGestureDetector(
      enabledCallback: () => route.popGestureEnabled && controller() != null,
      onStartPopGesture: () => PourBackGestureController(
        navigator: route.navigator!,
        controller: controller()!,
        getIsCurrent: () => route.isCurrent,
        getIsActive: () => route.isActive,
        pull: pull,
      ),
      child: page,
    );
  }
  return PourTransition(
    animation: animation,
    origin: origin,
    color: color,
    curve: curve,
    reverseCurve: reverseCurve,
    wobble: wobble,
    // Follow the finger exactly while it is down.
    linear: route.popGestureInProgress,
    pull: pull,
    child: page,
  );
}

/// Shared implementation of [PourPageRoute] and the route [PourPage] creates.
abstract class _PourRouteBase<T> extends PageRoute<T> {
  _PourRouteBase({
    super.settings,
    super.fullscreenDialog,
    super.allowSnapshotting,
  });

  final ValueNotifier<Offset?> _pull = ValueNotifier<Offset?>(null);

  Widget _buildContent(BuildContext context);
  Offset? get _origin;
  Color? get _color;
  Duration get _duration;
  Duration get _reverseDuration;
  Curve get _curve;
  Curve? get _reverseCurve;
  double get _wobble;
  bool? get _allowBackGesture;

  @override
  Duration get transitionDuration => _duration;

  @override
  Duration get reverseTransitionDuration => _reverseDuration;

  @override
  Color? get barrierColor => null;

  @override
  String? get barrierLabel => null;

  @override
  void install() {
    super.install();
    // Usually already loaded; this makes sure the first pour can use it.
    PourShader.load();
  }

  @override
  void dispose() {
    _pull.dispose();
    super.dispose();
  }

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) {
    return Semantics(
      scopesRoute: true,
      explicitChildNodes: true,
      child: _buildContent(context),
    );
  }

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    return buildPourTransition<T>(
      route: this,
      animation: animation,
      child: child,
      controller: () => controller,
      pull: _pull,
      allowBackGesture:
          _allowBackGesture ?? pourBackGestureDefault(defaultTargetPlatform),
      origin: _origin,
      color: _color,
      curve: _curve,
      reverseCurve: _reverseCurve,
      wobble: _wobble,
    );
  }
}

/// A page route whose screen pours in like liquid from [origin] and drains
/// back into it when popped.
///
/// ```dart
/// PourTapRegion(
///   onTap: (origin) => Navigator.of(context).push(
///     PourPageRoute<void>(
///       origin: origin,
///       color: swatch,
///       builder: (context) => DetailScreen(color: swatch),
///     ),
///   ),
///   child: Swatch(color: swatch),
/// )
/// ```
///
/// On iOS and macOS the user can swipe from the leading edge to drain the
/// screen interactively; set [allowBackGesture] to change that.
class PourPageRoute<T> extends _PourRouteBase<T> {
  /// Creates a pour route.
  PourPageRoute({
    required this.builder,
    this.origin,
    this.color,
    this.duration = kPourDuration,
    this.reverseDuration = kPourReverseDuration,
    this.curve = PourTransition.defaultCurve,
    this.reverseCurve,
    this.wobble = 1,
    this.allowBackGesture,
    this.maintainState = true,
    super.settings,
    super.fullscreenDialog,
    super.allowSnapshotting,
  });

  /// Builds the screen being poured in.
  final WidgetBuilder builder;

  /// Where the pour starts, in global coordinates. Null pours from the centre
  /// of the screen. See [PourTapRegion] and [PourTransition.originOf].
  final Offset? origin;

  /// Optional colour that leads the pour front before the screen shows
  /// through.
  final Color? color;

  /// How long the pour takes when pushed.
  final Duration duration;

  /// How long the drain takes when popped.
  final Duration reverseDuration;

  /// Curve of the pour when pushed.
  final Curve curve;

  /// Curve of the drain when popped. Defaults to [curve].
  final Curve? reverseCurve;

  /// How wobbly the liquid edge is, 0 to 3. 0 is a clean circle.
  final double wobble;

  /// Whether an edge swipe drains the route interactively. Null enables it
  /// on iOS and macOS only.
  final bool? allowBackGesture;

  @override
  final bool maintainState;

  @override
  Widget _buildContent(BuildContext context) => builder(context);

  @override
  Offset? get _origin => origin;

  @override
  Color? get _color => color;

  @override
  Duration get _duration => duration;

  @override
  Duration get _reverseDuration => reverseDuration;

  @override
  Curve get _curve => curve;

  @override
  Curve? get _reverseCurve => reverseCurve;

  @override
  double get _wobble => wobble;

  @override
  bool? get _allowBackGesture => allowBackGesture;

  @override
  String get debugLabel => '${super.debugLabel}(${settings.name})';
}

/// A [Page] that creates a pour route, for the pages API of [Navigator] and
/// for routers such as go_router.
///
/// ```dart
/// GoRoute(
///   path: '/colour/:hex',
///   pageBuilder: (context, state) => PourPage<void>(
///     key: state.pageKey,
///     origin: state.extra as Offset?,
///     child: DetailScreen(hex: state.pathParameters['hex']!),
///   ),
/// )
/// ```
class PourPage<T> extends Page<T> {
  /// Creates a pour page.
  const PourPage({
    required this.child,
    this.origin,
    this.color,
    this.duration = kPourDuration,
    this.reverseDuration = kPourReverseDuration,
    this.curve = PourTransition.defaultCurve,
    this.reverseCurve,
    this.wobble = 1,
    this.allowBackGesture,
    this.maintainState = true,
    this.fullscreenDialog = false,
    this.allowSnapshotting = true,
    super.key,
    super.name,
    super.arguments,
    super.restorationId,
    super.canPop,
    super.onPopInvoked,
  });

  /// The screen being poured in.
  final Widget child;

  /// Where the pour starts, in global coordinates. Null pours from the centre
  /// of the screen.
  final Offset? origin;

  /// Optional colour that leads the pour front.
  final Color? color;

  /// How long the pour takes when pushed.
  final Duration duration;

  /// How long the drain takes when popped.
  final Duration reverseDuration;

  /// Curve of the pour when pushed.
  final Curve curve;

  /// Curve of the drain when popped. Defaults to [curve].
  final Curve? reverseCurve;

  /// How wobbly the liquid edge is, 0 to 3.
  final double wobble;

  /// Whether an edge swipe drains the route interactively. Null enables it
  /// on iOS and macOS only.
  final bool? allowBackGesture;

  /// Whether the route keeps its state when another route covers it.
  final bool maintainState;

  /// Whether the route is a full-screen dialog. Full-screen dialogs have no
  /// back swipe.
  final bool fullscreenDialog;

  /// Whether the route may be snapshotted during transitions.
  final bool allowSnapshotting;

  @override
  Route<T> createRoute(BuildContext context) =>
      _PageBasedPourRoute<T>(page: this);
}

class _PageBasedPourRoute<T> extends _PourRouteBase<T> {
  _PageBasedPourRoute({required PourPage<T> page})
    : super(
        settings: page,
        fullscreenDialog: page.fullscreenDialog,
        allowSnapshotting: page.allowSnapshotting,
      );

  PourPage<T> get _page => settings as PourPage<T>;

  @override
  Widget _buildContent(BuildContext context) => _page.child;

  @override
  Offset? get _origin => _page.origin;

  @override
  Color? get _color => _page.color;

  @override
  Duration get _duration => _page.duration;

  @override
  Duration get _reverseDuration => _page.reverseDuration;

  @override
  Curve get _curve => _page.curve;

  @override
  Curve? get _reverseCurve => _page.reverseCurve;

  @override
  double get _wobble => _page.wobble;

  @override
  bool? get _allowBackGesture => _page.allowBackGesture;

  @override
  bool get maintainState => _page.maintainState;

  @override
  String get debugLabel => '${super.debugLabel}(${_page.name})';
}
