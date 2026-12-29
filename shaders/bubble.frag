#version 460 core
#include <flutter/runtime_effect.glsl>

uniform vec2 u_size;
uniform float u_time;
uniform vec2 u_pointer;
uniform vec4 u_greenFill;
uniform vec4 u_greenRim;
uniform vec4 u_redFill;
uniform vec4 u_redRim;
uniform vec4 u_borderColor;
uniform float u_batchOffset;

uniform vec4 u_b0;
uniform vec4 u_b1;
uniform vec4 u_b2;
uniform vec4 u_b3;
uniform vec4 u_b4;
uniform vec4 u_b5;
uniform vec4 u_b6;
uniform vec4 u_b7;
uniform vec4 u_b8;

out vec4 fragColor;

const float MIN_COLS = 4.0;
const float MAX_COLS = 18.0;
const float GLOW = 0.75;
const vec4 CELL_COLOR = vec4(1.0, 0.95, 0.7, 1.0);

float hash21(vec2 p) {
    p = mod(p, 64.0);
    vec3 p3 = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
    p3 += dot(p3, p3.yzx + 33.33);
    return fract((p3.x + p3.y) * p3.z);
}

float smin(float a, float b, float k) {
    float h = clamp(0.5 + 0.5 * (b - a) / k, 0.0, 1.0);
    return mix(b, a, h) - k * h * (1.0 - h);
}

void evalBubble(vec2 px, vec4 b, float localIdx, inout float dGreen, inout float dRed, inout vec3 fillOut, inout float hasFill) {
    float meta = b.w;
    if (meta == 0.0) return;

    vec2 roughDelta = abs(px - b.xy);
    float maxReach = b.z + 24.0;
    if (roughDelta.x > maxReach || roughDelta.y > maxReach) return;

    float fi = u_batchOffset + localIdx;
    bool isPos = meta > 0.0;
    float absMeta = abs(meta);
    float motion = clamp(floor(absMeta / 10000.0) / 100.0, 0.0, 1.0);
    float flipTime = mod(absMeta, 10000.0) - 11.0;

    vec2 pos = b.xy;
    float r = b.z;

    if (motion > 0.0) {
        float phase = fi * 1.6180339;
        float speed = 0.85 + mod(fi, 5.0) * 0.12;
        float drift = clamp(b.z * 0.075, 2.5, 7.0) * motion;

        pos += vec2(sin(u_time * speed + phase), cos(u_time * speed * 0.78 + phase)) * drift;

        vec2 pDelta = pos - u_pointer;
        float pDistSq = dot(pDelta, pDelta);
        if (pDistSq < 22500.0 && pDistSq > 0.0001) {
            float pDist = sqrt(pDistSq);
            float push = 1.0 - (pDist / 150.0);
            pos += (pDelta / pDist) * (push * push * 10.0 * motion);
        }

        r *= 1.0 + sin(u_time * speed * 1.15 + phase) * 0.008 * motion;
    }

    vec2 local = px - pos;
    float d = length(local) - r;

    float age = u_time - flipTime;
    float dur = 0.80;
    if (flipTime > 0.0 && age >= 0.0 && age < dur && d < 0.0) {
        float progress = age / dur;
        vec2 panelSize = vec2(max(r * 2.0, 1.0));
        vec2 uv = clamp((local + r) / panelSize, 0.0, 1.0);

        float cols = clamp(floor(panelSize.x / 24.0 + 0.5), MIN_COLS, MAX_COLS);
        float cellSize = panelSize.x / cols;
        float rows = max(floor(panelSize.y / cellSize + 0.5), 2.0);

        vec2 cellSizePx = panelSize / vec2(cols, rows);
        vec2 cell = vec2(min(floor(uv.x * cols), cols - 1.0), min(floor(uv.y * rows), rows - 1.0));
        vec2 f = fract(uv * vec2(cols, rows));

        float born = 0.05 + hash21(cell + vec2(7.0, 13.0)) * 0.80;
        float flashDur = 0.10;

        float live = step(born, progress) * (1.0 - step(born + flashDur, progress));
        float env = smoothstep(0.0, 0.04, progress) * (1.0 - smoothstep(0.94, 1.0, progress));

        vec3 nextCol = isPos ? u_greenFill.rgb : u_redFill.rgb;
        vec3 prevCol = isPos ? u_redFill.rgb : u_greenFill.rgb;
        vec3 col = born <= progress ? nextCol : prevCol;

        float cellAge = clamp((progress - born) / 0.25, 0.0, 1.0);
        col *= 1.0 + 0.35 * (1.0 - cellAge) * step(born, progress) * env;

        float borderPx = max(min(cellSizePx.x, cellSizePx.y) * 0.04, 1.0);
        vec2 e = min(f, 1.0 - f) * cellSizePx;
        float edge = clamp(borderPx - min(e.x, e.y), 0.0, 1.0);
        col *= 1.0 - 0.25 * env * edge;

        vec2 inner = abs(f - 0.5) * cellSizePx;
        float minSide = min(cellSizePx.x, cellSizePx.y);
        float sq = clamp(0.5 * minSide * 0.86 - max(inner.x, inner.y), 0.0, 1.0);
        col = mix(col, mix(CELL_COLOR.rgb, col * 1.8, 0.25), GLOW * live * sq * env);

        fillOut = col;
        hasFill = 1.0;
    }

    if (isPos) {
        dGreen = smin(dGreen, d, 5.5);
    } else {
        dRed = smin(dRed, d, 5.5);
    }
}

void main() {
    vec2 px = FlutterFragCoord().xy + (u_size * 0.0);

    float dGreen = 10000.0;
    float dRed = 10000.0;
    vec3 fillOut = vec3(0.0);
    float hasFill = 0.0;

    evalBubble(px, u_b0, 0.0, dGreen, dRed, fillOut, hasFill);
    evalBubble(px, u_b1, 1.0, dGreen, dRed, fillOut, hasFill);
    evalBubble(px, u_b2, 2.0, dGreen, dRed, fillOut, hasFill);
    evalBubble(px, u_b3, 3.0, dGreen, dRed, fillOut, hasFill);
    evalBubble(px, u_b4, 4.0, dGreen, dRed, fillOut, hasFill);
    evalBubble(px, u_b5, 5.0, dGreen, dRed, fillOut, hasFill);
    evalBubble(px, u_b6, 6.0, dGreen, dRed, fillOut, hasFill);
    evalBubble(px, u_b7, 7.0, dGreen, dRed, fillOut, hasFill);
    evalBubble(px, u_b8, 8.0, dGreen, dRed, fillOut, hasFill);

    float d = min(dGreen, dRed);
    if (d > 1.0) {
        fragColor = vec4(0.0);
        return;
    }

    bool isGreen = dGreen < dRed;
    vec3 baseFill = hasFill > 0.5 ? fillOut : (isGreen ? u_greenFill.rgb : u_redFill.rgb);
    vec3 rimTint = isGreen ? u_greenRim.rgb : u_redRim.rgb;

    float borderWidth = 2.0;
    float innerEdge = -borderWidth;

    float rimFactor = smoothstep(-14.0, innerEdge, d);
    vec3 fillCol = baseFill + rimTint * (rimFactor * rimFactor * rimFactor) * 0.22;

    float borderBlend = smoothstep(innerEdge - 0.75, innerEdge + 0.75, d);
    vec3 combined = mix(fillCol, u_borderColor.rgb, borderBlend);

    float alpha = 1.0 - smoothstep(-0.75, 0.75, d);
    fragColor = vec4(combined * alpha, alpha);
}
