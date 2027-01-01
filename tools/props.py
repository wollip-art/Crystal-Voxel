#!/usr/bin/env python3
"""props.py : the last props that were still flat, boxy or the wrong thing.
Run from the repository root; writes assets/vox/<name>.vox and refreshes their
entries in data/model_index.lua.

  rock_mound       the 4x4-tile rock drawn like the dirt banks (43-45 / 59-61 /
                   75-77), put together from the crystal_ledge_* pieces
  port_bollard     the mooring posts of both ports
  kanto_stone_post the white stone posts, with the round crown they are drawn with
  ship_door        the Fast Ship's red cabin doors
  ship_computer    the computer in the north-west cabin
  captain_chair    the captain's armchair
  base_plant, base_plant_p1   the potted palms underground, in both palettes
  roof_telescope, roof_capsules, roof_drinks   on top of the Goldenrod store
  mart_lift_frame, mart_lift_leaf      the store elevators (lib/TowerDoors.lua)
  gate_doorway, gate_door              the gatehouses' north doors

x runs east, y south (the side the camera sees), z up."""
import math
import re
import struct

VOX = 'assets/vox/%s.vox'


def load(name):
    b = open(VOX % name, 'rb').read()
    i, v, pal = 20, None, None
    while i < len(b):
        t, n = b[i:i + 4], struct.unpack('<I', b[i + 4:i + 8])[0]
        d = b[i + 12:i + 12 + n]
        if t == b'XYZI' and v is None:
            v = {tuple(d[k:k + 3]): d[k + 3] for k in range(4, len(d), 4)}
        if t == b'RGBA': pal = d
        i += 12 + n
    return v, pal


def save(name, size, v, pal):
    chunk = lambda t, b: t + struct.pack('<ii', len(b), 0) + b
    out = (chunk(b'SIZE', struct.pack('<iii', *size))
           + chunk(b'XYZI', struct.pack('<i', len(v)) + b''.join(
               bytes((*p, v[p])) for p in sorted(v, key=lambda p: p[::-1])))
           + chunk(b'RGBA', pal))
    open(VOX % name, 'wb').write(b'VOX ' + struct.pack('<i', 150) + b'MAIN'
                                 + struct.pack('<ii', 0, len(out)) + out)
    print(name, size, len(v), 'voxels')
    made.append((name, size, sorted(set(v.values())), pal))


made = []
SHARED = load('tower_lift_door')[1]      # the palette all the furniture shares
TAN, DARK, CREAM, GREY, STEEL, SKY, BLUE, RED, PINK = 1, 2, 5, 6, 7, 8, 9, 10, 11
PALE, DEEP = 12, 13                      # the gatehouses' two blues


def box(v, x, y, z, c):
    for i in range(*x):
        for j in range(*y):
            for k in range(*z): v[i, j, k] = c


# ---- the rock mound: the bank's own pieces, its foot drawn out to twice the
# height so that it stands as a boulder and not as a doormat
def mound():
    v, pal, rise = {}, None, 5
    rows = [('nw', 'n', 'n', 'ne')] + [('w', 'c', 'c', 'e')] * 2 + [('sw', 's', 's', 'se')]
    for r, row in enumerate(rows):
        for c, piece in enumerate(row):
            part, pal = load('crystal_ledge_' + piece)
            for (x, y, z), ink in part.items():
                for k in ([z + rise] if z > 2 else [z, z + 3] if z < 2 else range(z, z + rise + 1)):
                    v[c * 8 + x, r * 8 + y, k] = ink
    save('rock_mound', (32, 32, 8 + rise), v, pal)


