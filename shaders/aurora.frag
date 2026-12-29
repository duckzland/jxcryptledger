#version 460 core
#include <flutter/runtime_effect.glsl>

uniform vec2 u_size;
uniform float u_time;
uniform vec4 u_bgColor;
uniform vec4 u_primaryColor;
uniform vec4 u_secondaryColor;
uniform vec4 u_gridColor;

out vec4 fragColor;

float hash21(vec2 p) {
    p = fract(p * vec2(123.34, 456.21));
    p += dot(p, p + 45.32);
    return fract(p.x * p.y);
}

void main() {
    vec2 size = max(u_size, vec2(1.0));
    vec2 px = FlutterFragCoord().xy;
    vec2 uv = px / size;

    vec3 col = u_bgColor.rgb;

    vec2 orb1Pos = vec2(
        0.12 + 0.08 * sin(u_time * 0.35),
        0.15 + 0.07 * cos(u_time * 0.28)
    ) * size;
    vec2 orb2Pos = vec2(
        0.88 + 0.08 * cos(u_time * 0.31),
        0.85 + 0.07 * sin(u_time * 0.25)
    ) * size;

    float maxDim = max(size.x, size.y);
    float d1 = length(px - orb1Pos) / (maxDim * 0.55);
    float d2 = length(px - orb2Pos) / (maxDim * 0.55);

    float glow1 = pow(clamp(1.0 - d1, 0.0, 1.0), 2.2) * 0.22;
    float glow2 = pow(clamp(1.0 - d2, 0.0, 1.0), 2.2) * 0.20;

    col += u_primaryColor.rgb * glow1;
    col += u_secondaryColor.rgb * glow2;

    float spacing = 36.0;
    vec2 wave = vec2(
        sin(uv.y * 5.0 + u_time * 0.55) * 4.5,
        cos(uv.x * 5.0 + u_time * 0.45) * 4.5
    );
    vec2 gridCoord = (px + wave + vec2(u_time * 6.0, u_time * 4.0)) / spacing;
    vec2 f = fract(gridCoord);

    vec2 distToLine = min(f, 1.0 - f) * spacing;
    float lineMask = 1.0 - smoothstep(0.0, 1.35, min(distToLine.x, distToLine.y));

    float edgeFade = smoothstep(0.0, 0.15, uv.x) * smoothstep(1.0, 0.85, uv.x) *
                     smoothstep(0.0, 0.15, uv.y) * smoothstep(1.0, 0.85, uv.y);

    col = mix(col, u_gridColor.rgb, lineMask * 0.22 * edgeFade);

    vec2 nearestNode = floor(gridCoord + 0.5);
    float nodeDist = length((gridCoord - nearestNode) * spacing);
    float seed = hash21(nearestNode);
    float pulse = pow(max(0.0, sin(u_time * 1.4 + seed * 6.2831)), 10.0);
    float nodeDot = (1.0 - smoothstep(1.0, 3.2, nodeDist)) * pulse * edgeFade;

    col += mix(u_primaryColor.rgb, u_secondaryColor.rgb, seed) * nodeDot * 0.65;

    float dither = (hash21(px + fract(u_time)) - 0.5) / 255.0;
    col += dither;

    fragColor = vec4(col, 1.0);
}
