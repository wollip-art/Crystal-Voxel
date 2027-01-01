#!/usr/bin/env python3
"""decorations.py ART : the beds and plants the player can set up in the
bedroom (PLAYERS_HOUSE_2F), folded from the game's own drawings.
Run from the repository root; writes assets/vox/<name>.vox and refreshes their
entries in data/model_index.lua.

ART holds d1.png .. d3.png and d4.png, the 2D map at one pixel a texel with
  d1  MAGNAPLANT        d2  PINK_BED, TROPICPLANT
  d3  POLKADOT_BED, JUMBOPLANT        d4  PIKACHU_BED

x runs east, y south (the side the camera sees), z up."""
import math
import re
import struct
import sys

from PIL import Image

ART = sys.argv[1]
d = open('assets/vox/room_bed.vox', 'rb').read()
k = d.index(b'RGBA') + 12
PAL = d[k:k + 1024]                      # the palette all the furniture shares
DARK, WOOD, SHADE, WHITE, OLIVE = 2, 1, 4, 5, 17
LEAF, LIT = 16, 18
made = []


def ink(c):
    for i in range(255):
        if tuple(PAL[i * 4:i * 4 + 3]) == c: return i + 1
    raise SystemExit('not in the shared palette: %s' % (c,))


def art(n, x, y, w, h):
    im = Image.open('%s/d%d.png' % (ART, n)).convert('RGB')
    return [[ink(im.getpixel((x + i, y + j))) for i in range(w)] for j in range(h)]


def save(name, size, v):
    v = {p: c for p, c in v.items() if all(0 <= p[i] < size[i] for i in range(3))}
    chunk = lambda t, b: t + struct.pack('<ii', len(b), 0) + b
    out = (chunk(b'SIZE', struct.pack('<iii', *size))
           + chunk(b'XYZI', struct.pack('<i', len(v)) + b''.join(
               bytes((*p, v[p])) for p in sorted(v, key=lambda p: p[::-1])))
           + chunk(b'RGBA', PAL))
    open('assets/vox/%s.vox' % name, 'wb').write(
        b'VOX ' + struct.pack('<i', 150) + b'MAIN' + struct.pack('<ii', 0, len(out)) + out)
    print(name, size, len(v), 'voxels')
    made.append((name, size, sorted(set(v.values()))))


