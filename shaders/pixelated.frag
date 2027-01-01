#version 460 core
#include <flutter/runtime_effect.glsl>

uniform vec2 u_size;
uniform float u_scale;
uniform float u_radius;
uniform float u_progress;
uniform vec4 u_prevColor;
uniform vec4 u_nextColor;
uniform vec4 u_borderColor;
uniform float u_borderWidth;

out vec4 fragColor;

const float RADIUS = 6.5;
const float GLOW = 0.35;
const vec3 CELL_COLOR = vec3(1.0, 0.95, 0.7);

const float LIGHT_STRENGTH = 0.73;
const float BORDER_CONTRAST = 0.25;
const float BLEED_LIGHT_BOOST = 0.060;
const float BOTTOM_RIGHT_RATIO = 0.68;

const float BLEED_DISTANCE = 8.0;
const float WHITENESS = 0.06;
const float BASE_BORDER_STRENGTH = 0.45;

float hash21(vec2 p) {
    p = mod(p, 64.0);
    vec3 p3 = fract(p.xyx * vec3(0.1031, 0.1030, 0.0973));
    p3 += dot(p3, p3.yzx + 33.33);
    return fract((p3.x + p3.y) * p3.z);
}

float RectSDF(vec2 p, vec2 b, float r) {
    vec2 d = abs(p) - b + r;
    return min(max(d.x, d.y), 0.0) + length(max(d, 0.0)) - r;
}

float getLuma(vec3 c) {
    return dot(c, vec3(0.2126, 0.7152, 0.0722));
}

