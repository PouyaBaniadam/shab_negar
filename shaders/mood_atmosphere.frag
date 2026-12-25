#version 460 core
#include <flutter/runtime_effect.glsl>

// Uniform layout (24 floats total, indices 0..23):
// 0..1   : uResolution (width, height)
// 2      : uTime (elapsed seconds)
// 3      : uIsLight (1.0 = light mode, 0.0 = dark mode)
// 4      : uCurrMoodId (0/5=neutral, 1=joyful, 2=calm, 3=grateful, 4=excited,
//                       6=tired, 7=anxious, 8=sad, 9=angry,
//                       10=hopeful, 11=inspired, 12=nostalgic, 13=lonely)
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

float pow5(float x) {
  float x2 = x * x;
  return x2 * x2 * x;
}

float pow6(float x) {
  float x2 = x * x;
  return x2 * x2 * x2;
}

float pow8(float x) {
  float x2 = x * x;
  float x4 = x2 * x2;
  return x4 * x4;
}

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

float fbm2(vec2 p) {
  float v = 0.65 * valueNoise(p);
  p = mat2(0.8, -0.6, 0.6, 0.8) * p * 2.05 + vec2(13.7, 7.3);
  v += 0.35 * valueNoise(p);
  return v;
}

float ridgedNoise(vec2 p) {
  float n1 = 1.0 - abs(valueNoise(p) * 2.0 - 1.0);
  p = mat2(0.8, -0.6, 0.6, 0.8) * p * 2.12 + vec2(9.2, 5.4);
  float n2 = 1.0 - abs(valueNoise(p) * 2.0 - 1.0);
  return n1 * n1 * 0.65 + n2 * n2 * 0.35;
}

// ---------------------------------------------------------------------------
// MOOD 1: JOYFUL (ID = 1.0)
// ---------------------------------------------------------------------------

vec3 renderJoyfulScene(vec2 uv, vec2 p, float t) {
  vec3 gold = vec3(1.00, 0.74, 0.10);
  vec3 coral = vec3(1.00, 0.42, 0.34);
  vec3 warmCream = vec3(1.00, 0.94, 0.72);

  vec3 skyTop = mix(
    mix(uBaseTop, vec3(0.22, 0.12, 0.04), 0.76),
    mix(uBaseTop, vec3(1.00, 0.96, 0.86), 0.78),
    uIsLight
  );
  vec3 skyBot = mix(
    mix(uBaseBottom, coral * 0.24, 0.62),
    mix(uBaseBottom, vec3(0.99, 0.82, 0.66), 0.64),
    uIsLight
  );
  vec3 col = mix(skyTop, skyBot, smoothstep(0.0, 1.0, uv.y));

  vec2 sunPos = vec2(0.32, -0.44);
  vec2 toSun = p - sunPos;
  float sunDist = length(toSun);
  float rayAtten = exp(-sunDist * 1.25) * (1.0 - smoothstep(0.0, 1.40, uv.y));

  if (rayAtten > 0.004) {
    float sunAngle = atan(toSun.y, toSun.x);
    float rayWave = sin(sunAngle * 8.0 + t * 0.48 + sin(sunAngle * 3.0 - t * 0.3) * 1.1);
    float rays = smoothstep(0.28, 0.96, rayWave);
    col += mix(gold, warmCream, 0.50) * rays * rayAtten * (uIsLight > 0.5 ? 0.36 : 0.46);
  }
  col += mix(gold, warmCream, 0.55) * exp(-sunDist * 2.5) * (uIsLight > 0.5 ? 0.42 : 0.54);

  float lightFactor = uIsLight > 0.5 ? 0.78 : 1.0;
  for (int layer = 0; layer < 2; layer++) {
    float fl = float(layer);
    float scale = 3.5 + fl * 2.1;
    vec2 gridUv = p * scale;
    gridUv.y += t * (0.16 + fl * 0.08);
    gridUv.x += sin(t * 0.35 + fl * 2.1) * 0.28;

    vec2 cellId = floor(gridUv);
    vec2 cellUv = fract(gridUv) - 0.5;
    vec2 rnd = hash22(cellId + fl * 37.0);

    vec2 orbPos = (rnd - 0.5) * 0.48;
    float d = length(cellUv - orbPos);
    float radius = mix(0.11, 0.23, rnd.x);

    if (d < radius * 1.04) {
      float disc = 1.0 - smoothstep(radius * 0.78, radius, d);
      float ring = smoothstep(radius * 0.70, radius * 0.90, d) *
                   (1.0 - smoothstep(radius * 0.90, radius * 1.04, d));
      float pulse = 0.65 + 0.35 * sin(t * (1.4 + rnd.y) + rnd.x * 6.2831);
      vec3 orbColor = mix(gold, mix(coral, warmCream, rnd.y), rnd.x * 0.7);
      col += orbColor * max(0.0, disc * 0.18 + ring * 0.34 - fl * 0.04) * pulse * lightFactor;
    }
  }

  return col;
}

