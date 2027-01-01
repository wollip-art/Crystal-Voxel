#!/usr/bin/env python3
"""Build what stands in Tohjo Falls (data/voxel_heights.lua `placedModels`).

    tools/tohjo_falls.py   writes cave_exit.vox, its ground cave_exit_floor,
                           cave_bank and cave_spires to assets/vox/

cave_exit is the way out, seen from inside. The room's south wall is open there, a slot one cell wide through 16px rock.
Boulders line it, and a natural arch spans it; the daylight
beyond falls up the slot and into the room. The arch stands far enough back
that, looked down on from the south, it never covers whoever is leaving.

cave_bank is the stony edge of a pool, cave_spires a clump of stalagmites for
the ledges nobody walks on.

x runs east, y south, z up. The exit's own cell is x 16-31, y 0-15 of the
rock, and the floor model starts a cell and a half further north.
"""
import math, os

import cave_mouth

SX, SY, SZ = 48, 56, 27
MID = 23.5
ROCK = 16                       # the storey the slot is cut through
ARCH = 27.0                     # how far back the arch stands
# lightest to darkest: the cave's own four; then daylight, kept as it is
PALETTE = [(123, 115, 197), (99, 74, 123), (66, 33, 41), (16, 8, 16),
           (255, 248, 214), (250, 226, 150), (226, 184, 112), (160, 118, 96)]
LIGHT = (-0.38, 0.42, 0.82)


def hash2(x, y, z=0):
    return ((x * 73856093) ^ (y * 19349663) ^ (z * 83492791)) % 1000 / 1000


def stones():
    """(x, y, z, radius, height) of every stone: two courses along each side
    of the slot, a ring of them for the arch, a few lying on top."""
    out = []
    for side in (-1, 1):
        for course, (z, r) in enumerate(((3, 4.6), (10, 4.4), (14.6, 3.9))):
            y, i = 3.5 + course * 1.5, 0
            while y < SY - 3:
                grow = 0.85 + 0.35 * hash2(i, course * 7 + side + 3)
                # the top course is uneven, and low where the room begins
                drop = 0
                if course == 2:
                    drop = 3 if y < 7 else 4.5 * hash2(i + 5, side + 9) ** 1.5
                    grow *= 0.8 + 0.5 * hash2(i, side + 4)
                out.append((MID + side * (10.6 + 1.2 * hash2(i, course, side + 2)), y,
                            z - drop, r * grow, r * grow * 0.95))
                y += r * grow * 1.45
                i += 1
    for i in range(9):          # the arch, foot to foot
        a = math.pi * i / 8
        r = 4.4 + 1.5 * hash2(i, 11) + (1.2 if i in (0, 1, 7, 8) else 0)
        out.append((MID - 11.2 * math.cos(a), ARCH + 4 * hash2(i, 5) - 2,
                    6.5 + 10.6 * math.sin(a) ** 0.8, r, r * 0.85))
    out += [(9.5, 11, 16, 3.3, 3.6), (38.0, 14, 16, 3.6, 4.0), (8.6, 38, 16, 4.4, 4.6),
            (38.6, 42, 16, 3.4, 3.4), (40.5, 29, 16, 2.4, 2.2), (6.5, 26, 16, 2.8, 2.8)]
    return out


def rock():
    full = {}
    for cx, cy, cz, r, h in stones():
        for x in range(max(0, int(cx - r)), min(SX, int(cx + r) + 2)):
            for y in range(max(0, int(cy - r)), min(SY, int(cy + r) + 2)):
                for z in range(max(0, int(cz - h)), min(SZ, int(cz + h) + 2)):
                    n = ((x - cx) / r, (y - cy) / r, (z - cz) / h)
                    d = math.sqrt(sum(a * a for a in n))
                    u = abs(x - MID)
                    if d >= 1 or u < 6.2 and z < 13 - (u / 6.2) ** 3 * 2:
                        continue
                    # nothing in the plane of the room's own wall
                    if y == 0 and u > 8:
                        continue
                    if (x, y, z) not in full or d < full[x, y, z][0]:
                        full[x, y, z] = (d, n)
    v = {}
    for (x, y, z), (d, n) in full.items():
        u = abs(x - MID)
        c = ink(n, d, x, y, z)
        # the daylight on whatever faces it
        if z < ROCK - 1 and u < 8 and hash2(x, y, z) < (y - 26) / 34:
            c = 8 if c > 2 else 7
        if u < 10.5 or z > ROCK - 3:      # the rest is lost in the rock
            v[x, y, z] = c
    # the slot's sides behind the stones
    for x in (14, 15, 32, 33):
        for y in range(1, SY):
            for z in range(ROCK - 1):
                if (x, y, z) not in v:
                    v[x, y, z] = 3 if hash2(x, y, z) < 0.75 else 4
    # and outside itself, at the end of the slot
    for x in range(16, 32):
        for z in range(ROCK - 3):
            v[x, SY - 1, z] = 5 if z > 4 else 6
    return v


FY = 24                         # of the floor model lies in the room


def floor():
    """Daylight on the ground: white outside the arch, gold under it, and
    breaking up into specks where it runs out in the room."""
    v = {}
    w, h = 48, FY + SY
    for x in range(w):
        for j in range(h):
            y = j - FY
            u = abs(x - MID)
            if y >= 0:
                if u > 8:
                    continue
            elif u > 7.5 - y * 0.32:
                continue
            speck = hash2(x // 2, j // 2, 5)
            t = y + (speck - 0.5) * 9 - (u / 8) ** 2 * 3
            if t > 30:
                c = 5
            elif t > 13:
                c = 6
            elif y >= 0:
                c = 7
            else:
                # the room's own floor shows between the last of it
                if (x + j) % 2 or hash2(x, j, 9) > 0.95 + y / 26 - max(0, u - 5) * 0.05:
                    continue
                c = 7 if y > -9 else 8
            v[x, j, 0] = c
    return v, (w, h, 1)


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
    cave_mouth.save("cave_exit", (SX, SY, SZ), rock())
    cave_mouth.save("cave_exit_floor", *reversed(floor()))
    cave_mouth.save("cave_bank", (8, 32, 5), bank())
    cave_mouth.save("cave_spires", (24, 18, 22), spires())
