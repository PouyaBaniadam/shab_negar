#version 460 core
#include <flutter/runtime_effect.glsl>

// Uniform layout (24 floats total, indices 0..23):
// 0..1   : uResolution (width, height)
// 2      : uTime (elapsed seconds)
// 3      : uIsLight (1.0 = light mode, 0.0 = dark mode)
// 4      : uCurrMoodId (0=default, 1=joyful, 2=calm, 3=grateful, 4=excited, 5=neutral, 6=tired, 7=anxious, 8=sad, 9=angry)
// 5      : uPrevMoodId
// 6      : uTransition (0.0..1.0)
// 7..8   : uTouchOrigin (normalized 0..1 screen coordinates)
// 9..11  : uBaseTop (RGB)
// 12..14 : uBaseBottom (RGB)
// 15..17 : uCurrPrimary (RGB)
// 18..20 : uPrevPrimary (RGB)
// 21..23 : uDefaultSecondary (RGB)

uniform vec2 uResolution;
uniform float uTime;
uniform float uIsLight;
uniform float uCurrMoodId;
uniform float uPrevMoodId;
uniform float uTransition;
uniform vec2 uTouchOrigin;
uniform vec3 uBaseTop;
uniform vec3 uBaseBottom;
uniform vec3 uCurrPrimary;
uniform vec3 uPrevPrimary;
uniform vec3 uDefaultSecondary;

out vec4 fragColor;

// ---------------------------------------------------------------------------
// Fast procedural hashes & noise primitives (mobile GPU friendly)
// ---------------------------------------------------------------------------

float hash21(vec2 p) {
  p = fract(p * vec2(123.34, 456.21));
  p += dot(p, p + 45.32);
  return fract(p.x * p.y);
}

vec2 hash22(vec2 p) {
  float n = hash21(p);
  return vec2(n, hash21(p + n + 19.19));
}

