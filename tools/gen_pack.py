"""Generates the generated parts of the resource pack: marker texture, the 160-quad item model, item definition,
shake post effects, pack.mcmeta. Run from the project root: python3 tools/gen_pack.py"""
import json, os, struct, zlib

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'resourcepack')
PUFFS = 160
A = os.path.join(ROOT, 'assets', 'nuke')

def write(path, text):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, 'w') as f:
        f.write(text)

def png(path, w, h, rgba):
    raw = b''.join(b'\x00' + bytes(sum((list(rgba[y * w + x]) for x in range(w)), [])) for y in range(h))
    def chunk(t, d):
        c = struct.pack('>I', len(d)) + t + d
        return c + struct.pack('>I', zlib.crc32(t + d) & 0xFFFFFFFF)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, 'wb') as f:
        f.write(b'\x89PNG\r\n\x1a\n' + chunk(b'IHDR', struct.pack('>IIBBBBB', w, h, 8, 6, 0, 0, 0))
                + chunk(b'IDAT', zlib.compress(raw, 9)) + chunk(b'IEND', b''))

# marker texture: cell i = (x = i % 16, y = i // 16)
px = []
for i in range(256):
    px.append((i, i ^ 0xA5, (i * 73 + 41) & 255, 255) if i < PUFFS else (0, 0, 0, 255))
png(os.path.join(A, 'textures', 'item', 'marker.png'), 16, 16, px)

# model: one flat, almost zero-size south quad per puff; UV rect sits inside its marker texel (0.25 .. 0.75)
elements = []
for i in range(PUFFS):
    cx, cy = i % 16, i // 16
    elements.append({'from': [8, 8, 8], 'to': [8.01, 8.01, 8],
                     'faces': {'south': {'uv': [cx + 0.25, cy + 0.25, cx + 0.75, cy + 0.75],
                                         'texture': '#marker', 'tintindex': 0}}})
write(os.path.join(A, 'models', 'item', 'explosion.json'),
      json.dumps({'textures': {'marker': 'nuke:item/marker', 'particle': 'nuke:item/marker'}, 'elements': elements}))
write(os.path.join(A, 'items', 'explosion.json'), json.dumps({'model': {
    'type': 'minecraft:model', 'model': 'nuke:item/explosion',
    'tints': [{'type': 'minecraft:custom_model_data', 'index': 0, 'default': 16777215}]}}, indent=2))

# screen shake: 3 gains x 9 levels (5 ticks each = 2.25 s, the second half of the explosion)
ENV = [0.6, 1.0, 0.92, 0.8, 0.66, 0.52, 0.38, 0.25, 0.12]
GAIN = [0.0035, 0.006, 0.009]
for g, gain in enumerate(GAIN, 1):
    for k, env in enumerate(ENV, 1):
        write(os.path.join(A, 'post_effect', f'shake_{g}_{k}.json'), json.dumps({
            'targets': {'swap': {}},
            'passes': [
                {'vertex_shader': 'minecraft:core/screenquad', 'fragment_shader': 'nuke:post/shake',
                 'inputs': [{'sampler_name': 'In', 'target': 'minecraft:main'}], 'output': 'swap',
                 'uniforms': {'ShakeConfig': [{'name': 'Amplitude', 'type': 'float', 'value': round(gain * env, 6)}]}},
                {'vertex_shader': 'minecraft:core/screenquad', 'fragment_shader': 'minecraft:post/blit',
                 'inputs': [{'sampler_name': 'In', 'target': 'swap'}], 'output': 'minecraft:main',
                 'uniforms': {'BlitConfig': [{'name': 'ColorModulate', 'type': 'vec4', 'value': [1.0, 1.0, 1.0, 1.0]}]}}]},
            indent=2))

write(os.path.join(ROOT, 'pack.mcmeta'), json.dumps({'pack': {
    'description': 'Nuke: cinematic explosion cloud (Paper 26.3 only)',
    'pack_format': 97, 'min_format': [97, 1], 'max_format': [97, 1]}}, indent=2))
print('generated', PUFFS, 'puffs,', len(GAIN) * len(ENV), 'shake effects')
