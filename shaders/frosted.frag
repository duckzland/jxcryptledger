#version 460 core
#include <flutter/runtime_effect.glsl>

uniform vec2 u_size;
uniform vec4 u_tintColor;
uniform vec4 u_borderColor;

out vec4 fragColor;

const float RADIUS = 8.0;
const float HALF_BORDER = 0.5;
const float LIGHT_STRENGTH = 0.7;

float hash21(vec2 p) {
    p = fract(p * vec2(234.34, 435.345));
    p += dot(p, p + 34.23);
    return fract(p.x * p.y);
}

float RectSDF(vec2 p, vec2 b, float r) {
    vec2 d = abs(p) - b + vec2(r);
    return min(max(d.x, d.y), 0.0) + length(max(d, 0.0)) - r;
}

void main() {
    vec2 size = max(u_size, vec2(1.0));
    vec2 px = FlutterFragCoord().xy;

    vec2 halfSize = size * 0.5;
    float r = min(RADIUS, min(halfSize.x, halfSize.y));

    vec2 halfShapeSize = halfSize - vec2(HALF_BORDER);
    vec2 centeredPos = px - halfSize;

    float fDist = RectSDF(centeredPos, halfShapeSize, max(r - HALF_BORDER, 0.0));

    float tlDist = length(px);
    float brDist = length(size - px);

    float tlGlow = pow(clamp(1.0 - tlDist / 190.0, 0.0, 1.0), 1.6);
    float brGlow = pow(clamp(1.0 - brDist / 190.0, 0.0, 1.0), 1.6) * 0.68;
    float cornerGlow = max(tlGlow, brGlow);

    float tlBorderGlow = pow(clamp(1.0 - tlDist / 145.0, 0.0, 1.0), 1.5);
    float brBorderGlow = pow(clamp(1.0 - brDist / 145.0, 0.0, 1.0), 1.5) * 0.68;
    float borderCornerGlow = max(tlBorderGlow, brBorderGlow);

    vec3 fillCol = u_tintColor.rgb + vec3(0.025, 0.088, 0.175) * (cornerGlow * LIGHT_STRENGTH);
    fillCol += (hash21(floor(px)) - 0.5) * 0.015;
    vec4 v4FillColor = vec4(fillCol, u_tintColor.a);

    vec3 blueBorderTint = u_borderColor.rgb * 1.12 + vec3(0.11, 0.28, 0.38);
    vec3 borderCol = mix(u_borderColor.rgb, blueBorderTint, clamp(borderCornerGlow * 0.78 * LIGHT_STRENGTH, 0.0, 1.0));

    vec4 v4FromColor = vec4(borderCol, u_borderColor.a);
    vec4 v4ToColor = vec4(0.0);

    if (HALF_BORDER > 0.0) {
        if (fDist < 0.0) {
            v4ToColor = v4FillColor;
        }
        fDist = abs(fDist) - HALF_BORDER;
    }

    float fBlendAmount = smoothstep(-0.75, 0.75, fDist);
    vec4 outCol = mix(v4FromColor, v4ToColor, fBlendAmount);

    fragColor = vec4(outCol.rgb * outCol.a, outCol.a);
}
