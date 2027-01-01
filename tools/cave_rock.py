#!/usr/bin/env python3
"""Sculpt a cave's cliffs, outcrops and hop ledges, one 16px cell at a time.

    tools/cave_rock.py DUMP... > data/cave_rock.lua

DUMP is a map as text with its 2D picture beside it (same name, .png): a
header line "id tileset width height" in tiles, the tile rows, "COLL", then
the collision rows ("00." walkable, "07#" blocked).

The drawing decides everything. Rock you can stand on ends where its walkable
cells end; from there a cliff falls in two courses of stones, one for each
drawn row, and reaches the floor at the cell's far side. So no blocked cell
looks like floor, and no floor is level with a cell that blocks.
"""
import sys
from PIL import Image

CELL, T = 16, 8
TOP = {22, 36}                          # rock seen from above, and its rim
FACE = {5, 7, 10, 11, 21, 23, 37, 38, 39}
MOUTH = {14, 15, 30, 31}
STOREY = 16                             # as high as a flight of stairs climbs
OUTCROP = 25                            # a lone rock stands above the storey
COURSE = (0, 0, 1, 1, 2, 3, 5, 7)       # how a course of stones falls away
SHELF = (2, 2, 2, 4, 4, 4, 7, 7)        # the ground rising to a hop ledge


