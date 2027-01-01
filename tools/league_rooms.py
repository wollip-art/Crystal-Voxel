#!/usr/bin/env python3
"""league_rooms.py (from the repo root): the sculpted pieces of Lance's hall
and the Hall of Fame: statue_dragon, fame_machine, fame_terminal. The rooms
themselves are lib/RoomStage.lua. Also refreshes data/model_index.lua.
Axes: x east, y south, z up. Safe to re-run."""
import re, struct
P = lambda n: 'assets/vox/%s.vox' % n
d = open(P('statue_ball_c'), 'rb').read(); i = d.index(b'RGBA'); pal = d[i+12:i+12+1024]
DARK, LIGHT, BODY, SHADE, SKY, BLUE = 2, 5, 6, 7, 12, 13

def save(n, size, v):
    v = {p: c for p, c in v.items() if c}
    # what nobody can see is left out
    near = lambda p: [(p[0]+a, p[1]+b, p[2]+c) for a, b, c in
                      ((1,0,0),(-1,0,0),(0,1,0),(0,-1,0),(0,0,1),(0,0,-1))]
    v = {p: c for p, c in v.items() if p[2] == 0 or any(q not in v for q in near(p))}
    assert all(0 <= p[k] < size[k] for p in v for k in range(3)), (n, [p for p in v if any(not 0 <= p[k] < size[k] for k in range(3))][:3])
    c = lambda t, b: t + struct.pack('<ii', len(b), 0) + b
    body = (c(b'SIZE', struct.pack('<iii', *size)) + c(b'XYZI', struct.pack('<i', len(v)) +
            b''.join(bytes((*p, v[p])) for p in sorted(v, key=lambda p: p[::-1]))) + c(b'RGBA', pal))
    open(P(n), 'wb').write(b'VOX ' + struct.pack('<i', 150) + b'MAIN' + struct.pack('<ii', 0, len(body)) + body)
    index(n, size, sorted(set(v.values())))

def index(n, size, used):
    p = 'data/model_index.lua'; s = open(p, encoding='latin1', newline='').read()
    nl = '\r\n' if '\r\n' in s else '\n'
    like = re.search(r'^\["statue_ball_c"\]=\{\d+,\d+,\d+,(\d+),', s, re.M)[1]
    e = '["%s"]={%s},' % (n, ','.join(map(str, [*size, like, *used])))
    if '["%s"]=' % n in s: s = re.sub(r'(?m)^\["%s"\]=[^\r\n]*' % n, lambda _: e, s)
    else:
        L = s.split(nl); k = max(i for i, l in enumerate(L) if l.startswith('["') and l < e)
        L.insert(k + 1, e); s = nl.join(L)
    open(p, 'w', encoding='latin1', newline='').write(s); print(e)

def box(v, x0, x1, y0, y1, z0, z1, c):
    for x in range(x0, x1):
        for y in range(y0, y1):
            for z in range(z0, z1): v[x, y, z] = c
def ball(v, c, r, col, keep=lambda *p: True):
    for x in range(40):
        for y in range(40):
            for z in range(40):
                if sum(((q + .5 - a) / b) ** 2 for q, a, b in zip((x, y, z), c, r)) <= 1 and keep(x, y, z):
                    v[x, y, z] = col(x, y, z) if callable(col) else col

