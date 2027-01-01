#!/usr/bin/env python3
"""burned_tower.py (from the repo root): the inside of Ecruteak's Burned Tower.

On 1F, inked from the tiles themselves: the round charred logs with their
rings (tiles 17/33 from the front, 65/49 from above) and the fallen rock
(4 5 / 20 21). Round the floor, where the map is black: what the fire left of
the outer walls, the broken edge of the floor, two fallen beams, and the
splintered boards of the hole to the basement. Also the basement's stone steps
(54 55). Refreshes data/model_index.lua.
Axes: x east, y south, z up. Safe to re-run."""
import re, struct
P = lambda n: 'assets/vox/%s.vox' % n
read = lambda n: open(P(n), 'rb').read()
PAL = (lambda d: d[d.index(b'RGBA') + 12:][:1024])(read('tower_boulder_p1'))
ROCK = (lambda d: d[d.index(b'RGBA') + 12:][:1024])(read('cave_bank'))
MID, BLACK, DARK, LIGHT = 36, 37, 38, 39          # the tower's four colours
INK = {'.': LIGHT, ':': MID, 'o': DARK, '#': BLACK}

def noise(a, b, c=0):
    """Same ruin every time: 0..99."""
    n = (a * 73 + b * 151 + c * 283 + 17) % 1009
    return (n * n + a * 7 + b * 13) % 1009 % 100

def save(n, size, v, pal=PAL, indexed=True):
    near = lambda p: [(p[0]+a, p[1]+b, p[2]+c) for a, b, c in
                      ((1,0,0),(-1,0,0),(0,1,0),(0,-1,0),(0,0,1),(0,0,-1))]
    v = {p: c for p, c in v.items() if any(q not in v for q in near(p))}   # only what shows
    assert all(0 <= p[k] < size[k] for p in v for k in range(3)), n
    c = lambda t, b: t + struct.pack('<ii', len(b), 0) + b
    body = (c(b'SIZE', struct.pack('<iii', *size)) + c(b'XYZI', struct.pack('<i', len(v)) +
            b''.join(bytes((*p, v[p])) for p in sorted(v, key=lambda p: p[::-1]))) + c(b'RGBA', pal))
    open(P(n), 'wb').write(b'VOX ' + struct.pack('<i', 150) + b'MAIN' + struct.pack('<ii', 0, len(body)) + body)
    if not indexed: return
    f = 'data/model_index.lua'; s = open(f, encoding='latin1', newline='').read()
    nl = '\r\n' if '\r\n' in s else '\n'
    row = re.search(r'^\["tower_log"\]=\{\d+,\d+,\d+,(\d+),', s, re.M)[1]
    e = '["%s"]={%s},' % (n, ','.join(map(str, [*size, row, *sorted(set(v.values()))])))
    if '["%s"]=' % n in s: s = re.sub(r'(?m)^\["%s"\]=[^\r\n]*' % n, lambda _: e, s)
    else:
        L = s.split(nl); k = max(i for i, l in enumerate(L) if l.startswith('["') and l < e)
        L.insert(k + 1, e); s = nl.join(L)
    open(f, 'w', encoding='latin1', newline='').write(s); print(e, len(v), 'voxels')

def box(v, x0, x1, y0, y1, z0, z1, c):
    for x in range(x0, x1):
        for y in range(y0, y1):
            for z in range(z0, z1): v[x, y, z] = c(x, y, z) if callable(c) else c

