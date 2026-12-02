// Pour mask for pour_transition. Written from scratch by Omer Jahangir, 2026.
//
// A liquid front spreads out from uOrigin. Its distance from the origin is
// pushed in and out by smooth value noise so the edge looks viscous, and the
// wobble fades out as the pour settles.
//
// The same program has two modes:
//   uMode.x == 0: mask. Alpha is the area the incoming screen fills, used with
//                 BlendMode.dstIn over the screen.
//   uMode.x == 1: tint. Premultiplied uTint in the band just behind the front,
//                 drawn on top of the masked screen.
//
// Coordinates are local logical pixels. uOffset is subtracted from
// FlutterFragCoord so the same code works for a layer-local mask and for a
// draw on a canvas that is offset from the widget.

#version 460 core
precision highp float;

#include <flutter/runtime_effect.glsl>

uniform vec2 uSize;     // widget size, logical pixels
uniform vec2 uOffset;   // subtracted from the fragment coordinate
uniform vec2 uOrigin;   // pour centre, local logical pixels
uniform vec4 uFront;    // front radius, wobble px, band px, settle 0..1
uniform vec4 uNoise;    // seed, phase, antialias px, mode
uniform vec4 uTint;     // premultiplied tint colour

out vec4 fragColor;

float hash21(vec2 p) {
  vec3 q = fract(vec3(p.x, p.y, p.x) * 0.1031);
  q += dot(q, q.yzx + 33.33);
  return fract((q.x + q.y) * q.z);
}

// Smooth value noise in -1..1.
float valueNoise(vec2 p) {
  vec2 i = floor(p);
  vec2 f = fract(p);
  vec2 u = f * f * (3.0 - 2.0 * f);
  float a = hash21(i);
  float b = hash21(i + vec2(1.0, 0.0));
  float c = hash21(i + vec2(0.0, 1.0));
  float d = hash21(i + vec2(1.0, 1.0));
  return mix(mix(a, b, u.x), mix(c, d, u.x), u.y) * 2.0 - 1.0;
}

// How far the edge is pushed out (+) or pulled in (-) at this point, -1..1.
float edgeNoise(vec2 local, vec2 dir, float seed, float phase) {
  // Sampling the noise on a circle keeps the edge continuous all the way
  // round the origin. Two octaves: broad lobes and smaller drips.
  float lobes = valueNoise(dir * 1.6 + vec2(seed, phase * 0.9));
  float drips = valueNoise(dir * 3.8 + vec2(phase * -1.3, seed * 1.7));
  // A little position-based noise so the edge is not purely radial.
  float body = valueNoise(local / 170.0 + vec2(seed * 0.37, phase * 0.6));
  return lobes * 0.55 + drips * 0.25 + body * 0.2;
}

void main() {
  vec2 local = FlutterFragCoord().xy - uOffset;
  vec2 delta = local - uOrigin;
  float dist = length(delta);
  vec2 dir = delta / max(dist, 0.0001);

  float radius = uFront.x;
  float wobble = uFront.y;
  float band = uFront.z;
  float settle = uFront.w;
  float seed = uNoise.x;
  float phase = uNoise.y;
  float aa = uNoise.z;

  float edge = radius + edgeNoise(local, dir, seed, phase) * wobble;
  // The noise is scaled down near the origin so the start is a clean drop.
  edge = mix(radius, edge, clamp(radius / max(wobble * 3.0, 1.0), 0.0, 1.0));

  float outer = clamp((edge - dist) / aa + 0.5, 0.0, 1.0);
  float inner = clamp((edge - band - dist) / aa + 0.5, 0.0, 1.0);

  if (uNoise.w < 0.5) {
    // Mask: the screen fills everything behind the band. Once settled the
    // whole widget is opaque, whatever the noise does.
    float fill = band > 0.0 ? inner : outer;
    fill = max(fill, settle);
    fragColor = vec4(fill);
  } else {
    // Tint band, with a faint lighter lip right at the front.
    float amount = outer - inner;
    float lip = smoothstep(band * 0.55, 0.0, edge - dist) * outer;
    vec3 rgb = mix(uTint.rgb, vec3(uTint.a), lip * 0.18);
    fragColor = vec4(rgb, uTint.a) * amount * (1.0 - settle);
  }
}
