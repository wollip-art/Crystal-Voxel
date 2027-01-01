#!/usr/bin/env python3
"""Sculpt a cave's cliffs, outcrops and hop ledges, one 16px cell at a time.

    tools/cave_rock.py DUMP... > data/cave_rock.lua

DUMP is a map as text with its 2D picture beside it (same name, .png): a
header line "id tileset width height" in tiles, the tile rows, "COLL", then
the collision rows ("00." walkable, "07#" blocked).

The drawing decides everything. Rock you can stand on ends where its walkable
cells end; from there a cliff falls in as many courses of stones as it has
drawn rows, and reaches the floor, or the water, where the drawing does. So no
blocked cell looks like floor, and no floor is level with a cell that blocks.

A cave with more than two storeys takes the height of its floors from
data/cave_levels.lua. Pass every cave at once: the stones' shades are read off
TILESET_CAVE, which the dark caves draw with too, but too dark to tell apart.
"""
import functools
import multiprocessing
import os
import re
import sys
from PIL import Image

CELL, T = 16, 8
TOP = {22, 36}                          # rock seen from above, and its rim
FACE = {5, 7, 10, 11, 21, 23, 37, 38, 39}
MOUTH = {14, 15, 30, 31}
LADDER = {34, 35, 50, 51, 42, 43, 58, 59}   # drawn on rock one can stand on
WATER = 20
SOUTHWARD = {37, 38, 39} | MOUTH        # face seen from the south
STOREY = 16                             # as high as a flight of stairs climbs
OUTCROP = 25                            # a lone rock stands above the storey
MOUND = {"BURNED_TOWER_B1F": 10}        # or is as low as its one drawn course
HOP = {"south": lambda i, j: j, "east": lambda i, j: i, "west": lambda i, j: 15 - i,
       "southeast": lambda i, j: max(i, j), "southwest": lambda i, j: max(15 - i, j)}
# a plain piece of wall: which way it falls, and how far down a pixel is
LEAN = {38: (0, 1, lambda i, j: j), 23: (1, 0, lambda i, j: i), 21: (-1, 0, lambda i, j: 15 - i)}
COURSE = (0, 0, 1, 1, 2, 3, 5, 7)       # how a course of stones falls away
SHELF = (2, 2, 2, 4, 4, 4, 7, 7)        # the ground rising to a hop ledge


def storeys():
    """data/cave_levels.lua: map -> heights in pixels, a row of them a tile row."""
    here = os.path.dirname(os.path.abspath(__file__))
    text = open(os.path.join(here, "..", "data", "cave_levels.lua")).read()
    out = {}
    for name, body in re.findall(r"^  (\w+) = \{\n(.*?)^  \},", text, re.M | re.S):
        rows = re.findall(r'^    "(.*)",$', body, re.M)
        out[name] = [[0 if c in "-=" else 8 * int(c, 36) for c in r] for r in rows]
    return out


