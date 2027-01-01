#version 460 core
#include <flutter/runtime_effect.glsl>

uniform vec2 u_size;
uniform float u_time;
uniform vec2 u_pointer;
uniform vec4 u_greenFill;
uniform vec4 u_redFill;
uniform vec4 u_borderColor;
uniform float u_count;
uniform vec4 u_b[40];

out vec4 fragColor;

const float GLOW = 0.45;
const vec3 CELL_COLOR = vec3(1.0, 0.95, 0.7);

const float LIGHT_STRENGTH = 0.95;
const float BORDER_CONTRAST = 0.36;
const float BLEED_LIGHT_BOOST = 0.095;
const float BOTTOM_RIGHT_RATIO = 0.72;
const float BLEED_DISTANCE = 9.0;

const float WHITENESS = 0.09;

const float INNER_HALO_WIDTH = 12.0;
const float INNER_HALO_STRENGTH = 0.16;
const float CORNER_GLOW_MIN_RADIUS = 38.0;
const vec2 LIGHT_DIR = vec2(-0.750757, -0.660579);

float hash21(vec2 p) {
    p = mod(p, 64.0);
    vec3 p3 = fract(p.xyx * vec3(0.1031, 0.1030, 0.0973));
    p3 += dot(p3, p3.yzx + 33.33);
    return fract((p3.x + p3.y) * p3.z);
}

float getLuma(vec3 c) {
    return dot(c, vec3(0.2126, 0.7152, 0.0722));
}