void main() {
    float keepUniforms = (u_scale + u_radius) * 0.0;

    vec2 panelSize = max(u_size, vec2(1.0));
    vec2 localPx = FlutterFragCoord().xy;
    vec2 halfSize = panelSize * 0.5;
    float r = min(RADIUS + keepUniforms, min(halfSize.x, halfSize.y));

    float outerDist = RectSDF(localPx - halfSize, halfSize, r);
    if (outerDist > 0.75) {
        fragColor = vec4(0.0);
        return;
    }

    vec2 invPanelSize = 1.0 / panelSize;
    vec2 normPos = localPx * invPanelSize;
    vec4 fillCol = u_nextColor;

    if (u_progress < 1.0 && panelSize.x > 1.0 && panelSize.y > 1.0) {
        vec2 uv = clamp(normPos, 0.0, 1.0);
        float progress = u_progress;

        float baseCell = 24.0;
        float minCols = 8.0;
        float maxCols = 24.0;
        if (panelSize.x < 140.0) {
            baseCell = 10.0;
            minCols = 4.0;
        } else if (panelSize.x < 360.0) {
            baseCell = 15.0;
            minCols = 6.0;
            maxCols = 28.0;
        }

        float targetCellPx = min(baseCell, max(panelSize.y * 0.333333, 4.0));
        float cols = clamp(floor(panelSize.x / targetCellPx + 0.5), minCols, maxCols);
        float rows = max(floor(panelSize.y / (panelSize.x / cols) + 0.5), 2.0);

        vec2 gridDims = vec2(cols, rows);
        vec2 cellSizePx = panelSize / gridDims;
        vec2 gridPos = uv * gridDims;

        vec2 cell = min(floor(gridPos), gridDims - 1.0);
        vec2 f = fract(gridPos);

        float distFromCenter = abs(((cell.x + 0.5) / cols) - 0.5) * 2.0;
        float jitter = (hash21(cell + vec2(7.0, 13.0)) - 0.5) * 0.60;
        float wave = clamp(distFromCenter * 0.70 + 0.15 + jitter, 0.0, 1.0);

        float born = 0.04 + wave * 0.78;
        float isBorn = step(born, progress);
        float live = isBorn * (1.0 - step(born + 0.10, progress));
        float env = smoothstep(0.0, 0.04, progress) * (1.0 - smoothstep(0.94, 1.0, progress));

        vec3 col = mix(u_prevColor.rgb, u_nextColor.rgb, isBorn);

        float age = clamp((progress - born) * 4.0, 0.0, 1.0);
        col *= 1.0 + 0.35 * (1.0 - age) * isBorn * env;

        float minSide = min(cellSizePx.x, cellSizePx.y);
        float borderPx = max(minSide * 0.04, 1.0);
        vec2 e = min(f, 1.0 - f) * cellSizePx;
        float edge = clamp(borderPx - min(e.x, e.y), 0.0, 1.0);
        col *= 1.0 - 0.25 * env * edge;

        vec2 inner = abs(f - 0.5) * cellSizePx;
        float sq = clamp(minSide * 0.43 - max(inner.x, inner.y), 0.0, 1.0);
        col = mix(col, mix(CELL_COLOR, col * 1.8, 0.25), GLOW * live * sq * env);

        fillCol = vec4(col, mix(u_prevColor.a, u_nextColor.a, isBorn));
    }

    vec4 combined = fillCol;
    float bw = max(u_borderWidth, 0.0);
    float rimPx = max(bw, 1.2);
    float maxEffectDist = max(BLEED_DISTANCE, rimPx + 1.0);

    if (outerDist > -maxEffectDist) {
        float maxCh = max(max(fillCol.r, fillCol.g), fillCol.b);
        float minCh = min(min(fillCol.r, fillCol.g), fillCol.b);
        float invMaxCh = maxCh > 0.001 ? (1.0 / maxCh) : 0.0;
        float bgSaturation = (maxCh - minCh) * invMaxCh;

        vec3 bgHue = maxCh > 0.001 ? (fillCol.rgb * invMaxCh) : vec3(1.0);
        vec3 vividHue = bgHue * mix(bgHue, vec3(1.0), 0.15);
        vec3 highlightTint = mix(vividHue, vec3(1.0), WHITENESS);

        float xScale = mix(1.55, 0.65, smoothstep(160.0, 320.0, panelSize.x));
        vec2 focusScale = vec2(xScale, 1.35);

        float tlRaw = clamp(1.0 - length(normPos * focusScale), 0.0, 1.0);
        float brRaw = clamp(1.0 - length((1.0 - normPos) * focusScale), 0.0, 1.0);
        float tlFocus = (tlRaw * tlRaw) * (0.8 + 0.2 * tlRaw);
        float brFocus = (brRaw * brRaw) * (0.8 + 0.2 * brRaw) * BOTTOM_RIGHT_RATIO;
        float cornerFocus = max(tlFocus, brFocus) * LIGHT_STRENGTH;

        float fillLuma = getLuma(fillCol.rgb);
        float targetBorderLuma = min(fillLuma + BORDER_CONTRAST, 0.92);

        vec3 pureBorderTint = mix(vividHue, vec3(1.0), min(WHITENESS + 0.08, 1.0));
        float pureLuma = max(getLuma(pureBorderTint), 0.001);
        vec3 scaledBorder = pureBorderTint * (targetBorderLuma / pureLuma);

        float overflow = max(max(scaledBorder.r, max(scaledBorder.g, scaledBorder.b)) - 1.0, 0.0);
        vec3 peakBorder = clamp(scaledBorder, 0.0, 1.0);
        float remLuma = max(targetBorderLuma - getLuma(peakBorder), 0.0);
        peakBorder = clamp(peakBorder + (remLuma * 1.15 + overflow * 0.25), 0.0, 1.0);

        float baseBorderLuma = getLuma(u_borderColor.rgb);
        vec3 hueBorder = clamp(vividHue * (baseBorderLuma / max(getLuma(vividHue), 0.001)), 0.0, 1.0);
        vec3 rawTintedBase = mix(u_borderColor.rgb, hueBorder, mix(0.15, 0.72, bgSaturation));
        vec3 softBase = mix(fillCol.rgb, rawTintedBase, BASE_BORDER_STRENGTH);

        vec3 litBorderRgb = mix(softBase, peakBorder, clamp(cornerFocus, 0.0, 1.0));

        float hasBorder = step(0.001, bw) * step(0.001, u_borderColor.a);
        float borderBlend = smoothstep(-bw - 0.5, -bw + 0.5, outerDist) * hasBorder;
        combined = mix(fillCol, vec4(litBorderRgb, u_borderColor.a), borderBlend);

        float rimMask = smoothstep(-rimPx - 1.0, 0.0, outerDist);
        float bleedMask = smoothstep(-BLEED_DISTANCE, -bw, outerDist);

        float totalLift = (rimMask * (BORDER_CONTRAST * 0.30) + bleedMask * BLEED_LIGHT_BOOST) * cornerFocus;
        combined.rgb += highlightTint * totalLift;
    }

    float outA = combined.a * (1.0 - smoothstep(-0.75, 0.75, outerDist));
    fragColor = vec4(combined.rgb * outA, outA);
}
