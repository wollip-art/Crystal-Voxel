#!/usr/bin/env python3
"""Mesh Kanto's cliff cells from Johto's ledge models.

    tools/kanto_cliffs.py KEYS > data/kanto_cliffs.lua

KEYS has a neighbourhood key as the last word of each line (what
lib/KantoCliffs.lua key() returns for every cliff cell of every Kanto map).
"""
import os, struct, sys

VOX = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "vox")
AROUND = [(0, 0), (0, -1), (1, -1), (1, 0), (1, 1), (0, 1), (-1, 1), (-1, 0), (-1, -1)]
FAR = 99
CELL = 16


def load(name):
    b = open(os.path.join(VOX, name + ".vox"), "rb").read()
    i, v = 20, {}
    while i < len(b):
        n = struct.unpack("<i", b[i + 4:i + 8])[0]
        if b[i:i + 4] == b"XYZI":
            for j in range(struct.unpack("<i", b[i + 12:i + 16])[0]):
                x, y, z, c = b[i + 16 + j * 4:i + 20 + j * 4]
                v[x, y, z] = c
        i += 12 + n
    return v


PIECE = {k: load("crystal_ledge_" + k) for k in ("nw", "n", "ne", "w", "c", "e", "sw", "s", "se")}
# each piece as columns: how high, and the colour at every height
COLUMN = {}
for name, v in PIECE.items():
    for x in range(8):
        for y in range(8):
            zs = [z for z in range(8) if (x, y, z) in v]
            top = max(zs) if zs else -1
            last, colours = 2, []
            for z in range(top, -1, -1):
                last = v.get((x, y, z), last)
                colours.append(last)
            COLUMN[name, x, y] = colours[::-1]
# the bank's front as drawn, for wall that stands straight up
FRONT = {(x, z): next((PIECE["s"][x, y, z] for y in range(7, -1, -1) if (x, y, z) in PIECE["s"]), 2)
         for x in range(8) for z in range(8)}


