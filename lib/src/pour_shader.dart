import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';

/// Loads the pour mask fragment shader once per process.
///
/// Routes call [load] when they are pushed, so the shader is normally ready
/// by the first frame of the transition. Until it is ready, or on a platform
/// where it cannot load, the transition uses a circular clip reveal from the
/// same origin instead.
abstract final class PourShader {
  static const String _asset =
      'packages/pour_transition/shaders/pour_mask.frag';

  static ui.FragmentProgram? _program;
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
    return _loading ??= _fromAsset().then<ui.FragmentProgram?>(
      (program) => _program = program,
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

  static Future<ui.FragmentProgram> _fromAsset() async {
    try {
      return await ui.FragmentProgram.fromAsset(_asset);
    } on Object {
      // When this package is the root project (its own tests and tools) the
      // shader is bundled without the `packages/pour_transition/` prefix.
      return ui.FragmentProgram.fromAsset(_rootAsset);
    }
  }

  static const String _rootAsset = 'shaders/pour_mask.frag';

  /// Resets the loader as if the shader had never been requested.
  ///
  /// For tests only.
  @visibleForTesting
  static void debugReset() {
    _program = null;
    _loading = null;
    _failed = false;
    _debugForceFallback = false;
  }
}
