// Shared pour shape for pour_transition's shaders. Written from scratch by
// Omer Jahangir, 2026.
//
// A splashy liquid front opens out from an origin like a wheel: a lobed
// shape that zooms up from the tap while it turns and unwinds, then comes to
// rest. Around the front a spray of small streaks breaks it up: holes in the
// liquid just behind the front and droplets just ahead of it.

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

// Two octaves only: broad, rounded shapes without small wiggles, roughly
// -1..1.
float smoothFbm(vec2 p) {
  return valueNoise(p) * 0.72 + valueNoise(p * 2.03 + vec2(17.1, 9.2)) * 0.28;
}

vec2 rotate(vec2 v, float a) {
  float c = cos(a);
  float s = sin(a);
  return vec2(c * v.x - s * v.y, s * v.x + c * v.y);
}

// How far the edge is pushed out (+) or pulled in (-) here, roughly -1..1.
//
// [rel] is the position relative to the origin divided by the front radius,
// so the front sits near length(rel) == 1 and the shape keeps its look as it
// grows: the whole splash zooms out from the tap instead of sprouting new
// detail at its edge. [spin] turns the pattern about the origin and [twist]
// turns it more the further out it is, so the lobes curl like the arms of a
// wheel that unwinds as the pour opens.
float edgeNoise(vec2 rel, float seed, float spin, float twist, float phase) {
  float r = length(rel);
  vec2 p = rotate(rel, spin + twist * r);
  vec2 dir = p / max(r, 0.0001);
  // Lobes: smooth noise around the circle, drifting slightly with distance
  // so each lobe leans into a curve.
  float lobes = smoothFbm(dir * 1.9 + vec2(seed, seed * 0.7) + r * 0.4);
  // Body: gently domain-warped noise for uneven, rounded bulges.
  vec2 q = p * 2.2 + vec2(seed * 0.31, seed * 0.17);
  vec2 warp = vec2(
    smoothFbm(q + vec2(phase, 0.0)),
    smoothFbm(q + vec2(5.2, 1.3 - phase))
  );
  float body = smoothFbm(q * 0.8 + warp * 0.6);
  return lobes * 0.75 + body * 0.25;
}

// A field of short streaks, one at most per cell, with random length,
// thickness and angle. Returns coverage 0..1. A cell shows its streak when
// its random value is under [density], so streaks pop in and out as the
// density changes rather than fading.
float streaks(vec2 p, float cell, float density, float seed) {
  vec2 id = floor(p / cell);
  vec2 f = p - id * cell;
  float h = hash21(id + seed);
  if (h >= density) {
    return 0.0;
  }
  float h2 = hash21(id + seed + 7.7);
  float h3 = hash21(id + seed + 3.1);
  float angle = hash21(id + seed + 11.3) * 6.2831853;
  vec2 d = vec2(cos(angle), sin(angle));
  vec2 centre = cell * (0.3 + 0.4 * vec2(h2, h3));
  float halfLen = cell * (0.05 + 0.22 * h2);
  float halfWidth = 1.1 + 1.6 * h3;
  vec2 v = f - centre;
  float along = clamp(dot(v, d), -halfLen, halfLen);
  float off = length(v - d * along);
  return clamp(halfWidth - off + 0.5, 0.0, 1.0);
}

// The pour at [local] (logical pixels). Returns the fill, 0..1, and writes
// the signed distance to the front to [sd]: positive inside the liquid,
// negative ahead of it.
//
// front: radius px, raggedness 0..1, spray 0..1, antialias px
// shape: seed, phase, spin rad, twist rad
// spray: spray reach px, spray cell px
float pourFill(vec2 local, vec2 origin, vec4 front, vec4 shape, vec2 spray,
               out float sd) {
  vec2 delta = local - origin;
  float dist = length(delta);
  float radius = front.x;
  float n = edgeNoise(delta / max(radius, 0.0001), shape.x, shape.z, shape.w,
                      shape.y);
  // The edge moves in proportion to the radius, so a small pour is a small
  // copy of a big one.
  sd = radius * (1.0 + n * front.y) - dist;
  float fill = clamp(sd / front.w + 0.5, 0.0, 1.0);

  // Spray density: strongest right at the front, gone spray.x away from it.
  float behind = front.z * smoothstep(spray.x, 0.0, sd) * step(0.0, sd);
  float ahead = front.z * smoothstep(spray.x * 0.3, 0.0, -sd) * step(sd, 0.0);
  float holes = streaks(local, spray.y, behind * 0.4, shape.x);
  float drops = streaks(local + spray.y * 0.5, spray.y * 1.15, ahead * 0.3,
                        shape.x + 29.0);
  return max(fill * (1.0 - holes), drops);
}
