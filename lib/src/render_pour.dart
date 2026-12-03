import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';

import 'pour_shader.dart';

/// How far the pour centre leans toward the finger during a back swipe, as a
/// fraction of the distance between them.
const double _kPullLean = 0.25;

/// Width of the soft liquid edge in logical pixels.
const double _kEdgeAntialias = 2.5;

/// How far the pour shape turns, in radians, while it opens.
const double _kSpin = 3.4;

/// How much more the outside of the shape is turned than the middle at the
/// start of the pour, in radians, so the lobes curl like wheel arms.
const double _kTwist = 2.6;

/// How far the screen's content is twisted around the origin at the front,
/// in radians, at the start of the pour.
const double _kSwirl = 1.5;

/// How much the content at the front is pushed out from the origin at the
/// start of the pour, as a fraction of its distance.
const double _kSwirlPull = 0.2;

/// Reveals its child as a liquid pour spreading out from an origin.
///
/// [progress] runs from 0 (nothing shown) to 1 (child fully shown). At 0 and
/// 1 the child is painted without any layer, so a settled route costs nothing.
/// In between, where [PourShader.swirlProgram] is available, the child is
/// drawn through the swirl shader as an image filter, which cuts it to the
/// pour shape and twists its content near the front. Otherwise it is masked
/// by the pour shader with [BlendMode.dstIn], and when
/// [PourShader.program] is unavailable a circular clip from the same origin
/// is used instead.
class RenderPour extends RenderProxyBox {
  /// Creates the render object.
  RenderPour({
    required this._progress,
    this._origin,
    this._pull,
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

  /// Multiplier for how ragged the edge is and how much it sprays. 0 gives a
  /// clean circle.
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
  final LayerHandle<ImageFilterLayer> _filterLayer =
      LayerHandle<ImageFilterLayer>();
  ui.FragmentShader? _maskShader;
  ui.FragmentShader? _swirlShader;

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
    _clearLayers();
    _maskShader?.dispose();
    _maskShader = null;
    _swirlShader?.dispose();
    _swirlShader = null;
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
      _clearLayers();
      return;
    }
    if (_progress >= 1) {
      _clearLayers();
      context.paintChild(child, offset);
      return;
    }

    final front = _PourFront.resolve(
      size: size,
      progress: _progress,
      origin: _origin == null ? null : globalToLocal(_origin!),
      pull: _pull == null ? null : globalToLocal(_pull!),
      wobble: _wobble,
    );

    final swirl = PourShader.swirlProgram;
    final program = PourShader.program;
    if (swirl != null) {
      _maskLayer.layer = null;
      _clipLayer.layer = null;
      _paintWithSwirl(context, offset, swirl, front);
    } else if (program != null) {
      _filterLayer.layer = null;
      _clipLayer.layer = null;
      _paintWithShader(context, offset, program, front);
    } else {
      _filterLayer.layer = null;
      _maskLayer.layer = null;
      _paintFallback(context, offset, front);
    }
  }

  void _clearLayers() {
    _filterLayer.layer = null;
    _maskLayer.layer = null;
    _clipLayer.layer = null;
  }

  void _paintWithSwirl(
    PaintingContext context,
    Offset offset,
    ui.FragmentProgram program,
    _PourFront front,
  ) {
    final shader = _swirlShader ??= program.fragmentShader();
    // Floats 0 and 1 are the input texture size, set by the engine.
    shader
      ..setFloat(2, size.width)
      ..setFloat(3, size.height)
      ..setFloat(4, front.centre.dx)
      ..setFloat(5, front.centre.dy)
      ..setFloat(6, front.radius)
      ..setFloat(7, front.ragged)
      ..setFloat(8, front.spray)
      ..setFloat(9, _kEdgeAntialias)
      ..setFloat(10, front.seed)
      ..setFloat(11, front.phase)
      ..setFloat(12, front.spin)
      ..setFloat(13, front.twist)
      ..setFloat(14, front.sprayReach)
      ..setFloat(15, front.sprayCell)
      ..setFloat(16, front.swirl)
      ..setFloat(17, front.swirlDepth)
      ..setFloat(18, front.swirlPull)
      ..setFloat(19, 0);
    // The child is painted at the layer's origin, so the filter's input
    // texture starts at this box's top left corner.
    final layer = _filterLayer.layer ??= ImageFilterLayer();
    layer
      ..imageFilter = ui.ImageFilter.shader(
        shader,
        filterQuality: FilterQuality.low,
      )
      ..offset = offset;
    context.pushLayer(layer, super.paint, Offset.zero);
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
    _setUniforms(mask, front);
    final layer = _maskLayer.layer ??= ShaderMaskLayer();
    layer
      ..shader = mask
      ..maskRect = offset & size
      ..blendMode = BlendMode.dstIn;
    context.pushLayer(layer, super.paint, offset);
  }