# ---- the mooring post (tiles 1 2 / 17 18): a smooth round-headed post, lit from
# the west, a dark line at the water and the drawing's cleat on its face
def bollard():
    lit, shade, dark = 2, 3, 4
    pal = load('cave_boulder')[1]
    v, R, H, crown = {}, 6.6, 16, 6
    for x in range(14):
        for y in range(14):
            dx, dy = x - 6.5, y - 6.5
            d = (dx * dx + dy * dy) ** .5
            if d > R: continue
            top = H - crown + crown * (1 - (d / (R + .3)) ** 2) ** .5
            for z in range(round(top)):
                v[x, y, z] = dark if z < 2 else lit if dx + dy * .35 < 2 else shade
    front = lambda x, z: max((y for y in range(14) if (x, y, z) in v), default=None)
    for z, xs in ((11, (5, 6)), (10, (5, 6, 7)), (9, (7, 8)), (8, (8,))):
        for x in xs: v[x, front(x, z), z] = shade if z == 11 else dark
    save('port_bollard', (14, 14, H), v, pal)


# ---- the white stone post: the drum as it was, and a low crown on it
def stone_post():
    v, pal = load('kanto_stone_post')
    v = {p: c for p, c in v.items() if p[2] < 22}
    rim, white, grey = 1, 4, 2
    for x in range(30):
        for y in range(30):
            d = ((x - 14.5) ** 2 + (y - 14.5) ** 2) ** .5
            if d > 12.6: continue
            h = round(5.4 * (1 - (d / 13.2) ** 2) ** .5)
            for z in range(h):
                # the drawing's grey crescent along the crown's near edge
                v[x, y, 22 + z] = grey if d > 9.4 and y > 14 else white
            v[x, y, 21] = rim if d > 11.8 else white
    save('kanto_stone_post', (30, 30, 27), v, pal)


# ---- doors, drawn one pixel a voxel
def faced(art, key, depth, height, front, back=DARK):
    """a wall piece wearing `art`, `front(x, row)` voxels deep at each pixel"""
    v = {}
    for row, line in enumerate(art):
        for x, ch in enumerate(line):
            z, f = height - 1 - row, front(x, row)
            for y in range(f): v[x, y, z] = back
            v[x, f - 1, z] = key[ch]
    return v


def ship_door():
    art = ['................', '....:######:....', '...##oooooo##...', '..#oo::::::oo#..',
           '.o#o:oo##oo:o#o.', '.#o:oo#::#oo:o#.', '.#o:oo#::#oo:o#.', '.#o:ooo##ooo:o#.',
           '.#o:oooooo###o#.', '.#o:oooooo#.#o#.', '.#o:oooooo#:#o#.', '.#o:oooooo#:#o#.',
           '.#o:ooooooo#:o#.', '.#o::::::::::o#.', '.#oooooooooooo#.', '.##############.']
    key = {'.': CREAM, ':': PINK, 'o': RED, '#': DARK}

    def front(x, row):
        ch, inside = art[row][x], 3 <= x <= 12 and 3 <= row <= 13
        if ch == '.' and not inside: return 15          # the bulkhead
        if inside and 10 <= x <= 12 and 8 <= row <= 12 and ch != 'o': return 16   # the handle
        if inside and row <= 7 and 5 <= x <= 10 and ch in '#:' and 4 <= row <= 7: return 14
        return 15 if inside else 16                     # the rim stands proud
    v = faced(art, key, 16, 16, front)
    for x in range(16):
        for y in range(15): v[x, y, 15] = CREAM
    save('ship_door', (16, 16, 16), v, SHARED)


def mart_lift():
    v, _ = load('mart_lift_door')
    leaf = {}
    for x in range(1, 15):
        for z in range(1, 13):
            for y in range(5, 16): v.pop((x, y, z), None)
            v[x, 4, z] = STEEL if z > 2 else DARK       # the car's back wall
        for y in range(5, 14): v[x, y, 0] = GREY
    for x in range(1, 8):
        for z in range(12):
            leaf[x - 1, 0, z] = STEEL
            leaf[x - 1, 1, z] = {1: CREAM, 7: DARK}.get(x, GREY)
    save('mart_lift_frame', (16, 16, 16), v, SHARED)
    save('mart_lift_leaf', (7, 2, 12), leaf, SHARED)


