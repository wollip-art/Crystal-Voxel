#!/usr/bin/env python3
"""Draws assets/sky/atlas.png, the one picture lib/Sky.lua reads.

    python3 tools/sky_atlas.py            (needs numpy and pillow)

1024 x 256 texels over half a turn of sky, so it wraps twice round. Nothing in
it is a colour; lib/Sky.lua picks those from the hour. Channels:

  R  clouds: 0 none, then 64 / 128 / 192 / 255 = deep shade .. sunlit
  G  clouds: the cloud's rank. It shows while rank < cover, so a clearing sky
     loses whole clouds instead of wearing holes in all of them
  B  stars: brightness
  A  stars: twinkle phase and tint (never 0, so no tool drops the RGB)

Rows 0-95 are the far bank (small, along the horizon), rows 96-255 the near
clouds, both bottom row = lowest. The stars tile over all 256 rows.
"""
import os
import sys
import numpy as np
from PIL import Image

W, H, FAR = 1024, 256, 96
rng = np.random.default_rng(151)
shade = np.zeros((H, W), int)
rank = np.zeros((H, W))
BAYER = np.array([[0, 8, 2, 10], [12, 4, 14, 6],
                  [3, 11, 1, 9], [15, 7, 13, 5]]) / 16 + 1 / 32


def cloud(cx, base, top, half, height, puffs, rk):
    """One cumulus: a heap of spheres on a flat base row, lit from above."""
    lean, crown = rng.uniform(-0.35, 0.35), []
    for i in range(puffs):                       # the body
        t = (i + 0.5) / puffs * 2 - 1
        arch = max(0.0, 1 - abs(t - lean) ** 1.5 / (1 + abs(lean)) ** 1.5)
        r = height * (0.17 + 0.25 * arch) * rng.uniform(0.85, 1.15)
        peak = height * (0.30 + 0.70 * arch) * rng.uniform(0.82, 1.0)
        x = t * half * 0.88 + rng.uniform(-0.5, 0.5) * half / puffs
        up = max(peak - r, r * 0.5)
        while up > 0:                            # a stack down to the base
            crown.append((x + rng.uniform(-0.3, 0.3) * r, up, r, 0.0))
            up -= r * 0.9
            r *= 1.08
    for x, up, r, _ in list(crown):              # knobbly edges on all of it
        for _k in range(3):
            a = rng.uniform(0.1, np.pi - 0.1)
            q = r * rng.uniform(0.28, 0.5)
            crown.append((x + np.cos(a) * r * 0.85, up + np.sin(a) * r * 0.85,
                          q, r * 0.45))
    span = int(half + height)
    for dx in range(-span, span + 1):
        x = int(cx + dx) % W
        for up in range(0, int(height * 1.35) + 1):
            y = base - up
            if y < top:
                break
            best, n = -1e9, None
            for bx, by, r, z0 in crown:
                ex, ey = dx - bx, up - by
                d = r * r - ex * ex - ey * ey
                if d > 0 and np.sqrt(d) + z0 > best:
                    best = np.sqrt(d) + z0
                    n = (ex / r, ey / r)
            # Where two clouds cross, the one that shows more often is in
            # front; the other way round it would be left with a hole.
            if n is None or (shade[y, x] and rank[y, x] < rk):
                continue
            # which way this lump faces, and how deep in the heap it sits
            level = 2.05 + 1.5 * n[1] - 0.55 * n[0] + 1.5 * (up / height - 0.42)
            s = int(np.floor(level + (BAYER[y % 4, x % 4] - 0.5) * 0.45))
            shade[y, x] = max(1, min(4, s + 1))
            rank[y, x] = rk


def spaced(count, jitter):
    step = W / count
    return [(i + rng.uniform(-jitter, jitter)) * step for i in range(count)]


