#version 330
#extension GL_ARB_separate_shader_objects : require

#ifdef GLINT
#include <minecraft:globals.glsl>
#endif
#include <minecraft:fog.glsl>
#include <minecraft:dynamictransforms.glsl>
#include <minecraft:oit.glsl>
#include <nuke:common.glsl>

uniform sampler2D Sampler0;

#ifdef GLINT
uniform sampler2D GlintSampler;
#endif

#ifndef OIT_ALPHA_ONLY
layout(location = 0) in float sphericalVertexDistance;
layout(location = 1) in float cylindricalVertexDistance;
#endif
layout(location = 2) in vec4 vertexColor;
#ifndef OIT_ALPHA_ONLY
layout(location = 3) in vec4 lightMapColor;
layout(location = 4) in vec4 overlayColor;
#endif
layout(location = 5) in vec2 texCoord0;
#ifdef GLINT
layout(location = 6) in vec2 texCoordGlint;
#endif
layout(location = 7) in vec4 nukeA;
layout(location = 8) in vec4 nukeB;
layout(location = 9) in vec3 nukeLight;

#ifndef OIT_ALPHA_ONLY
layout(location = 0) out vec4 fragColor;
#endif

#ifndef OIT_ALPHA_ONLY
vec4 calculateFinalColor(vec4 color) {
    color.rgb = mix(overlayColor.rgb, color.rgb, overlayColor.a);
    color *= lightMapColor;

    #ifdef GLINT
    vec4 glintColor = GlintAlpha * texture(GlintSampler, texCoordGlint);// Glint color modulator?
    // Matches BlendFuntion.GLINT
    color.rgb += glintColor.rgb * glintColor.rgb;
    #endif

    #ifdef OIT_ACCUMULATE
    color = sampleColorForAccumulation(color);
    vec4 fogColor = vec4(FogColor.rgb * color.a, FogColor.a);
    #else
    vec4 fogColor = FogColor;
    #endif

    return apply_fog(color, sphericalVertexDistance, cylindricalVertexDistance, FogEnvironmentalStart, FogEnvironmentalEnd, FogRenderDistanceStart, FogRenderDistanceEnd, fogColor);
}
#endif

// NUKE: procedural puff. Discards (dithered) outside the lumpy soft edge, otherwise returns an opaque colour.
vec3 nukeShade() {
    vec2 p = nukeA.xy;
    float kind = nukeA.w;
    float alpha = nukeB.x;
    float tone = nukeB.y;
    float seed = nukeB.z;
    float t = nukeB.w;

    float r = length(p);
    vec2 dirv = p / max(r, 1e-4);
    float en = nuke_vnoise(dirv * 1.7 + seed * 37.0 + vec2(t * 0.12, -t * 0.09));
    float en2 = nuke_vnoise(dirv * 3.9 - seed * 11.0 + t * 0.2);
    float edge = 0.9 + 0.22 * (en - 0.5) + 0.07 * (en2 - 0.5);
    float coverage = smoothstep(edge, edge - 0.32, r);
    float a = coverage * alpha;
    float dither = fract(52.9829189 * fract(dot(gl_FragCoord.xy, vec2(0.06711056, 0.00583715))));
    if (a <= dither) {
        discard;
    }

    if (kind > 1.5 && kind < 2.5) {
        float core = smoothstep(0.7, 0.0, r);
        return mix(vec3(0.95, 0.35, 0.08), vec3(1.0, 0.78, 0.35), core);
    }

    float rn = min(r / edge, 1.0);
    vec3 n = vec3(p / edge, sqrt(1.0 - rn * rn));
    vec2 q = p * 1.5 + seed * 53.0 + t * 0.05;
    float h0 = nuke_vnoise(q * 1.2) + 0.5 * nuke_vnoise(q * 2.7);
    float hx = nuke_vnoise((q + vec2(0.12, 0.0)) * 1.2) + 0.5 * nuke_vnoise((q + vec2(0.12, 0.0)) * 2.7);
    float hy = nuke_vnoise((q + vec2(0.0, 0.12)) * 1.2) + 0.5 * nuke_vnoise((q + vec2(0.0, 0.12)) * 2.7);
    n = normalize(n + vec3(-(hx - h0), -(hy - h0), 0.0) * 2.2);

    float diffuse = dot(n, nukeLight) * 0.5 + 0.5;
    float lit = diffuse * mix(0.62, 1.12, clamp(tone, 0.0, 1.0));

    vec3 shadow = vec3(0.549, 0.369, 0.220); // #8C5E38
    vec3 mid = vec3(0.851, 0.682, 0.431);    // #D9AE6E
    vec3 high = vec3(0.961, 0.847, 0.565);   // #F5D890
    vec3 c = mix(shadow, mid, smoothstep(0.25, 0.6, lit));
    c = mix(c, high, smoothstep(0.62, 0.95, lit));
    c = mix(c, vec3(1.0, 0.94, 0.75), clamp(tone - 1.0, 0.0, 0.6) * (0.5 + 0.5 * n.z));
    c *= 0.93 + 0.14 * nuke_vnoise(p * 0.8 + seed * 9.0);
    return c;
}

void main() {
    if (nukeA.z >= 0.0) {
        vec3 rgb = nukeShade();
        #ifdef OIT_ALPHA_ONLY
        executeAlphaOnlyPhase(gl_FragCoord.z, 1.0);
        #else
        vec4 nc = vec4(rgb, 1.0);
        #ifdef OIT_ACCUMULATE
        nc = sampleColorForAccumulation(nc);
        #endif
        fragColor = nc;
        #endif
        return;
    }

    vec4 color = texture(Sampler0, texCoord0);
    #ifdef ALPHA_CUTOUT
    if (color.a < ALPHA_CUTOUT) {
        discard;
    }
    #endif

    color *= vertexColor * ColorModulator;

    #ifdef GLINT
    color.a = max(color.a, GlintAlpha);
    #endif

    #ifdef OIT_ALPHA_ONLY
    executeAlphaOnlyPhase(gl_FragCoord.z, color.a);
    #else
    fragColor = calculateFinalColor(color);
    #endif
}