def gate():
    art = ['b:::::::::::::#b', 'b:::::::::::::#b', 'b:...........:#b', 'b:bbbbbbbbbbbb#b',
           'b:bbbbbbbbbbbb#b', 'b:b#:::::::##b#b', 'b:b#:######b#b#b', 'b#b#:######b#b#b',
           'b#b##bbbbbbb#b#b', 'b#b##########b#b', 'b#b#::::::::#b#b', 'b#b##bbbbbbb#b#b',
           'b#b#:########b#b', 'b#b##bbbbbbb#b#b', 'bbb##########bbb', 'bbbbbbbbbbbbbbbb']
    key = {'.': CREAM, ':': PALE, '#': DEEP, 'b': DARK}
    v = faced(art, key, 16, 16, lambda x, row: 16)
    top = [PALE, CREAM] + [DEEP] * 5 + [DARK]           # tile 16, back to front
    for x in range(16):
        for y in range(15): v[x, y, 15] = top[y % 8]
    leaf = {}
    for x in range(2, 14):
        for z in range(1, 13):
            for y in range(5, 16): v.pop((x, y, z), None)
            v[x, 4, z] = STEEL
            row = 15 - z
            ch = art[row][x]
            # the two panels are let into the leaf by a pixel
            sunk = 4 <= x <= 11 and (row in (6, 7) or row in (10, 12)) and ch != 'b'
            leaf[x - 2, 0, z - 1] = DARK
            if not sunk: leaf[x - 2, 1, z - 1] = key[ch]
            else: leaf[x - 2, 0, z - 1] = key[ch]
        for y in range(5, 16): v[x, y, 0] = DARK
    save('gate_doorway', (16, 16, 16), v, SHARED)
    save('gate_door', (12, 2, 12), leaf, SHARED)


# ---- the Fast Ship's furniture
def ship_computer():
    """tiles 45 61 / 82 83 / 92 93: a blue set with its screen over a keyboard"""
    v = {}
    box(v, (0, 16), (1, 15), (0, 7), BLUE)              # the desk
    box(v, (0, 16), (14, 15), (0, 7), SKY)
    for z in (1, 3, 5): box(v, (3, 13), (14, 15), (z, z + 1), DARK)
    for x in (0, 15): box(v, (x, x + 1), (1, 15), (0, 7), DARK)
    box(v, (0, 16), (1, 15), (7, 8), DARK)
    box(v, (1, 15), (2, 14), (7, 8), BLUE)
    box(v, (2, 14), (10, 14), (8, 9), DARK)             # the keyboard
    for y in (10, 12):
        for x in range(3, 13): v[x, y, 8] = CREAM if (x + y) % 2 else SKY
    box(v, (2, 14), (1, 9), (8, 20), BLUE)              # the set
    box(v, (2, 14), (8, 9), (8, 20), SKY)
    for x in (2, 13): box(v, (x, x + 1), (1, 9), (8, 20), CREAM)
    box(v, (2, 14), (1, 9), (19, 20), CREAM)
    box(v, (3, 13), (8, 9), (10, 19), DARK)             # the screen, let in
    box(v, (4, 12), (8, 9), (11, 18), 0)
    for p in [p for p, c in v.items() if c == 0]: del v[p]
    box(v, (4, 12), (7, 8), (11, 18), DARK)
    for x, z in ((5, 16), (6, 16), (5, 14), (6, 14), (7, 14), (8, 14), (5, 12), (6, 12)):
        v[x, 7, z] = SKY
    save('ship_computer', (16, 16, 20), v, SHARED)


def captain_chair():
    """tiles 84 85 / 66 67 / 23 24: a dark-backed blue armchair on a red base"""
    v = {}
    for x, y in ((3, 3), (11, 3), (3, 11), (11, 11)): box(v, (x, x + 2), (y, y + 2), (0, 3), DARK)
    box(v, (2, 14), (2, 14), (3, 5), RED)
    box(v, (2, 14), (2, 14), (5, 8), DARK)
    box(v, (3, 13), (4, 14), (7, 9), BLUE)              # the seat
    box(v, (3, 13), (13, 14), (5, 9), SKY)
    box(v, (3, 13), (1, 4), (5, 20), DARK)              # the back
    box(v, (4, 12), (3, 4), (17, 19), BLUE)
    for x in (4, 11): v[x, 3, 17] = v[x, 3, 18] = SKY
    for x0 in (1, 13):                                  # the arms
        box(v, (x0, x0 + 2), (3, 13), (7, 12), DARK)
        box(v, (x0, x0 + 2), (4, 13), (12, 13), SKY)
    save('captain_chair', (16, 16, 20), v, SHARED)