# the far bank: low, long, close together
ranks = (np.argsort(rng.permutation(19)) + 0.5) / 19
for x, rk in zip(spaced(19, 0.28), ranks):
    cloud(x, FAR - 1 - int(rng.integers(0, 34)), 0, rng.uniform(22, 52),
          rng.uniform(13, 28), int(rng.integers(4, 7)), rk)
# the near ones: big, tall, well apart, at two heights
ranks = (np.argsort(rng.permutation(6)) + 0.5) / 6
for i, (x, rk) in enumerate(zip(spaced(6, 0.18), ranks)):
    cloud(x, H - 2 - (i % 2) * 52 - int(rng.integers(0, 10)), FAR + 1,
          rng.uniform(52, 92), rng.uniform(44, 66), int(rng.integers(5, 8)), rk)
# streaks of cirrus over everything
for i in range(9):
    cx, y0 = rng.uniform(0, W), FAR + 4 + int(rng.integers(0, 34))
    length, rk = rng.uniform(50, 120), rng.uniform(0.1, 0.9)
    for dx in range(int(-length), int(length)):
        t = 1 - abs(dx) / length
        for k in range(3):
            y = int(y0 + k * 3 + 2.5 * np.sin(dx / 23 + k + i))
            x = int(cx + dx + k * 14) % W
            if FAR < y < H and t * 0.75 > BAYER[y % 4, x % 4] and shade[y, x] == 0:
                shade[y, x], rank[y, x] = 3, rk

# the stars
star = np.zeros((H, W))
phase = rng.uniform(0.02, 1, (H, W))


def dot(x, y, b, p=None):
    x, y = int(x) % W, int(y) % H
    if b > star[y, x]:
        star[y, x] = b
        if p is not None:
            phase[y, x] = p


for _ in range(1500):
    dot(rng.uniform(0, W), rng.uniform(0, H), rng.uniform(0.18, 0.55))
for _ in range(170):
    dot(rng.uniform(0, W), rng.uniform(0, H), rng.uniform(0.7, 0.95))
for _ in range(26):                              # the bright ones, as crosses
    x, y, p = rng.uniform(0, W), rng.uniform(0, H), rng.uniform(0.02, 1)
    dot(x, y, 1.0, p)
    for ox, oy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
        dot(x + ox, y + oy, 0.5, p)
# the Milky Way: a winding river up the sky, which tiles with the 256 rows
yy, xx = np.mgrid[0:H, 0:W]
mid = 330 + 46 * np.sin(yy * 2 * np.pi / H) + 14 * np.sin(yy * 6 * np.pi / H + 1)
d = np.abs((xx - mid + W / 2) % W - W / 2)
lump = 0.75 + 0.25 * np.sin(xx / 17 + yy * 4 * np.pi / H) * np.sin(yy * 10 * np.pi / H)
dens = np.exp(-(d / 46) ** 2) * lump
dens -= 0.55 * np.exp(-((d - 5) / 7) ** 2)       # its dark lane
haze = dens * 0.62 > BAYER[yy % 4, xx % 4]
star[haze & (star == 0)] = 0.10
for _ in range(900):
    y = rng.integers(0, H)
    dot(mid[y, 0] + rng.normal(0, 30), y, rng.uniform(0.2, 0.7))

img = np.zeros((H, W, 4), np.uint8)
img[..., 0] = np.array([0, 64, 128, 192, 255])[shade]
img[..., 1] = np.round(rank * 255)
img[..., 2] = np.round(star * 255)
img[..., 3] = np.clip(np.round(phase * 255), 1, 255)
# the phase only matters under a star; flat elsewhere, for a smaller file
img[..., 3][star == 0] = 255
out = os.path.join(os.path.dirname(__file__), "..", "assets", "sky")
os.makedirs(out, exist_ok=True)
out = os.path.join(out, "atlas.png")
Image.fromarray(img, "RGBA").save(out, optimize=True)
print(out, os.path.getsize(out), file=sys.stderr)
