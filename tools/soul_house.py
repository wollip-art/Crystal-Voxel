"""Build the Soul House offering on the plain grave's existing palette."""
from pathlib import Path
from struct import pack, unpack_from

VOX = Path(__file__).resolve().parents[1] / "assets" / "vox"
stone = (VOX / "gravestone.vox").read_bytes()
count = unpack_from("<I", stone, 56)[0]
end = 60 + 4 * count
points = {tuple(stone[i:i+3]): stone[i+3] for i in range(60, end, 4)}

# The right eight pixels of the grave, read from top to bottom. The
# bud breaks into $3f above $4f. Omit the stone and checked floor.
# The light cup faces south, with a folded petal on its right.
flower = (
    "  ##    ",
    "##ww##  ",
    "#wyyw## ",
    "#wyyw#w#",
    " #ww#yw#",
    "#y##ww##",
    "#yyo##o#",
    "#oyyyoo#",
    "##oooo##",
    " y####o ",
)
colors = {"#": 2, "w": 5, "y": 14, "o": 15}

# Round the vessel across the floor. Its shoulders flare below the
# flower. Set the bloom back at the tip so the opening faces up too.
for row, line in enumerate(flower):
    z = 9 - row
    for x, pixel in enumerate(line):
        if pixel == " ":
            continue
        if row >= 6:
            radius = (3.9, 4.1, 3.8, 3.1)[row - 6]
            depths = [y for y in range(8)
                      if (x - 3.5)**2 + (y - 3.5)**2 <= radius**2]
        else:
            back, front = ((2, 3), (1, 4), (1, 5), (1, 6), (2, 6), (2, 6))[row]
            if x in (0, 7):
                back, front = back + 1, front - 1
            if x >= 5:
                back, front = back - 1, front - 1
            depths = range(back, front + 1)
        for y in depths:
            color = pixel
            if row < 6 and pixel == "#" and depths[0] < y < depths[-1]:
                color = "y" if row >= 4 else "w"
            points[8 + x, 16 + y, z] = colors[color]


def chunk(tag, data):
    return tag + pack("<II", len(data), 0) + data


body = chunk(b"SIZE", pack("<III", 16, 24, 18))
body += chunk(b"XYZI", pack("<I", len(points)) + b"".join(
    bytes((*pos, color)) for pos, color in sorted(points.items())))
body += stone[end:]
(VOX / "gravestone_b.vox").write_bytes(stone[:16] + pack("<I", len(body)) + body)
