#!/usr/bin/env python3
"""Build what stands in Tohjo Falls (data/voxel_heights.lua `placedModels`).

    tools/tohjo_falls.py   writes cave_exit, cave_exit_light, cave_bank and
                           cave_spires to assets/vox/

cave_exit is the way out on the south side of a room, seen from inside: one
cell wide, two deep. Its yellow is a model of its own, so that the rock can be
shaded like the storey it is cut into (`tint`). It follows the drawing; see cave_exit() below.

cave_bank is the stony edge of a pool, cave_spires a clump of stalagmites for
the ledges nobody walks on.

x runs east, y south, z up.
"""
import math, os

import cave_mouth

DEEP = 32                       # how far the exit is cut into the rock
ROCK = 16                       # and the storey it is cut through
# lightest to darkest: the cave's own four; then the exit tile's yellow and the
# grey speckled into it, kept as drawn
PALETTE = [(123, 115, 197), (99, 74, 123), (66, 33, 41), (16, 8, 16),
           (247, 247, 90), (132, 115, 148)]
LIGHT = (-0.38, 0.42, 0.82)


def hash2(x, y, z=0):
    return ((x * 73856093) ^ (y * 19349663) ^ (z * 83492791)) % 1000 / 1000


# TILESET_CAVE's own drawings, a (lightest) to d (black): the stones of its rock
# faces ($26) and its plain rock ($16)
STONE = "cdcbbbca abdddcaa abccdcaa bccdcdbb cbccdcbb bcdcddbc cdcddddc dddbbccd".split()
PLAIN = "bababaaa abcbabab babacaba aaababaa babababa abababcb aaaababa aaababaa".split()
# how far the rock reaches in from either side, from the exit's far end: the
# drawing's rounded corners. Beyond them it is the one-pixel outline
CORNER = [7, 5, 4, 3, 3, 2, 2, 2]
LIT, HALF = 5, 6


def cave_exit():
    """The way out as its tile ($1A $1B) draws it: a shallow bay of yellow
    light, speckled where it meets the room, its far corners rounded and a
    black line round it. Here the bay is cut a storey deep into the rock."""
    def shade(art, a, b):
        return "abcd".index(art[b % 8][a % 8]) + 1

    def inset(y):
        back = DEEP - 1 - y
        return DEEP if back < 1 else CORNER[back - 1] if back <= len(CORNER) else 1

    def rock(x, y):
        return not (0 <= x < 16 and y >= 0) or min(x, 15 - x) < inset(y)
    v = {}
    for x in range(16):
        for y in range(DEEP):
            if not rock(x, y):
                # the speckled rows are three pixels deep in the drawing
                v[x, y, 0] = HALF if y < 6 and (x + y) % 2 else LIT
                continue
            edge = y and any(not rock(x + i, y + j) for i in (-1, 0, 1) for j in (-1, 0, 1)
                             if 0 <= x + i < 16 and y + j < DEEP)
            for z in range(ROCK + 1):
                side = 0 < inset(y) < DEEP and min(x, 15 - x) < 2
                v[x, y, z] = shade(STONE, y if side else x, 15 - z)
            v[x, y, ROCK] = 4 if edge or min(x, 15 - x) == 0 and inset(y) == 1 \
                else shade(PLAIN, x, y)
    # seen from the room, the same light stands in the wall at the end
    for (x, y, z) in [p for p in v if 0 < p[2] < 12]:
        u = min(x, 15 - x)
        if u >= 3 and y >= DEEP - 7 and z < 12 - max(0, 5 - u):
            v[x, y, z] = HALF if z > 7 and (x + z) % 2 else LIT
    return v


def ink(n, d, x, y, z):
    """Lightest to darkest, by how a stone's surface faces the light."""
    lit = sum(a * b for a, b in zip(n, LIGHT)) / max(d, 0.3) + (hash2(x, y, z) - 0.5) * 0.4
    return 1 if lit > 0.88 else 2 if lit > 0.5 else 3 if lit > -0.1 else 4


def bank():
    """Two cells of wet stones, a pixel or three out of the water."""
    full, y, i = {}, 1.5, 0
    while y < 32:
        r, cx = 2.6 + 1.5 * hash2(i, 21), 4.6 + 1.4 * hash2(i, 22)
        for x in range(8):
            for j in range(max(0, int(y - r)), min(32, int(y + r) + 2)):
                for z in range(5):
                    n = ((x - cx) / r, (j - y) / r, z / (r * 1.1))
                    d = math.sqrt(sum(a * a for a in n))
                    if d < 1 and ((x, j, z) not in full or d < full[x, j, z][0]):
                        full[x, j, z] = (d, n)
        y += r * 1.5
        i += 1
    return {p: ink(n, d, *p) for p, (d, n) in full.items()}


SPIRES = [(12.5, 8.5, 4.6, 21), (6.5, 11.5, 3.4, 12), (17.6, 11.8, 3.6, 14),
          (11.0, 14.2, 2.4, 6), (19.5, 6.6, 2.4, 8)]


def spires():
    v = {}
    for x in range(24):
        for y in range(18):
            for z in range(22):
                best = None
                for cx, cy, r, h in SPIRES:
                    # a flared foot, a ringed shaft, a blunt tip
                    f = z / h
                    if f >= 1:
                        continue
                    wide = r * ((1 - f) ** 0.75 * 0.85 + 0.35 * max(0, 1 - z / 2.5)) \
                        + 0.45 * math.sin(z * 1.9 + cx)
                    d = math.hypot(x - cx, y - cy) / max(wide, 0.75)
                    if d < 1 and (best is None or d < best[0]):
                        best = (d, ((x - cx) / r, (y - cy) / r, 0.35 + 0.3 * f))
                if best:
                    d, n = best
                    size = math.sqrt(sum(a * a for a in n))
                    v[x, y, z] = ink(n, size, x, y, z)
    return v


if __name__ == "__main__":
    cave_mouth.PALETTE = PALETTE
    way_out = cave_exit()
    size = (16, DEEP, ROCK + 1)
    cave_mouth.save("cave_exit", size, {p: c for p, c in way_out.items() if c < LIT})
    cave_mouth.save("cave_exit_light", size, {p: c for p, c in way_out.items() if c >= LIT})
    cave_mouth.save("cave_bank", (8, 32, 5), bank())
    cave_mouth.save("cave_spires", (24, 18, 22), spires())