def bed(name, n):
    """room_bed with its mattress and pillow swapped for this bed's drawing"""
    b, v = d[d.index(b'XYZI') + 12:], {}
    for i in range(struct.unpack('<i', b[:4])[0]):
        x, y, z, c = b[4 + i * 4:8 + i * 4]
        v[x, y, z] = c
    a = art(n, 0, 64, 16, 32)
    edge = a[9][1]                       # the blanket's own border colour
    for (x, y, z) in v:
        if not (1 <= x < 15 and 4 <= y < 28): continue
        if z in (3, 4): v[x, y, z] = edge
        if z == 5: v[x, y, z] = a[6 + (y - 4) * 18 // 24][x]
        if z > 5: v[x, y, z] = WHITE     # the pillow
    save(name, (16, 32, 11), v)


# ---- plants: the tub they all stand in, and three ways to grow out of it
def tub(v, cy):
    for x in range(16):
        for y in range(int(cy) - 8, int(cy) + 8):
            r = math.hypot(x + .5 - 8, y + .5 - cy)
            for z in range(9):
                edge = (5, 5.2, 5.4, 5.6, 5.8, 5.8, 5.8, 6.4, 6.4)[z]
                if r > edge: continue
                v[x, y, z] = (DARK if z == 0 or z == 6 or z == 8 and r < 4.8
                              else WOOD if z > 6 or x < 7 else SHADE)
    for z in range(8, 14):
        for x in (7, 8):
            for y in (int(cy) - 1, int(cy)): v[x, y, z] = SHADE


def bush(v, a, top, cy, cz, rx, rz):
    """a leafy ball wearing the drawing row by row; `top` is the drawing's row
    at the ball's crown"""
    for x in range(16):
        for y in range(int(cy) - 8, int(cy) + 8):
            for z in range(int(cz - rz) - 1, int(cz + rz) + 2):
                q = math.sqrt((x + .5 - 8) ** 2 / rx ** 2 + (y + .5 - cy) ** 2 / rx ** 2
                              + (z + .5 - cz) ** 2 / rz ** 2)
                if q > 1 - ((x * 7 + y * 5 + z * 11) % 5) * .035: continue
                row = max(top, min(len(a) - 1, top + int(cz + rz - z)))
                c = a[row][(x + y * 3) % 16]
                if c not in (LEAF, OLIVE, LIT): c = OLIVE
                v[x, y, z] = c


def magna():
    v = {}
    tub(v, 16)
    bush(v, art(1, 112, 64, 16, 16), 0, 16, 19.5, 8, 8)
    save('room_magnaplant', (16, 24, 28), v)


def tropic():
    """broad fronds that arch out of the tub and hang at the tips"""
    v, cy = {}, 16
    tub(v, cy)
    for z in range(8, 20):
        for x in (7, 8):
            for y in (cy - 1, cy): v[x, y, z] = SHADE
    for ring, (count, lift, reach, start, turn) in enumerate(
            ((8, 4, 8.4, 15, 0), (7, 7.5, 7.6, 18, .4), (5, 9, 4.5, 20, .1))):
        for i in range(count):
            t = turn + 2 * math.pi * i / count
            for s in range(41):
                f = s / 40
                out = reach * f
                z = start + lift * math.sin(f * math.pi * .78) - 3.6 * f * f
                wide = 1.9 * math.sin(math.pi * min(1, .18 + f * .8))
                for w in range(-4, 5):
                    o = w / 2
                    if abs(o) > wide: continue
                    x = 8 + out * math.cos(t) - o * math.sin(t)
                    y = cy + out * math.sin(t) + o * math.cos(t)
                    p = (int(math.floor(x)), int(math.floor(y)), int(z - abs(o) * .5))
                    v[p] = (OLIVE if abs(o) < .3 else LIT if f > .55 and (i + ring) % 2 == 0 or abs(o) > 1.2
                            else LEAF)
    save('room_tropicplant', (16, 24, 32), v)


def jumbo():
    """a tall clipped bush in two tiers, as drawn: a small crown on a big skirt"""
    v, cy, a = {}, 24, art(3, 112, 64, 16, 24)
    tub(v, cy)
    bush(v, a, 8, cy, 18.5, 8, 7.5)
    bush(v, a, 2, cy, 28, 6.8, 7)
    bush(v, a, 0, cy, 35, 4.2, 4.5)
    save('room_jumboplant', (16, 32, 40), v)


def index():
    """refresh data/model_index.lua, byte by byte: its line endings are mixed"""
    path = 'data/model_index.lua'
    s = open(path, 'rb').read()
    head = s[s.index(b'palettes={') + 10:s.index(b'models')]
    pals = [re.sub(rb'\\(\d{3})', lambda m: bytes([int(m[1])]), m[1])
            for m in re.finditer(rb'"((?:\\\d{3}|[^"\\])*)"', head)]
    for name, size, used in made:
        line = b'["%s"]={%s},\r\n' % (name.encode(), b','.join(
            str(i).encode() for i in (*size, pals.index(PAL) + 1, *used)))
        old = re.search(rb'^\["%s"\]=.*\n' % name.encode(), s, re.M)
        at = old.span() if old else (s.index(b'["mart_lift_door"]'),) * 2
        s = s[:at[0]] + line + s[at[1]:]
    open(path, 'wb').write(s)


bed('room_bed_pink', 2)
bed('room_bed_polkadot', 3)
bed('room_bed_pikachu', 4)
magna()
tropic()
jumbo()
index()
