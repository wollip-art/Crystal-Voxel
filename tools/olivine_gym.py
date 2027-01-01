#!/usr/bin/env python3
"""olivine_gym.py (from the repo root): the pieces of Olivine Gym, sculpted
after their tiles: gym_boulder, gym_bumper (two rings of the ribbed pipe along
the walls) and gym_pipe_end (its closed south end). The raised sand arena is
lib/RoomStage.lua. Refreshes data/model_index.lua bytewise. Safe to re-run.
Axes: x east, y south, z up."""
import math, re, struct

P = lambda n: 'assets/vox/%s.vox' % n
d = open(P('gym_bumper'), 'rb').read(); i = d.index(b'RGBA'); pal = d[i + 12:i + 12 + 1024]
TAN, DARK, SAND, BROWN, CREAM, RED, PINK = 1, 2, 3, 4, 5, 10, 11


def save(name, size, v):
    # kept solid: a hollow shell would be meshed on its inside too
    c = lambda t, b: t + struct.pack('<ii', len(b), 0) + b
    body = (c(b'SIZE', struct.pack('<iii', *size)) + c(b'XYZI', struct.pack('<i', len(v)) +
            b''.join(bytes((*p, v[p])) for p in sorted(v, key=lambda p: p[::-1]))) + c(b'RGBA', pal))
    open(P(name), 'wb').write(b'VOX ' + struct.pack('<i', 150) + b'MAIN' + struct.pack('<ii', 0, len(body)) + body)
    line = b'["%s"]={%s},' % (name.encode(), b','.join(b'%d' % k for k in (*size, 1, *sorted(set(v.values())))))
    f = 'data/model_index.lua'; s = open(f, 'rb').read()
    old = re.search(rb'(?m)^\["%s"\]=[^\r\n]*' % name.encode(), s)
    if old: s = s[:old.start()] + line + s[old.end():]
    else:
        at = s.index(b'["gym_bumper"]'); at = s.index(b'\n', at) + 1
        s = s[:at] + line + (b'\r\n' if s[at-2:at] == b'\r\n' else b'\n') + s[at:]
    open(f, 'wb').write(s); print(name, size, len(v))


# ---- the boulder, tiles 70 71 / 86 87. Its drawing is a ball seen from the
# south and above, so it is laid over the ball from exactly there.
ART = """
      bbbbb
    bc::##bc
   c::::###bc
  c:::::##bbbc
 b::::::###bcbc
 c:::::##bbbbcc
 b:::##bbbcbcbcb
c###:bbcbcbcbcbc
c#::bbcbbbcbcbcc
cb:#bcbc#bbcbcbc
cbbbbbc###cbcbcb
bcbbbc###cbcbccb
cbcbcb##cbccc#bc
bcbcccbc##bccbbc
 bcbcbc##bbcbccb
  bcbcbccccbb
""".split('\n')[1:17]
INK = {'#': TAN, 'c': DARK, ':': SAND, 'b': BROWN}


def boulder():
    R, H = 7.7, 14
    solid = {}
    for x in range(16):
        for y in range(16):
            for z in range(H):
                dx, dy, dz = (x - 7.5) / R, (y - 7.5) / R, (z + .5 - 5.6) / (8.4 if z > 5 else 9.5)
                # knocked about a little: no two sides of it alike
                a = math.atan2(dy, dx)
                lump = 1 + .06 * math.sin(3 * a + 1)
                if (abs(dx) ** 2.3 + abs(dy) ** 2.3 + abs(dz) ** 2.3) <= lump: solid[x, y, z] = 0
    # every column's outline is stretched onto the same column of the drawing;
    # the far side, never drawn, wears the drawing turned round
    def seen(x, y, z):
        if (z + .5 - 5.6) / 8.4 + (y - 7.5) / R > -.12: return x, y - z
        return 15 - x, 15 - y - z
    span = {}
    for p in solid:
        x, s = seen(*p)
        lo, hi = span.get(x, (99, -99)); span[x] = (min(lo, s), max(hi, s))
    for p in solid:
        x, s = seen(*p)
        lo, hi = span[x]
        col = [r for r in range(16) if x < len(ART[r]) and ART[r][x] != ' ']
        t = (s - lo) / max(1, hi - lo)
        solid[p] = INK[ART[col[min(len(col) - 1, int(t * len(col)))]][x]]
        if seen(*p)[0] != p[0] or p[1] < 3:                                   # in broad patches, not dots
            solid[p] = SAND if t < .2 and x < 9 else BROWN if t < .45 or x < 5 else DARK
    return solid


# ---- the pipe, tiles 10 11: a ring every 8px, red in the groove, pink behind
# it and cream on its crest, red again low down the sides
def pipe(length, end=False):
    v, CZ = {}, 7.5
    for y in range(length):
        k = (y - 3) % 8                                 # the groove is drawn on row 3
        R = [6.9, 7.6, 8.0, 8.0, 8.0, 8.0, 8.0, 7.6][k]
        cap = length - 1 - y
        if end and cap < 4: R = min(R, [5.0, 6.3, 7.1, 7.6][cap])
        for x in range(16):
            for z in range(16):
                dx, dz = x - 7.5, z - CZ
                if math.hypot(dx, dz) > R: continue
                side = abs(dx) if z > CZ else 9
                if k == 0: c = RED
                elif z < 4: c = RED
                elif k <= 3: c = PINK
                else: c = CREAM if side < (4 if k == 4 else 6) else PINK
                if end and cap < 4:
                    c = RED if cap < 3 or z < 9 else PINK
                v[x, y, z] = c
            # down to the floor, so that no light comes under it
            if abs(x - 7.5) < R - 1:
                for z in range(0, 6): v.setdefault((x, y, z), RED)
    return v


if __name__ == '__main__':
    save('gym_boulder', (16, 16, 14), boulder())
    save('gym_bumper', (16, 16, 16), pipe(16))
    save('gym_pipe_end', (16, 16, 16), pipe(16, True))