# ---- the dragon's head on its plinth: jaws open to the east, as drawn
def dragon():
    v, Y = {}, 18
    box(v, 0, 16, 9, 27, 0, 2, SHADE); box(v, 1, 15, 10, 26, 2, 4, LIGHT)
    box(v, 2, 14, 11, 25, 4, 11, BODY); box(v, 1, 15, 10, 26, 11, 13, SHADE)
    box(v, 1, 15, 10, 26, 13, 14, LIGHT)
    for x in range(4, 12): v[x, 24, 5] = v[x, 24, 9] = SHADE          # a sunk panel
    for z in range(5, 10): v[4, 24, z] = v[11, 24, z] = SHADE
    stone = lambda x, y, z: BODY
    ball(v, (6, Y, 16), (5.2, 5, 5), stone)                            # the neck
    ball(v, (5.5, Y, 20), (4, 4, 5), stone)
    ball(v, (6.5, Y, 25.5), (5, 4.6, 4.2), stone)                      # the skull
    ball(v, (11, Y, 26), (5, 3.2, 2.7), stone, lambda x, y, z: z >= 24)   # the muzzle
    ball(v, (11, Y, 19.6), (4.6, 3, 2), stone)                         # the lower jaw
    for (x, y, z), c in list(v.items()):                                # the gullet
        if x >= 9 and 20 < z < 24 and z > 13: del v[x, y, z]
    for y in range(Y - 3, Y + 3):
        for z in range(21, 24): v[8, y, z] = DARK
    for x in range(9, 14):
        for y in range(Y - 1, Y + 1): v[x, y, 21] = DARK               # the tongue's shadow
    for y in (Y - 3, Y + 2):                                            # teeth
        for x in (11, 13): v[x, y, 23] = v[x - 1, y, 21] = LIGHT
    for y in (Y - 1, Y): v[15, y, 22 if 0 else 24] = SHADE
    for y in (Y - 2, Y + 1): v[14, y, 28] = DARK; v[13, y, 28] = BODY   # nostrils
    for s in (-1, 1):
        f = lambda k: Y + k if s > 0 else Y - 1 - k
        for x, c in ((8, DARK), (9, LIGHT), (10, DARK)):                # the eye, deep under a brow
            v[x, f(4), 26] = c; v[x, f(3), 26] = c
        for x in range(7, 12): v[x, f(4), 28] = LIGHT; v[x, f(3), 28] = LIGHT
        for x in range(7, 11): v[x, f(4), 27] = SHADE
        for x, z in ((4, 22), (3, 23), (2, 24), (4, 23), (3, 24), (4, 24), (3, 25), (4, 21)):
            v[x, f(5), z] = LIGHT if x == 3 or z == 24 else SHADE       # the cheek frill
            v[x, f(4), z] = SHADE
        for k, (x, z) in enumerate(((5, 29), (4, 30), (3, 31), (2, 32), (1, 33), (0, 34))):  # horns
            o = 3 + k // 2
            for dz in (0, 1):
                v[x, f(o), z + dz] = LIGHT
                if k < 4: v[x + 1, f(o), z + dz] = LIGHT
                if k < 2: v[x, f(o - 1), z + dz] = BODY
    for x, h in ((11, 29), (9, 31), (7, 32), (5, 31), (3, 30)):        # the crest
        for z in range(27, h + 1):
            for y in (Y - 1, Y):
                v[x, y, z] = LIGHT if z > h - 2 else BODY
                if z < h: v[x - 1, y, z] = BODY if z < h - 1 else SHADE
    for z, x in ((16, 1), (19, 1), (22, 0)):                            # and down the nape
        for y in (Y - 1, Y): v[x, y, z] = LIGHT; v[x + 1, y, z] = BODY; v[x + 1, y, z + 1] = SHADE
    for (x, y, z), c in list(v.items()):                                # scales
        if c == BODY and 14 <= z < 24 and x < 9 and (x + y + 2 * z) % 5 == 0: v[x, y, z] = SHADE
    return v
save('statue_dragon', (16, 32, 36), dragon())

