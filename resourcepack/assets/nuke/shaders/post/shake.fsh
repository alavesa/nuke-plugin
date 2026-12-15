#version 330
#extension GL_ARB_separate_shader_objects : require

#include <minecraft:globals.glsl>

uniform sampler2D InSampler;

layout(std140) uniform ShakeConfig {
    float Amplitude;
};

layout(location = 0) in vec2 texCoord;
layout(location = 0) out vec4 fragColor;

void main() {
    float s = GameTime * 24000.0 / 20.0;
    vec2 off = vec2(
        sin(s * 41.0) * 0.5 + sin(s * 67.3 + 1.3) * 0.3 + sin(s * 23.7 + 2.1) * 0.2,
        sin(s * 37.9 + 0.7) * 0.5 + sin(s * 71.1 + 2.9) * 0.3 + sin(s * 19.3 + 4.4) * 0.2);
    // zoom in just enough that the shifted image never shows the screen edge
    vec2 uv = (texCoord - 0.5) * (1.0 - 2.2 * Amplitude) + 0.5 + off * Amplitude;
    fragColor = vec4(texture(InSampler, uv).rgb, 1.0);
}
