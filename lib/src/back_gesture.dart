import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';

/// Width of the edge strip that starts a back swipe, in logical pixels.
const double kPourBackGestureWidth = 20;

/// Fling speed, in screen widths per second, that decides the outcome of a
/// back swipe regardless of how far it went.
const double _kMinFlingVelocity = 1;

/// How long the pour takes to settle after the finger lifts.
const Duration _kSettleDuration = Duration(milliseconds: 350);

/// Whether pour routes allow the back swipe on [platform] when the caller
/// does not say. True on iOS and macOS, where an edge swipe is the native
/// way back; Android and the others use their own system back instead.
bool pourBackGestureDefault(TargetPlatform platform) => switch (platform) {
  TargetPlatform.iOS || TargetPlatform.macOS => true,
  _ => false,
};

/// Starts an interactive back swipe for a route and returns its controller.
typedef PourBackGestureStarter = PourBackGestureController Function();

/// Drives a route's animation from an edge swipe so the pour drains back
/// following the finger, then settles open or closed when it lifts.
///
/// Created by the edge detector that pour routes wrap their page in. Works in
/// fractions of the page width: a full-width drag takes the route from 1
/// (shown) to 0 (gone).
class PourBackGestureController {
  /// Creates a controller and tells [navigator] a user gesture has started.
  PourBackGestureController({
    required this.navigator,
    required this.controller,
    required this.getIsCurrent,
    required this.getIsActive,
    required this.pull,
  }) {
    navigator.didStartUserGesture();
  }

  /// The navigator that owns the route.
  final NavigatorState navigator;

  /// The route's animation controller.
  final AnimationController controller;

  /// Whether the route is still the top route.
  final ValueGetter<bool> getIsCurrent;

  /// Whether the route is still in the navigator.
  final ValueGetter<bool> getIsActive;

  /// The finger position, which the pour leans toward.
  final ValueNotifier<Offset?> pull;

  /// Moves the route by [delta], a fraction of the page width. Positive
  /// values drain the pour.
  void dragUpdate(double delta, Offset globalPosition) {
    controller.value -= delta;
    pull.value = globalPosition;
  }

  /// Ends the swipe with [velocity] in page widths per second and lets the
  /// pour settle open or drain away.
  void dragEnd(double velocity) {
    const curve = Curves.fastEaseInToSlowEaseOut;
    final isCurrent = getIsCurrent();
    final bool animateForward;
    if (!isCurrent) {
      // Popped or replaced by code mid-swipe: follow the navigator.
      animateForward = getIsActive();
    } else if (velocity.abs() >= _kMinFlingVelocity) {
      animateForward = velocity <= 0;
    } else {
      animateForward = controller.value > 0.5;
    }

    if (animateForward) {
      final remaining = (1 - controller.value).clamp(0.0, 1.0);
      controller.animateTo(
        1,
        duration: _kSettleDuration * math.max(remaining, 0.3),
        curve: curve,
      );
    } else {
      if (isCurrent) {
        navigator.pop();
      }
      if (controller.isAnimating) {
        controller.animateBack(
          0,
          duration: _kSettleDuration * math.max(controller.value, 0.3),
          curve: curve,
        );
      }
    }

    if (controller.isAnimating) {
      // Keep the gesture flag up until the pour settles so the transition
      // does not switch from linear back to its curve mid-flight.
      late AnimationStatusListener listener;
      listener = (status) {
        navigator.didStopUserGesture();
        controller.removeStatusListener(listener);
        if (status.isCompleted) {
          pull.value = null;
        }
      };
      controller.addStatusListener(listener);
    } else {
      navigator.didStopUserGesture();
      if (controller.isCompleted) {
        pull.value = null;
      }
    }
  }
}

/// Puts a thin strip on the leading edge of [child] that starts a back swipe.
class PourBackGestureDetector extends StatefulWidget {
  /// Creates the detector.
  const PourBackGestureDetector({
    super.key,
    required this.enabledCallback,
    required this.onStartPopGesture,
    required this.child,
  });

  /// Whether a swipe may start right now.
  final ValueGetter<bool> enabledCallback;

  /// Called when a swipe starts.
  final PourBackGestureStarter onStartPopGesture;

  /// The page.
  final Widget child;

  @override
  State<PourBackGestureDetector> createState() =>
      _PourBackGestureDetectorState();
}

class _PourBackGestureDetectorState extends State<PourBackGestureDetector> {
  PourBackGestureController? _controller;
  late final HorizontalDragGestureRecognizer _recognizer;

  @override
  void initState() {
    super.initState();
    _recognizer = HorizontalDragGestureRecognizer(debugOwner: this)
      ..onStart = _handleDragStart
      ..onUpdate = _handleDragUpdate
      ..onEnd = _handleDragEnd
      ..onCancel = _handleDragCancel;
  }

  @override
  void dispose() {
    _recognizer.dispose();
    final controller = _controller;
    if (controller != null) {
      // Disposed mid-swipe: release the navigator's gesture flag.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (controller.navigator.mounted) {
          controller.navigator.didStopUserGesture();
        }
      });
      _controller = null;
    }
    super.dispose();
  }

  void _handleDragStart(DragStartDetails details) {
    _controller = widget.onStartPopGesture();
    _controller!.pull.value = details.globalPosition;
  }

  void _handleDragUpdate(DragUpdateDetails details) {
    _controller?.dragUpdate(
      _toLogical(details.primaryDelta! / context.size!.width),
      details.globalPosition,
    );
  }

  void _handleDragEnd(DragEndDetails details) {
    _controller?.dragEnd(
      _toLogical(details.velocity.pixelsPerSecond.dx / context.size!.width),
    );
    _controller = null;
  }

  void _handleDragCancel() {
    _controller?.dragEnd(0);
    _controller = null;
  }

  void _handlePointerDown(PointerDownEvent event) {
    if (widget.enabledCallback()) {
      _recognizer.addPointer(event);
    }
  }

  double _toLogical(double value) => switch (Directionality.of(context)) {
    TextDirection.rtl => -value,
    TextDirection.ltr => value,
  };

  @override
  Widget build(BuildContext context) {
    assert(debugCheckHasDirectionality(context));
    final padding = MediaQuery.paddingOf(context);
    final notch = switch (Directionality.of(context)) {
      TextDirection.rtl => padding.right,
      TextDirection.ltr => padding.left,
    };
    return Stack(
      fit: StackFit.passthrough,
      children: <Widget>[
        widget.child,
        PositionedDirectional(
          start: 0,
          width: math.max(notch, kPourBackGestureWidth),
          top: 0,
          bottom: 0,
          child: Listener(
            onPointerDown: _handlePointerDown,
            behavior: HitTestBehavior.translucent,
          ),
        ),
      ],
    );
  }
}
