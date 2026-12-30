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

const float GLOW = 0.35;
const vec4 CELL_COLOR = vec4(1.0, 0.95, 0.7, 1.0);

float hash21(vec2 p) {
    p = mod(p, 64.0);
    vec3 p3 = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
    p3 += dot(p3, p3.yzx + 33.33);
    return fract((p3.x + p3.y) * p3.z);
}

float RectSDF(vec2 p, vec2 b, float r) {
    vec2 d = abs(p) - b + vec2(r);
    return min(max(d.x, d.y), 0.0) + length(max(d, 0.0)) - r;
}

void main() {
    vec2 panelSize = max(u_size, vec2(1.0));
    vec2 localPx = FlutterFragCoord().xy;

    vec2 halfSize = panelSize * 0.5;
    float r = clamp(u_radius, 0.0, min(halfSize.x, halfSize.y));

    float outerDist = RectSDF(localPx - halfSize, halfSize, r);

    if (outerDist > 0.75) {
        fragColor = vec4(0.0);
        return;
    }

    vec4 fillCol;
    if (u_progress >= 1.0 || panelSize.x <= 1.0 || panelSize.y <= 1.0) {
        fillCol = u_nextColor;
    } else {
        float autoScale = max(u_scale, 1.0);
        vec2 logicalSize = panelSize / autoScale;
        vec2 uv = clamp(localPx / panelSize, 0.0, 1.0);
        float progress = u_progress;

        float baseCell = 24.0;
        float minCols = 8.0;
        float maxCols = 24.0;

        if (logicalSize.x < 140.0) {
            baseCell = 10.0;
            minCols = 4.0;
            maxCols = 24.0;
        } else if (logicalSize.x < 360.0) {
            baseCell = 15.0;
            minCols = 6.0;
            maxCols = 28.0;
        }

        float maxCellByHeight = max(panelSize.y / 3.0, 4.0 * autoScale);
        float targetCellPx = min(baseCell * autoScale, maxCellByHeight);

        float cols = clamp(floor(panelSize.x / targetCellPx + 0.5), minCols, maxCols);
        float cellSize = panelSize.x / cols;
        float rows = max(floor(panelSize.y / cellSize + 0.5), 2.0);

        vec2 cellSizePx = panelSize / vec2(cols, rows);
        vec2 cell = vec2(
            min(floor(uv.x * cols), cols - 1.0),
            min(floor(uv.y * rows), rows - 1.0)
        );
        vec2 f = fract(uv * vec2(cols, rows));

        float cellCenterX = (cell.x + 0.5) / cols;
        float distFromCenter = abs(cellCenterX - 0.5) * 2.0;
        float jitter = (hash21(cell + vec2(7.0, 13.0)) - 0.5) * 0.60;
        float wave = clamp(distFromCenter * 0.70 + 0.15 + jitter, 0.0, 1.0);

        float born = 0.04 + wave * 0.78;
        float flashDur = 0.10;

        float live = step(born, progress) * (1.0 - step(born + flashDur, progress));
        float env = smoothstep(0.0, 0.04, progress) * (1.0 - smoothstep(0.94, 1.0, progress));

        vec4 col = born <= progress ? u_nextColor : u_prevColor;

        float age = clamp((progress - born) / 0.25, 0.0, 1.0);
        col.rgb *= 1.0 + 0.35 * (1.0 - age) * step(born, progress) * env;

        float borderPx = max(min(cellSizePx.x, cellSizePx.y) * 0.04, 1.0);
        vec2 e = min(f, 1.0 - f) * cellSizePx;
        float edge = clamp(borderPx - min(e.x, e.y), 0.0, 1.0);
        col.rgb *= 1.0 - 0.25 * env * edge;

        vec2 inner = abs(f - 0.5) * cellSizePx;
        float minSide = min(cellSizePx.x, cellSizePx.y);
        float sq = clamp(0.5 * minSide * 0.86 - max(inner.x, inner.y), 0.0, 1.0);
        col.rgb = mix(col.rgb, mix(CELL_COLOR.rgb, col.rgb * 1.8, 0.25), GLOW * live * sq * env);

        fillCol = col;
    }

    float bw = max(u_borderWidth, 0.0);
    float hasBorder = step(0.001, bw) * step(0.001, u_borderColor.a);
    float borderBlend = smoothstep(-bw - 0.5, -bw + 0.5, outerDist) * hasBorder;
    vec4 combined = mix(fillCol, u_borderColor, borderBlend);

    float outerMask = 1.0 - smoothstep(-0.75, 0.75, outerDist);
    float outA = combined.a * outerMask;

    fragColor = vec4(combined.rgb * outA, outA);
}
