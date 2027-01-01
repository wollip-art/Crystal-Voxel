#!/usr/bin/env python3
"""lighthouse.py (from the repo root): the pieces inside Olivine Lighthouse.

  lighthouse_planter       tiles 90 91 / 76 77: leaves piled up against the wall
  lighthouse_planter_low   tiles 78 78 / 76 77: the low one under the windows
  ship_dining_s_p1         the Fast Ship's table for one, in the blues it has here

  ship_bed_p1              the keeper's bed: only its headboard is touched here

Refreshes data/model_index.lua bytewise. Safe to re-run.
Axes: x east, y south, z up. Models are kept solid (see olivine_gym.py)."""
import math, re, struct

P = lambda n: 'assets/vox/%s.vox' % n
INDEX = 'data/model_index.lua'


def load(name):
    b = open(P(name), 'rb').read(); i, v, pal = 20, None, None
    while i < len(b):
        t, n = b[i:i + 4], struct.unpack('<I', b[i + 4:i + 8])[0]; d = b[i + 12:i + 12 + n]
        if t == b'XYZI' and v is None: v = {tuple(d[k:k + 3]): d[k + 3] for k in range(4, len(d), 4)}
        if t == b'RGBA': pal = d
        i += 12 + n
    return v, pal


SHARED = load('tower_lift_door')[1]
DARK, GREY = 2, 7
LEAF = {'#': 26, 'c': 25, 'e': 27, '.': DARK}        # lit, green, deep, the gaps

# the drawing: lit tufts hanging over the top, a shaded fold under them, then
# the round mass of leaves below
ART = """
ee#cc.ee#ececee.
.cece..cec#ce#ce
eece..e.cececee.
.ee..e..e#ee.cee
....e.e...eee...
.e.e.c.e.e...e..
..e.#.c.e.e.e.e.
...c.c.e.c.c.e..
.ec.e.e.c.#.e...
ec#c.e.e.c.c.#c.
.ec...e.e.e..ce.
ecee...e.e#ecec.
.ee.ec#.ececeee.
..eeeeee.eee.e.e
""".split()


def planter(high):
    """Leaves sloping up from a low trough to the wall behind, wearing the
    drawing from front foot to back top. Seen from the game's camera the slope
    is foreshortened to just the drawing's height."""
    top = 13 if high else 8                  # where the leaves end at the back
    first = 0 if high else 6                 # the low one is the lower half only
    rows = len(ART) - first
    row = lambda y, z: first + max(0, min(rows - 1, int((y + top - 1 - z) / (11 + top) * rows)))
    v = {}
    for x in range(16):
        for y in range(16):
            # a round shoulder, steep at the front, in clumps of leaves
            t = (15.5 - y) / 15.5
            base = 5 + (top - 5) * (1 - (1 - t) ** 1.7)
            clump = math.cos((x - 3.5 + (4 if y > 8 else 0)) * math.pi / 4) * .7 \
                + math.cos((y - 3) * math.pi / 5) * .5
            h = max(4, min(top, round(base + clump - .3)))
            if ART[row(y, h - 1)][x] == '#': h = min(top + high, h + 1)
            if y == 15: h = 4                # the rim stays clear of them
            for z in range(4, h):
                u = y if x in (0, 15) and z < h - 1 and y < 15 else x    # the ends of a row
                v[x, y, z] = LEAF[ART[row(y, z)][u]]
    # the trough: dark as the drawing's foot, with a stone rim
    for x in range(16):
        for y in range(16):
            for z in range(4): v[x, y, z] = GREY if z == 3 else DARK
    # a few leaves hanging over the rim
    for x in range(16):
        if x % 8 in (1, 2, 5): v[x, 15, 3] = LEAF['c' if x % 8 == 2 else 'e']
    return v


def chunk(t, b): return t + struct.pack('<ii', len(b), 0) + b


def save(name, size, v, pal):
    body = (chunk(b'SIZE', struct.pack('<iii', *size)) + chunk(b'XYZI', struct.pack('<i', len(v)) +
            b''.join(bytes((*p, v[p])) for p in sorted(v, key=lambda p: p[::-1]))) + chunk(b'RGBA', pal))
    open(P(name), 'wb').write(b'VOX ' + struct.pack('<i', 150) + b'MAIN' + struct.pack('<ii', 0, len(body)) + body)
    s = open(INDEX, 'rb').read()
    at, end = s.index(b'palettes={') + 10, s.index(b'}, models')
    quoted = re.findall(rb'"(?:\\\d{3}|[^"\\])*"', s[at:end])
    pals = [re.sub(rb'\\(\d{3})', lambda k: bytes([int(k[1])]), q[1:-1]) for q in quoted]
    if pal not in pals:
        s = s[:end] + (b'' if s[:end].rstrip().endswith(b',') else b',') + \
            b'"' + b''.join(b'\\%03d' % k for k in pal) + b'"' + s[end:]
        pals.append(pal)
    line = b'["%s"]={%s},' % (name.encode(), b','.join(
        b'%d' % k for k in (*size, pals.index(pal) + 1, *sorted(set(v.values())))))
    old = re.search(rb'(?m)^\["%s"\]=[^\r\n]*' % name.encode(), s)
    if old: s = s[:old.start()] + line + s[old.end():]
    else:
        at = s.index(b'["mart_lift_door"]')
        s = s[:at] + line + b'\r\n' + s[at:]
    open(INDEX, 'wb').write(s); print(name, size, len(v))


if __name__ == '__main__':
    save('lighthouse_planter', (16, 16, 14), planter(True), SHARED)
    save('lighthouse_planter_low', (16, 16, 8), planter(False), SHARED)
    # its blues are in no other room, so it has a palette of its own
    v, pal = load('ship_dining_s')
    pal = bytearray(pal)
    for slot, rgb in {5: (222, 255, 222), 8: (123, 255, 255), 9: (41, 140, 255), 13: (41, 140, 255)}.items():
        pal[slot * 4 - 4:slot * 4 - 1] = bytes(rgb)
    save('ship_dining_s_p1', (32, 48, 14), v, bytes(pal))
    # the keeper's bed: its headboard is brown wood under a pale rail, as drawn
    v, pal = load('ship_bed_p1')
    for z in range(6, 10):
        for x in (1, 2, 13, 14): v[x, 3, z] = 19
        for x in range(4, 12): v[x, 3, z] = 21
    save('ship_bed_p1', (16, 32, 11), v, pal)
