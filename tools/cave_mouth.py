#!/usr/bin/env python3
"""Build the cave entrance: a low rocky outcrop with a tunnel in it.

    tools/cave_mouth.py     writes crystal_cave_entrance.vox, its ground
                            crystal_cave_floor.vox, and slowpoke_well.vox
                            to assets/vox/

One outcrop serves Johto and Kanto. It is three cells wide, so its shoulders
come down on the banks either side of the mouth, and it is laid in 8px courses
of the same crystal_ledge_* rock as those banks. In Kanto's taller cliffs the
upper part sinks into the wall and the front stands a little proud of it.

Slowpoke Well is the same outcrop on open ground, so it brings its own lowest
course: rock over all three cells, down to the banks that flank its steps.

x runs east, y south, z up. The mouth's own cell is x 16-31, y 16-31.
"""
import math, os, struct

from kanto_cliffs import COLUMN, FRONT, VOX

SX, SY = 48, 38
MID = 23.5
DIM, DARK = 6, 7            # colours the map's palette leaves alone
PALETTE = [(48, 28, 12), (112, 64, 28), (168, 108, 48), (208, 156, 80),
           (240, 208, 136), (34, 24, 16), (10, 8, 7)]
TUNNEL_BACK = 19
# x, y, radius, height
STONES = [(12.0, 34.0, 2.6, 4), (14.8, 35.0, 1.6, 2), (34.6, 34.2, 2.9, 5),
          (31.6, 35.4, 1.4, 2), (38.4, 33.6, 1.8, 3)]

# per course: half width, back, front, and how square the outline is
COURSES = [(13.5, 16, 33.2, 5.0), (21.5, 3, 32.2, 3.6), (13.5, 11, 30.2, 3.4)]

WELL = [(24.0, 0, 31.9, 9.0), (20.5, 3, 31.2, 3.6), (13.5, 9, 30.2, 3.4)]


def wobble(a, k):
    """A slow, repeatable unevenness of a pixel or two."""
    return 1.2 * math.sin(a * 0.42 + k * 2.1) + 0.8 * math.sin(a * 1.1 + k * 4.3)


def inside(x, y, k, courses=COURSES):
    if not (0 <= x < SX and 0 <= y < SY and 0 <= k < len(courses)):
        return False
    half, back, front, power = courses[k]
    if k == 0 and courses is WELL:
        # squared off to its cells, with the odd stone missing at the corners
        return y < 32 and min(x, SX - 1 - x) + min(y, 9) > 3 + wobble(x + y, 0)
    if k == 0 and y < back:
        return False
    # the front is shallow and square, the back a long slope
    middle = 24 if k else 26
    reach = (front - middle) if y > middle else (middle - back)
    u = abs(x - MID + wobble(y, k)) / half
    v = max(0, abs(y - middle) - 0.5 + (0.6 if y > middle else 1.2) * wobble(x, k + 3)) / reach
    if k == 0 and y <= middle:
        v = 0
    return u ** power + v ** power <= 1


def opening(x, y, z):
    """The tunnel: straight sides under a round, slightly uneven crown."""
    if y < TUNNEL_BACK:
        return False
    u = abs(x - MID)
    if z < 9:
        return u < 7 + (0.6 if z < 3 else 0)
    return (u / 7.2) ** 2 + ((z - 8.5) / 7.6) ** 2 < 1


def distance(x, y, k, dx, dy, reach, courses):
    for i in range(1, reach + 1):
        if not inside(x + dx * i, y + dy * i, k, courses):
            return i - 1
    return 99


