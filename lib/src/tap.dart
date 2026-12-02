import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';

import 'pour_transition.dart';

/// Remembers where the user last lifted a finger (or mouse button), so routes
/// pushed from an `onTap` can pour from that point without passing it along.
///
/// `PourPageTransitionsBuilder` uses it for app-wide transitions. Call
/// [ensureInitialized] once, for example in `main`, so the very first push
/// already knows the tap.
abstract final class PourTapTracker {
  static bool _installed = false;
  static Offset? _lastTap;
  static DateTime? _lastTapTime;

  /// How old a tap may be and still count as the origin of a push.
  static Duration maxAge = const Duration(milliseconds: 800);

  /// Starts listening to pointer events app-wide. Safe to call many times,
  /// and before `runApp`: it initializes the widgets binding if needed.
  static void ensureInitialized() {
    if (_installed) {
      return;
    }
    _installed = true;
    WidgetsFlutterBinding.ensureInitialized();
    GestureBinding.instance.pointerRouter.addGlobalRoute(_handleEvent);
  }

  static void _handleEvent(PointerEvent event) {
    if (event is PointerUpEvent) {
      record(event.position);
    }
  }

  /// Records [globalPosition] as the latest tap. [PourTapRegion] calls this
  /// for keyboard and screen-reader activations too.
  static void record(Offset globalPosition) {
    _lastTap = globalPosition;
    _lastTapTime = DateTime.now();
  }

  /// The latest tap in global coordinates if it happened within [maxAge],
  /// otherwise null.
  static Offset? get recentTap {
    final time = _lastTapTime;
    if (time == null || DateTime.now().difference(time) > maxAge) {
      return null;
    }
    return _lastTap;
  }

  /// Forgets the latest tap.
  static void clear() {
    _lastTap = null;
    _lastTapTime = null;
  }
}

/// Signature for [PourTapRegion.onTap]. [origin] is in global coordinates.
typedef PourTapCallback = void Function(Offset origin);

/// Calls [onTap] with the position the user tapped, ready to use as a pour
/// origin.
///
/// Keyboard and screen-reader activations have no position, so they report
/// the centre of [child] instead.
class PourTapRegion extends StatefulWidget {
  /// Creates a tap region.
  const PourTapRegion({
    super.key,
    required this.onTap,
    required this.child,
    this.behavior = HitTestBehavior.opaque,
    this.excludeFromSemantics = false,
  });

  /// Called with the tap position in global coordinates.
  final PourTapCallback? onTap;

  /// The tappable content.
  final Widget child;

  /// How the region behaves during hit testing.
  final HitTestBehavior behavior;

  /// Whether to leave the tap action out of the semantics tree, for when
  /// [child] already provides one.
  final bool excludeFromSemantics;

  @override
  State<PourTapRegion> createState() => _PourTapRegionState();
}

class _PourTapRegionState extends State<PourTapRegion> {
  Offset? _down;

  void _handleTap() {
    final origin = _down ?? PourTransition.originOf(context);
    _down = null;
    if (origin == null) {
      return;
    }
    PourTapTracker.record(origin);
    widget.onTap?.call(origin);
  }

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onTap != null;
    return GestureDetector(
      behavior: widget.behavior,
      excludeFromSemantics: widget.excludeFromSemantics,
      onTapDown: enabled ? (details) => _down = details.globalPosition : null,
      onTapCancel: enabled ? () => _down = null : null,
      onTap: enabled ? _handleTap : null,
      child: widget.child,
    );
  }
}
