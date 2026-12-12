"""Street lamps for a mapped stage that is flown at dusk.

Reads <level>_map_roads.png (made by make_map.py / osm_to_map.py) and writes
<level>_map_lamps.png: a grey image, same size, with a soft round spot where each lamp's light
falls on the ground. Lamps stand at the kerb about every 7 units: on both sides of streets and
highways, on alternate sides of lanes. Railways and bridges get none.

    python tools/make_lamps.py data/levels/frontier/level_05_map.json

It needs nothing but the road image, so no map data is fetched.
"""
import json
import sys

import numpy as np
from PIL import Image

SPACING = 7.0      # units between lamps along a road
REACH = 1.1        # how far the light spreads (the spot's sigma), units
KERB = 0.8         # how far outside the road's edge a lamp stands, units


def make(layout_path):
    layout = json.load(open(layout_path, encoding="utf-8"))
    px = float(layout.get("px", 3))
    base = layout_path[:-5]
    road = np.asarray(Image.open(base + "_roads.png"), dtype=np.float32) / 255.0
    h, w = road.shape[:2]
    dist = road[..., 0] ** 2 * 16.0          # units to the nearest road's centre line
    half = road[..., 1] * 8.0
    kind = road[..., 3]
    exact = np.where(kind > 0.87, 1.0, np.where(kind > 0.54, 0.66, np.where(kind > 0.2, 0.33, 0.0)))
    usable = (kind > 0.2) & (np.abs(kind - exact) <= 0.04)       # a lane, street or highway, not past its end
    # Which way is "away from the road" at each point: up the slope of the distance.
    gy, gx = np.gradient(dist)
    centre = np.argwhere(usable & (dist < 0.75 / px + 0.12))
    # Walk the centre-line points in a fixed order and keep one wherever no lamp is nearer than
    # SPACING, so the result is the same every time.
    order = np.lexsort((centre[:, 1], centre[:, 0]))
    cell = SPACING * px
    taken = {}
    out = np.zeros((h, w), dtype=np.float32)
    r_px = int(np.ceil(REACH * px * 3.0))
    yy, xx = np.mgrid[-r_px:r_px + 1, -r_px:r_px + 1]
    count = 0
    for y, x in centre[order]:
        cy, cx = int(y // cell), int(x // cell)
        near = False
        for ny in (cy - 1, cy, cy + 1):
            for nx in (cx - 1, cx, cx + 1):
                for (qy, qx) in taken.get((ny, nx), ()):
                    if (qy - y) ** 2 + (qx - x) ** 2 < cell * cell:
                        near = True
                        break
                if near:
                    break
            if near:
                break
        if near:
            continue
        taken.setdefault((cy, cx), []).append((y, x))
        # The road's direction is unknown at the centre line itself (the distance is flat there):
        # look a little way to each side for the way out.
        best = None
        for ang in np.linspace(0.0, np.pi, 12, endpoint=False):
            dy, dx = np.sin(ang), np.cos(ang)
            step = (half[y, x] + KERB) * px
            ends = []
            for sign in (1.0, -1.0):
                ey, ex = int(round(y + dy * step * sign)), int(round(x + dx * step * sign))
                if 0 <= ey < h and 0 <= ex < w:
                    ends.append((dist[ey, ex], ey, ex))
            if len(ends) == 2:
                score = min(ends[0][0], ends[1][0])
                if best is None or score > best[0]:
                    best = (score, ends)
        if best is None:
            continue
        # A point that is still "on a road" out there is in a junction: no lamp in the carriageway.
        spots = [(ey, ex) for d, ey, ex in best[1] if d >= half[y, x] + KERB * 0.6]
        if kind[y, x] <= 0.54 and len(spots) == 2:
            spots = [spots[count % 2]]                    # lanes: one side, alternating
        for ey, ex in spots:
            y0, y1 = max(ey - r_px, 0), min(ey + r_px + 1, h)
            x0, x1 = max(ex - r_px, 0), min(ex + r_px + 1, w)
            blob = np.exp(-((yy[y0 - ey + r_px:y1 - ey + r_px, x0 - ex + r_px:x1 - ex + r_px]) ** 2 +
                            (xx[y0 - ey + r_px:y1 - ey + r_px, x0 - ex + r_px:x1 - ex + r_px]) ** 2) / (2.0 * (REACH * px) ** 2))
            out[y0:y1, x0:x1] = np.maximum(out[y0:y1, x0:x1], blob)
        count += 1
    Image.fromarray((out * 255.0 + 0.5).astype(np.uint8), "L").save(base + "_lamps.png", optimize=True)
    print("wrote", base + "_lamps.png:", count, "lamp posts")


if __name__ == "__main__":
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    make(sys.argv[1])