// ---------------------------------------------------------------------------
// MOOD 2: CALM (ID = 2.0)
// ---------------------------------------------------------------------------

vec3 renderCalmScene(vec2 uv, vec2 p, float t) {
  vec3 emerald = vec3(0.00, 0.80, 0.58);
  vec3 turquoise = vec3(0.18, 0.88, 0.84);

  vec3 bgTop = mix(
    mix(uBaseTop, vec3(0.02, 0.13, 0.16), 0.78),
    mix(uBaseTop, vec3(0.84, 0.98, 0.95), 0.78),
    uIsLight
  );
  vec3 bgBot = mix(
    mix(uBaseBottom, vec3(0.02, 0.22, 0.25), 0.74),
    mix(uBaseBottom, vec3(0.74, 0.94, 0.91), 0.72),
    uIsLight
  );
  vec3 col = mix(bgTop, bgBot, smoothstep(0.0, 1.0, uv.y));

  float d1 = length(p - vec2(-0.16, -0.14));
  float d2 = length(p - vec2(0.20, 0.22));

  float rWave1 = pow6(max(0.0, sin(d1 * 20.0 - t * 1.45))) * exp(-d1 * 1.7);
  float rWave2 = pow6(max(0.0, sin(d2 * 17.0 - t * 1.20 + 1.4))) * exp(-d2 * 1.8);
  float rippleCrests = rWave1 + rWave2;

  vec2 waterP = p + vec2((rWave1 - rWave2) * 0.02);
  float caustic = ridgedNoise(waterP * 2.4 + vec2(t * 0.09, -t * 0.07));
  caustic = smoothstep(0.55, 0.96, caustic);

  col += mix(emerald, turquoise, 0.6) * (caustic * 0.28 + rippleCrests * 0.34) * (uIsLight > 0.5 ? 0.85 : 1.05);

  float breath = 0.5 + 0.5 * sin(t * 0.78);
  float zenHalo = exp(-length(p - vec2(0.0, -0.12)) * (1.85 - breath * 0.35));
  col += mix(emerald, turquoise, 0.5) * zenHalo * (uIsLight > 0.5 ? 0.18 : 0.24);

  return col;
}

// ---------------------------------------------------------------------------
// MOOD 3: GRATEFUL (ID = 3.0)
// ---------------------------------------------------------------------------

vec3 renderGratefulScene(vec2 uv, vec2 p, float t) {
  vec3 rose = vec3(1.00, 0.20, 0.50);
  vec3 peachGold = vec3(1.00, 0.68, 0.42);
  vec3 blush = vec3(1.00, 0.88, 0.90);

  vec3 bgTop = mix(
    mix(uBaseTop, vec3(0.20, 0.04, 0.11), 0.76),
    mix(uBaseTop, vec3(1.00, 0.92, 0.95), 0.80),
    uIsLight
  );
  vec3 bgBot = mix(
    mix(uBaseBottom, vec3(0.16, 0.05, 0.10), 0.72),
    mix(uBaseBottom, vec3(1.00, 0.88, 0.84), 0.74),
    uIsLight
  );
  vec3 col = mix(bgTop, bgBot, smoothstep(0.0, 1.0, uv.y));

  float phase = t * 2.1;
  float heartbeat = clamp(
    pow6(max(0.0, sin(phase))) + 0.55 * pow8(max(0.0, sin(phase - 0.62))),
    0.0,
    1.0
  );

  float distCenter = length(p - vec2(0.0, -0.06));
  float heartGlow = exp(-distCenter * (1.9 - heartbeat * 0.35));
  col += mix(rose, peachGold, 0.45) * heartGlow * (0.26 + heartbeat * 0.18) *
         (uIsLight > 0.5 ? 0.85 : 1.05);

  float foldPhase = p.y * 3.0 + sin(p.x * 3.2 + t * 0.34) * 0.55;
  float silkCrest = exp(-abs(sin(foldPhase)) * 7.5);
  col += mix(rose, peachGold, uv.x) * silkCrest * (uIsLight > 0.5 ? 0.22 : 0.28);

  vec2 gUv = p * 4.0 + vec2(sin(t * 0.3) * 0.22, t * 0.14);
  vec2 id = floor(gUv);
  vec2 gv = fract(gUv) - 0.5;
  vec2 rnd = hash22(id + 29.0);
  float d = length(gv - (rnd - 0.5) * 0.46);
  if (d < 0.10) {
    float spark = smoothstep(0.10, 0.015, d);
    col += mix(rose, mix(peachGold, blush, rnd.y), rnd.x) * spark * (uIsLight > 0.5 ? 0.22 : 0.30);
  }

  return col;
}

// ---------------------------------------------------------------------------
// MOOD 4: EXCITED (ID = 4.0)
// ---------------------------------------------------------------------------

