# Nuke: cinematic explosion cloud

Paper **26.3** only, Java 25, resource pack **format 97.1** (mandatory). Vanilla clients. No fallbacks: no particles,
no other versions, no degraded mode. Wrong version or missing pack config = the plugin logs a SEVERE error and disables itself.

The explosion is purely visual. No vanilla explosion is created, so no blocks, entities, sky, terrain or lighting are touched.

## Setup
1. `tools/build_pack.sh` generates the pack and writes `dist/nuke-pack.zip` and its SHA-1 (`dist/nuke-pack.zip.sha1`).
2. Host the zip at a URL clients can reach.
3. `./gradlew build` (JDK 25+), drop `build/libs/nuke-1.0.0.jar` in `plugins/`, start once, edit `plugins/Nuke/config.yml`:
   `resource-pack.url` and `resource-pack.sha1`, restart. Players get the pack on join as **required**.
4. **Entity tracking range.** The server only sends the display to players inside its tracking range. In `spigot.yml`:
   `world-settings: default: entity-tracking-range: display: 288` (the reference view is 100-200 blocks away; the default 128 is too
   short). It is also capped by `view-distance`, so use at least 18 for a viewer 280 blocks out. `effect.view-range` (default 8 = 512 blocks)
   is the client-side render distance of the display.
5. Command: `/nuke [x y z [world]]`, permission `nuke.use` (op by default). No coordinates = the targeted block.

## How it works
* One `ItemDisplay` per explosion. Item model `nuke:explosion` = 160 flat, almost zero-size quads, all at one point.
  Each quad's UV sits inside its own texel of `marker.png`; the texel holds the puff index plus a checksum.
* `core/item.vsh` (copied from vanilla 26.3, `#include`-based) samples `Sampler0` in the vertex stage. A quad is a puff only if its UV
  has the 0.25/0.75 sub-texel pattern AND the texel checksum matches; otherwise the vanilla code path runs unchanged.
  Puffs are expanded into camera-facing quads in view space and positioned by `nuke:puffs.glsl`, which is the whole timeline as a function of time.
* Start tick: `custom_model_data` colour 0 (24 bits), read from the vertex colour. `GameTime * 24000` gives the client tick;
  the difference is wrapped into +-12000 ticks (24000-tick wrap) and the spawn has a configurable 3-tick lead so a client clock slightly behind still starts at t=0.
* `core/item.fsh`: procedural noise-lit puffs, #F5D890 / #D9AE6E / #8C5E38 ramp, lumpy slowly-churning edge, dithered discard
  (interleaved gradient noise), opaque output so depth testing hides cloud behind terrain. All define variants (cutout, glint, glint special, OIT accumulate/alpha-only/depth-bounds/transmittance/additive) keep the vanilla structure.
* Puffs are camera-parallel discs placed through `ProjMat`, so the reversed depth buffer needs no special handling. Puffs nearer than ~12 blocks dither out instead of popping.
* Two choices to know about: puff azimuths are distributed around the direction to the viewer (the 160 quads are not wasted on the far side),
  and from t=2.4 s a thin slab at the viewer's eye height is kept free of cloud (puffs near it shrink), which is what produces the ragged horizon gap.
* Shake: post effects `nuke:shake_<gain>_<level>` (3 gains x 9 levels of 5 ticks) are added per player from t=2.25 s, driven by `GameTime`.
* After t=4.5 s the cloud fades out over 0.6 s (dither); the entity is removed after `effect.lifetime-ticks` (104). It is non-persistent.

Tunables for the cloud (sizes, timings, gap angle) are constants in `resourcepack/assets/nuke/shaders/include/puffs.glsl`
and `core/item.vsh`; `tools/gen_pack.py` regenerates texture, model and post effects.

## What was tested
* `./gradlew build` against paper-api 26.3.build.277: compiles.
* Shaders: glslang 16.7.0 (`-V --target-env vulkan1.0`), vanilla 26.3 includes inlined, `item.vsh` + `item.fsh` for: ALPHA_CUTOUT, GLINT, GLINT+GLINT_SPECIAL,
  OIT_ACCUMULATE, OIT_ALPHA_ONLY+OIT_TRANSMITTANCE, OIT_ALPHA_ONLY+OIT_DEPTH_BOUNDS, OIT_ALPHA_ONLY+OIT_ADDITIVE, and `post/shake.fsh`: all pass.
  This proves they compile, not that they render correctly.
* Paper 26.3 build 277 headless boot: refuses to enable with empty config (clear SEVERE message); enables with URL+SHA-1;
  `/nuke x y z world` spawns, console usage messages, no exceptions, clean disable.

## NOT tested
* **Nothing in a real client.** I did not see the effect. Whether it looks like the brief, its timing, the screen fractions,
  the horizon gap, performance (many overlapping fullscreen puffs) and the shake are all unverified.
* Assumptions about the 26.3 client that were read from bytecode/vanilla files but not observed: `Position` in item shaders is world-aligned camera-relative
  (the billboard and light use `ModelViewMat` on that assumption); the marker quads are baked with the winding I derived (if they are culled, nothing shows);
  zero-area element faces survive model baking; the marker sprite is classified opaque and stays in the cutout pipeline; the atlas keeps exact texel values at mip 0;
  `pack.mcmeta` `min_format`/`max_format` = [97,1] is accepted.
* Post effect delivery (`Player#postEffects()`) was compiled, not observed; resource pack download/required kick, `PlayerJoinEvent` send path, tracking range, tick-wrap behaviour.
* Vulkan backend vs OpenGL backend at runtime.
