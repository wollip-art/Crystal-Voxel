#!/usr/bin/env python3
"""mart_lift.py : the elevator door of the Celadon and Goldenrod Dept. Stores.
Run from the repository root; writes assets/vox/mart_lift_door.vox.
The face is the tile drawing (6 7 / 22 23), one pixel a voxel: a dark frame
flush with the wall, two steel leaves set back in it, and the row of lamps on
a lintel over them. The top carries the stripes of the wall's own top, tile 17."""
import struct

d = open('assets/vox/tower_lift_door.vox', 'rb').read()
i = d.index(b'RGBA'); pal = d[i + 12:i + 12 + 1024]   # the shared palette
DARK, CREAM, GREY, STEEL = 2, 5, 6, 7
COLOUR = {'#': DARK, 'w': CREAM, '.': GREY, 's': STEEL}
LEAF = '#w.....##w.....#'
FACE = ['#' * 16, '###swswsswsws###', '#w.##########..#'] + [LEAF] * 12 + ['#' * 16]
TOP = 'w..s' * 4                                       # tile 17, west to east
W, D, H, RECESS = 16, 16, 16, 2


def front(x, row):
    """where the face stands, in voxels from the wall's back"""
    if x in (0, 15) or row == 0: return D              # the frame
    if row == 15: return D - 1                         # the sill
    if 3 <= x <= 12 and row <= 2: return D             # the lintel and lamps
    return D - RECESS - (1 if x in (7, 8) else 0)      # leaves, and their gap


v = {}
for x in range(W):
    for z in range(H):
        row = H - 1 - z
        face = front(x, row)
        for y in range(face): v[x, y, z] = DARK
        v[x, face - 1, z] = COLOUR[FACE[row][x]]
    for y in range(D - 1): v[x, y, H - 1] = COLOUR[TOP[x]]

chunk = lambda t, b: t + struct.pack('<ii', len(b), 0) + b
out = (chunk(b'SIZE', struct.pack('<iii', W, D, H))
       + chunk(b'XYZI', struct.pack('<i', len(v)) + b''.join(
           bytes((*p, v[p])) for p in sorted(v, key=lambda p: p[::-1])))
       + chunk(b'RGBA', pal))
open('assets/vox/mart_lift_door.vox', 'wb').write(
    b'VOX ' + struct.pack('<i', 150) + b'MAIN' + struct.pack('<ii', 0, len(out)) + out)