vec3 renderExcitedScene(vec2 uv, vec2 p, float t) {
  vec3 violet = vec3(0.55, 0.24, 1.00);
  vec3 magenta = vec3(1.00, 0.16, 0.58);
  vec3 cyan = vec3(0.05, 0.92, 1.00);

  vec3 bgTop = mix(
    mix(uBaseTop, vec3(0.10, 0.03, 0.22), 0.80),
    mix(uBaseTop, vec3(0.93, 0.89, 1.00), 0.78),
    uIsLight
  );
  vec3 bgBot = mix(
    mix(uBaseBottom, vec3(0.17, 0.03, 0.21), 0.76),
    mix(uBaseBottom, vec3(0.98, 0.88, 0.97), 0.74),
    uIsLight
  );
  vec3 col = mix(bgTop, bgBot, smoothstep(0.0, 1.0, uv.y));

  vec2 q = p + vec2(sin(p.y * 3.2 + t * 1.15) * 0.18, cos(p.x * 2.8 - t * 0.95) * 0.14);
  float ribbonWave = sin(q.x * 3.8 + t * 1.3 + sin(q.y * 3.0 - t * 0.9));
  float aurora = exp(-abs(ribbonWave) * 5.2);

  vec3 prism = 0.5 + 0.5 * cos(vec3(0.0, 2.0, 4.0) + (q.x + q.y) * 2.8 + t * 0.9);
  vec3 auroraCol = mix(mix(violet, magenta, prism.r), cyan, prism.b * 0.7);
  col += auroraCol * aurora * (uIsLight > 0.5 ? 0.32 : 0.46);

  vec2 sUv = p * 4.8 + vec2(cos(t * 0.4) * 0.22, t * 0.22);
  vec2 id = floor(sUv);
  vec2 gv = fract(sUv) - 0.5;
  vec2 rnd = hash22(id + 53.0);

  vec2 dVec = gv - (rnd - 0.5) * 0.44;
  float dist = length(dVec);
  if (dist < 0.22) {
    float core = smoothstep(0.08, 0.0, dist);
    float rays = max(0.0, 1.0 - abs(dVec.x * dVec.y * 190.0)) * smoothstep(0.22, 0.015, dist);
    float twinkle = 0.5 + 0.5 * sin(t * (3.4 + rnd.x * 2.4) + rnd.y * 6.2831);
    vec3 starCol = mix(cyan, mix(magenta, vec3(1.0), 0.55), rnd.x);
    col += starCol * (core * 0.90 + rays * 0.95) * twinkle * twinkle * (uIsLight > 0.5 ? 0.32 : 0.48);
  }

  return col;
}

// ---------------------------------------------------------------------------
// MOOD 5 (AND DEFAULT 0): NEUTRAL (ID = 5.0 / 0.0)
// ---------------------------------------------------------------------------

vec3 renderNeutralScene(vec2 uv, vec2 p, float t) {
  vec3 slateBlue = vec3(0.38, 0.49, 0.66);
  vec3 silverCyan = vec3(0.56, 0.76, 0.94);
  vec3 pearlGlow = vec3(0.86, 0.93, 1.00);

  vec3 bgTop = mix(
    mix(uBaseTop, vec3(0.06, 0.10, 0.17), 0.78),
    mix(uBaseTop, vec3(0.91, 0.95, 0.99), 0.80),
    uIsLight
  );
  vec3 bgBot = mix(
    mix(uBaseBottom, vec3(0.10, 0.15, 0.24), 0.76),
    mix(uBaseBottom, vec3(0.83, 0.89, 0.96), 0.76),
    uIsLight
  );
  vec3 col = mix(bgTop, bgBot, smoothstep(0.0, 1.0, uv.y));

  float waveCurve = p.y * 2.2 - sin(p.x * 2.5 + t * 0.40) * 0.34 - cos(p.x * 1.4 - t * 0.25) * 0.18;
  float ribbonBody = exp(-abs(waveCurve) * 3.8);
  float ribbonCrest = exp(-abs(waveCurve) * 22.0);
  col += mix(slateBlue, silverCyan, 0.6) * ribbonBody * (uIsLight > 0.5 ? 0.22 : 0.26);
  col += pearlGlow * ribbonCrest * (uIsLight > 0.5 ? 0.28 : 0.36);

  vec2 haloPos = vec2(-0.18 + sin(t * 0.22) * 0.10, -0.28 + cos(t * 0.18) * 0.07);
  col += silverCyan * exp(-length(p - haloPos) * 2.1) * (uIsLight > 0.5 ? 0.22 : 0.28);

  vec2 mUv = p * 5.2 + vec2(t * 0.10, sin(t * 0.24) * 0.18);
  vec2 id = floor(mUv);
  vec2 gv = fract(mUv) - 0.5;
  vec2 rnd = hash22(id + 61.0);
  float d = length(gv - (rnd - 0.5) * 0.48);
  if (d < 0.085) {
    float mote = smoothstep(0.085, 0.015, d);
    float shimmer = 0.55 + 0.45 * sin(t * (1.4 + rnd.y) + rnd.x * 6.2831);
    col += mix(silverCyan, pearlGlow, rnd.y) * mote * shimmer * (uIsLight > 0.5 ? 0.24 : 0.34);
  }

  return col;
}

