import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';

import 'pour_shader.dart';

/// How far the pour centre leans toward the finger during a back swipe, as a
/// fraction of the distance between them.
const double _kPullLean = 0.25;

/// Antialiasing width of the liquid edge in logical pixels.
const double _kEdgeAntialias = 1.25;

/// Reveals its child as a liquid pour spreading out from an origin.
///
/// [progress] runs from 0 (nothing shown) to 1 (child fully shown). At 0 and
/// 1 the child is painted without any layer, so a settled route costs nothing.
/// In between, the child is masked by the pour shader with
/// [BlendMode.dstIn]; when [PourShader.program] is unavailable a circular clip
/// from the same origin is used instead.
class RenderPour extends RenderProxyBox {
  /// Creates the render object.
  RenderPour({
    required this._progress,
    this._origin,
    this._pull,
    this._color,
    this._wobble = 1,
    RenderBox? child,
  }) : super(child);

  /// Pour progress, 0 to 1. Values outside the range are clamped.
  double get progress => _progress;
  double _progress;
  set progress(double value) {
    if (value == _progress) {
      return;
    }
    final wasActive = _isActive;
    _progress = value;
    if (wasActive != _isActive) {
      markNeedsCompositingBitsUpdate();
    }
    markNeedsPaint();
  }

  /// Where the pour starts, in global (screen) coordinates. Null means the
  /// centre of this box.
  Offset? get origin => _origin;
  Offset? _origin;
  set origin(Offset? value) {
    if (value == _origin) {
      return;
    }
    _origin = value;
    markNeedsPaint();
  }

  /// The finger position during an interactive back swipe, in global
  /// coordinates, or null. The pour leans a little toward it.
  Offset? get pull => _pull;
  Offset? _pull;
  set pull(Offset? value) {
    if (value == _pull) {
      return;
    }
    _pull = value;
    markNeedsPaint();
  }

  /// Optional colour that leads the pour front before the child shows through.
  Color? get color => _color;
  Color? _color;
  set color(Color? value) {
    if (value == _color) {
      return;
    }
    _color = value;
    markNeedsPaint();
  }

  /// Multiplier for how wobbly the edge is. 0 gives a clean circle.
  double get wobble => _wobble;
  double _wobble;
  set wobble(double value) {
    if (value == _wobble) {
      return;
    }
    _wobble = value;
    markNeedsPaint();
  }

  bool get _isActive => _progress > 0 && _progress < 1;

  final LayerHandle<ShaderMaskLayer> _maskLayer =
      LayerHandle<ShaderMaskLayer>();
  final LayerHandle<ClipPathLayer> _clipLayer = LayerHandle<ClipPathLayer>();
  ui.FragmentShader? _maskShader;
  ui.FragmentShader? _tintShader;