# ---- the potted palm (tiles 30 31 / 46 47 / 62 63): fronds that arch out of a
# short trunk and droop, over a brown pot
def palm():
    for name, lime, leaf, moss, clay, rust in (('base_plant', 26, 25, 27, 21, 19),
                                               ('base_plant_p1', 18, 16, 17, TAN, 4)):
        v = {}
        for x in range(16):
            for y in range(16):
                d = math.hypot(x - 7.5, y - 7.5)
                for z in range(8):
                    if d <= (4.2 if z < 1 else 3.9 + z * .16 if z < 6 else 5.3):
                        v[x, y, z] = DARK if z == 5 or z == 7 and d < 4.2 else rust if x > 9 else clay
                if d < 1.5:
                    for z in range(8, 20): v[x, y, z] = DARK if z % 3 == 0 else rust
        for i in range(10):
            turn, low = i * math.tau / 10 + .2, i % 2
            reach = 6.2 if low else 7.4
            for s in range(40):
                t = s / 39
                out, z = reach * t, 20 - 3 * low + (5 - low) * math.sin(t * 2.6) - 7 * t * t
                for w in (-1, 0, 1):
                    if w and (t > .85 or t < .2): continue
                    x = 7.5 + out * math.cos(turn) - w * .9 * math.sin(turn)
                    y = 7.5 + out * math.sin(turn) + w * .9 * math.cos(turn)
                    p = (min(15, max(0, round(x))), min(15, max(0, round(y))))
                    top = round(z)
                    v[(*p, top)] = lime if w == 0 and t > .25 else leaf if s % 7 < 5 else moss
                    v[(*p, top - 1)] = moss if s % 5 else DARK
        # its cell is the lower one of the two the drawing covers
        save(name, (16, 32, 28), {(x, y + 8, z): c for (x, y, z), c in v.items()}, SHARED)


# ---- the roof of the Goldenrod store
RAIL = ['eeeeeeee', 'oooooooo', 'eeeeeeee', 'boeoboeo', 'boeoboeo', 'eoeeeoee', 'bboobboo', 'bbbbbbbb']
RAIL_KEY = {'e': DARK, 'o': GREY, 'b': STEEL}


def roof_telescope():
    """tiles 153 154 / 169 170: a coin telescope looking out over the railing"""
    v = {}
    box(v, (8, 16), (0, 16), (0, 8), DARK)              # the railing runs on
    for x in range(8, 16):
        for y in range(16): v[x, y, 7] = (STEEL, GREY, DARK, GREY, DARK, DARK, GREY, DARK)[x - 8]
    box(v, (1, 8), (6, 14), (0, 2), DARK)
    box(v, (2, 7), (7, 13), (2, 4), STEEL)
    box(v, (3, 6), (8, 11), (4, 10), GREY)              # the post
    box(v, (3, 6), (10, 11), (4, 10), STEEL)
    box(v, (2, 7), (7, 12), (10, 11), DARK)
    for x in range(0, 15):                              # the tube
        for y in range(6, 13):
            for z in range(11, 17):
                if (y in (6, 12)) + (z in (11, 16)) > 1: continue
                v[x, y, z] = (DARK if x in (0, 4, 9) else CREAM if x < 4
                              else GREY if x < 9 else PALE if z > 13 else DEEP)
    save('roof_telescope', (16, 16, 17), v, SHARED)