// ---------------------------------------------------------------------------
// MOOD 6: TIRED (ID = 6.0)
// ---------------------------------------------------------------------------

vec3 renderTiredScene(vec2 uv, vec2 p, float t) {
  vec3 indigo = vec3(0.31, 0.27, 0.90);
  vec3 moonLavender = vec3(0.78, 0.80, 0.99);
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

  float nebula = fbm2(p * 1.5 + vec2(t * 0.02, t * 0.015));
  col += indigo * nebula * (uIsLight > 0.5 ? 0.14 : 0.22);

  vec2 moonCenter = vec2(0.25, -0.30 + sin(t * 0.2) * 0.015);
  float dMoon = length(p - moonCenter);
  float dShadow = length(p - (moonCenter + vec2(-0.042, -0.025)));

  float crescent = clamp(
    smoothstep(0.092, 0.087, dMoon) - smoothstep(0.085, 0.080, dShadow) * 0.96,
    0.0,
    1.0
  );

  col += mix(indigo, moonLavender, 0.55) * exp(-dMoon * 2.8) * (uIsLight > 0.5 ? 0.28 : 0.36);
  col += mix(moonLavender, vec3(1.0), 0.65) * crescent * (uIsLight > 0.5 ? 0.45 : 0.72);

  vec2 stUv = p * 7.5;
  vec2 id = floor(stUv);
  vec2 gv = fract(stUv) - 0.5;
  vec2 rnd = hash22(id + 71.0);
  if (rnd.x >= 0.42) {
    float d = length(gv - (rnd - 0.5) * 0.60);
    if (d < 0.055) {
      float sleepyBlink = smoothstep(-0.1, 0.95, sin(t * (0.45 + rnd.x * 0.4) + rnd.y * 6.2831));
      float star = smoothstep(0.055, 0.01, d) * sleepyBlink;
      col += moonLavender * star * (uIsLight > 0.5 ? 0.30 : 0.54);
    }
  }

  return col;
}

// ---------------------------------------------------------------------------
// MOOD 7: ANXIOUS (ID = 7.0)
// ---------------------------------------------------------------------------

vec3 renderAnxiousScene(vec2 uv, vec2 p, float t) {
  vec3 amber = vec3(1.00, 0.44, 0.00);
  vec3 copper = vec3(0.88, 0.26, 0.08);
  vec3 tenseGold = vec3(1.00, 0.72, 0.26);

  vec3 bgTop = mix(
    mix(uBaseTop, vec3(0.14, 0.06, 0.03), 0.80),
    mix(uBaseTop, vec3(0.99, 0.92, 0.85), 0.78),
    uIsLight
  );
  vec3 bgBot = mix(
    mix(uBaseBottom, vec3(0.11, 0.05, 0.04), 0.78),
    mix(uBaseBottom, vec3(0.97, 0.87, 0.78), 0.74),
    uIsLight
  );
  vec3 col = mix(bgTop, bgBot, smoothstep(0.0, 1.0, uv.y));

  float jitterTime = t * 1.45 + sin(t * 3.4) * 0.18;
  float warpNoise = fbm2(p * 2.4 + vec2(jitterTime * 0.34, -jitterTime * 0.28));
  vec2 warpedP = p + (warpNoise - 0.5) * 0.28;

  float waveA = pow5(max(0.0, sin(length(warpedP - vec2(-0.2, -0.1)) * 18.0 - jitterTime * 2.8)));
  float waveB = pow5(max(0.0, sin(length(warpedP - vec2(0.22, 0.15)) * 20.0 - jitterTime * 3.1 + 1.7)));
  col += mix(copper, amber, 0.6) * (waveA + waveB) * 0.5 * (uIsLight > 0.5 ? 0.26 : 0.34);

  float filaments = ridgedNoise(warpedP * 2.8 + vec2(jitterTime * 0.20, -jitterTime * 0.16));
  float f2 = filaments * filaments;
  filaments = f2 * f2;
  col += mix(amber, tenseGold, 0.55) * filaments * (uIsLight > 0.5 ? 0.30 : 0.42);

  return col;
}

// ---------------------------------------------------------------------------
// MOOD 8: SAD (ID = 8.0) - Early horizontal exit skips ~77% of screen!
// ---------------------------------------------------------------------------