# ------------------------------------------------------------------ the logs --
TOP = ['..####..', '.#:oo:#.', '#.o::o:#', '#.:oo::#', '#.:oo::#', '#o.:::##', '.#o.:##.', '..####..']
BARK = ['.oo##:', ':.::o#', ':::oo#', ':o:oo#', ':oooo#', 'ooo:o#', 'ooooo#', 'o:o:o#', 'o:ooo#', 'oooo##']
ROUND = [(2, 5), (1, 6), (0, 7), (0, 7), (0, 7), (0, 7), (1, 6), (2, 5)]
HIGH = 15
def post(v, ox, oy, h=HIGH):
    for y, (a, b) in enumerate(ROUND):
        for x in range(a, b + 1):
            for z in range(h):
                if z == h - 1:
                    c = INK[TOP[y][x]] if TOP[y][x] != '.' or 0 < x < 7 and 1 < y < 6 else BLACK
                else:
                    # the drawn bark goes round the log, lit side west, and is
                    # only ever black in the cleft towards the next one
                    row = BARK[min(9, (h - 2 - z) * 10 // (h - 1))]
                    turn = x if y >= 4 else 7 - x
                    c = INK[row[max(0, min(5, turn - 1))]]
                    if x in (0, 7): c = (MID if z % 7 else DARK) if x == 0 else DARK if z % 4 else BLACK
                v[ox + x, oy + y, z] = c

def logs():
    v = {}; box(v, 0, 8, 7, 9, 0, 12, BLACK); post(v, 0, 4); save('tower_log_p1', (8, 16, HIGH), v)
    v = {}; box(v, 7, 9, 0, 8, 0, 12, BLACK); post(v, 4, 0)
    save('tower_log_side_p1', (16, 8, HIGH), v); save('tower_log_side_top_p1', (16, 8, HIGH), v)
    v = {}; box(v, 0, 16, 7, 9, 0, 12, BLACK); box(v, 7, 9, 9, 16, 0, 12, BLACK)
    post(v, 0, 4); post(v, 8, 4); save('tower_log_join_p1', (16, 16, HIGH), v)

# --------------------------------------------------------------- fallen rock --
def rock():
    d = read('cave_boulder'); i = d.index(b'SIZE'); size = struct.unpack('<iii', d[i+12:i+24])
    j = d.index(b'XYZI'); n = struct.unpack('<i', d[j+12:j+16])[0]
    ink = {1: LIGHT, 2: MID, 3: DARK, 4: BLACK}
    v = {tuple(d[j+16+4*k:j+19+4*k]): ink[d[j+19+4*k]] for k in range(n)}
    save('tower_boulder_p1', size, v)

# ------------------------------------------------------- what is left of the walls --
def wall(n, length, tops, salt, side):
    """Studs with scorched boards between them, `tops(u)` high, falling away in
    splinters. `side`: 'n' has the room to the south, 'w' east, 'e' west."""
    v, THICK = {}, 5
    def put(u, t, z, c):                # t: 0 at the room's side
        v[(u, THICK - 1 - t, z) if side == 'n' else
          (THICK - 1 - t, u, z) if side == 'w' else (t, u, z)] = c
    for u in range(length):
        stud = (u + salt * 5) % 24 < 4
        full = tops(u)
        top = full - noise(u // 3, salt) % 7
        if stud: top = full + 4 + noise(u // 24, salt, 3) % 7 - (u % 4 in (0, 3))
        for z in range(max(2, top)):
            course, r = divmod(z, 6)
            gone = z > 9 and noise((u + course * 7) // 13, course, salt) < 20     # boards burnt away
            char = top - z + noise(u // 2, z // 3, salt) % 4
            if stud:
                c = BLACK if char < 6 else DARK if (u + salt * 5) % 24 in (0, 3) or noise(u, z // 5) < 20 else MID
                for t in range(4): put(u, t, z, c if t < 3 else BLACK)
            elif not gone:
                c = (BLACK if r == 0 or char < 5 else DARK if char < 11 or noise((u + course * 7) // 13, course, 5) < 55
                     else LIGHT if r == 5 and char > 15 else MID)
                for t in (2, 3): put(u, t, z, c if t == 2 else BLACK)
    size = (length, THICK, max(z for *_, z in v) + 1)
    save(n, size if side == 'n' else (THICK, length, size[2]), v)

def walls():
    def back(u):                        # two gaps burnt right down, highest in the corners
        gap = min(abs(u - 92) / 20, abs(u - 196) / 26)
        return round(min(38 - 10 * abs(1 - abs(u - 136) / 136) , 14 + 26 * gap))
    wall('burned_wall_n', 255, lambda u: back(u), 1, 'n')
    drop = lambda u, a: round(max(4, a - 0.15 * u - (8 if 70 < u < 110 else 0)))
    wall('burned_wall_w', 255, lambda u: drop(u, 34), 2, 'w')
    wall('burned_wall_e', 255, lambda u: drop(u, 30), 3, 'e')

def edge():
    """The floor's south edge: a last splintered board over the joists' ends,
    and the dark under the floor behind them."""
    v, W, D = {}, 255, 24
    for x in range(W):
        reach = 2 + noise(x // 8, 1) % 5 - (noise(x // 17, 2) < 30) * 2
        for y in range(max(1, reach)):
            box(v, x, x + 1, y, y + 1, 6, 8, lambda X, Y, Z: BLACK if Y == reach - 1 or Z == 6 else DARK if Y % 4 == 3 or noise(X // 8, Y // 2, 3) < 25 else MID)
    for x in range(8, W - 6, 24):
        n = 4 + noise(x, 5) % 4
        box(v, x, x + 5, 0, n, 0, 6, lambda X, Y, Z: MID if Y == n - 1 and 0 < Z < 5 and 0 < (X - x) < 4 else DARK)
    v = {(x, y, z + D): c for (x, y, z), c in v.items()}
    box(v, 0, W, 3, 4, 0, D, BLACK)
    for x in range(W):
        for z in range(D, D + 6): v.setdefault((x, 3, z), BLACK)
    save('burned_floor_edge', (W, 8, 8 + D), v)

def beam(n, size, a, b, r=2.3):
    """A charred timber from a to b, snapped at both ends."""
    v, L = {}, sum((q - p) ** 2 for p, q in zip(a, b)) ** .5
    d = [(q - p) / L for p, q in zip(a, b)]
    for x in range(size[0]):
        for y in range(size[1]):
            for z in range(size[2]):
                p = (x + .5 - a[0], y + .5 - a[1], z + .5 - a[2])
                t = sum(q * e for q, e in zip(p, d))
                off = [q - t * e for q, e in zip(p, d)]
                jag = noise(x // 2, y // 2, z // 2) % 4
                if jag <= t <= L - jag and max(map(abs, off)) < r:
                    v[x, y, z] = (BLACK if t < 5 + jag else MID if off[2] > .6 and
                                  noise(int(t) // 7, 1, 7) < 70 else DARK)
    save(n, size, v)

def hole():
    """Broken board ends round the hole, two of them hanging, and the joist
    they broke from. Its top is the floor; the middle 16 by 16 is open."""
    v = {}
    for y in range(16):
        b = y // 4
        for side in (0, 1):
            n = 1 + noise(b, side, 4) % 4 + (noise(y, side, 6) < 40)
            for k in range(n):
                x = k if side == 0 else 15 - k
                for z in (10, 11): v[x, y, z - (k > 2)] = BLACK if k >= n - 2 or y % 4 == 3 else DARK if z == 10 else MID
    for x in range(16):
        for z in range(4, 10): v[x, 0, z] = v[x, 1, z] = DARK if z in (8, 9) else BLACK      # the joist behind
    save('burned_hole', (16, 16, 12), v)

# --------------------------------------------------------- the basement's steps --
def steps():
    v = {}
    for y in range(16):
        h = 16 - 4 * (y // 4)
        for x in range(16):
            for z in range(h):
                riser = z >= h - 4 and y % 4 == 3
                c = 4 if x == 0 else 3 if x == 1 and z < h - 1 else 2
                if z == h - 1: c = 4 if x == 0 else 2 if y % 4 == 0 or x == 15 else 1
                elif riser: c = 4 if z == h - 4 else c if x < 2 else 2
                elif z < h - 1 and y == 15: c = 3
                v[x, y, z] = c
    save('cave_steps', (16, 16, 16), v, ROCK, False)     # like cave_bank, read from the file

logs(); rock(); walls(); edge(); hole(); steps()
# each leans in one plane only: a beam across the grid costs six times the faces
beam('burned_beam_a', (5, 70, 42), (2.5, 3, 37), (2.5, 66, 13))
beam('burned_beam_b', (38, 5, 34), (2, 2.5, 30), (35, 2.5, 13))
