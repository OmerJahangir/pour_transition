// Pour mask for pour_transition. Written from scratch by Omer Jahangir, 2026.
//
// The output alpha is the area the incoming screen fills, used with
// BlendMode.dstIn over the screen. This is the fallback for renderers without
// ImageFilter.shader; see pour_swirl.frag. Coordinates are local logical
// pixels.

#version 460 core
precision highp float;

#include <flutter/runtime_effect.glsl>
#include "pour_common.glsl"

uniform vec2 uSize;     // widget size, logical pixels
uniform vec2 uOrigin;   // pour centre, local logical pixels
uniform vec4 uFront;    // front radius px, raggedness 0..1, spray 0..1, antialias px
uniform vec4 uShape;    // seed, phase, spin rad, twist rad
uniform vec2 uSpray;    // spray reach px, spray cell px

out vec4 fragColor;

void main() {
  float sd;
  float fill = pourFill(FlutterFragCoord().xy, uOrigin, uFront, uShape, uSpray, sd);
  fragColor = vec4(fill);
}