def roof_capsules():
    """tiles 196-199 / 212-215 / 200-203: three capsule machines at the rail"""
    v = {}
    box(v, (0, 32), (0, 8), (0, 8), DARK)
    for x in range(32):
        for y in range(8): v[x, y, 7] = RAIL_KEY[RAIL[y][x % 8]]
    LEAF, MOSS, LIME = 16, 17, 18
    for i in range(3):
        x0 = 1 + i * 10
        box(v, (x0, x0 + 10), (8, 16), (0, 6), STEEL)   # the base and its slot
        box(v, (x0, x0 + 10), (15, 16), (0, 1), DARK)
        box(v, (x0, x0 + 1), (8, 16), (0, 17), DARK)
        box(v, (x0 + 9, x0 + 10), (8, 16), (0, 17), DARK)
        box(v, (x0 + 1, x0 + 2), (15, 16), (1, 6), GREY)
        box(v, (x0 + 4, x0 + 6), (15, 16), (1, 3), DARK)
        v[x0 + 4, 15, 4] = v[x0 + 5, 15, 4] = LIME
        box(v, (x0 + 1, x0 + 9), (8, 16), (6, 7), DARK)
        for x in range(x0 + 1, x0 + 9):                 # the capsules
            for y in range(8, 15):
                for z in range(7, 14):
                    v[x, y, z] = (LEAF, MOSS, LEAF, LIME, MOSS, LEAF, DARK)[(x * 3 + y * 2 + z * 5 + x * z) % 7]
        box(v, (x0, x0 + 10), (8, 16), (14, 15), DARK)
        box(v, (x0 + 1, x0 + 9), (8, 16), (15, 18), CREAM)   # the lid
        box(v, (x0 + 1, x0 + 9), (15, 16), (15, 16), GREY)
        box(v, (x0 + 4, x0 + 6), (11, 13), (17, 18), GREY)
    save('roof_capsules', (32, 16, 18), v, SHARED)


def roof_drinks():
    """tiles 217 218 / 219 220: the blue drinks machine, its back to the benches"""
    v = {}
    box(v, (6, 16), (1, 15), (0, 21), DEEP)
    box(v, (6, 16), (14, 15), (0, 21), DARK)
    box(v, (7, 15), (14, 15), (1, 13), DEEP)
    box(v, (7, 8), (14, 15), (1, 20), GREY)
    box(v, (8, 15), (14, 15), (13, 19), CREAM)          # the lit panel
    box(v, (10, 13), (14, 15), (15, 17), PALE)
    box(v, (11, 15), (14, 15), (7, 12), DARK)           # the hatch
    box(v, (12, 14), (14, 15), (8, 11), PALE)
    for x in (6, 15): box(v, (x, x + 1), (1, 15), (0, 20), DARK)
    box(v, (6, 16), (1, 15), (19, 20), DARK)
    box(v, (7, 15), (2, 14), (20, 21), CREAM)
    box(v, (9, 12), (6, 9), (20, 21), GREY)
    save('roof_drinks', (16, 16, 21), v, SHARED)


def index():
    """refresh data/model_index.lua, byte by byte: its line endings are mixed"""
    path = 'data/model_index.lua'
    s = open(path, 'rb').read()
    head = s[s.index(b'palettes={') + 10:s.index(b'models')]
    pals = [re.sub(rb'\\(\d{3})', lambda k: bytes([int(k[1])]), m[1])
            for m in re.finditer(rb'"((?:\\\d{3}|[^"\\])*)"', head)]
    for name, size, used, pal in made:
        n = name.encode()
        line = b''
        if pal in pals:
            line = b'["%s"]={%s},\r\n' % (n, b','.join(
                str(k).encode() for k in (*size, pals.index(pal) + 1, *used)))
        old = re.search(rb'^\["%s"\]=.*\n' % n, s, re.M)
        if old: s = s[:old.start()] + line + s[old.end():]
        elif line:
            at = s.index(b'["mart_lift_door"]')
            s = s[:at] + line + s[at:]
        print(name, 'indexed' if line else 'not indexed (own palette)')
    open(path, 'wb').write(s)


for make in (mound, bollard, stone_post, ship_door, mart_lift, gate, ship_computer, captain_chair,
             palm, roof_telescope, roof_capsules, roof_drinks):
    make()
index()