float valueNoise(vec2 p) {
  vec2 i = floor(p);
  vec2 f = fract(p);
  vec2 u = f * f * (3.0 - 2.0 * f);

  float a = hash21(i);
  float b = hash21(i + vec2(1.0, 0.0));
  float c = hash21(i + vec2(0.0, 1.0));
  float d = hash21(i + vec2(1.0, 1.0));

  return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

float fbm3(vec2 p) {
  float v = 0.0;
  float amp = 0.5;
  mat2 rot = mat2(0.8, -0.6, 0.6, 0.8);
  for (int i = 0; i < 3; i++) {
    v += amp * valueNoise(p);
    p = rot * p * 2.02 + vec2(13.7, 7.3);
    amp *= 0.5;
  }
  return v;
}

// Ridged noise for caustic webs, lightning filaments, and molten magma veins
float ridgedNoise(vec2 p) {
  float v = 0.0;
  float amp = 0.55;
  mat2 rot = mat2(0.8, -0.6, 0.6, 0.8);
  for (int i = 0; i < 3; i++) {
    float n = valueNoise(p);
    n = 1.0 - abs(n * 2.0 - 1.0);
    v += n * n * amp;
    p = rot * p * 2.15 + vec2(9.2, 5.4);
    amp *= 0.5;
  }
  return v;
}

// ---------------------------------------------------------------------------
// MOOD 1: JOYFUL (ID = 1.0)
// Volumetric golden crepuscular sunbeams, warm aurora & rising bokeh orbs
// ---------------------------------------------------------------------------

vec3 renderJoyfulScene(vec2 uv, vec2 p, float t) {
  vec3 gold = vec3(1.00, 0.72, 0.08);
  vec3 coral = vec3(1.00, 0.44, 0.34);
  vec3 warmCream = vec3(1.00, 0.92, 0.68);

  vec3 skyTop = mix(
    mix(uBaseTop, vec3(0.24, 0.14, 0.05), 0.72),
    mix(uBaseTop, vec3(1.00, 0.95, 0.84), 0.75),
    uIsLight
  );
  vec3 skyMid = mix(
    mix(uBaseBottom, vec3(0.16, 0.08, 0.06), 0.68),
    mix(uBaseBottom, vec3(1.00, 0.89, 0.72), 0.65),
    uIsLight
  );
  vec3 skyBot = mix(
    mix(uBaseBottom, coral * 0.25, 0.55),
    mix(uBaseBottom, vec3(0.99, 0.83, 0.68), 0.58),
    uIsLight
  );

  vec3 col = mix(skyTop, skyMid, smoothstep(0.0, 0.55, uv.y));
  col = mix(col, skyBot, smoothstep(0.45, 1.0, uv.y));

  vec2 sunPos = vec2(0.32, -0.44);
  vec2 toSun = p - sunPos;
  float sunDist = length(toSun);
  float sunAngle = atan(toSun.y, toSun.x);

  float rayWave1 = sin(sunAngle * 7.0 + t * 0.45 + sin(sunAngle * 3.0 - t * 0.3) * 1.4);
  float rayWave2 = sin(sunAngle * 13.0 - t * 0.65 + cos(sunAngle * 5.0 + t * 0.25));
  float rays = smoothstep(-0.2, 1.0, rayWave1 * 0.6 + rayWave2 * 0.4);
  float rayAtten = exp(-sunDist * 1.15) * (1.0 - smoothstep(0.0, 1.45, uv.y));
  col += mix(gold, warmCream, 0.45) * rays * rayAtten * (uIsLight > 0.5 ? 0.34 : 0.42);

  float sunGlow = exp(-sunDist * 2.1);
  col += mix(gold, warmCream, 0.5) * sunGlow * (uIsLight > 0.5 ? 0.42 : 0.52);

  float caustic = fbm3(p * 2.2 + vec2(t * 0.14, -t * 0.18));
  col += mix(coral, gold, caustic) * caustic * (uIsLight > 0.5 ? 0.14 : 0.20);

  for (int layer = 0; layer < 3; layer++) {
    float fl = float(layer);
    float scale = 3.2 + fl * 1.8;
    float speed = 0.16 + fl * 0.07;

    vec2 gridUv = p * scale;
    gridUv.y += t * speed;
    gridUv.x += sin(t * 0.35 + fl * 2.1) * 0.35;

    vec2 cellId = floor(gridUv);
    vec2 cellUv = fract(gridUv) - 0.5;
    vec2 rnd = hash22(cellId + fl * 37.0);

    vec2 orbPos = (rnd - 0.5) * 0.52;
    orbPos.x += sin(t * (0.8 + rnd.x) + rnd.y * 6.2831) * 0.10;

    float d = length(cellUv - orbPos);
    float radius = mix(0.11, 0.26, rnd.x);

    float disc = 1.0 - smoothstep(radius * 0.35, radius, d);
    float rim = smoothstep(radius * 0.45, radius * 0.85, d) *
                (1.0 - smoothstep(radius * 0.85, radius * 1.05, d));
    float pulse = 0.65 + 0.35 * sin(t * (1.4 + rnd.y) + rnd.x * 6.2831);

    vec3 orbColor = mix(gold, mix(coral, warmCream, rnd.y), rnd.x * 0.7);
    float layerAlpha = (0.28 - fl * 0.06) * pulse * (uIsLight > 0.5 ? 0.75 : 1.0);
    col += orbColor * (disc * 0.75 + rim * 0.55) * layerAlpha;
  }

  return col;
}

// ---------------------------------------------------------------------------
// MOOD 2: CALM (ID = 2.0)
// Zen turquoise-emerald lagoon caustics & 4-second breathing water ripples
// ---------------------------------------------------------------------------

vec3 renderCalmScene(vec2 uv, vec2 p, float t) {
  vec3 emerald = vec3(0.00, 0.77, 0.55);
  vec3 turquoise = vec3(0.16, 0.84, 0.80);
  vec3 deepTeal = vec3(0.02, 0.22, 0.26);

  vec3 bgTop = mix(
    mix(uBaseTop, vec3(0.02, 0.14, 0.17), 0.76),
    mix(uBaseTop, vec3(0.84, 0.97, 0.94), 0.75),
    uIsLight
  );
  vec3 bgBot = mix(
    mix(uBaseBottom, deepTeal, 0.72),
    mix(uBaseBottom, vec3(0.75, 0.94, 0.91), 0.70),
    uIsLight
  );
  vec3 col = mix(bgTop, bgBot, smoothstep(0.0, 1.0, uv.y));

  // Slow 4-second meditative breathing cadence
  float breath = 0.5 + 0.5 * sin(t * 0.78);

  // Concentric zen water ripples from two gentle focal points
  vec2 c1 = vec2(-0.18 + sin(t * 0.18) * 0.08, -0.15 + cos(t * 0.15) * 0.08);
  vec2 c2 = vec2(0.22 + cos(t * 0.14) * 0.08, 0.24 + sin(t * 0.17) * 0.08);
  float d1 = length(p - c1);
  float d2 = length(p - c2);

  float ring1 = sin(d1 * 18.0 - t * 1.35) * exp(-d1 * 1.6);
  float ring2 = sin(d2 * 15.0 - t * 1.15 + 1.4) * exp(-d2 * 1.7);
  float ripples = (ring1 + ring2) * 0.5;

  // Refract coordinates gently with the water ripples
  vec2 waterP = p + vec2(ripples * 0.025, ripples * 0.025);

  // Silky underwater caustic light web
  vec2 warp = vec2(
    fbm3(waterP * 1.8 + vec2(t * 0.09, -t * 0.07)),
    fbm3(waterP * 1.8 + vec2(-t * 0.08, t * 0.06) + 5.2)
  );
  float causticWeb = ridgedNoise(waterP * 2.1 + warp * 0.85 + vec2(0.0, -t * 0.06));
  causticWeb = smoothstep(0.28, 0.92, causticWeb);

  vec3 causticCol = mix(emerald, turquoise, 0.55 + 0.45 * sin(t * 0.4 + uv.x * 2.0));
  col += causticCol * causticWeb * (uIsLight > 0.5 ? 0.24 : 0.30) * (0.85 + 0.3 * breath);

  // Soft specular highlight on the ripple crests
  float crest = smoothstep(0.15, 0.85, ripples + 0.35);
  col += mix(turquoise, vec3(0.90, 1.00, 0.98), 0.5) * crest * (uIsLight > 0.5 ? 0.16 : 0.18);

  // Breathing zen halo in the upper center
  float zenHalo = exp(-length(p - vec2(0.0, -0.12)) * (1.65 - breath * 0.35));
  col += mix(emerald, turquoise, 0.5) * zenHalo * (uIsLight > 0.5 ? 0.22 : 0.26);

  return col;
}

// ---------------------------------------------------------------------------
// MOOD 3: GRATEFUL (ID = 3.0)
// Warm heartbeat lub-dub aura, velvet rose-gold silk & drifting luminous motes
// ---------------------------------------------------------------------------

vec3 renderGratefulScene(vec2 uv, vec2 p, float t) {
  vec3 rose = vec3(1.00, 0.18, 0.49);
  vec3 peachGold = vec3(1.00, 0.68, 0.42);
  vec3 blush = vec3(1.00, 0.86, 0.88);

  vec3 bgTop = mix(
    mix(uBaseTop, vec3(0.20, 0.05, 0.12), 0.74),
    mix(uBaseTop, vec3(1.00, 0.92, 0.95), 0.78),
    uIsLight
  );
  vec3 bgBot = mix(
    mix(uBaseBottom, vec3(0.16, 0.06, 0.10), 0.70),
    mix(uBaseBottom, vec3(1.00, 0.88, 0.84), 0.72),
    uIsLight
  );
  vec3 col = mix(bgTop, bgBot, smoothstep(0.0, 1.0, uv.y));

  // Warm lub-dub heartbeat rhythm radiating from the heart center
  float phase = t * 2.1;
  float beat1 = pow(max(0.0, sin(phase)), 6.0);
  float beat2 = 0.55 * pow(max(0.0, sin(phase - 0.62)), 8.0);
  float heartbeat = clamp(beat1 + beat2, 0.0, 1.0);

  vec2 heartCenter = vec2(0.0, -0.06);
  float distCenter = length(p - heartCenter);

  // Expanding warm aura rings driven by the heartbeat
  float pulseWave = sin(distCenter * 9.0 - t * 2.1) * 0.5 + 0.5;
  float heartGlow = exp(-distCenter * (1.75 - heartbeat * 0.35));
  col += mix(rose, peachGold, 0.45) * heartGlow * (0.28 + heartbeat * 0.18) *
         (uIsLight > 0.5 ? 0.85 : 1.05);
  col += mix(peachGold, blush, 0.5) * pulseWave * exp(-distCenter * 2.1) *
         (uIsLight > 0.5 ? 0.18 : 0.22);

  // Velvet rose-gold silk curtains
  float silkAngle = p.y * 2.4 + sin(p.x * 2.8 + t * 0.32) * 0.65;
  float silkFold = pow(0.5 + 0.5 * sin(silkAngle + fbm3(p * 1.6 + t * 0.12) * 2.2), 2.0);
  col += mix(rose, peachGold, uv.x) * silkFold * (uIsLight > 0.5 ? 0.16 : 0.22);

  // Gentle floating warm ember-petals
  for (int i = 0; i < 2; i++) {
    float fi = float(i);
    vec2 gUv = p * (3.6 + fi * 1.6);
    gUv.y += t * (0.12 + fi * 0.05);
    gUv.x += sin(t * 0.3 + gUv.y * 0.6 + fi) * 0.28;

    vec2 id = floor(gUv);
    vec2 gv = fract(gUv) - 0.5;
    vec2 rnd = hash22(id + fi * 29.0);

    vec2 pos = (rnd - 0.5) * 0.48;
    float d = length(gv - pos);
    float spark = smoothstep(0.16, 0.02, d);
    vec3 sparkCol = mix(rose, mix(peachGold, blush, rnd.y), rnd.x);
    col += sparkCol * spark * (0.24 - fi * 0.06) * (uIsLight > 0.5 ? 0.75 : 1.0);
  }

  return col;
}

// ---------------------------------------------------------------------------
// MOOD 4: EXCITED (ID = 4.0)
// Electric iridescent plasma aurora & twinkling 4-point starburst sparkles
// ---------------------------------------------------------------------------

vec3 renderExcitedScene(vec2 uv, vec2 p, float t) {
  vec3 violet = vec3(0.55, 0.24, 1.00);
  vec3 magenta = vec3(1.00, 0.16, 0.58);
  vec3 cyan = vec3(0.05, 0.90, 1.00);

  vec3 bgTop = mix(
    mix(uBaseTop, vec3(0.11, 0.04, 0.24), 0.78),
    mix(uBaseTop, vec3(0.93, 0.89, 1.00), 0.78),
    uIsLight
  );
  vec3 bgBot = mix(
    mix(uBaseBottom, vec3(0.18, 0.04, 0.22), 0.75),
    mix(uBaseBottom, vec3(0.98, 0.88, 0.97), 0.74),
    uIsLight
  );
  vec3 col = mix(bgTop, bgBot, smoothstep(0.0, 1.0, uv.y));

  // Energetic flowing plasma aurora ribbons
  vec2 q = p;
  q.x += sin(p.y * 3.2 + t * 1.15) * 0.22;
  q.y += cos(p.x * 2.8 - t * 0.95) * 0.18;

  float plasma1 = sin(q.x * 4.5 + t * 1.4) * cos(q.y * 4.0 - t * 1.1);
  float plasma2 = fbm3(q * 2.6 + vec2(t * 0.45, -t * 0.38));
  float aurora = smoothstep(-0.3, 0.95, plasma1 * 0.5 + plasma2 * 0.8);

  // Prism iridescent color cycling
  vec3 prism = 0.5 + 0.5 * cos(vec3(0.0, 2.0, 4.0) + (q.x + q.y) * 2.6 + t * 0.9);
  vec3 auroraCol = mix(mix(violet, magenta, prism.r), cyan, prism.b * 0.65);
  col += auroraCol * aurora * (uIsLight > 0.5 ? 0.30 : 0.44);

  // Twinkling 4-point starburst sparkles
  for (int layer = 0; layer < 2; layer++) {
    float fl = float(layer);
    vec2 sUv = p * (4.2 + fl * 2.4);
    sUv.y += t * (0.20 + fl * 0.08);
    sUv.x += cos(t * 0.4 + fl * 1.7) * 0.25;

    vec2 id = floor(sUv);
    vec2 gv = fract(sUv) - 0.5;
    vec2 rnd = hash22(id + fl * 53.0);

    vec2 starPos = (rnd - 0.5) * 0.44;
    vec2 dVec = gv - starPos;

    // Rotate each star slightly
    float ang = t * (1.2 + rnd.x) + rnd.y * 6.2831;
    float ca = cos(ang);
    float sa = sin(ang);
    vec2 rVec = vec2(ca * dVec.x - sa * dVec.y, sa * dVec.x + ca * dVec.y);

    float dist = length(rVec);
    float core = smoothstep(0.11, 0.0, dist);
    // 4-point star flare rays
    float rays = max(0.0, 1.0 - abs(rVec.x * rVec.y * 140.0)) * smoothstep(0.24, 0.02, dist);
    float twinkle = pow(0.5 + 0.5 * sin(t * (3.2 + rnd.x * 2.5) + rnd.y * 6.2831), 2.2);

    vec3 starCol = mix(cyan, mix(magenta, vec3(1.0), 0.5), rnd.x);
    col += starCol * (core * 0.9 + rays * 0.85) * twinkle * (uIsLight > 0.5 ? 0.32 : 0.48);
  }

  return col;
}

// ---------------------------------------------------------------------------
// MOOD 5: NEUTRAL (ID = 5.0)
// Minimalist Nord stratosphere mist & ultra-soft drifting cloud layers
// ---------------------------------------------------------------------------

vec3 renderNeutralScene(vec2 uv, vec2 p, float t) {
  vec3 slate = vec3(0.39, 0.45, 0.55);
  vec3 silverMist = vec3(0.66, 0.73, 0.82);

  vec3 bgTop = mix(
    mix(uBaseTop, vec3(0.08, 0.11, 0.16), 0.70),
    mix(uBaseTop, vec3(0.92, 0.94, 0.97), 0.75),
    uIsLight
  );
  vec3 bgBot = mix(
    mix(uBaseBottom, vec3(0.12, 0.16, 0.22), 0.68),
    mix(uBaseBottom, vec3(0.86, 0.90, 0.95), 0.72),
    uIsLight
  );
  vec3 col = mix(bgTop, bgBot, smoothstep(0.0, 1.0, uv.y));

  // Horizontal stratosphere cloud bands drifting calmly
  vec2 cloudUv1 = vec2(p.x * 1.2 + t * 0.04, p.y * 2.4);
  vec2 cloudUv2 = vec2(p.x * 2.0 - t * 0.025, p.y * 3.2 + 4.1);

  float cloud1 = fbm3(cloudUv1);
  float cloud2 = fbm3(cloudUv2);
  float mist = smoothstep(0.25, 0.85, cloud1 * 0.6 + cloud2 * 0.4);

  vec3 mistCol = mix(slate, silverMist, cloud1);
  col = mix(col, mistCol, mist * (uIsLight > 0.5 ? 0.22 : 0.26));

  // Soft balanced horizon sheen
  float horizon = exp(-abs(p.y + 0.05) * 3.2);
  col += silverMist * horizon * (uIsLight > 0.5 ? 0.12 : 0.14);

  return col;
}

// ---------------------------------------------------------------------------
// MOOD 6: TIRED (ID = 6.0)
// Nocturnal deep indigo sky, crescent moon halo & slow drowsy blinking stars
// ---------------------------------------------------------------------------

vec3 renderTiredScene(vec2 uv, vec2 p, float t) {
  vec3 indigo = vec3(0.31, 0.27, 0.90);
  vec3 moonLavender = vec3(0.76, 0.78, 0.98);
  vec3 nightNavy = vec3(0.03, 0.04, 0.11);

  vec3 bgTop = mix(
    nightNavy,
    mix(uBaseTop, vec3(0.84, 0.86, 0.96), 0.78),
    uIsLight
  );
  vec3 bgBot = mix(
    mix(nightNavy, indigo * 0.28, 0.65),
    mix(uBaseBottom, vec3(0.78, 0.81, 0.95), 0.75),
    uIsLight
  );
  vec3 col = mix(bgTop, bgBot, smoothstep(0.0, 1.0, uv.y));

  // Slow nocturnal nebula drift
  float nebula = fbm3(p * 1.5 + vec2(t * 0.02, t * 0.015));
  col += indigo * nebula * (uIsLight > 0.5 ? 0.14 : 0.22);

  // Crescent moon & sleepy atmospheric halo in the upper sky
  vec2 moonCenter = vec2(0.25, -0.30 + sin(t * 0.2) * 0.015);
  float dMoon = length(p - moonCenter);
  float dShadow = length(p - (moonCenter + vec2(-0.042, -0.025)));

  float moonDisc = smoothstep(0.095, 0.082, dMoon);
  float shadowCut = smoothstep(0.088, 0.074, dShadow);
  float crescent = clamp(moonDisc - shadowCut * 0.92, 0.0, 1.0);

  float moonHalo = exp(-dMoon * 2.4);
  col += mix(indigo, moonLavender, 0.55) * moonHalo * (uIsLight > 0.5 ? 0.28 : 0.36);
  col += mix(moonLavender, vec3(1.0), 0.6) * crescent * (uIsLight > 0.5 ? 0.42 : 0.65);

  // Drowsy, very slow-blinking starfield
  for (int layer = 0; layer < 2; layer++) {
    float fl = float(layer);
    vec2 stUv = p * (6.5 + fl * 3.5);
    vec2 id = floor(stUv);
    vec2 gv = fract(stUv) - 0.5;
    vec2 rnd = hash22(id + fl * 71.0);

    vec2 starPos = (rnd - 0.5) * 0.65;
    float d = length(gv - starPos);

    // Slow sleepy blink cycle
    float sleepyBlink = smoothstep(-0.2, 0.95, sin(t * (0.45 + rnd.x * 0.4) + rnd.y * 6.2831));
    float star = smoothstep(0.065, 0.01, d) * sleepyBlink;

    // Only render a sparse subset of cells as stars
    float exists = step(0.45, rnd.x);
    col += moonLavender * star * exists * (uIsLight > 0.5 ? 0.28 : 0.48);
  }

  return col;
}

// ---------------------------------------------------------------------------
// MOOD 7: ANXIOUS (ID = 7.0)
// Restless amber-copper turbulent interference waves & pulsing tension veins
// ---------------------------------------------------------------------------

vec3 renderAnxiousScene(vec2 uv, vec2 p, float t) {
  vec3 amber = vec3(1.00, 0.43, 0.00);
  vec3 copper = vec3(0.88, 0.26, 0.08);
  vec3 tenseGold = vec3(1.00, 0.68, 0.22);

  vec3 bgTop = mix(
    mix(uBaseTop, vec3(0.15, 0.07, 0.03), 0.78),
    mix(uBaseTop, vec3(0.99, 0.92, 0.85), 0.76),
    uIsLight
  );
  vec3 bgBot = mix(
    mix(uBaseBottom, vec3(0.11, 0.05, 0.04), 0.76),
    mix(uBaseBottom, vec3(0.97, 0.87, 0.78), 0.72),
    uIsLight
  );
  vec3 col = mix(bgTop, bgBot, smoothstep(0.0, 1.0, uv.y));

  // Uneven, restless pulse modulation
  float jitterTime = t * 1.45 + sin(t * 3.4) * 0.18;

  // Counter-rotating turbulent domain warp
  vec2 w1 = vec2(
    fbm3(p * 2.5 + vec2(jitterTime * 0.35, -jitterTime * 0.28)),
    fbm3(p * 2.5 + vec2(-jitterTime * 0.32, jitterTime * 0.30) + 3.7)
  );
  vec2 warpedP = p + (w1 - 0.5) * 0.35;

  // Interfering wave fields creating restless visual vibration
  float waveA = sin(length(warpedP - vec2(-0.2, -0.1)) * 16.0 - jitterTime * 2.6);
  float waveB = sin(length(warpedP - vec2(0.22, 0.15)) * 18.0 - jitterTime * 2.9 + 1.7);
  float interference = smoothstep(-0.4, 0.9, (waveA + waveB) * 0.5);

  col += mix(copper, amber, interference) * interference * (uIsLight > 0.5 ? 0.22 : 0.30);

  // Tense electric amber veins
  float filaments = ridgedNoise(warpedP * 2.8 + vec2(jitterTime * 0.22, -jitterTime * 0.18));
  filaments = pow(clamp(filaments, 0.0, 1.0), 2.4);
  col += mix(amber, tenseGold, 0.5) * filaments * (uIsLight > 0.5 ? 0.24 : 0.34);

  return col;
}

// ---------------------------------------------------------------------------
// MOOD 8: SAD (ID = 8.0)
// Obsidian charcoal night, cold descending mist & procedural raindrops on glass
// ---------------------------------------------------------------------------

vec3 rainDropLayer(vec2 p, float t, float scale, float seedOffset) {
  vec2 aspect = vec2(2.3, 1.0);
  vec2 uv = p * scale * aspect;
  uv.y -= t * 0.28;

  vec2 gv = fract(uv) - 0.5;
  vec2 id = floor(uv);

  float n = hash21(id + seedOffset);
  t += n * 6.283185;

  float w = p.y * 8.0;
  float x = (n - 0.5) * 0.56;
  x += (0.35 - abs(x)) * sin(3.0 * w) * pow(sin(w), 6.0) * 0.38;
  float y = -sin(t + sin(t + sin(t) * 0.5)) * 0.43;
  y -= (gv.x - x) * (gv.x - x);

  vec2 dropPos = (gv - vec2(x, y)) / aspect;
  float drop = smoothstep(0.055, 0.025, length(dropPos));

  vec2 trailPos = (gv - vec2(x, t * 0.28)) / aspect;
  trailPos.y = (fract(trailPos.y * 8.0) - 0.5) / 8.0;
  float trail = smoothstep(0.028, 0.012, length(trailPos));
  float fogTrail = smoothstep(-0.05, 0.05, dropPos.y);
  fogTrail *= smoothstep(0.5, y, gv.y);
  trail *= fogTrail;
  fogTrail *= smoothstep(0.05, 0.035, abs(dropPos.x));

  vec2 normalOffset = drop * dropPos + trail * trailPos;
  float meniscus = drop * smoothstep(-0.01, 0.04, dropPos.y) + trail * 0.45;
  return vec3(normalOffset, meniscus + fogTrail * 0.22);
}

vec3 renderSadScene(vec2 uv, vec2 p, float t) {
  vec3 obsTop = mix(
    vec3(0.024, 0.030, 0.048),
    vec3(0.76, 0.80, 0.86),
    uIsLight
  );
  vec3 obsMid = mix(
    vec3(0.042, 0.054, 0.082),
    vec3(0.68, 0.73, 0.81),
    uIsLight
  );
  vec3 obsBot = mix(
    vec3(0.018, 0.022, 0.036),
    vec3(0.60, 0.66, 0.75),
    uIsLight
  );

  vec3 rain1 = rainDropLayer(p, t * 0.85, 3.2, 11.3);
  vec3 rain2 = rainDropLayer(p * 1.55 + vec2(1.7, -2.3), t * 0.65, 3.4, 47.9);
  vec2 rainNormal = (rain1.xy + rain2.xy * 0.75) * 1.45;
  float rainSpec = clamp(rain1.z + rain2.z * 0.7, 0.0, 1.0);

  vec2 rUv = clamp(uv + rainNormal, 0.0, 1.0);
  vec2 rP = p + rainNormal;

  vec3 col = mix(obsTop, obsMid, smoothstep(0.0, 0.55, rUv.y));
  col = mix(col, obsBot, smoothstep(0.5, 1.0, rUv.y));

  float mist1 = fbm3(rP * 1.8 + vec2(t * 0.03, -t * 0.09));
  float mist2 = fbm3(rP * 3.4 + vec2(-t * 0.04, -t * 0.14));
  float mist = mist1 * 0.65 + mist2 * 0.35;

  vec3 mistTone = mix(
    vec3(0.16, 0.21, 0.31),
    vec3(0.86, 0.90, 0.95),
    uIsLight
  );
  col = mix(col, mistTone, mist * (uIsLight > 0.5 ? 0.38 : 0.32));

  vec2 moonPos = vec2(-0.24, -0.28);
  float moonGlow = exp(-length(rP - moonPos) * 2.2);
  vec3 moonColor = mix(
    vec3(0.32, 0.42, 0.58),
    vec3(0.92, 0.95, 1.00),
    uIsLight
  );
  col += moonColor * moonGlow * (uIsLight > 0.5 ? 0.26 : 0.24);

  vec2 distantLightPos = vec2(0.28, 0.22 + sin(t * 0.25) * 0.04);
  float distantGlow = exp(-length(rP - distantLightPos) * 2.8);
  col += vec3(0.24, 0.32, 0.46) * distantGlow * (uIsLight > 0.5 ? 0.14 : 0.18);

  vec2 streakUv = rP * vec2(18.0, 2.2);
  streakUv.x += streakUv.y * 0.35;
  streakUv.y -= t * 3.6;
  float distantStreak = smoothstep(0.78, 0.96, valueNoise(streakUv));
  col += moonColor * distantStreak * (uIsLight > 0.5 ? 0.07 : 0.06);

  vec3 dropHighlight = mix(
    vec3(0.56, 0.68, 0.86),
    vec3(0.96, 0.98, 1.00),
    uIsLight
  );
  col += dropHighlight * rainSpec * (uIsLight > 0.5 ? 0.30 : 0.24);

  return col;
}

// ---------------------------------------------------------------------------
// MOOD 9: ANGRY (ID = 9.0)
// Smoldering magma fissures, rising thermal heat distortion & fire embers
// ---------------------------------------------------------------------------

vec3 renderAngryScene(vec2 uv, vec2 p, float t) {
  vec3 crimson = vec3(1.00, 0.12, 0.22);
  vec3 moltenOrange = vec3(1.00, 0.46, 0.05);
  vec3 emberGold = vec3(1.00, 0.82, 0.28);

  vec3 bgTop = mix(
    vec3(0.08, 0.02, 0.03),
    mix(uBaseTop, vec3(0.99, 0.88, 0.89), 0.78),
    uIsLight
  );
  vec3 bgBot = mix(
    vec3(0.22, 0.03, 0.05),
    mix(uBaseBottom, vec3(0.98, 0.80, 0.78), 0.74),
    uIsLight
  );

  // Rising thermal heat-haze distortion
  vec2 heatWarp = vec2(
    sin(p.y * 12.0 - t * 3.8 + p.x * 4.0) * 0.018,
    cos(p.x * 10.0 - t * 3.2) * 0.012
  );
  vec2 hUv = clamp(uv + heatWarp, 0.0, 1.0);
  vec2 hP = p + heatWarp;

  vec3 col = mix(bgTop, bgBot, smoothstep(0.0, 1.0, hUv.y));

  // Furnace glow rising from the bottom of the screen
  float furnace = smoothstep(0.15, 1.05, hUv.y);
  col += mix(crimson, moltenOrange, 0.4) * furnace * (uIsLight > 0.5 ? 0.24 : 0.38);

  // Smoldering magma veins / volcanic fissures
  float cracks = ridgedNoise(hP * 2.4 + vec2(sin(t * 0.3) * 0.2, t * 0.22));
  float magmaMask = pow(clamp(cracks, 0.0, 1.0), 3.0);
  float pulse = 0.75 + 0.25 * sin(t * 2.8 + hP.y * 4.0);
  vec3 magmaCol = mix(crimson, moltenOrange, smoothstep(0.3, 0.9, magmaMask));
  col += magmaCol * magmaMask * pulse * (uIsLight > 0.5 ? 0.28 : 0.46);

  // 3 parallax layers of rising fire embers on turbulent drafts
  for (int layer = 0; layer < 3; layer++) {
    float fl = float(layer);
    float scale = 4.5 + fl * 2.2;
    float speed = 0.48 + fl * 0.18;

    vec2 eUv = hP * scale;
    eUv.y += t * speed;
    eUv.x += sin(t * (1.2 + fl * 0.4) + eUv.y * 0.7) * 0.35;

    vec2 id = floor(eUv);
    vec2 gv = fract(eUv) - 0.5;
    vec2 rnd = hash22(id + fl * 41.0);

    vec2 emberPos = (rnd - 0.5) * 0.52;
    float d = length(gv - emberPos);

    float sparkCore = smoothstep(0.11, 0.01, d);
    float sparkGlow = exp(-d * 9.5);
    float flicker = 0.6 + 0.4 * sin(t * (5.0 + rnd.x * 4.0) + rnd.y * 6.2831);

    vec3 sparkCol = mix(crimson, mix(moltenOrange, emberGold, rnd.y), rnd.x);
    float exists = step(0.28, rnd.x);
    col += sparkCol * (sparkCore * 0.85 + sparkGlow * 0.45) * flicker * exists *
           (uIsLight > 0.5 ? 0.30 : 0.52);
  }

  return col;
}

// ---------------------------------------------------------------------------
// DEFAULT AMBIENT AURORA (ID = 0.0 — HomeScreen & unselected mood)
// ---------------------------------------------------------------------------

vec3 renderDefaultAuroraScene(vec2 uv, vec2 p, float t, vec3 primary) {
  vec3 secondary = uDefaultSecondary;

  vec3 baseA = mix(uBaseTop, primary, uIsLight > 0.5 ? 0.16 : 0.22);
  vec3 baseB = mix(uBaseBottom, secondary, uIsLight > 0.5 ? 0.18 : 0.24);
  vec3 col = mix(baseA, baseB, smoothstep(0.0, 1.0, uv.y * 0.75 + uv.x * 0.25));

  vec2 orb1 = vec2(0.32 + sin(t * 0.32) * 0.10, -0.34 + cos(t * 0.27) * 0.08);
  vec2 orb2 = vec2(-0.34 + cos(t * 0.29) * 0.10, 0.12 + sin(t * 0.35) * 0.10);
  vec2 orb3 = vec2(0.24 + sin(t * 0.24 + 1.5) * 0.12, 0.36 + cos(t * 0.31) * 0.08);

  float g1 = exp(-length(p - orb1) * 1.85);
  float g2 = exp(-length(p - orb2) * 1.95);
  float g3 = exp(-length(p - orb3) * 2.05);

  float opacity = uIsLight > 0.5 ? 0.38 : 0.46;
  col += primary * g1 * opacity;
  col += secondary * g2 * (opacity * 0.85);
  col += mix(primary, secondary, 0.5) * g3 * (opacity * 0.75);

  float ribbon = fbm3(p * 1.85 + vec2(t * 0.11, -t * 0.08));
  col += mix(primary, secondary, ribbon) * ribbon * (uIsLight > 0.5 ? 0.14 : 0.18);

  return col;
}

// ---------------------------------------------------------------------------
// Scene dispatcher for all 9 emotional moods + default ambient state
// ---------------------------------------------------------------------------

vec3 evaluateMoodScene(float moodId, vec2 uv, vec2 p, float t, vec3 primary) {
  if (moodId < 0.5) {
    return renderDefaultAuroraScene(uv, p, t, primary);
  }
  if (moodId < 1.5) {
    return renderJoyfulScene(uv, p, t);
  }
  if (moodId < 2.5) {
    return renderCalmScene(uv, p, t);
  }
  if (moodId < 3.5) {
    return renderGratefulScene(uv, p, t);
  }
  if (moodId < 4.5) {
    return renderExcitedScene(uv, p, t);
  }
  if (moodId < 5.5) {
    return renderNeutralScene(uv, p, t);
  }
  if (moodId < 6.5) {
    return renderTiredScene(uv, p, t);
  }
  if (moodId < 7.5) {
    return renderAnxiousScene(uv, p, t);
  }
  if (moodId < 8.5) {
    return renderSadScene(uv, p, t);
  }
  return renderAngryScene(uv, p, t);
}

// ---------------------------------------------------------------------------
// Main entrypoint with Radial Liquid Shockwave Transition from uTouchOrigin
// ---------------------------------------------------------------------------

void main() {
  vec2 res = max(uResolution, vec2(1.0));
  vec2 fragCoord = FlutterFragCoord().xy;
  vec2 uv = fragCoord / res;
  float minDim = min(res.x, res.y);
  vec2 p = (fragCoord - 0.5 * res) / minDim;

  // Fast path when no mood transition is active
  if (uTransition >= 0.999 || abs(uCurrMoodId - uPrevMoodId) < 0.1) {
    vec3 steadyCol = evaluateMoodScene(uCurrMoodId, uv, p, uTime, uCurrPrimary);
    fragColor = vec4(clamp(steadyCol, 0.0, 1.0), 1.0);
    return;
  }

  // Compute radial distance from the tapped mood button in aspect-corrected space
  vec2 originPx = uTouchOrigin * res;
  vec2 deltaFromTouch = (fragCoord - originPx) / minDim;
  float dist = length(deltaFromTouch);
  vec2 dir = dist > 0.0001 ? (deltaFromTouch / dist) : vec2(0.0, 1.0);

  // Max corner reach in aspect-corrected units
  float maxReach = length(res / minDim) * 1.12;
  float easedProg = 1.0 - pow(1.0 - clamp(uTransition, 0.0, 1.0), 2.4);
  float waveRadius = easedProg * maxReach;

  // Organic liquid edge wobble along the expanding wavefront
  float angle = atan(dir.y, dir.x);
  float edgeWobble = sin(angle * 6.0 + uTime * 5.0) * 0.025 * (1.0 - easedProg);
  float signedDist = (dist + edgeWobble) - waveRadius;

  // Shockwave ring envelope & refractive UV warp
  float ringWidth = 0.18;
  float ringMask = exp(-(signedDist * signedDist) / (ringWidth * ringWidth * 0.32));
  float rippleOsc = sin(signedDist * 28.0 - uTransition * 10.0);
  vec2 warpOffset = dir * ringMask * rippleOsc * 0.032 * (1.0 - easedProg);

  vec2 warpedUv = clamp(uv + warpOffset, 0.0, 1.0);
  vec2 warpedP = p + warpOffset;

  vec3 prevCol = evaluateMoodScene(uPrevMoodId, warpedUv, warpedP, uTime, uPrevPrimary);
  vec3 currCol = evaluateMoodScene(uCurrMoodId, warpedUv, warpedP, uTime, uCurrPrimary);

  // Smooth liquid blend across the expanding wave boundary
  float revealMask = 1.0 - smoothstep(-ringWidth * 0.65, ringWidth * 0.65, signedDist);
  vec3 finalCol = mix(prevCol, currCol, revealMask);

  // Luminous refractive crest along the shockwave ring
  vec3 crestColor = mix(uCurrPrimary, vec3(1.0), uIsLight > 0.5 ? 0.45 : 0.35);
  finalCol += crestColor * ringMask * (1.0 - easedProg) * (uIsLight > 0.5 ? 0.32 : 0.44);

  fragColor = vec4(clamp(finalCol, 0.0, 1.0), 1.0);
}

