// Pour with swirl for pour_transition. Written from scratch by Omer
// Jahangir, 2026.
//
// Used as an ImageFilter.shader over the incoming screen where the renderer
// supports it (Impeller). Like pour_mask.frag it cuts the screen to the pour
// shape, and it also moves the screen's pixels: near the front the content is
// twisted around the origin and pulled in toward it, as if the liquid were
// still turning, and it straightens out as the front passes.

#version 460 core
precision highp float;

#include <flutter/runtime_effect.glsl>
#include "pour_common.glsl"

uniform vec2 uTexSize;  // input texture size, physical pixels (set by engine)
uniform vec2 uBox;      // widget size, logical pixels
uniform vec2 uOrigin;   // pour centre, local logical pixels
uniform vec4 uFront;    // front radius px, raggedness 0..1, spray 0..1, antialias px
uniform vec4 uShape;    // seed, phase, spin rad, twist rad
uniform vec2 uSpray;    // spray reach px, spray cell px
uniform vec4 uSwirl;    // swirl angle rad, swirl depth px, pull 0..1, unused

uniform sampler2D uTexture;

out vec4 fragColor;

void main() {
  vec2 scale = uTexSize / uBox;
  vec2 local = FlutterFragCoord().xy / scale;

  float sd;
  float fill = pourFill(local, uOrigin, uFront, uShape, uSpray, sd);
  if (fill <= 0.0) {
    fragColor = vec4(0.0);
    return;
  }

  // How strongly this point is still caught in the swirl: fully at the
  // front, easing off to nothing uSwirl.y behind it.
  float depth = max(uSwirl.y, 1.0);
  float w = 1.0 - smoothstep(0.0, depth, max(sd, 0.0));
  w = w * w * (3.0 - 2.0 * w);

  // Sample the screen from a point turned back around the origin and pushed
  // out from it, so the content near the front looks twisted and stretched
  // toward the tap.
  vec2 delta = local - uOrigin;
  vec2 source = uOrigin + rotate(delta, -uSwirl.x * w) * (1.0 - uSwirl.z * w);
  // No y flip on OpenGL ES: checked on Impeller GLES (Flutter 3.50), where
  // the flip the ImageFilter.shader docs suggest turns the screen upside
  // down.
  vec2 uv = clamp(source / uBox, vec2(0.0), vec2(1.0));
  fragColor = texture(uTexture, uv) * fill;
}