void main() {
    float keepUniforms = (u_size.x + u_borderColor.a) * 0.0;
    vec2 px = FlutterFragCoord().xy;

    float bestD = 10000.0;
    vec2 bestLocal = vec2(0.0);
    float bestDist = 0.0;
    float bestR = 20.0;
    bool bestIsGreen = true;
    float bestFi = 0.0;
    float bestFlipTime = -11.0;
    bool found = false;

    int count = int(u_count);
    for (int i = 0; i < 40; i++) {
        if (i >= count) break;

        vec4 b = u_b[i];
        float meta = b.w;
        if (meta == 0.0) continue;

        float r = b.z;
        float maxReach = r + 16.0;
        vec2 roughDelta = abs(px - b.xy);
        if (roughDelta.x > maxReach || roughDelta.y > maxReach) continue;

        bool isPos = meta > 0.0;
        float absMeta = abs(meta);
        float fi = floor(absMeta * 0.0000025);
        float rem = absMeta - fi * 400000.0;
        float motion = clamp(floor(rem * 0.00285714285) * 0.001, 0.0, 1.0);

        vec2 pos = b.xy;
        if (motion > 0.0) {
            float phase = fi * 1.6180339;
            float speed = 0.85 + mod(fi, 5.0) * 0.12;
            float drift = clamp(r * 0.075, 2.5, 7.0) * motion;
            float wt = u_time * speed;

            pos += vec2(sin(wt + phase), cos(wt * 0.78 + phase)) * drift;

            vec2 pDelta = pos - u_pointer;
            float pDistSq = dot(pDelta, pDelta);
            if (pDistSq < 22500.0 && pDistSq > 0.0001) {
                float invPDist = inversesqrt(pDistSq);
                float push = 1.0 - (pDistSq * invPDist * 0.00666667);
                pos += pDelta * (invPDist * push * push * 10.0 * motion);
            }

            r *= 1.0 + sin(wt * 1.15 + phase) * 0.008 * motion;
        }

        vec2 local = px - pos;
        float distSq = dot(local, local);
        float cullR = r + 1.5;
        if (distSq > cullR * cullR) continue;

        float dist = sqrt(distSq);
        float d = dist - r;

        if (d < bestD) {
            bestD = d;
            bestLocal = local;
            bestDist = dist;
            bestR = r;
            bestIsGreen = isPos;
            bestFi = fi;
            bestFlipTime = mod(rem, 350.0) - 11.0;
            found = true;
        }
    }

    if (!found || bestD > 1.0) {
        fragColor = vec4(0.0);
        return;
    }

    vec3 pureFill = bestIsGreen ? u_greenFill.rgb : u_redFill.rgb;
    vec3 layerFill = pureFill;

    float age = mod(u_time - bestFlipTime + 300.0, 300.0);
    if (bestFlipTime > 0.0 && age >= 0.0 && age < 0.80 && bestD < 0.0) {
        float progress = age * 1.25;
        float invP = 1.0 - progress;
        float eased = 1.0 - invP * invP;

        float diameter = max(bestR * 2.0, 1.0);
        vec2 uv = clamp((bestLocal + bestR) / diameter, 0.0, 1.0);

        float baseCell = clamp(bestR * 0.16, 4.0, 24.0);
        float cols = clamp(floor(diameter / baseCell + 0.5), 6.0, 18.0);
        float cellSizePx = diameter / cols;

        vec2 uvGrid = uv * cols;
        vec2 cell = min(floor(uvGrid), cols - 1.0);
        vec2 f = fract(uvGrid);

        vec2 cellCenterNorm = ((cell + 0.5) / cols) * 2.0 - 1.0;
        float radialDist = min(length(cellCenterNorm), 1.0);
        float rnd = hash21(cell + vec2(bestFi * 3.1, 13.0));
        float born = clamp(0.02 + radialDist * 0.35 + rnd * 0.50, 0.02, 0.86);

        float isBorn = step(born, eased);
        float live = isBorn * (1.0 - step(born + 0.11, eased));
        float env = smoothstep(0.0, 0.04, progress) * (1.0 - smoothstep(0.94, 1.0, progress));

        vec3 prevCol = bestIsGreen ? u_redFill.rgb : u_greenFill.rgb;
        vec3 col = mix(prevCol, pureFill, isBorn);

        float cellAge = clamp((eased - born) * 4.0, 0.0, 1.0);
        col *= 1.0 + 0.40 * (1.0 - cellAge) * isBorn * env;

        float borderPx = max(cellSizePx * 0.04, 1.0);
        vec2 e = min(f, 1.0 - f) * cellSizePx;
        float edge = clamp(borderPx - min(e.x, e.y), 0.0, 1.0);
        col *= 1.0 - 0.25 * env * edge;

        vec2 inner = abs(f - 0.5) * cellSizePx;
        float sq = clamp(0.43 * cellSizePx - max(inner.x, inner.y), 0.0, 1.0);
        col = mix(col, mix(CELL_COLOR, col * 1.8, 0.25), GLOW * live * sq * env);

        layerFill = col;
    }

    vec3 combined = layerFill;
    float haloW = clamp(bestR * 0.45, 3.0, INNER_HALO_WIDTH);
    float maxRimReach = max(haloW, BLEED_DISTANCE + 1.0);

    if (bestD > -maxRimReach) {
        vec2 bestNormal = bestDist > 0.0001 ? (bestLocal / bestDist) : vec2(0.0, -1.0);

        float maxCh = max(max(layerFill.r, layerFill.g), layerFill.b);
        vec3 bgHue = maxCh > 0.001 ? (layerFill / maxCh) : vec3(1.0);
        vec3 vividHue = bgHue * mix(bgHue, vec3(1.0), 0.15);
        vec3 highlightTint = mix(vividHue, vec3(1.0), WHITENESS);

        float innerHaloMask = smoothstep(-haloW, -1.5, bestD);
        vec3 innerHaloColor = mix(highlightTint, pureFill * 1.55 + 0.08, 0.55);
        vec3 withInnerHalo = layerFill + innerHaloColor * (innerHaloMask * innerHaloMask) * INNER_HALO_STRENGTH;

        float cornerEnable = smoothstep(CORNER_GLOW_MIN_RADIUS - 2.0, CORNER_GLOW_MIN_RADIUS + 2.0, bestR);
        float tlRaw = clamp(dot(bestNormal, LIGHT_DIR), 0.0, 1.0);
        float brRaw = clamp(dot(bestNormal, -LIGHT_DIR), 0.0, 1.0);
        float tlFocus = (tlRaw * tlRaw) * (0.6 + 0.4 * tlRaw);
        float brFocus = (brRaw * brRaw) * (0.6 + 0.4 * brRaw) * BOTTOM_RIGHT_RATIO;
        float cornerFocus = max(tlFocus, brFocus) * LIGHT_STRENGTH * cornerEnable;

        float fillLuma = getLuma(layerFill);
        float targetBorderLuma = min(fillLuma + BORDER_CONTRAST, 0.95);
        vec3 pureBorderTint = mix(vividHue, vec3(1.0), min(WHITENESS + 0.10, 1.0));
        float pureLuma = max(getLuma(pureBorderTint), 0.001);
        vec3 scaledBorder = pureBorderTint * (targetBorderLuma / pureLuma);

        float overflow = max(max(scaledBorder.r, max(scaledBorder.g, scaledBorder.b)) - 1.0, 0.0);
        vec3 peakBorder = clamp(scaledBorder, 0.0, 1.0);
        float remLuma = max(targetBorderLuma - getLuma(peakBorder), 0.0);
        peakBorder = clamp(peakBorder + (remLuma * 1.15 + overflow * 0.25), 0.0, 1.0);

        vec3 smallBorder = mix(layerFill * 1.18, peakBorder, 0.22);
        vec3 largeBaseBorder = mix(layerFill * 1.12, peakBorder, 0.08);
        vec3 baseBorder = mix(smallBorder, largeBaseBorder, cornerEnable);

        vec3 litBorderRgb = mix(baseBorder, peakBorder, clamp(cornerFocus, 0.0, 1.0));

        float borderBlend = smoothstep(-2.0, -0.75, bestD);
        combined = mix(withInnerHalo, litBorderRgb, borderBlend);

        float rimPxMask = smoothstep(-2.4, -0.75, bestD);
        float bleedMask = smoothstep(-BLEED_DISTANCE - 1.0, -1.5, bestD);
        float rimLift = rimPxMask * (BORDER_CONTRAST * 0.42) * cornerFocus;
        float bleedLift = bleedMask * BLEED_LIGHT_BOOST * cornerFocus;
        combined += highlightTint * (rimLift + bleedLift);
    }

    float alpha = (1.0 - smoothstep(-0.75, 0.75, bestD)) + keepUniforms;
    fragColor = vec4(combined * alpha, alpha);
}