vec3 rainDropLayer(vec2 p, float t, float scale, float seedOffset) {
  vec2 aspect = vec2(2.3, 1.0);
  vec2 uv = p * scale * aspect;
  uv.y -= t * 0.28;

  vec2 gv = fract(uv) - 0.5;
  vec2 id = floor(uv);

  float n = hash21(id + seedOffset);
  float w = p.y * 8.0;
  float sW = sin(w);
  float sW2 = sW * sW;
  float x = (n - 0.5) * 0.56;
  x += (0.35 - abs(x)) * sin(3.0 * w) * (sW2 * sW2 * sW2) * 0.38;

  // Outside horizontal drop/rim/fog-trail envelope (0.046 * 2.3 = 0.1058)
  if (abs(gv.x - x) > 0.115) {
    return vec3(0.0);
  }

  float tLocal = t + n * 6.283185;
  float y = -sin(tLocal + sin(tLocal + sin(tLocal) * 0.5)) * 0.43;
  y -= (gv.x - x) * (gv.x - x);

  vec2 dropPos = (gv - vec2(x, y)) / aspect;
  float dropDist = length(dropPos);
  float drop = smoothstep(0.044, 0.022, dropDist);
  float dropRim = smoothstep(0.046, 0.034, dropDist) * smoothstep(0.020, 0.034, dropDist);

  vec2 trailPos = (gv - vec2(x, tLocal * 0.28)) / aspect;
  trailPos.y = (fract(trailPos.y * 8.0) - 0.5) / 8.0;
  float trail = smoothstep(0.022, 0.010, length(trailPos));
  float fogTrail = smoothstep(-0.04, 0.04, dropPos.y) * smoothstep(0.5, y, gv.y);
  trail *= fogTrail;
  fogTrail *= smoothstep(0.045, 0.030, abs(dropPos.x));

  vec2 normalOffset = drop * dropPos + trail * trailPos;
  float meniscus = drop * smoothstep(-0.01, 0.035, dropPos.y) + dropRim * 0.65 + trail * 0.40;
  return vec3(normalOffset, meniscus + fogTrail * 0.18);
}

vec3 renderSadScene(vec2 uv, vec2 p, float t) {
  vec3 obsTop = mix(vec3(0.024, 0.030, 0.048), vec3(0.76, 0.80, 0.86), uIsLight);
  vec3 obsBot = mix(vec3(0.018, 0.022, 0.036), vec3(0.60, 0.66, 0.75), uIsLight);

  vec3 rain1 = rainDropLayer(p, t * 0.85, 3.2, 11.3);
  vec3 rain2 = rainDropLayer(p * 1.55 + vec2(1.7, -2.3), t * 0.65, 3.4, 47.9);
  vec2 rainNormal = (rain1.xy + rain2.xy * 0.75) * 1.55;
  float rainSpec = clamp(rain1.z + rain2.z * 0.75, 0.0, 1.0);

  vec2 rUv = clamp(uv + rainNormal, 0.0, 1.0);
  vec2 rP = p + rainNormal;

  vec3 col = mix(obsTop, obsBot, smoothstep(0.0, 1.0, rUv.y));

  float mist = fbm2(rP * 1.9 + vec2(t * 0.03, -t * 0.10));
  vec3 mistTone = mix(vec3(0.16, 0.21, 0.31), vec3(0.86, 0.90, 0.95), uIsLight);
  col = mix(col, mistTone, mist * (uIsLight > 0.5 ? 0.36 : 0.30));

  float moonGlow = exp(-length(rP - vec2(-0.24, -0.28)) * 2.4);
  vec3 moonColor = mix(vec3(0.32, 0.42, 0.58), vec3(0.92, 0.95, 1.00), uIsLight);
  col += moonColor * moonGlow * (uIsLight > 0.5 ? 0.26 : 0.24);

  if (rainSpec > 0.002) {
    vec3 dropHighlight = mix(vec3(0.62, 0.75, 0.94), vec3(0.98, 0.99, 1.00), uIsLight);
    col += dropHighlight * rainSpec * (uIsLight > 0.5 ? 0.36 : 0.30);
  }

  return col;
}

// ---------------------------------------------------------------------------
// MOOD 9: ANGRY (ID = 9.0)
// ---------------------------------------------------------------------------

