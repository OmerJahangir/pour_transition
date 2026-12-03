import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';

/// Loads the pour fragment shaders once per process.
///
/// There are two: a mask that cuts the incoming screen to the pour shape, and
/// a swirl that does the same and also twists the screen's content near the
/// front. The swirl runs as an [ui.ImageFilter.shader], so it is only used
/// where [ui.ImageFilter.isShaderFilterSupported] (Impeller); elsewhere the
/// mask is used.
///
/// Routes call [load] when they are pushed, so the shaders are normally ready
/// by the first frame of the transition. Until they are ready, or on a
/// platform where they cannot load, the transition uses a circular clip
/// reveal from the same origin instead.
abstract final class PourShader {
  static const String _maskName = 'pour_mask.frag';
  static const String _swirlName = 'pour_swirl.frag';

  static ui.FragmentProgram? _program;
  static ui.FragmentProgram? _swirl;
  static Future<ui.FragmentProgram?>? _loading;
  static bool _failed = false;

  /// The loaded program, or null while it is loading, if it failed to load or
  /// if [debugForceFallback] is set.
  static ui.FragmentProgram? get program {
    if (debugForceFallback) {
      return null;
    }
    return _program;
  }

  /// The loaded swirl program, or null when the renderer cannot run it as an
  /// image filter, while it is loading, if it failed to load, or if
  /// [debugForceFallback] or [debugDisableSwirl] is set.
  static ui.FragmentProgram? get swirlProgram {
    if (debugForceFallback ||
        debugDisableSwirl ||
        !ui.ImageFilter.isShaderFilterSupported) {
      return null;
    }
    return _swirl;
  }

  /// Uses the plain mask even where the swirl could run.
  ///
  /// For comparing the two. Only honoured in debug builds.
  static bool get debugDisableSwirl => kDebugMode && _debugDisableSwirl;
  static set debugDisableSwirl(bool value) => _debugDisableSwirl = value;
  static bool _debugDisableSwirl = false;

  /// Whether loading failed. The circular fallback is then used for the rest
  /// of the process.
  static bool get failed => _failed;

  /// Forces the circular clip fallback even when the shader is available.
  ///
  /// For tests and for comparing the two renderers. Only honoured in debug
  /// builds; it is ignored in profile and release.
  static bool get debugForceFallback => kDebugMode && _debugForceFallback;
  static set debugForceFallback(bool value) => _debugForceFallback = value;
  static bool _debugForceFallback = false;

  /// Starts loading the shader if it has not started yet.
  ///
  /// Completes with the program, or with null if the platform cannot load it.
  /// Never throws. Call it early, for example in `main`, to make sure the
  /// very first pour uses the shader.
  static Future<ui.FragmentProgram?> load() {
    return _loading ??= _fromAsset(_maskName).then<ui.FragmentProgram?>(
      (program) async {
        _warmUp(program);
        _program = program;
        // The swirl is optional: without it the mask is used.
        if (ui.ImageFilter.isShaderFilterSupported) {
          try {
            final swirl = await _fromAsset(_swirlName);
            _swirl = swirl;
            unawaited(_warmUpSwirl(swirl));
          } on Object catch (error) {
            debugPrint('pour_transition: swirl unavailable ($error)');
          }
        }
        return program;
      },
      onError: (Object error, StackTrace stack) {
        _failed = true;
        debugPrint(
          'pour_transition: shader unavailable, using the circular '
          'fallback ($error)',
        );
        return null;
      },
    );
  }

  static Future<ui.FragmentProgram> _fromAsset(String name) async {
    try {
      return await ui.FragmentProgram.fromAsset(
        'packages/pour_transition/shaders/$name',
      );
    } on Object {
      // When this package is the root project (its own tests and tools) the
      // shader is bundled without the `packages/pour_transition/` prefix.
      return ui.FragmentProgram.fromAsset('shaders/$name');
    }
  }

  /// Draws the shader once off screen so the GPU pipeline is built now rather
  /// than on the first frame of the first pour, where it would drop frames.
  static void _warmUp(ui.FragmentProgram program) {
    try {
      final shader = program.fragmentShader();
      final recorder = ui.PictureRecorder();
      ui.Canvas(recorder).drawRect(
        const ui.Rect.fromLTWH(0, 0, 2, 2),
        ui.Paint()..shader = shader,
      );
      final picture = recorder.endRecording();
      picture.toImageSync(2, 2).dispose();
      picture.dispose();
      shader.dispose();
    } on Object {
      // Only a speed-up; the pour works without it.
    }
  }

  /// Draws the swirl once through a layer with the filter, off screen and
  /// without blocking, so its GPU pipeline is ready before the first pour.
  static Future<void> _warmUpSwirl(ui.FragmentProgram program) async {
    try {
      final shader = program.fragmentShader()
        ..setFloat(2, 4)
        ..setFloat(3, 4)
        ..setFloat(6, 8)
        ..setFloat(9, 1);
      final recorder = ui.PictureRecorder();
      const rect = ui.Rect.fromLTWH(0, 0, 4, 4);
      ui.Canvas(recorder)
        ..saveLayer(
          rect,
          ui.Paint()..imageFilter = ui.ImageFilter.shader(shader),
        )
        ..drawRect(rect, ui.Paint()..color = const ui.Color(0xFFFFFFFF))
        ..restore();
      final picture = recorder.endRecording();
      final image = await picture.toImage(4, 4);
      image.dispose();
      picture.dispose();
      shader.dispose();
    } on Object {
      // Only a speed-up; the pour works without it.
    }
  }

  /// Resets the loader as if the shader had never been requested.
  ///
  /// For tests only.
  @visibleForTesting
  static void debugReset() {
    _program = null;
    _swirl = null;
    _loading = null;
    _failed = false;
    _debugForceFallback = false;
    _debugDisableSwirl = false;
  }
}
