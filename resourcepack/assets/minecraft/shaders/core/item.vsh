#version 330
#extension GL_ARB_separate_shader_objects : require

#include <minecraft:light.glsl>
#include <minecraft:fog.glsl>
#include <minecraft:dynamictransforms.glsl>
#include <minecraft:projection.glsl>
#include <minecraft:sample_lightmap.glsl>
#include <minecraft:globals.glsl>
#include <nuke:puffs.glsl>

layout(location = 0) in vec3 Position;
layout(location = 1) in vec4 Color;
layout(location = 2) in vec2 UV0;
layout(location = 3) in ivec2 UV1;
layout(location = 4) in ivec2 UV2;
#ifdef GLINT_SPECIAL
layout(location = 5) in vec2 UV3;
#endif
layout(location = 6) in vec3 Normal;

uniform sampler2D Sampler0; // NUKE: read in the vertex stage to find the marker quads
#ifndef OIT_ALPHA_ONLY
uniform sampler2D Sampler1;
uniform sampler2D Sampler2;

layout(location = 0) out float sphericalVertexDistance;
layout(location = 1) out float cylindricalVertexDistance;
#endif
layout(location = 2) out vec4 vertexColor;
#ifndef OIT_ALPHA_ONLY
layout(location = 3) out vec4 lightMapColor;
layout(location = 4) out vec4 overlayColor;
#endif

layout(location = 5) out vec2 texCoord0;
#ifdef GLINT
layout(location = 6) out vec2 texCoordGlint;
#endif

// NUKE: xy = puff-local coords, z = puff index (-1 = not a nuke quad), w = kind
layout(location = 7) out vec4 nukeA;
// NUKE: x = alpha, y = tone, z = seed, w = seconds since start
layout(location = 8) out vec4 nukeB;
// NUKE: key light direction in view space
layout(location = 9) out vec3 nukeLight;

void main() {
    gl_Position = ProjMat * ModelViewMat * vec4(Position, 1.0);

    #ifndef OIT_ALPHA_ONLY
    sphericalVertexDistance = fog_spherical_distance(Position);
    cylindricalVertexDistance = fog_cylindrical_distance(Position);
    #endif
    vertexColor = minecraft_mix_light(Light0_Direction, Light1_Direction, Normal, Color);
    #ifndef OIT_ALPHA_ONLY
    lightMapColor = sample_lightmap(Sampler2, UV2);
    overlayColor = texelFetch(Sampler1, UV1, 0);
    #endif

    texCoord0 = UV0;
    #ifdef GLINT
    #ifdef GLINT_SPECIAL
    texCoordGlint = (TextureMat * vec4(UV3, 0.0, 1.0)).xy;
    #else
    texCoordGlint = (TextureMat * vec4(UV0, 0.0, 1.0)).xy;
    #endif
    #endif

    nukeA = vec4(0.0, 0.0, -1.0, 0.0);
    nukeB = vec4(0.0);
    nukeLight = vec3(0.0);

    // NUKE marker detection: sub-texel UV pattern (0.25 / 0.75) AND a checksummed marker texel
    vec2 px = UV0 * vec2(textureSize(Sampler0, 0));
    vec2 sub = fract(px);
    vec2 off = abs(sub - 0.25) * abs(sub - 0.75);
    if (off.x < 0.002 && off.y < 0.002) {
        ivec4 mk = ivec4(texelFetch(Sampler0, ivec2(px), 0) * 255.0 + 0.5);
        int idx = mk.r;
        if (idx < NUKE_PUFFS && mk.g == (idx ^ 165) && mk.b == ((idx * 73 + 41) & 255) && mk.a == 255) {
            ivec3 c = ivec3(Color.rgb * 255.0 + 0.5);
            float start = float(c.r * 65536 + c.g * 256 + c.b);
            float el = mod(GameTime * 24000.0 - start + 12000.0, 24000.0) - 12000.0;
            float t = el / 20.0;

            gl_Position = vec4(2.0, 2.0, 2.0, 1.0);
            nukeA.z = float(idx);
            if (t >= 0.0 && t <= NUKE_T_END + NUKE_T_FADE) {
                vec3 anchor = Position;
                vec2 vd = -anchor.xz;
                vd = dot(vd, vd) > 1e-4 ? normalize(vd) : vec2(1.0, 0.0);
                NukePuff p = nuke_puff(idx, t, vd);

                float radius = p.radius;
                if (p.kind < 1.5) {
                    // keep a thin ragged slab at eye height free so the horizon, sun and treetops show through
                    vec3 c3 = anchor + p.offset;
                    float horiz = length(c3.xz) + 1e-3;
                    float ang = 0.028 * smoothstep(2.4, 3.4, t) * (0.4 + 1.2 * p.seed);
                    float lim = abs(c3.y) - ang * horiz;
                    radius = min(radius, max(lim, 0.0) * 1.35);
                }

                vec3 vc = (ModelViewMat * vec4(anchor + p.offset, 1.0)).xyz;
                float depth = -vc.z;
                float nearFade = smoothstep(1.5, 12.0, depth);
                float alpha = p.alpha * nearFade;
                if (radius > 0.05 && alpha > 0.003 && depth > 0.5) {
                    vec2 corner = step(0.5, sub);
                    vec2 q = vec2(corner.x * 2.0 - 1.0, 1.0 - corner.y * 2.0);
                    vc.xy += q * 1.3 * radius;
                    gl_Position = ProjMat * vec4(vc, 1.0);
                    nukeA = vec4(q * 1.3, float(idx), p.kind);
                    nukeB = vec4(alpha, p.tone, p.seed, t);
                    nukeLight = normalize(mat3(ModelViewMat) * normalize(vec3(0.30, 0.85, 0.35)));
                }
            }
        }
    }
}