vec3 renderAngryScene(vec2 uv, vec2 p, float t) {
  vec3 crimson = vec3(1.00, 0.12, 0.22);
  vec3 moltenOrange = vec3(1.00, 0.46, 0.05);
  vec3 emberGold = vec3(1.00, 0.84, 0.30);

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

  vec2 heatWarp = vec2(
    sin(p.y * 12.0 - t * 3.8 + p.x * 4.0) * 0.016,
    cos(p.x * 10.0 - t * 3.2) * 0.011
  );
  vec2 hUv = clamp(uv + heatWarp, 0.0, 1.0);
  vec2 hP = p + heatWarp;

  vec3 col = mix(bgTop, bgBot, smoothstep(0.0, 1.0, hUv.y));

  float furnace = smoothstep(0.18, 1.05, hUv.y);
  col += mix(crimson, moltenOrange, 0.4) * furnace * (uIsLight > 0.5 ? 0.24 : 0.38);

  float cracks = ridgedNoise(hP * 2.5 + vec2(sin(t * 0.3) * 0.2, t * 0.22));
  float c2 = cracks * cracks;
  float magmaMask = c2 * c2;
  float pulse = 0.75 + 0.25 * sin(t * 2.8 + hP.y * 4.0);
  vec3 magmaCol = mix(crimson, emberGold, smoothstep(0.35, 0.92, magmaMask));
  col += magmaCol * magmaMask * pulse * (uIsLight > 0.5 ? 0.32 : 0.52);

  float lightFactor = uIsLight > 0.5 ? 0.32 : 0.54;
  for (int layer = 0; layer < 2; layer++) {
    float fl = float(layer);
    vec2 eUv = hP * (4.8 + fl * 2.2);
    eUv.y += t * (0.48 + fl * 0.18);
    eUv.x += sin(t * (1.2 + fl * 0.4) + eUv.y * 0.7) * 0.32;

    vec2 id = floor(eUv);
    vec2 gv = fract(eUv) - 0.5;
    vec2 rnd = hash22(id + fl * 41.0);

    if (rnd.x >= 0.32) {
      float d = length(gv - (rnd - 0.5) * 0.50);
      if (d < 0.36) {
        float spark = smoothstep(0.085, 0.01, d) + exp(-d * 13.0) * 0.50;
        float flicker = 0.6 + 0.4 * sin(t * (5.0 + rnd.x * 4.0) + rnd.y * 6.2831);
        vec3 sparkCol = mix(crimson, mix(moltenOrange, emberGold, rnd.y), rnd.x);
        col += sparkCol * spark * flicker * lightFactor;
      }
    }
  }

  return col;
}

// ---------------------------------------------------------------------------
// MOOD 10: HOPEFUL (ID = 10.0)
// ---------------------------------------------------------------------------

vec3 renderHopefulScene(vec2 uv, vec2 p, float t) {
  vec3 skyBlue = vec3(0.05, 0.65, 0.92);
  vec3 dawnGold = vec3(1.00, 0.78, 0.34);
  vec3 mistAqua = vec3(0.42, 0.92, 0.98);

  vec3 bgTop = mix(
    mix(uBaseTop, vec3(0.03, 0.11, 0.22), 0.80),
    mix(uBaseTop, vec3(0.86, 0.95, 1.00), 0.80),
    uIsLight
  );
  vec3 bgBot = mix(
    mix(uBaseBottom, vec3(0.18, 0.12, 0.10), 0.72),
    mix(uBaseBottom, vec3(1.00, 0.92, 0.82), 0.74),
    uIsLight
  );
  vec3 col = mix(bgTop, bgBot, smoothstep(0.0, 1.0, uv.y));

  float archCurve = (p.y - 0.18) + p.x * p.x * 0.55 - sin(t * 0.35 + p.x * 2.0) * 0.025;
  float horizonGlow = exp(-abs(archCurve) * 4.5);
  float horizonCrisp = exp(-abs(archCurve) * 26.0);
  col += mix(skyBlue, dawnGold, smoothstep(0.45, 0.0, abs(p.x))) * horizonGlow * (uIsLight > 0.5 ? 0.28 : 0.36);
  col += mix(dawnGold, vec3(1.0), 0.55) * horizonCrisp * (uIsLight > 0.5 ? 0.34 : 0.46);

  float beam = pow6(max(0.0, sin((p.x * 1.8 - p.y * 0.9) * 5.0 + t * 0.4)));
  col += mix(mistAqua, dawnGold, uv.y) * beam * (1.0 - uv.y) * (uIsLight > 0.5 ? 0.18 : 0.24);

  return col;
}

// ---------------------------------------------------------------------------
// MOOD 11: INSPIRED (ID = 11.0)
// ---------------------------------------------------------------------------

vec3 renderInspiredScene(vec2 uv, vec2 p, float t) {
  vec3 teal = vec3(0.08, 0.72, 0.65);
  vec3 electricCyan = vec3(0.22, 0.92, 0.96);
  vec3 ideaGold = vec3(1.00, 0.84, 0.36);

  vec3 bgTop = mix(
    mix(uBaseTop, vec3(0.03, 0.13, 0.16), 0.80),
    mix(uBaseTop, vec3(0.85, 0.98, 0.97), 0.78),
    uIsLight
  );
  vec3 bgBot = mix(
    mix(uBaseBottom, vec3(0.05, 0.18, 0.20), 0.76),
    mix(uBaseBottom, vec3(0.80, 0.95, 0.93), 0.74),
    uIsLight
  );
  vec3 col = mix(bgTop, bgBot, smoothstep(0.0, 1.0, uv.y));

  float w1 = p.y * 2.8 - sin(p.x * 3.6 + t * 0.85) * 0.36;
  float w2 = p.y * 2.8 - cos(p.x * 3.2 - t * 0.70) * 0.32;
  float ribbon1 = exp(-abs(w1) * 16.0);
  float ribbon2 = exp(-abs(w2) * 16.0);
  col += electricCyan * ribbon1 * (uIsLight > 0.5 ? 0.28 : 0.38);
  col += mix(teal, ideaGold, 0.6) * ribbon2 * (uIsLight > 0.5 ? 0.24 : 0.34);

  vec2 gUv = p * 5.0 + vec2(-t * 0.12, t * 0.16);
  vec2 id = floor(gUv);
  vec2 gv = fract(gUv) - 0.5;
  vec2 rnd = hash22(id + 91.0);
  if (rnd.y >= 0.38) {
    vec2 dVec = gv - (rnd - 0.5) * 0.45;
    float dist = length(dVec);
    if (dist < 0.18) {
      float glint = smoothstep(0.075, 0.0, dist) +
                    max(0.0, 1.0 - abs(dVec.x * dVec.y * 220.0)) * smoothstep(0.18, 0.02, dist);
      float pulse = 0.5 + 0.5 * sin(t * (2.6 + rnd.x * 2.0) + rnd.y * 6.2831);
      col += mix(electricCyan, ideaGold, rnd.x) * glint * pulse * (uIsLight > 0.5 ? 0.30 : 0.46);
    }
  }

  return col;
}