def column(x, y, k, courses):
    """Colours of course k at (x, y) from the bottom up (cf. kanto_cliffs)."""
    if not inside(x, y, k, courses):
        return []
    if inside(x, y, k + 1, courses):
        return [FRONT[(x + y + k * 3) % 8, z] for z in range(8)]
    step = 5 if k < 2 else 7
    e, w = distance(x, y, k, 1, 0, step, courses), distance(x, y, k, -1, 0, step, courses)
    s, n = distance(x, y, k, 0, 1, step, courses), distance(x, y, k, 0, -1, step, courses)
    px, py, name = (x + k * 3) % 8, y % 8, ""
    scale = 8 / step
    if s < step or n < step:
        name = "s" if s <= n else "n"
        py = 7 - int(s * scale) if s <= n else int(n * scale)
    if e < step or w < step:
        name += "e" if e <= w else "w"
        px = 7 - int(e * scale) if e <= w else int(w * scale)
    if not name:
        c = COLUMN["c", px, py]
        return c + [c[-1]] * (7 - len(c))
    return COLUMN[name, px, py]


def outcrop(courses, stones):
    v = {}
    for x in range(SX):
        for y in range(SY):
            for k in range(len(courses)):
                for z, c in enumerate(column(x, y, k, courses)):
                    v[x, y, k * 8 + z] = c
    # stones fallen either side of the way in, clear of where one walks
    for cx, cy, r, h in stones:
        for x in range(SX):
            for y in range(28, SY):
                for z in range(h):
                    d = ((x - cx) / r) ** 2 + ((y - cy) / r) ** 2 + (z / h) ** 2
                    if d < 1 and (x, y, z) not in v:
                        v[x, y, z] = 4 if z == h - 1 else 3 if z else 2
    # the tunnel, its lining darker the deeper it goes
    front = {}
    for x in range(SX):
        for z in range(24):
            ys = [y for y in range(SY) if (x, y, z) in v]
            front[x, z] = max(ys) if ys else 0
    for p in [p for p in v if opening(*p)]:
        del v[p]
    for (x, y, z) in list(v):
        if y < TUNNEL_BACK - 1 or z > 17:
            continue
        near = [q for q in ((x + 1, y, z), (x - 1, y, z), (x, y + 1, z), (x, y, z - 1))
                if opening(*q)]
        if near:
            deep = front.get((min(max(x, 17), 30), min(z, 15)), 31) - y
            v[x, y, z] = 1 if deep < 2 else DIM if deep < 5 else DARK
    return v


def floor():
    """Trodden earth: dark in the tunnel, breaking up as it meets the path.
    Sixteen wide from the mouth's own cell, and laid flush with the ground."""
    v = {}
    for x in range(16):
        for y in range(2, 22):
            ragged = 17 + 1.6 * wobble(x, 1) - abs(x - 7.5) * 0.25
            if y > ragged:
                continue
            speck = (x * 7 + y * 13 + x * y) % 11
            if y < 8:
                c = DARK
            elif y < 11 + (speck % 2):
                c = DIM
            elif y < 13 + (speck % 3 == 0):
                c = 2
            else:
                c = 3 if speck < 4 else 4
            v[x, y, 0] = c
    # all five rock shades, so both models rank them as the banks do
    v[0, 2, 0], v[1, 2, 0], v[2, 2, 0] = 1, 5, 2
    return v


def save(name, size, v):
    chunk = lambda i, c: i + struct.pack("<ii", len(c), 0) + c
    pal = b"".join(bytes(c) + b"\xff" for c in PALETTE) + bytes(4) * (256 - len(PALETTE))
    body = (chunk(b"SIZE", struct.pack("<iii", *size))
            + chunk(b"XYZI", struct.pack("<i", len(v))
                    + b"".join(bytes((*p, c)) for p, c in sorted(v.items())))
            + chunk(b"RGBA", pal))
    with open(os.path.join(VOX, name + ".vox"), "wb") as f:
        f.write(b"VOX " + struct.pack("<i", 150) + b"MAIN" + struct.pack("<ii", 0, len(body)) + body)
    print(name, len(v), "voxels")


if __name__ == "__main__":
    save("crystal_cave_entrance", (SX, SY, 24), outcrop(COURSES, STONES))
    save("slowpoke_well", (SX, SY, 24), outcrop(WELL, []))
    save("crystal_cave_floor", (16, 22, 1), floor())
