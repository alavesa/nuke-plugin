#ifndef NUKE_PUFFS_GLSL
#define NUKE_PUFFS_GLSL

#include <nuke:common.glsl>

// The whole explosion as a function of time. Everything is in blocks, in world-aligned axes, relative to the
// explosion centre. The "viewer direction" vd is the horizontal unit vector from the centre towards the camera:
// puffs are distributed around it so none of the 160 quads is spent on the side nobody can see.
//
// Index layout:   0..69   dome (cauliflower hemisphere, two shells)
//                70..137  low rolling wall (ring that sweeps out and past the viewer)
//               138..149  small orange glows around the hill, 1.4 s .. 2.2 s
//               150..159  hot cream core, the first second only

struct NukePuff {
    vec3 offset;
    float radius;
    float alpha;
    float tone;   // 0 dark tan .. 1 cream, above 1 = hot core
    float kind;   // 0 dome, 1 wall, 2 glow, 3 core
    float seed;
};

float nuke_ease_out(float x) {
    float y = 1.0 - clamp(x, 0.0, 1.0);
    return 1.0 - y * y * y;
}

float nuke_dome_r(float t) {
    return 60.0 * (1.0 - exp(-t / 0.7)) + 6.0 * t;
}

float nuke_spread(float t) {
    return 100.0 * pow(smoothstep(2.6, 4.5, t), 1.2);
}

float nuke_lift(float t) {
    return 0.12 * nuke_dome_r(t) + 30.0 * smoothstep(1.5, 4.5, t);
}

float nuke_front_r(float t) {
    float u = clamp((t - 1.9) / 2.6, 0.0, 1.0);
    return 15.0 + 200.0 * (1.0 - pow(1.0 - u, 1.12));
}

NukePuff nuke_puff(int i, float t, vec2 vd) {
    NukePuff p;
    p.offset = vec3(0.0);
    p.radius = 0.0;
    p.alpha = 1.0;
    p.tone = 1.0;
    p.kind = 0.0;
    p.seed = nuke_rand(i, 0);

    vec2 vp = vec2(-vd.y, vd.x);
    float r1 = nuke_rand(i, 1);
    float r2 = nuke_rand(i, 2);
    float r3 = nuke_rand(i, 3);
    float r4 = nuke_rand(i, 4);
    float r5 = nuke_rand(i, 5);

    if (i < 70) {
        float y01 = (float(i) + 0.5) / 70.0;
        float psi = (fract(float(i) * 0.61803398) - 0.5) * 4.4;
        float shell = (i % 3 == 0) ? 0.55 + 0.2 * r1 : 0.86 + 0.16 * r1;
        float delay = 0.02 + 0.55 * pow(y01, 1.3) + 0.15 * r2;
        float g = nuke_ease_out((t - delay) / 0.7);
        float rd = nuke_dome_r(t);
        float spread = nuke_spread(t);
        float rh = rd + spread;
        float hd = 0.5 * rd + 0.1 * spread;
        float sinT = sqrt(1.0 - y01 * y01);
        vec2 dir = cos(psi) * vd + sin(psi) * vp;
        p.offset = vec3(dir.x * sinT * rh * shell,
                        nuke_lift(t) + y01 * hd * shell + 0.03 * rd * sin(t * 1.9 + float(i)),
                        dir.y * sinT * rh * shell);
        p.radius = (0.2 + 0.14 * r3) * (rd + 0.45 * spread) * (1.0 + 0.4 * (1.0 - y01)) * g;
        p.tone = 0.72 + 0.28 * y01;
        p.kind = 0.0;
    } else if (i < 138) {
        int m = i - 70;
        float s = fract(float(m) * 0.61803398) * 2.0 - 1.0;
        float psi = sign(s) * pow(abs(s), 1.35) * 2.9;
        float delay = 1.95 + 0.45 * (1.0 - abs(psi) / 2.9) + 0.12 * r3;
        float g = nuke_ease_out((t - delay) / 0.5);
        float rf = nuke_front_r(t);
        float rw = (14.0 + 0.13 * rf) * (0.8 + 0.5 * r5);
        float ring = rf * (0.35 + 0.65 * r2);
        vec2 dir = cos(psi) * vd + sin(psi) * vp;
        p.offset = vec3(dir.x * ring, rw * (0.3 + 0.55 * r4) + 0.1 * rw * sin(t * 2.3 + float(i)), dir.y * ring);
        p.radius = rw * g;
        p.tone = mix(0.12, 0.92, smoothstep(2.55, 3.45, t - 0.15 * (1.0 - r2))) * (0.85 + 0.15 * r1);
        p.kind = 1.0;
    } else if (i < 150) {
        int m = i - 138;
        float start = 1.4 + 0.45 * r1;
        float dur = 0.45 + 0.35 * r2;
        float u = (t - start) / dur;
        float on = (u > 0.0 && u < 1.0) ? sin(3.14159265 * u) : 0.0;
        float flicker = 0.65 + 0.35 * sin(t * 43.0 + float(m) * 5.1) * sin(t * 29.0 + float(m) * 2.3);
        float psi = (r3 * 2.0 - 1.0) * 2.4;
        float rr = (0.6 + 0.55 * r4) * nuke_dome_r(1.7) * 0.9;
        vec2 dir = cos(psi) * vd + sin(psi) * vp;
        p.offset = vec3(dir.x * rr, 2.0 + 14.0 * r5, dir.y * rr);
        p.radius = 4.0 + 5.0 * nuke_rand(i, 6);
        p.alpha = on * flicker;
        p.kind = 2.0;
    } else {
        int m = i - 150;
        float rd = nuke_dome_r(t);
        float g = nuke_ease_out(t / 0.3);
        p.offset = vec3((r1 - 0.5) * 0.35 * rd, nuke_lift(t) + (0.15 + 0.4 * r2) * 0.5 * rd, (r3 - 0.5) * 0.35 * rd);
        p.radius = rd * (0.45 + 0.3 * r4) * g;
        p.alpha = 1.0 - smoothstep(0.55, 1.25, t - 0.06 * float(m));
        p.tone = 1.3;
        p.kind = 3.0;
    }

    p.alpha *= 1.0 - smoothstep(NUKE_T_END, NUKE_T_END + NUKE_T_FADE, t);
    return p;
}

#endif