  void _setUniforms(ui.FragmentShader shader, _PourFront front) {
    shader
      ..setFloat(0, size.width)
      ..setFloat(1, size.height)
      ..setFloat(2, front.centre.dx)
      ..setFloat(3, front.centre.dy)
      ..setFloat(4, front.radius)
      ..setFloat(5, front.ragged)
      ..setFloat(6, front.spray)
      ..setFloat(7, _kEdgeAntialias)
      ..setFloat(8, front.seed)
      ..setFloat(9, front.phase)
      ..setFloat(10, front.spin)
      ..setFloat(11, front.twist)
      ..setFloat(12, front.sprayReach)
      ..setFloat(13, front.sprayCell);
  }

  void _paintFallback(
    PaintingContext context,
    Offset offset,
    _PourFront front,
  ) {
    // A circle the size of the shape's average edge.
    final clip = Path()
      ..addOval(Rect.fromCircle(center: front.centre, radius: front.radius));
    _clipLayer.layer = context.pushClipPath(
      needsCompositing,
      offset,
      Offset.zero & size,
      clip,
      super.paint,
      oldLayer: _clipLayer.layer,
    );
  }

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(DoubleProperty('progress', _progress))
      ..add(DiagnosticsProperty<Offset>('origin', _origin, defaultValue: null))
      ..add(DiagnosticsProperty<Offset>('pull', _pull, defaultValue: null))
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
    required this.ragged,
    required this.spray,
    required this.sprayReach,
    required this.sprayCell,
    required this.spin,
    required this.twist,
    required this.swirl,
    required this.swirlDepth,
    required this.swirlPull,
    required this.seed,
    required this.phase,
  });

  factory _PourFront.resolve({
    required Size size,
    required double progress,
    required Offset? origin,
    required Offset? pull,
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
    final amount = wobble.clamp(0.0, 3.0);
    // How far the edge strays from the circle, as a fraction of the radius.
    // It rounds out as the pour lands, so the last corner is covered right
    // at the end instead of the shape overshooting and the tail of the
    // animation playing behind a screen that is already full.
    final ragged = math.min(0.46 * amount, 0.7) * (1 - t * t * t);
    // The lowest dip of the edge reaches the farthest corner exactly at
    // t == 1.
    final radius = t * ((reach + _kEdgeAntialias * 2) / (1 - ragged));
    // A light spray of holes and droplets around the front that has cleared
    // by the time the pour lands.
    final spray = math.min(amount, 1.0) * (1 - math.pow(t, 2));
    // The shape turns as it opens and comes to rest at the end, so the drain
    // turns the other way as it closes.
    final rest = 1 - t;
    final spin = -_kSpin * rest * rest * math.min(amount, 1.0);
    final twist = _kTwist * rest * math.min(amount, 1.0);

    // Different taps get differently shaped edges, but the same tap always
    // looks the same.
    final seed = ((start.dx * 0.37 + start.dy * 0.73) % 61.0) + 3.0;

    return _PourFront(
      centre: centre,
      radius: radius,
      ragged: ragged,
      spray: spray.toDouble(),
      sprayReach: reach * 0.32,
      sprayCell: math.max(14.0, shortest * 0.06),
      spin: spin,
      twist: twist,
      // The content swirls hardest early on and has straightened out by the
      // time the pour lands.
      swirl: _kSwirl * rest * math.min(amount, 1.0),
      swirlDepth: reach * 0.45,
      swirlPull: _kSwirlPull * rest * math.min(amount, 1.0),
      seed: seed,
      phase: t * 0.6,
    );
  }

  final Offset centre;
  final double radius;
  final double ragged;
  final double spray;
  final double sprayReach;
  final double sprayCell;
  final double spin;
  final double twist;
  final double swirl;
  final double swirlDepth;
  final double swirlPull;
  final double seed;
  final double phase;
}