class Around:
    """The rock of one 3x3 neighbourhood; the middle cell starts at (0, 0)."""

    def __init__(self, key):
        self.cells = {d: (key[i * 2], key[i * 2 + 1]) for i, d in enumerate(AROUND)}
        self.memo = {}

    def h(self, d):
        c = self.cells.get(d)
        return None if c is None or c[0] == "X" else int(c[0], 16)

    def base(self, d, dx, dy):
        """Lowest layer of cell d that shows on that side, None if none does."""
        me, other = self.h(d), (d[0] + dx, d[1] + dy)
        him = self.h(other)
        if him is None:
            return None
        if him < me:
            return him
        if dy == 0 and self.cells[d][1] == ("e" if dx > 0 else "w") \
                and self.cells[other][1] == ("w" if dx > 0 else "e"):
            return 0                       # two cliffs back to back
        return None

    def footprint(self, d, k):
        """(west, east, north, south) edges of layer k in cell d, or None."""
        h = self.h(d)
        if h is None or k >= h:
            return None
        e, w, s = self.base(d, 1, 0), self.base(d, -1, 0), self.base(d, 0, 1)
        narrow = e is not None and w is not None

        def inset(b, narrow=False):
            if b is None or k < b:
                return 0
            # the crest keeps a whole ledge piece where the fall allows it
            room = 4 if narrow else 8 if h - b <= 4 else 11
            return (k - b) * room // max(1, h - b - 1)
        south = CELL - inset(s)
        if self.cells[d][1] == "m":
            # the arch stands four deep at the back, with the wall over it
            # and the crest running on across the notch
            south = 1 if k < 2 else 4 if k == 2 else south
        return inset(w, narrow), CELL - inset(e, narrow), 0, south

    def inside(self, x, y, k):
        d = (x // CELL, y // CELL)
        if self.h(d) is None:
            return None         # past what the key tells: no edge to draw
        f = self.footprint(d, k)
        if f is None:
            return False
        x, y = x % CELL, y % CELL
        return f[0] <= x < f[1] and f[2] <= y < f[3]

    def distance(self, x, y, k, dx, dy, reach):
        for i in range(1, reach + 1):
            r = self.inside(x + dx * i, y + dy * i, k)
            if r is None:
                return FAR
            if not r:
                return i - 1
        return FAR

    def step(self, d, k):
        """How much of layer k shows past the layer above it."""
        a, b = self.footprint(d, k), self.footprint(d, k + 1)
        if b is not None and self.cells[d][1] == "m":
            return 4
        if b is None:
            # the crest ends inside its own cell, which is all a neighbour
            # two cells off can count on
            back = max(a[0], CELL - a[1], CELL - a[3])
            return 4 if a[0] and a[1] < CELL else max(2, min(8, CELL - back))
        return max(1, min(8, max(b[0] - a[0], a[1] - b[1], a[3] - b[3])))

    def column(self, x, y, k):
        """Colours of layer k's rock at (x, y) from the bottom up."""
        key = (x, y, k)
        if key not in self.memo:
            self.memo[key] = self.make(x, y, k)
        return self.memo[key]

    def make(self, x, y, k):
        if not self.inside(x, y, k):
            return ()
        px, py = (x + k * 3) % 8, y % 8     # courses do not line up
        if self.inside(x, y, k + 1):
            return [FRONT[(x + y + k * 3) % 8, z] for z in range(8)]
        step = self.step((x // CELL, y // CELL), k)
        e, w = self.distance(x, y, k, 1, 0, step), self.distance(x, y, k, -1, 0, step)
        s, n = self.distance(x, y, k, 0, 1, step), self.distance(x, y, k, 0, -1, step)
        name, scale = "", 8 / step
        if self.h((x // CELL, y // CELL)) == k + 1:
            step -= 1           # meet the level ground behind at its height
        if s < step or n < step:
            name = "s" if s <= n else "n"
            py = 7 - int(s * scale) if s <= n else int(n * scale)
        if e < step or w < step:
            name += "e" if e <= w else "w"
            px = 7 - int(e * scale) if e <= w else int(w * scale)
        if not name:
            # level ground: Johto's speckle without its one-pixel dips, which
            # cost more faces than the rest of the cell together
            c = COLUMN["c", px, py]
            return c + [c[-1]] * (7 - len(c))
        return COLUMN[name, px, py]

    def at(self, x, y, z):
        c = self.column(x, y, z // 8)
        return c[z % 8] if z % 8 < len(c) else None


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


def mesh(key):
    r = Around(key)
    top = r.h((0, 0)) * 8
    span, zs, out = range(CELL), range(top), []
    # colours 1 and 2 land on one shade of the palette, so they merge
    solid = lambda x, y, z: r.at(x, y, z)
    tone = lambda c: 2 if c == 1 else c

    def shown(x, y, z, dx, dy, dz):
        c = solid(x, y, z)
        if c is None or solid(x + dx, y + dy, z + dz) is not None:
            return None
        return tone(c)

    for x in span:
        for y, z, a, b, c in rects(span, zs, lambda y, z: shown(x, y, z, 1, 0, 0)):
            out.append((1, c, x + 1, y, z, a, b))
        for y, z, a, b, c in rects(span, zs, lambda y, z: shown(x, y, z, -1, 0, 0)):
            out.append((2, c, x, y, z, a, b))
    for z in zs:
        for x, y, a, b, c in rects(span, span, lambda x, y: shown(x, y, z, 0, 0, 1)):
            out.append((3, c, x, y, z + 1, a, b))
        for x, y, a, b, c in rects(span, span, lambda x, y: shown(x, y, z, 0, 0, -1) if z else None):
            out.append((4, c, x, y, z, a, b))
    for y in span:
        for x, z, a, b, c in rects(span, zs, lambda x, z: shown(x, y, z, 0, 1, 0)):
            out.append((5, c, x, y + 1, z, a, b))
        for x, z, a, b, c in rects(span, zs, lambda x, z: shown(x, y, z, 0, -1, 0)):
            out.append((6, c, x, y, z, a, b))
    text = "".join("".join(map(chr, (d + 32, c + 32, x + 32, y + 32, z - top + 120, a + 32, b + 32)))
                   for d, c, x, y, z, a, b in out)
    return text, len(out)


def main():
    keys = sorted({line.split()[-1] for line in open(sys.argv[1]) if line.strip()})
    models, cells, faces = {}, [], 0
    for key in keys:
        text, n = mesh(key)
        if text not in models:
            models[text] = len(models) + 1
            faces += n
        cells.append((key, models[text]))
    print("-- Generated by tools/kanto_cliffs.py. See lib/KantoCliffs.lua.")
    print("-- cells: neighbourhood -> model; models: seven characters a face.")
    print("return {\ncells = {")
    for key, n in cells:
        print('["%s"]=%d,' % (key, n))
    print("},\nmodels = {")
    for text in models:
        print('"%s",' % text.replace("\\", "\\\\").replace('"', '\\"'))
    print("},\n}")
    sys.stderr.write("%d cells, %d models, %d faces\n" % (len(cells), len(models), faces))


main()