class Map:
    def __init__(self, path):
        text = open(path).read().split("\n")
        self.id, _, w, h = text[0].split()
        self.w, self.h = int(w), int(h)
        self.tile = [list(map(int, r.split())) for r in text[1:1 + self.h]]
        rows = text[2 + self.h:2 + self.h + self.h // 2]
        self.coll = [r.split() for r in rows]
        im = Image.open(path[:-4] + ".png").convert("RGB")
        box = im.crop((0, 0, self.w * T, self.h * T))
        # the four shades of the rock, light to dark, by the cap and the face
        px = box.load()
        seen = {px[x, y] for y in range(self.h * T) for x in range(self.w * T)
                if self.tile[y // T][x // T] in TOP | FACE}
        shades = sorted(seen, key=sum, reverse=True)
        assert len(shades) == 4, shades
        self.shade = lambda x, y: min(range(4), key=lambda i: sum(
            abs(a - b) for a, b in zip(shades[i], px[x, y]))) + 1
        self.blocked = lambda cx, cy: self.coll[cy][cx][2] == "#"
        self.sort()
        # one course of the drawn wall, for rock that stands straight up
        wx, wy = next((x, y) for y in range(self.h) for x in range(self.w)
                      if self.tile[y][x] == 38)
        self.wall = [[self.shade(wx * T + i, wy * T + j) for i in range(T)] for j in range(T)]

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
        return (cx, cy) not in self.kind and set(self.tiles(cx, cy)) <= TOP

    def height(self, x, y):
        cx, cy = x // CELL, y // CELL
        kind = self.kind.get((cx, cy))
        if kind is None:
            return None
        i, j = x % CELL, y % CELL
        ink = self.shade(x, y)
        # two-pixel blocks: a stone bulges, its speckles do not
        block = [self.shade(x // 2 * 2 + a, y // 2 * 2 + b) for a in (0, 1) for b in (0, 1)]
        bump = 1 if block.count(1) > 2 else -1 if block.count(4) > 2 else 0
        if kind in ("south", "east", "west"):
            d = {"south": j, "east": i, "west": 15 - i}[kind]
            return SHELF[d] if d < 8 else max(1, 8 - COURSE[d - 8] + bump)
        if kind == "stone":
            sx, sy = self.stone[cx, cy]
            u, v = x - sx * CELL, y - sy * CELL
            d = max(8 - u, u - 23, v - 23, 0)
            if u + v < 11 or 31 - u + v < 11:
                return 0                       # the drawn corners are cut off
            return max(3, OUTCROP - (0, 1, 2, 4, 6, 9, 13, 17, 21)[d] + bump) if d \
                else OUTCROP - (1 if ink > 2 else 0)
        # a cliff: how far this pixel is from the rock one can stand on
        best = 99.0
        for ty in (-1, 0, 1):
            for tx in (-1, 0, 1):
                if not self.on_top(cx + tx, cy + ty):
                    continue
                x0, y0 = (cx + tx) * CELL, (cy + ty) * CELL
                dx, dy = max(x0 - x, x - x0 - 15, 0), max(y0 - y, y - y0 - 15, 0)
                best = min(best, (dx * dx + dy * dy) ** .5)
        raised = 0
        if kind == "mouth" or any(self.kind.get((cx + s, cy)) == "mouth" for s in (-1, 1)):
            mid = next(c for c in (cx - 1, cx, cx + 1) if self.kind.get((c, cy)) == "mouth") * CELL + 7.5
            away = abs(x - mid)
            if away < 16 and j < 15:           # an outcrop round the opening
                raised = round(24 - max(0, away - 9) ** 1.5 - max(0, j - 10) * 1.2) + bump
        d = int(best + .5)
        if d > 16:
            return raised                      # drawn as floor: leave it floor
        course, t = divmod(max(d, 1) - 1, 8)
        return max(raised, 2, STOREY - course * 7 - COURSE[t] + bump)

    def kerb(self, cx, cy):
        """Crumbled stones along a rock's far edge, where the drop is out of
        sight behind it, and the drawn wall down that side for a camera that
        can see it. They lie on the rock: the cell itself stays as it is."""
        def solid(x, y, z):
            tall = (3, 4, 4, 3, 2, 3, 3, 1)[(x + 3 * (cx % 2)) % 8]
            return 0 <= x < CELL and 0 <= z < tall - (y == 2) - (x in (0, 15)) and 0 <= y < 3
        span, zs, out = range(CELL), range(4), []
        tone = lambda x, y, z: self.wall[min(7, (y + 3 - z) * 2)][(x + 3 * (cx % 2)) % 8]
        for d, dx, at in ((1, 1, 1), (2, -1, 0)):
            for x in span:
                for y, z, a, b, c in rects(span, zs, lambda y, z: solid(x, y, z)
                                           and not solid(x + dx, y, z) and tone(x, y, z)):
                    out.append((d, c, x + at, y, STOREY + z, a, b))
        for z in zs:
            for x, y, a, b, c in rects(span, span, lambda x, y: solid(x, y, z)
                                       and not solid(x, y, z + 1) and tone(x, y, z)):
                out.append((3, c, x, y, STOREY + z + 1, a, b))
        for d, dy, at in ((5, 1, 1), (6, -1, 0)):
            for y in span:
                for x, z, a, b, c in rects(span, zs, lambda x, z: solid(x, y, z)
                                           and not solid(x, y + dy, z) and tone(x, y, z)):
                    out.append((d, c, x, y + at, STOREY + z, a, b))
        for x, z, a, b, c in rects(span, span, lambda x, z: self.wall[(15 - z) % 8][7 - x % 8]):
            out.append((6, c, x, 0, z, a, b))
        return pack(out)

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
        h = {}
        for y in range(-1, 17):
            for x in range(-1, 17):
                X, Y = cx * CELL + x, cy * CELL + y
                inside = 0 <= X < self.w * T and 0 <= Y < self.h * T
                h[x, y] = self.height(X, Y) if inside else 99
                if 0 <= x < 16 and 0 <= y < 16 and self.hollow(X, Y, 1):
                    h[x, y] = max(h[x, y], 1)    # a dark floor right to the front
                if inside and h[x, y] is None:
                    # what stands next door hides whatever is under its top
                    h[x, y] = STOREY if self.on_top(X // CELL, Y // CELL) else 0
        ox, oy = cx * CELL, cy * CELL
        solid = lambda x, y, z: z < 0 or (z < h[x, y] and not (
            h[x, y] != 99 and self.hollow(ox + x, oy + y, z)))
        span, zs, out = range(CELL), range(40), []

        kind = self.kind[cx, cy]
        beside = any(self.kind.get((cx + s, cy)) == "mouth" for s in (-1, 0, 1))

        def tone(x, y, z, dz):
            X, Y = ox + x, oy + y
            if kind == "mouth":
                if self.hollow(X, oy + 9, z) or z < 2:
                    return 4
                # round the opening the stones are the wall's beside it
                X -= CELL
            if kind in ("south", "east", "west") and not dz \
                    and {"south": y, "east": x, "west": 15 - x}[kind] < 8:
                return 3                       # worn steps up to the edge
            # a tall drop shows more stones than the one drawn at its foot
            under = h[x, y] - 1 - z
            if not dz and under > 2 and (kind == "stone" or beside):
                return self.wall[under % 8][(x + y + 3 * (under // 8)) % 8]
            return self.shade(X, Y)

        def shown(x, y, z, dx, dy, dz):
            if not solid(x, y, z) or solid(x + dx, y + dy, z + dz):
                return None
            return tone(x, y, z, dz)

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
        return pack(out)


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


def main():
    models, faces, placed, out = {}, [], 0, []
    for path in sys.argv[1:]:
        m = Map(path)
        cells = []
        kerbs = [(x, y) for y in range(m.h // 2) for x in range(m.w // 2) if m.rimmed(x, y)]
        for cx, cy in sorted(list(m.kind) + kerbs, key=lambda p: (p[1], p[0])):
            text, n = m.cell(cx, cy) if (cx, cy) in m.kind else m.kerb(cx, cy)
            if not n:
                continue
            if text not in models:
                models[text] = len(models) + 1
                faces.append(n)
            cells.append((cx, cy, models[text]))
            placed += faces[models[text] - 1]
        out.append("  %s = { sum = %d, w = %d, h = %d," % (m.id, checksum(m), m.w, m.h))
        row = ""
        for c in cells:
            row += "%d,%d,%d, " % c
            if len(row) > 90:
                out.append("    " + row.rstrip())
                row = ""
        out.append("    " + row.rstrip() + " },")
    print("-- Generated by tools/cave_rock.py. See lib/CaveRock.lua.")
    print("-- maps: cell x, cell y, model; models: seven characters a face.")
    print("return {\nmaps = {\n%s\n},\nmodels = {" % "\n".join(out))
    for text in models:
        print('"%s",' % text.replace("\\", "\\\\").replace('"', '\\"'))
    print("},\n}")
    sys.stderr.write("%d models, %d faces, %d drawn\n" % (len(models), sum(faces), placed))


if __name__ == "__main__":
    main()