class Map:
    art = {}                            # tile -> its 8x8 shades, 1 light to 4 dark

    def __init__(self, path, levels=None):
        text = open(path).read().split("\n")
        self.id, self.set, w, h = text[0].split()
        self.w, self.h = int(w), int(h)
        self.tile = [list(map(int, r.split())) for r in text[1:1 + self.h]]
        rows = text[2 + self.h:2 + self.h + self.h // 2]
        self.coll = [r.split() for r in rows]
        self.levels = (levels or {}).get(self.id)
        if self.set == "TILESET_CAVE":
            self.learn(path[:-4] + ".png")
        
    def blocked(self, cx, cy):
        return self.coll[cy][cx][2] == "#"

    def learn(self, picture):
        px = Image.open(picture).convert("RGB").load()
        seen = {px[x, y] for y in range(self.h * T) for x in range(self.w * T)
                if self.tile[y // T][x // T] in TOP | FACE}
        shades = sorted(seen, key=sum, reverse=True)
        assert len(shades) == 4, (self.id, shades)
        for y in range(self.h):
            for x in range(self.w):
                t = self.tile[y][x]
                if t not in Map.art:
                    Map.art[t] = [[min(range(4), key=lambda i: sum(
                        abs(a - b) for a, b in zip(shades[i], px[x * T + u, y * T + v]))) + 1
                        for u in range(T)] for v in range(T)]

    def shade(self, x, y):
        return Map.art[self.tile[y // T][x // T]][y % T][x % T]

    def ready(self):
        self.wall = Map.art[38]         # one course, for rock standing straight up
        self.sort()
        self.near, self.foot = {}, {}
        for c, kind in list(self.kind.items()):
            self.near[c], self.foot[c] = self.around(*c)
            t = self.tiles(*c)
            if self.levels and WATER in t:
                k = t.index(WATER)
                self.foot[c] = self.levels[c[1] * 2 + k // 2][c[0] * 2 + k % 2]
            if kind == "mouth":             # it opens at the foot of its cliff
                tall = self.run(c[0] * 2, c[1] * 2)
                self.foot[c] = tall[3] if tall else self.foot[c]
        for c, kind in list(self.kind.items()):
            # a strip of bank between the floor and the water is not a cliff
            if kind == "cliff" and not any(v > self.foot[c] for v in self.near[c]) and not any(
                    self.tile[c[1] * 2 + j][c[0] * 2 + i] in SOUTHWARD
                    and self.run(c[0] * 2 + i, c[1] * 2 + j) for i in (0, 1) for j in (0, 1)):
                del self.kind[c]

    def tiles(self, cx, cy):
        return [self.tile[cy * 2 + j][cx * 2 + i] for j in (0, 1) for i in (0, 1)]

    def sort(self):
        """What every cell is: cliff, outcrop, hop ledge or cave mouth."""
        self.kind, self.stone = {}, {}
        W, H = self.w // 2, self.h // 2
        for cy in range(H):
            for cx in range(W):
                t = set(self.tiles(cx, cy))
                if t & MOUTH:
                    self.kind[cx, cy] = "mouth"
                elif self.blocked(cx, cy) and t & FACE:
                    self.kind[cx, cy] = "cliff"
                    # one tile of face beside open floor is a ledge to hop
                    tl = self.tiles(cx, cy)
                    if tl == [1, 1, 38, 38]:
                        self.kind[cx, cy] = "south"
                    elif tl == [1, 23, 1, 23]:
                        self.kind[cx, cy] = "east"
                    elif tl == [21, 1, 21, 1]:
                        self.kind[cx, cy] = "west"
                    elif tl == [1, 23, 38, 39]:
                        self.kind[cx, cy] = "southeast"
                    elif tl == [21, 1, 37, 38]:
                        self.kind[cx, cy] = "southwest"
        # a lone rock is two cells square with its own rim all round
        for cy in range(H - 1):
            for cx in range(W - 1):
                if self.tiles(cx, cy) == [5, 36, 21, 22] \
                        and self.tiles(cx + 1, cy) == [36, 7, 22, 23] \
                        and self.tiles(cx, cy + 1) == [21, 22, 37, 38] \
                        and self.tiles(cx + 1, cy + 1) == [22, 23, 38, 39]:
                    for d in (0, 1):
                        for e in (0, 1):
                            self.kind[cx + d, cy + e] = "stone"
                            self.stone[cx + d, cy + e] = (cx, cy)

    def on_top(self, cx, cy):
        """Walkable or not, whole-cell rock that no face is drawn on."""
        if not (0 <= cx < self.w // 2 and 0 <= cy < self.h // 2):
            return False
        t = set(self.tiles(cx, cy))
        return (cx, cy) not in self.kind and (t <= TOP or t <= LADDER)

    def level(self, cx, cy):
        """How high the floor, rock top or water of a cell lies."""
        if self.levels:
            return self.levels[cy * 2 + 1][cx * 2]
        return STOREY if self.on_top(cx, cy) else 0

    def inside(self, cx, cy):
        return 0 <= cx < self.w // 2 and 0 <= cy < self.h // 2

    def around(self, cx, cy):
        """(top cells by level, the lowest floor) among a cell's neighbours."""
        tops, low = {}, []
        for ty in (-1, 0, 1):
            for tx in (-1, 0, 1):
                c = cx + tx, cy + ty
                if not self.inside(*c) or c in self.kind:
                    continue
                if self.on_top(*c):
                    tops.setdefault(self.level(*c), []).append(c)
                if not {54, 55} & set(self.tiles(*c)):
                    low.append((self.level(*c), tx and ty and 1 or 0))
        best = max(tops) if tops else STOREY
        below = [v for v, corner in low if v < best and not corner] \
            or [v for v, _ in low if v < best]
        return tops, min(below) if below else max(0, best - STOREY)

    @functools.cache
    def run(self, tx, ty):
        """The drawn face a tile belongs to, from the rock above to its foot:
        (first row, rows, height above, height below)."""
        a = b = ty
        while a > 0 and self.tile[a - 1][tx] in SOUTHWARD:
            a -= 1
        while b < self.h - 1 and self.tile[b + 1][tx] in SOUTHWARD:
            b += 1
        if b - a < 2:
            return None
        up = a and self.on_top(tx // 2, (a - 1) // 2)
        top = self.level(tx // 2, (a - 1) // 2) if up \
            else self.levels[a][tx] if self.levels else STOREY
        foot = 0
        if b < self.h - 1:
            c = tx // 2, (b + 1) // 2
            foot = self.levels[b + 1][tx] if self.levels else self.level(*c)
        return a, b - a + 1, top, foot

    @functools.cache
    def height(self, x, y):
        cx, cy = x // CELL, y // CELL
        kind = self.kind.get((cx, cy))
        if kind is None:
            return None
        i, j = x % CELL, y % CELL
        tile = self.tile[y // T][x // T]
        ink = self.shade(x, y)
        # two-pixel blocks: a stone bulges, its speckles do not
        block = [self.shade(x // 2 * 2 + a, y // 2 * 2 + b) for a in (0, 1) for b in (0, 1)]
        bump = 1 if block.count(1) > 2 else -1 if block.count(4) > 2 else 0
        if kind in HOP:
            d = HOP[kind](i, j)
            return self.foot[cx, cy] + (SHELF[d] if d < 8 else max(1, 8 - COURSE[d - 8] + bump))
        if kind == "stone":
            sx, sy = self.stone[cx, cy]
            u, v = x - sx * CELL, y - sy * CELL
            d = max(8 - u, u - 23, v - 23, 0)
            if u + v < 11 or 31 - u + v < 11:
                return self.foot[cx, cy]       # the drawn corners are cut off
            if self.id in MOUND:
                top = MOUND[self.id]
                return self.foot[cx, cy] + (max(2, top - COURSE[min(d, 8) - 1] + bump) if d else top)
            return self.foot[cx, cy] + (max(3, OUTCROP - (0, 1, 2, 4, 6, 9, 13, 17, 21)[d] + bump)
                                        if d else OUTCROP - (1 if ink > 2 else 0))
        # a cliff: how far this pixel is from the rock one can stand on
        tops, foot = self.near[cx, cy], self.foot[cx, cy]
        if tile == WATER:
            return foot - 2
        raised = foot
        if kind == "mouth" or any(self.kind.get((cx + s, cy)) == "mouth" for s in (-1, 1)):
            at = next(c for c in (cx - 1, cx, cx + 1) if self.kind.get((c, cy)) == "mouth")
            mid = at * CELL + 7.5
            away = abs(x - mid)
            if away < 16 and j < 15:           # an outcrop round the opening
                raised = self.foot[at, cy] + round(24 - max(0, away - 9) ** 1.5 - max(0, j - 10) * 1.2) + bump

        def fall(top, low, d, reach):
            if d > reach:
                return low                     # drawn as floor: leave it floor
            course, t = divmod(max(d, 1) - 1, 8)
            drop = (top - low - 2) / (reach // 8)
            return max(low + 2, round(top - course * drop - COURSE[t] * drop / 7) + bump)

        tall = self.run(x // T, y // T) if tile in SOUTHWARD else None
        if tall:
            first, rows, top, low = tall
            if top <= low:
                return max(raised, low)
            # the side a tall face ends at is rounded off
            d = y - first * T + 1 + {37: max(0, 4 - x % T), 39: max(0, x % T - 3)}.get(tile, 0)
            return max(raised, fall(top, low, min(d, rows * T), rows * T))
        # the wall of a room that is itself upstairs: the rock behind it is no
        # higher than the floor, so its two courses lie on top of it
        dx, dy, d = LEAN.get(tile, (0, 0, 0))
        if len(set(self.tiles(cx, cy))) == 1 and (dx or dy) and self.on_top(cx + dx, cy + dy):
            floor = self.level(cx + dx, cy + dy)
            if self.on_top(cx - dx, cy - dy) and self.level(cx - dx, cy - dy) <= floor:
                return floor + 6 - COURSE[d(i, j) % 8] // 2 + bump
        reach = 8 if WATER in self.tiles(cx, cy) else 16
        out = raised
        for top, cells in tops.items():
            best = 99.0
            for tx, ty in cells:
                x0, y0 = tx * CELL, ty * CELL
                dx, dy = max(x0 - x, x - x0 - 15, 0), max(y0 - y, y - y0 - 15, 0)
                best = min(best, (dx * dx + dy * dy) ** .5)
            if top > foot:
                out = max(out, fall(top, foot, int(best + .5), reach))
        return out

    def kerb(self, cx, cy):
        """Crumbled stones along a rock's far edge, where the drop is out of
        sight behind it, and the drawn wall down that side for a camera that
        can see it. They lie on the rock: the cell itself stays as it is."""
        drop = self.level(cx, cy) - (self.level(cx, cy - 1) if cy else 0)
        if drop < 1:
            return "", 0, 0
        def solid(x, y, z):
            tall = (3, 4, 4, 3, 2, 3, 3, 1)[(x + 3 * (cx % 2)) % 8]
            return 0 <= x < CELL and 0 <= z < tall - (y == 2) - (x in (0, 15)) and 0 <= y < 3
        span, zs, out = range(CELL), range(4), []
        tone = lambda x, y, z: self.wall[min(7, (y + 3 - z) * 2)][(x + 3 * (cx % 2)) % 8]
        for d, dx, at in ((1, 1, 1), (2, -1, 0)):
            for x in span:
                for y, z, a, b, c in rects(span, zs, lambda y, z: solid(x, y, z)
                                           and not solid(x + dx, y, z) and tone(x, y, z)):
                    out.append((d, c, x + at, y, drop + z, a, b))
        for z in zs:
            for x, y, a, b, c in rects(span, span, lambda x, y: solid(x, y, z)
                                       and not solid(x, y, z + 1) and tone(x, y, z)):
                out.append((3, c, x, y, drop + z + 1, a, b))
        for d, dy, at in ((5, 1, 1), (6, -1, 0)):
            for y in span:
                for x, z, a, b, c in rects(span, zs, lambda x, z: solid(x, y, z)
                                           and not solid(x, y + dy, z) and tone(x, y, z)):
                    out.append((d, c, x, y + at, drop + z, a, b))
        for x, z, a, b, c in rects(span, range(drop), lambda x, z: self.wall[(-1 - z) % 8][7 - x % 8]):
            out.append((6, c, x, 0, z, a, b))
        return pack(out) + (self.level(cx, cy) - drop,)

    def rimmed(self, cx, cy):
        return self.on_top(cx, cy) and set(self.tiles(cx, cy)[:2]) == {36}

    def hollow(self, x, y, z):
        """The tunnel of a cave mouth."""
        if self.kind.get((x // CELL, y // CELL)) != "mouth":
            return False
        away = abs(x % CELL - 7.5)
        return z > 0 and y % CELL > 1 and away < 7 and z < 19 - max(0, away - 4) ** 1.4

    def cell(self, cx, cy):
        """Visible faces of one cell, as (direction, colour, x, y, z, a, b)."""
        h, wet = {}, set()
        for y in range(-1, 17):
            for x in range(-1, 17):
                X, Y = cx * CELL + x, cy * CELL + y
                inside = 0 <= X < self.w * T and 0 <= Y < self.h * T
                h[x, y] = self.height(X, Y) if inside else 99
                if inside and h[x, y] is not None and self.tile[Y // T][X // T] == WATER:
                    wet.add((x, y))
                if 0 <= x < 16 and 0 <= y < 16 and self.hollow(X, Y, 1):
                    h[x, y] = max(h[x, y], self.foot[cx, cy] + 1)    # a dark floor right to the front
                if inside and h[x, y] is None:
                    # what stands next door hides whatever is under its top
                    h[x, y] = self.level(X // CELL, Y // CELL)
        # a model stands on the floor at its foot, and brings that floor along
        # where it is higher than the map's own
        low = min(v for p, v in h.items() if p not in wet)
        under = low - 1 if low > 0 else 0
        h = {p: v if v == 99 else v - under for p, v in h.items()}
        ox, oy = cx * CELL, cy * CELL
        lift = self.foot[cx, cy] - under
        solid = lambda x, y, z: z < 0 or (z < h[x, y] and not (
            h[x, y] != 99 and self.hollow(ox + x, oy + y, z - lift)))
        span, zs, out = range(CELL), range(max(v for v in h.values() if v != 99)), []

        kind = self.kind[cx, cy]
        beside = any(self.kind.get((cx + s, cy)) == "mouth" for s in (-1, 0, 1))

        def tone(x, y, z, dz, drop):
            X, Y = ox + x, oy + y
            if kind == "mouth":
                if self.hollow(X, oy + 9, z - lift) or z - lift < 2:
                    return 4
                # round the opening the stones are the wall's beside it
                X -= CELL
            if kind in HOP and not dz and HOP[kind](x, y) < 8:
                return 3                       # worn steps up to the edge
            # a tall drop shows more stones than the one drawn at its foot
            deep = h[x, y] - 1 - z
            if not dz and (drop > 9 or deep > 2 and (kind == "stone" or beside)):
                return self.wall[deep % 8][(x + y + 3 * (deep // 8)) % 8]
            return self.shade(X, Y)

        def shown(x, y, z, dx, dy, dz):
            if (x, y) in wet or not solid(x, y, z) or solid(x + dx, y + dy, z + dz):
                return None
            return tone(x, y, z, dz, h[x, y] - h[x + dx, y + dy])

        for d, dx, at in ((1, 1, 1), (2, -1, 0)):
            for x in span:
                for y, z, a, b, c in rects(span, zs, lambda y, z: shown(x, y, z, dx, 0, 0)):
                    out.append((d, c, x + at, y, z, a, b))
        for z in zs:
            for x, y, a, b, c in rects(span, span, lambda x, y: shown(x, y, z, 0, 0, 1)):
                out.append((3, c, x, y, z + 1, a, b))
            if kind == "mouth" and z:
                for x, y, a, b, c in rects(span, span, lambda x, y: shown(x, y, z, 0, 0, -1)):
                    out.append((4, c, x, y, z, a, b))
        for d, dy, at in ((5, 1, 1), (6, -1, 0)):
            for y in span:
                for x, z, a, b, c in rects(span, zs, lambda x, z: shown(x, y, z, 0, dy, 0)):
                    out.append((d, c, x, y + at, z, a, b))
        return pack(out) + (under,)


def pack(faces):
    return "".join("".join(chr(v + 40) for v in f) for f in faces), len(faces)


def rects(us, vs, sample):
    grid = {(u, v): c for v in vs for u in us for c in [sample(u, v)] if c}
    for v in vs:
        for u in us:
            c = grid.get((u, v))
            if not c:
                continue
            a = 1
            while grid.get((u + a, v)) == c:
                a += 1
            b = 1
            while all(grid.get((u + i, v + b)) == c for i in range(a)):
                b += 1
            for i in range(a):
                for j in range(b):
                    del grid[u + i, v + j]
            yield u, v, a, b, c


def checksum(m):
    """The same sum lib/CaveRock.lua takes, to spot a map that was edited."""
    s = 0
    for row in m.tile:
        for t in row:
            s = (s * 31 + t) % 1000003
    return s


def carve(m):
    """Every model of a map, in reading order: cell x, cell y, faces, height."""
    kerbs = [(x, y) for y in range(m.h // 2) for x in range(m.w // 2) if m.rimmed(x, y)]
    out = []
    for cx, cy in sorted(list(m.kind) + kerbs, key=lambda p: (p[1], p[0])):
        text, n, base = m.cell(cx, cy) if (cx, cy) in m.kind else m.kerb(cx, cy)
        if n:
            out.append((cx, cy, text, n, base))
    return out


def main():
    models, faces, placed, out = {}, [], 0, []
    high = storeys()
    maps = [Map(path, high) for path in sys.argv[1:]]
    for m in maps:
        m.ready()
    # the maps share nothing, so they are carved side by side
    with multiprocessing.get_context("fork").Pool() as pool:
        carved = pool.map(carve, maps, 1)
    for m, found in zip(maps, carved):
        cells = []
        for cx, cy, text, n, base in found:
            if text not in models:
                models[text] = len(models) + 1
                faces.append(n)
            cells.append((cx, cy, models[text], base))
            placed += n
        out.append("  %s = { sum = %d, w = %d, h = %d,%s" % (
            m.id, checksum(m), m.w, m.h, " storeys = true," if m.levels else ""))
        row = ""
        for c in cells:
            row += "%d,%d,%d,%d, " % c if m.levels else "%d,%d,%d, " % c[:3]
            if len(row) > 90:
                out.append("    " + row.rstrip())
                row = ""
        out.append("    " + row.rstrip() + " },")
    print("-- Generated by tools/cave_rock.py. See lib/CaveRock.lua.")
    print("-- maps: cell x, cell y, model, and with `storeys` its height off the floor;\n"
          "-- models: seven characters a face.")
    print("return {\nmaps = {\n%s\n},\nmodels = {" % "\n".join(out))
    for text in models:
        text = text.replace("\\", "\\\\").replace('"', '\\"')
        print('"%s",' % "".join(c if ord(c) < 127 else "\\%d" % ord(c) for c in text))
    print("},\n}")
    sys.stderr.write("%d models, %d faces, %d drawn\n" % (len(models), sum(faces), placed))


if __name__ == "__main__":
    main()