  @override
  bool get alwaysNeedsCompositing => child != null && _isActive;

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    if (PourShader.program == null && !PourShader.failed) {
      PourShader.load().then((program) {
        if (program != null && attached && _isActive) {
          markNeedsPaint();
        }
      });
    }
  }

  @override
  void dispose() {
    _maskLayer.layer = null;
    _clipLayer.layer = null;
    _maskShader?.dispose();
    _tintShader?.dispose();
    _maskShader = null;
    _tintShader = null;
    super.dispose();
  }

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    // Nothing is visible yet, so let touches reach whatever is behind.
    if (_progress <= 0) {
      return false;
    }
    return super.hitTest(result, position: position);
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final child = this.child;
    if (child == null || _progress <= 0) {
      _maskLayer.layer = null;
      _clipLayer.layer = null;
      return;
    }
    if (_progress >= 1) {
      _maskLayer.layer = null;
      _clipLayer.layer = null;
      context.paintChild(child, offset);
      return;
    }

    final front = _PourFront.resolve(
      size: size,
      progress: _progress,
      origin: _origin == null ? null : globalToLocal(_origin!),
      pull: _pull == null ? null : globalToLocal(_pull!),
      tinted: _color != null,
      wobble: _wobble,
    );

    final program = PourShader.program;
    if (program != null) {
      _clipLayer.layer = null;
      _paintWithShader(context, offset, program, front);
    } else {
      _maskLayer.layer = null;
      _paintFallback(context, offset, front);
    }
  }

  void _paintWithShader(
    PaintingContext context,
    Offset offset,
    ui.FragmentProgram program,
    _PourFront front,
  ) {
    final mask = _maskShader ??= program.fragmentShader();
    // The engine draws a shader mask translated to the mask rect, so the
    // fragment coordinates are already local to this box.
    _setUniforms(mask, front, Offset.zero, mode: 0);
    final layer = _maskLayer.layer ??= ShaderMaskLayer();
    layer
      ..shader = mask
      ..maskRect = offset & size
      ..blendMode = BlendMode.dstIn;
    context.pushLayer(layer, super.paint, offset);

    final color = _color;
    if (color != null && front.band > 0) {
      final tint = _tintShader ??= program.fragmentShader();
      // The tint is drawn on the parent canvas, where this box starts at
      // [offset].
      _setUniforms(tint, front, offset, mode: 1, color: color);
      context.canvas.drawRect(offset & size, Paint()..shader = tint);
    }
  }

  void _setUniforms(
    ui.FragmentShader shader,
    _PourFront front,
    Offset offset, {
    required int mode,
    Color? color,
  }) {
    final a = color?.a ?? 0;
    shader
      ..setFloat(0, size.width)
      ..setFloat(1, size.height)
      ..setFloat(2, offset.dx)
      ..setFloat(3, offset.dy)
      ..setFloat(4, front.centre.dx)
      ..setFloat(5, front.centre.dy)
      ..setFloat(6, front.radius)
      ..setFloat(7, front.wobble)
      ..setFloat(8, front.band)
      ..setFloat(9, 0)
      ..setFloat(10, front.seed)
      ..setFloat(11, front.phase)
      ..setFloat(12, _kEdgeAntialias)
      ..setFloat(13, mode.toDouble())
      ..setFloat(14, (color?.r ?? 0) * a)
      ..setFloat(15, (color?.g ?? 0) * a)
      ..setFloat(16, (color?.b ?? 0) * a)
      ..setFloat(17, a);
  }

  void _paintFallback(
    PaintingContext context,
    Offset offset,
    _PourFront front,
  ) {
    final childRadius = math.max(0.0, front.radius - front.band);
    final clip = Path()
      ..addOval(Rect.fromCircle(center: front.centre, radius: childRadius));
    _clipLayer.layer = context.pushClipPath(
      needsCompositing,
      offset,
      Offset.zero & size,
      clip,
      super.paint,
      oldLayer: _clipLayer.layer,
    );

    final color = _color;
    if (color != null && front.band > 0) {
      final centre = front.centre + offset;
      final ring = Path()
        ..fillType = PathFillType.evenOdd
        ..addOval(Rect.fromCircle(center: centre, radius: front.radius))
        ..addOval(Rect.fromCircle(center: centre, radius: childRadius));
      context.canvas
        ..save()
        ..clipRect(offset & size)
        ..drawPath(ring, Paint()..color = color)
        ..restore();
    }
  }

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(DoubleProperty('progress', _progress))
      ..add(DiagnosticsProperty<Offset>('origin', _origin, defaultValue: null))
      ..add(DiagnosticsProperty<Offset>('pull', _pull, defaultValue: null))
      ..add(ColorProperty('color', _color, defaultValue: null))
      ..add(DoubleProperty('wobble', _wobble, defaultValue: 1.0))
      ..add(
        FlagProperty(
          'fallback',
          value: PourShader.program == null,
          ifTrue: 'circular fallback',
        ),
      );
  }
}

/// Geometry of the pour front for one frame, in local logical pixels.
class _PourFront {
  const _PourFront({
    required this.centre,
    required this.radius,
    required this.wobble,
    required this.band,
    required this.seed,
    required this.phase,
  });

  factory _PourFront.resolve({
    required Size size,
    required double progress,
    required Offset? origin,
    required Offset? pull,
    required bool tinted,
    required double wobble,
  }) {
    final start = origin ?? size.center(Offset.zero);
    final centre = pull == null ? start : start + (pull - start) * _kPullLean;

    // Distance to the farthest corner: the front must pass it to cover the box.
    var reach = 0.0;
    for (final corner in <Offset>[
      Offset.zero,
      Offset(size.width, 0),
      Offset(0, size.height),
      Offset(size.width, size.height),
    ]) {
      reach = math.max(reach, (corner - centre).distance);
    }

    final shortest = size.shortestSide;
    final t = progress.clamp(0.0, 1.0);
    // The wobble is strongest mid-pour and calms as the liquid settles.
    final wobblePx =
        math.min(shortest * 0.07, 44.0) *
        wobble.clamp(0.0, 3.0) *
        (0.3 + 0.7 * math.sin(math.pi * t));
    final band = tinted ? shortest * 0.16 * math.pow(1 - t, 0.8) : 0.0;
    // At t == 1 the band's inner edge minus the wobble is past every corner.
    final radius = t * (reach + wobblePx + band + _kEdgeAntialias * 2);

    // Different taps get differently shaped edges, but the same tap always
    // looks the same.
    final seed = ((start.dx * 0.37 + start.dy * 0.73) % 61.0) + 3.0;

    return _PourFront(
      centre: centre,
      radius: radius,
      wobble: wobblePx,
      band: band,
      seed: seed,
      phase: t * 2.6,
    );
  }

  final Offset centre;
  final double radius;
  final double wobble;
  final double band;
  final double seed;
  final double phase;
}
