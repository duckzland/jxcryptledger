#version 460 core
#include <flutter/runtime_effect.glsl>

uniform vec2 u_size;
uniform float u_time;
uniform vec4 u_bgColor;
uniform vec4 u_gridColor;

out vec4 fragColor;

float hash21(vec2 p) {
    p = fract(p * vec2(123.34, 456.21));
    p += dot(p, p + 45.32);
    return fract(p.x * p.y);
}

vec3 paletteColor(int idx) {
    if (idx == 0) return vec3(0.000, 0.533, 0.859);
    if (idx == 1) return vec3(0.000, 0.839, 0.584);
    if (idx == 2) return vec3(0.298, 0.475, 0.686);
    return vec3(0.604, 0.518, 0.722);
}

vec3 samplePalette(float t) {
    float idx = mod(t, 4.0);
    int i0 = int(floor(idx));
    int i1 = int(mod(float(i0 + 1), 4.0));
    return mix(paletteColor(i0), paletteColor(i1), smoothstep(0.0, 1.0, fract(idx)));
}

void main() {
    vec2 size = max(u_size, vec2(1.0));
    vec2 px = FlutterFragCoord().xy;
    vec2 uv = px / size;

    vec3 col = u_bgColor.rgb;

    vec2 orb1Pos = vec2(
        0.15 + 0.10 * sin(u_time * 0.35),
        0.18 + 0.08 * cos(u_time * 0.28)
    ) * size;
    vec2 orb2Pos = vec2(
        0.85 + 0.09 * cos(u_time * 0.31),
        0.82 + 0.08 * sin(u_time * 0.25)
    ) * size;
    vec2 orb3Pos = vec2(
        0.52 + 0.15 * sin(u_time * 0.22 + 1.4),
        0.38 + 0.12 * cos(u_time * 0.26 + 0.8)
    ) * size;

    float maxDim = max(size.x, size.y);
    float glow1 = pow(clamp(1.0 - length(px - orb1Pos) / (maxDim * 0.55), 0.0, 1.0), 2.1) * 0.22;
    float glow2 = pow(clamp(1.0 - length(px - orb2Pos) / (maxDim * 0.52), 0.0, 1.0), 2.2) * 0.16;
    float glow3 = pow(clamp(1.0 - length(px - orb3Pos) / (maxDim * 0.48), 0.0, 1.0), 2.3) * 0.14;

    col += paletteColor(0) * glow1;
    col += paletteColor(1) * glow2;
    col += paletteColor(3) * glow3;

    float spacing = 36.0;
    vec2 wave = vec2(
        sin(uv.y * 5.0 + u_time * 0.55) * 4.5,
        cos(uv.x * 5.0 + u_time * 0.45) * 4.5
    );
    vec2 gridCoord = (px + wave + vec2(u_time * 6.0, u_time * 4.0)) / spacing;
    vec2 f = fract(gridCoord);

    vec2 distToLine = min(f, 1.0 - f) * spacing;
    float lineMask = 1.0 - smoothstep(0.0, 1.35, min(distToLine.x, distToLine.y));

    float edgeFade = smoothstep(0.0, 0.14, uv.x) * smoothstep(1.0, 0.86, uv.x) *
                     smoothstep(0.0, 0.14, uv.y) * smoothstep(1.0, 0.86, uv.y);

    float sweep = (uv.x * 2.5 - uv.y * 2.0) + u_time * 0.35;
    vec3 dynamicGridCol = mix(u_gridColor.rgb, samplePalette(sweep), 0.24);

    col = mix(col, dynamicGridCol, lineMask * 0.25 * edgeFade);

    vec2 nearestNode = floor(gridCoord + 0.5);
    float nodeDist = length((gridCoord - nearestNode) * spacing);
    float seed = hash21(nearestNode);

    float phase = u_time * 1.5 + seed * 6.2831853;
    float cycle = floor((phase + 1.5707963) / 6.2831853);
    float cycleSeed = hash21(nearestNode + vec2(cycle * 13.7, cycle * 31.3));
    float colorSeed = hash21(nearestNode + vec2(cycle * 27.1 + 17.3, 29.1));

    float pulse = pow(max(0.0, sin(phase)), 8.0);
    float radiusScale = mix(0.55, 2.35, cycleSeed) * mix(0.65, 1.0, pulse);

    float coreDot = 1.0 - smoothstep(0.8 * radiusScale, 2.2 * radiusScale, nodeDist);
    float haloDot = (1.0 - smoothstep(1.4 * radiusScale, 6.2 * radiusScale, nodeDist)) * 0.45;
    float nodeIntensity = (coreDot + haloDot) * pulse * edgeFade;

    int colorIndex = int(floor(mod(colorSeed * 4.0, 4.0)));
    vec3 dotColor = paletteColor(colorIndex);

    col += dotColor * nodeIntensity * 0.85;

    float dither = (hash21(px + fract(u_time)) - 0.5) / 255.0;
    col += dither;

    fragColor = vec4(col, 1.0);
}