// ---------------------------------------------------------------------------
// MOOD 12: NOSTALGIC (ID = 12.0)
// ---------------------------------------------------------------------------

vec3 renderNostalgicScene(vec2 uv, vec2 p, float t) {
  vec3 terracotta = vec3(0.88, 0.48, 0.37);
  vec3 warmAmber = vec3(0.98, 0.72, 0.38);
  vec3 duskPlum = vec3(0.42, 0.24, 0.46);

  vec3 bgTop = mix(
    mix(uBaseTop, vec3(0.13, 0.07, 0.14), 0.80),
    mix(uBaseTop, vec3(0.98, 0.92, 0.89), 0.78),
    uIsLight
  );
  vec3 bgBot = mix(
    mix(uBaseBottom, vec3(0.20, 0.10, 0.08), 0.76),
    mix(uBaseBottom, vec3(0.99, 0.85, 0.78), 0.74),
    uIsLight
  );
  vec3 col = mix(bgTop, bgBot, smoothstep(0.0, 1.0, uv.y));

  float streakDist = abs((p.x * 0.7 + p.y * 0.7) + sin(t * 0.22) * 0.12);
  float flareCore = exp(-streakDist * 14.0);
  float flareGlow = exp(-streakDist * 3.5);
  col += mix(duskPlum, terracotta, 0.65) * flareGlow * (uIsLight > 0.5 ? 0.20 : 0.26);
  col += warmAmber * flareCore * (uIsLight > 0.5 ? 0.24 : 0.32);

  vec2 dUv = p * 4.6 + vec2(t * 0.06, -t * 0.05);
  vec2 id = floor(dUv);
  vec2 gv = fract(dUv) - 0.5;
  vec2 rnd = hash22(id + 113.0);
  float d = length(gv - (rnd - 0.5) * 0.48);
  if (d < 0.09) {
    float mote = smoothstep(0.09, 0.02, d);
    float shimmer = 0.55 + 0.45 * sin(t * (1.1 + rnd.y) + rnd.x * 6.2831);
    col += mix(terracotta, warmAmber, rnd.y) * mote * shimmer * (uIsLight > 0.5 ? 0.24 : 0.34);
  }

  return col;
}

// ---------------------------------------------------------------------------
// MOOD 13: LONELY (ID = 13.0)
// ---------------------------------------------------------------------------

vec3 renderLonelyScene(vec2 uv, vec2 p, float t) {
  vec3 sapphire = vec3(0.12, 0.24, 0.58);
  vec3 coldIce = vec3(0.58, 0.78, 1.00);

  vec3 bgTop = mix(
    vec3(0.015, 0.025, 0.075),
    mix(uBaseTop, vec3(0.80, 0.86, 0.96), 0.78),
    uIsLight
  );
  vec3 bgBot = mix(
    vec3(0.03, 0.06, 0.16),
    mix(uBaseBottom, vec3(0.70, 0.78, 0.92), 0.74),
    uIsLight
  );
  vec3 col = mix(bgTop, bgBot, smoothstep(0.0, 1.0, uv.y));

  float horiz = p.y - 0.24;
  float line = exp(-abs(horiz) * 32.0);
  float glow = exp(-abs(horiz) * 5.0);
  col += sapphire * glow * (uIsLight > 0.5 ? 0.22 : 0.32);
  col += coldIce * line * (uIsLight > 0.5 ? 0.28 : 0.38);

  if (p.y <= 0.22) {
    vec2 stUv = p * 8.0;
    vec2 id = floor(stUv);
    vec2 gv = fract(stUv) - 0.5;
    vec2 rnd = hash22(id + 137.0);
    if (rnd.x >= 0.58) {
      float d = length(gv - (rnd - 0.5) * 0.55);
      if (d < 0.05) {
        float star = smoothstep(0.05, 0.008, d);
        float blink = 0.5 + 0.5 * sin(t * (0.6 + rnd.y * 0.5) + rnd.x * 6.2831);
        col += coldIce * star * blink * (uIsLight > 0.5 ? 0.34 : 0.62);
      }
    }
  }

  return col;
}

