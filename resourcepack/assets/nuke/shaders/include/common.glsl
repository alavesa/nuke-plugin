#ifndef NUKE_COMMON_GLSL
#define NUKE_COMMON_GLSL

// Shared constants and noise for the nuke explosion. Included by core/item.vsh, core/item.fsh and the shake post pass.

#define NUKE_PUFFS 160
#define NUKE_T_END 4.5
#define NUKE_T_FADE 0.6

// Marker texel written by tools/gen_pack.py: R = puff index, G = index ^ 0xA5, B = (index * 73 + 41) & 255, A = 255.
// Three channels tied together by a checksum, plus a sub-texel UV pattern, so no vanilla texel/vertex can match by accident.

uint nuke_pcg(uint v) {
    uint s = v * 747796405u + 2891336453u;
    uint w = ((s >> ((s >> 28u) + 4u)) ^ s) * 277803737u;
    return (w >> 22u) ^ w;
}

// uniform random in [0, 1) from a puff index and a channel number
float nuke_rand(int index, int channel) {
    return float(nuke_pcg(uint(index) * 9781u + uint(channel) * 6271u + 17u) & 0xFFFFFFu) / 16777216.0;
}

float nuke_hash2(vec2 p) {
    ivec2 i = ivec2(floor(p)) + ivec2(32768);
    uint h = nuke_pcg(uint(i.x) + nuke_pcg(uint(i.y)));
    return float(h & 0xFFFFu) / 65536.0;
}

// smooth value noise, 0..1
float nuke_vnoise(vec2 p) {
    vec2 i = floor(p);
    vec2 f = fract(p);
    f = f * f * (3.0 - 2.0 * f);
    float a = nuke_hash2(i);
    float b = nuke_hash2(i + vec2(1.0, 0.0));
    float c = nuke_hash2(i + vec2(0.0, 1.0));
    float d = nuke_hash2(i + vec2(1.0, 1.0));
    return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

#endif