# ---- the machine that records the champions
def machine():
    v, W = {}, 64
    m = lambda x: 63 - x
    def both(x0, x1, y0, y1, z0, z1, c):
        box(v, x0, x1, y0, y1, z0, z1, c); box(v, 64 - x1, 64 - x0, y0, y1, z0, z1, c)
    box(v, 0, W, 0, 40, 0, 3, BLUE)                                     # the base and its pad
    box(v, 15, 49, 24, 40, 2, 3, SKY)
    for x in range(15, 49):
        for y in (24, 39): v[x, y, 2] = BLUE
    box(v, 15, 49, 40, 44, 0, 2, BLUE); box(v, 15, 49, 44, 48, 0, 1, BLUE)   # two steps
    box(v, 15, 49, 41, 43, 1, 2, SKY); box(v, 15, 49, 45, 47, 0, 1, SKY)
    # the rail: a U of ribbed blue metal
    rib = [SKY, SKY, BLUE, SKY, SKY, BLUE, SKY, BLUE]
    for x in range(15):
        for y in range(40):
            k = min(x, 39 - y)                                          # in from the outside
            if k >= 8: continue
            top = 13 if 0 < k < 7 else 12
            for z in range(3, top):
                c = BLUE
                if z == top - 1: c = rib[k]
                elif z == 9: c = DARK
                elif z == 8 and (x + y) % 8 == 3: c = LIGHT
                elif z == 3: c = DARK
                for q in (x, m(x)): v[q, y, z] = c
    # the low cabinets between rail and console
    both(8, 16, 8, 30, 3, 9, BLUE); both(9, 15, 10, 29, 8, 9, SKY)
    both(8, 17, 0, 8, 3, 15, BLUE)
    for z in (6, 9, 12):
        both(8, 17, 7, 9, z, z + 2, SKY)
        both(8, 17, 7, 9, z + 1, z + 2, DARK)
        for x in (15, 48): v[x, 8, z] = LIGHT
    # the housing: a tall hood with vents
    box(v, 17, 47, 0, 13, 3, 35, BLUE); box(v, 19, 45, 0, 14, 20, 36, SKY)
    box(v, 18, 46, 0, 12, 35, 37, SKY); box(v, 21, 43, 2, 10, 36, 38, BLUE)
    for z in range(20, 36):
        for x in (18, 45): v[x, 13, z] = DARK
    for z in (31, 29, 27):
        for x0 in (22, 39):
            v[x0, 13, z] = v[x0 + 1, 13, z] = DARK; v[x0 + 2, 13, z] = LIGHT
    # the screen, tipped back in its bezel
    for z in range(11, 26):
        y = 20 - round((z - 11) * 6 / 14)
        for x in range(23, 41):
            edge = x in (23, 40) or z in (11, 25)
            c = SKY if z == 25 else BLUE if edge or x in (24, 39) or z == 12 else DARK
            for q in range(12, y + (1 if c != DARK else 0)): v[x, q, z] = BLUE
            v[x, y if c != DARK else y - 1, z] = c
    for x in (24, 25, 27, 38, 39): v[x, 14, 25] = LIGHT
    v[27, 15, 22] = LIGHT; v[26, 15, 22] = v[28, 15, 22] = BLUE
    for x in (28, 30, 31, 33, 34, 35): v[x, 17, 17] = SKY                # a line on it
    # arms sweeping down either side of the desk
    for y in range(13, 24):
        top = [22, 22, 21, 20, 19, 18, 16, 15, 14, 13, 12][y - 13]
        for x in range(17, 23):
            if y > 20 and x < 19 or y > 22 and x < 21: continue
            for z in range(3, top + (x in (19, 20))):
                c = DARK if x in (17, 22) else BLUE
                if z >= top - 1 and x in (19, 20): c = SKY
                if y > 19 and z >= top - 1 and x == 20: c = LIGHT
                for q in (x, m(x)): v[q, y, z] = c
    # the desk and its keys
    box(v, 23, 41, 13, 24, 3, 11, DARK)
    box(v, 23, 41, 21, 24, 3, 10, BLUE); box(v, 24, 40, 23, 24, 5, 8, SKY)
    for x0, x1, c in ((24, 27, LIGHT), (28, 36, SKY), (37, 40, LIGHT)):
        box(v, x0, x1, 21, 23, 10, 12, c); box(v, x0, x1, 23, 24, 10, 11, BLUE)
    return v
save('fame_machine', (64, 48, 38), machine())

def terminal():
    v = {}
    box(v, 0, 16, 2, 22, 0, 3, SHADE); box(v, 0, 16, 2, 22, 1, 2, DARK)
    box(v, 5, 11, 21, 22, 1, 2, LIGHT)
    for z in range(3, 16):
        f = 19 - round((z - 3) * 6 / 12)                                # the face leans back
        for x in range(1, 15):
            for y in range(4, f + 1):
                c = BODY
                if x in (1,) and y == f: c = LIGHT
                if x in (14,) or z == 3: c = SHADE
                v[x, y, z] = c
            r, k = z - 6, x - 5
            if 0 <= r < 7 and 0 <= k < 6:
                v[x, f, z] = 0 if 0 < r < 6 else DARK
                v[x, f - 1, z] = LIGHT if r in (1, 3, 5) and k in (1, 3) or r in (2, 4) and k in (2, 4) and 0 else DARK
    for x in range(1, 15):
        v[x, 13, 15] = LIGHT; v[x, 4, 15] = SHADE
    return v
save('fame_terminal', (16, 24, 16), terminal())