// ---------------------------------------------------------------------------
// Scene dispatcher
// ---------------------------------------------------------------------------

vec3 evaluateMoodScene(float moodId, vec2 uv, vec2 p, float t) {
  if (moodId < 0.5) return renderNeutralScene(uv, p, t);
  if (moodId < 1.5) return renderJoyfulScene(uv, p, t);
  if (moodId < 2.5) return renderCalmScene(uv, p, t);
  if (moodId < 3.5) return renderGratefulScene(uv, p, t);
  if (moodId < 4.5) return renderExcitedScene(uv, p, t);
  if (moodId < 5.5) return renderNeutralScene(uv, p, t);
  if (moodId < 6.5) return renderTiredScene(uv, p, t);
  if (moodId < 7.5) return renderAnxiousScene(uv, p, t);
  if (moodId < 8.5) return renderSadScene(uv, p, t);
  if (moodId < 9.5) return renderAngryScene(uv, p, t);
  if (moodId < 10.5) return renderHopefulScene(uv, p, t);
  if (moodId < 11.5) return renderInspiredScene(uv, p, t);
  if (moodId < 12.5) return renderNostalgicScene(uv, p, t);
  return renderLonelyScene(uv, p, t);
}

// ---------------------------------------------------------------------------
// Main entrypoint (no atan, no pow, dual-scene short-circuit outside ring)
// ---------------------------------------------------------------------------

void main() {
  vec2 res = max(uResolution, vec2(1.0));
  vec2 fragCoord = FlutterFragCoord().xy;
  vec2 uv = fragCoord / res;
  float minDim = min(res.x, res.y);
  vec2 p = (fragCoord - 0.5 * res) / minDim;

  if (uTransition >= 0.999 || abs(uCurrMoodId - uPrevMoodId) < 0.1) {
    vec3 steadyCol = evaluateMoodScene(uCurrMoodId, uv, p, uTime);
    fragColor = vec4(clamp(steadyCol, 0.0, 1.0), 1.0);
    return;
  }

  vec2 originPx = uTouchOrigin * res;
  vec2 deltaFromTouch = (fragCoord - originPx) / minDim;
  float dist = length(deltaFromTouch);
  vec2 dir = dist > 0.0001 ? (deltaFromTouch / dist) : vec2(0.0, 1.0);

  float maxReach = length(res / minDim) * 1.12;
  float inv = 1.0 - clamp(uTransition, 0.0, 1.0);
  float easedProg = 1.0 - inv * inv * inv;
  float waveRadius = easedProg * maxReach;

  // Exact trig identity for sin(6*theta + phase) without atan()
  float c1 = dir.x;
  float s1 = dir.y;
  float c3 = 4.0 * c1 * c1 * c1 - 3.0 * c1;
  float s3 = 3.0 * s1 - 4.0 * s1 * s1 * s1;
  float sin6 = 2.0 * s3 * c3;
  float cos6 = c3 * c3 - s3 * s3;
  float phase = uTime * 5.0;
  float edgeWobble = (sin6 * cos(phase) + cos6 * sin(phase)) * 0.025 * (1.0 - easedProg);
  float signedDist = (dist + edgeWobble) - waveRadius;

  float ringWidth = 0.16;
  float revealMask = 1.0 - smoothstep(-ringWidth * 0.60, ringWidth * 0.60, signedDist);

  float ringMask = 0.0;
  vec2 warpOffset = vec2(0.0);
  if (abs(signedDist) < ringWidth * 1.5) {
    ringMask = exp(-(signedDist * signedDist) / (ringWidth * ringWidth * 0.28));
    float rippleOsc = sin(signedDist * 30.0 - uTransition * 10.0);
    warpOffset = dir * ringMask * rippleOsc * 0.028 * (1.0 - easedProg);
  }

  vec2 warpedUv = clamp(uv + warpOffset, 0.0, 1.0);
  vec2 warpedP = p + warpOffset;

  vec3 finalCol;
  if (revealMask <= 0.001) {
    finalCol = evaluateMoodScene(uPrevMoodId, warpedUv, warpedP, uTime);
  } else if (revealMask >= 0.999) {
    finalCol = evaluateMoodScene(uCurrMoodId, warpedUv, warpedP, uTime);
  } else {
    vec3 prevCol = evaluateMoodScene(uPrevMoodId, warpedUv, warpedP, uTime);
    vec3 currCol = evaluateMoodScene(uCurrMoodId, warpedUv, warpedP, uTime);
    finalCol = mix(prevCol, currCol, revealMask);
  }

  if (ringMask > 0.001) {
    vec3 crestColor = mix(uCurrPrimary, vec3(1.0), uIsLight > 0.5 ? 0.48 : 0.38);
    finalCol += crestColor * ringMask * (1.0 - easedProg) * (uIsLight > 0.5 ? 0.34 : 0.48);
  }

  fragColor = vec4(clamp(finalCol, 0.0, 1.0), 1.0);
}