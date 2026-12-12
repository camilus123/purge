"""Bakes a stage map from its layout file.

A stage that has a map does not use the endless rule-made ground. Its ground is laid out as a whole
in `<level>_map.json` (towns, the river and coast, roads as lines) and baked by this tool into two
images the game reads:

  <level>_map_ground.png   red = woods, green = farmland, blue = built-up (0.5 suburb, 1 centre),
                           alpha = water (0.5 is the shore; higher is deeper, 1/32 per unit)
  <level>_map_roads.png    red = square root of (distance to the nearest road's centre line / 16), which
                           keeps the distance fine close to the line,
                           green = that road's half width (1/8 per unit), blue = centre-line dashes,
                           alpha = kind of road (0 railway, 0.33 lane, 0.66 street, 1 highway), moved
                           0.08 towards the middle where the nearest point is the end of a road
  <level>_map_cover.png    more kinds of ground as soft masks: red = mown or grazed grass, green =
                           orchard or vineyard, blue = bare ground, alpha = paved yard or car park
  <level>_map_over.png     the same four values for bridges, which are drawn above everything else
                           (a road in the layout with "bridge": true)

The images are 4 pixels per unit; the top row is the far end of the stage. Distances are stored
rather than shapes, so road edges and shores stay sharp at any zoom.

Usage:  python tools/make_map.py data/levels/frontier/level_01_map.json
        python tools/make_map.py --design frontier1     (writes the layout file first, then bakes)
Needs numpy, scipy and Pillow. Edit the layout file by hand and bake again to change a map.
"""
import json
import math
import os
import sys

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage

PX = 4            # pixels per unit
BLOCK = 32.0      # city blocks; streets run on the lines between them
ROAD_WIDTH = {"lane": 0.85, "rail": 0.75, "street": 1.3, "highway": 2.2}
# Railway is at the far end of the scale: values blended between a lane and a street at a junction
# must not land on it.
ROAD_KIND = {"rail": 0.0, "lane": 0.33, "street": 0.66, "highway": 1.0}


# ---------------------------------------------------------------- helpers

def smooth_line(points, step=3.0):
    """A Catmull-Rom curve through the points, sampled about every `step` units."""
    pts = [np.array(p, dtype=float) for p in points]
    if len(pts) < 3:
        return [list(p) for p in pts]
    ext = [pts[0] * 2 - pts[1]] + pts + [pts[-1] * 2 - pts[-2]]
    out = []
    for i in range(1, len(ext) - 2):
        p0, p1, p2, p3 = ext[i - 1], ext[i], ext[i + 1], ext[i + 2]
        n = max(2, int(np.linalg.norm(p2 - p1) / step))
        for k in range(n):
            t = k / n
            out.append(0.5 * ((2 * p1) + (-p0 + p2) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t * t + (-p0 + 3 * p1 - 3 * p2 + p3) * t ** 3))
    out.append(pts[-1])
    return [[round(float(p[0]), 2), round(float(p[1]), 2)] for p in out]


def value_noise(shape, cell, rng):
    """Smooth random field (0..1) with features about `cell` pixels across."""
    h, w = shape
    gh, gw = int(h / cell) + 3, int(w / cell) + 3
    grid = rng.random((gh, gw))
    return ndimage.zoom(grid, (h / (gh - 2), w / (gw - 2)), order=3)[:h, :w].clip(0, 1) if False else \
        ndimage.map_coordinates(grid, np.mgrid[0:h, 0:w] / cell + 1.0, order=3, mode="nearest")


# ---------------------------------------------------------------- design: stage 1 of Frontier

def design_frontier1():
    """Coastal Approach: in from the sea over a harbour town, up a river valley of farms and woods,
    through a market town on the river, to a city at the end."""
    rng = np.random.default_rng(101)
    width, length, y_top = 144.0, 3200.0, 160.0     # the map covers y from y_top down to y_top - length
    y_end = y_top - length
    # The river comes down the right-hand side and meets the sea at the harbour.
    river_pts = []
    y = y_end - 40.0
    while y < -150.0:
        x = 34.0 + 16.0 * math.sin(y * 0.0052 + 1.0) + 7.0 * math.sin(y * 0.0131 + 2.3)
        river_pts.append([x, y])
        y += 60.0
    river_pts.append([30.0, -150.0])
    river_pts.append([22.0, -70.0])
    river = smooth_line(river_pts, 4.0)
    widths = [3.6 + 2.2 * min(1.0, max(0.0, (p[1] - y_end) / length)) + (5.0 if p[1] > -200 else 0.0) * min(1.0, (p[1] + 200) / 120.0) for p in river]

    # The coast: sea below (towards the start), with a bay round the river mouth.
    coast = []
    for x in np.arange(-80.0, 81.0, 8.0):
        coast.append([float(x), -95.0 + 22.0 * math.sin(x * 0.045 + 0.6) + 10.0 * math.sin(x * 0.11) + 38.0 * math.exp(-((x - 22.0) / 26.0) ** 2)])
    sea = [[-90.0, y_top + 40.0]] + [[c[0], c[1]] for c in coast] + [[90.0, y_top + 40.0]]

    # Spaced so the whole journey fits the stage: about 2,300 units are flown before it ends.
    towns = [
        {"name": "harbour", "center": [-16.0, -272.0], "radius": [58.0, 84.0], "core": 0.0},
        {"name": "market town", "center": [16.0, -1040.0], "radius": [70.0, 100.0], "core": 0.42},
        {"name": "city", "center": [0.0, -1984.0], "radius": [100.0, 270.0], "core": 0.62},
    ]
    # The highway: along grid lines through each town (so it is their main street), curving between.
    highway = smooth_line([[-32.0, -150.0], [-32.0, -210.0], [-32.0, -400.0], [-40.0, -500.0], [-56.0, -640.0], [-48.0, -800.0],
                           [-34.0, -900.0], [-32.0, -940.0], [-32.0, -1150.0], [-36.0, -1230.0], [-54.0, -1400.0], [-46.0, -1560.0],
                           [-34.0, -1680.0], [-32.0, -1720.0], [-32.0, y_end - 40.0]], 4.0)
    roads = [{"type": "highway", "points": highway}]
    # Country lanes: across the valley to the river and beyond, and spurs into the towns.
    for y0, bend in [(-560.0, 18.0), (-720.0, -14.0), (-1290.0, 10.0), (-1450.0, -16.0), (-1600.0, 12.0)]:
        roads.append({"type": "lane", "points": smooth_line([[-80.0, y0 + bend], [-56.0, y0 + bend * 0.4], [-20.0, y0], [20.0, y0 - bend * 0.3], [80.0, y0 - bend]], 4.0)})
    roads.append({"type": "lane", "points": smooth_line([[6.0, -1290.0], [10.0, -1220.0], [4.0, -1170.0], [0.0, -1152.0]], 4.0)})
    roads.append({"type": "lane", "points": smooth_line([[-20.0, -560.0], [-8.0, -480.0], [-2.0, -400.0], [0.0, -360.0]], 4.0)})
    return {
        "_comment": "Layout of the stage's ground. Edit and bake again with tools/make_map.py. x runs -72..72; y runs from y_top (start of the stage) down.",
        "width": width, "length": length, "y_top": y_top, "seed": 101,
        "sea": [sea], "rivers": [{"points": river, "half_width": [round(w, 2) for w in widths]}],
        "towns": towns, "roads": roads,
        "woods": {"amount": 0.26, "size": 70.0}, "farms": {"amount": 0.5, "size": 110.0},
    }


DESIGNS = {"frontier1": (design_frontier1, "data/levels/frontier/level_01_map.json")}


# ---------------------------------------------------------------- bake

def bake(layout_path):
    spec = json.load(open(layout_path, encoding="utf-8"))
    width, length, y_top = spec["width"], spec["length"], spec["y_top"]
    # Pixels per unit. A graphics card takes images up to 16384 pixels long, so a map longer than
    # 4096 units is baked a little coarser ("px" in the layout).
    global PX
    PX = int(spec.get("px", 4))
    w, h = int(width * PX), int(length * PX)
    rng = np.random.default_rng(spec.get("seed", 1))

    def to_px(pt):
        return ((pt[0] + width * 0.5) * PX, (y_top - pt[1]) * PX)      # row 0 is y_top?  no: flipped below

    # Work with row 0 at y_top (the start), then flip at the end so the far end is the top row.
    ys = y_top - (np.arange(h) + 0.5) / PX
    xs = (np.arange(w) + 0.5) / PX - width * 0.5
    X, Y = np.meshgrid(xs, ys)

    # ---- water: signed distance to the shore, positive in the water
    sd = np.full((h, w), -1e3)
    for poly in spec.get("sea", []):
        img = Image.new("L", (w, h), 0)
        ImageDraw.Draw(img).polygon([to_px(p) for p in poly], fill=255)
        inside = np.array(img) > 127
        sd = np.maximum(sd, (ndimage.distance_transform_edt(inside) - ndimage.distance_transform_edt(~inside)) / PX)
    for river in spec.get("rivers", []):
        line = np.zeros((h, w), dtype=bool)
        hw_img = np.zeros((h, w), dtype=np.float32)
        pts, hws = river["points"], river["half_width"]
        for a, b, wa, wb in zip(pts[:-1], pts[1:], hws[:-1], hws[1:]):
            n = max(2, int(math.hypot(b[0] - a[0], b[1] - a[1]) * PX * 1.5))
            for k in range(n + 1):
                t = k / n
                px, py = to_px([a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t])
                ix, iy = int(px), int(py)
                if 0 <= ix < w and 0 <= iy < h:
                    line[iy, ix] = True
                    hw_img[iy, ix] = wa + (wb - wa) * t
        dist, idx = ndimage.distance_transform_edt(~line, return_indices=True)
        sd = np.maximum(sd, hw_img[idx[0], idx[1]] - dist / PX)
    # Islands: land inside a lake, cut back out of the water.
    for poly in spec.get("islands", []):
        img = Image.new("L", (w, h), 0)
        ImageDraw.Draw(img).polygon([to_px(p) for p in poly], fill=255)
        land = np.array(img) > 127
        if land.any():
            sd = np.minimum(sd, -(ndimage.distance_transform_edt(land) - ndimage.distance_transform_edt(~land)) / PX)
    # The masks above are whole pixels, so the shore runs in steps: round them off.
    from smooth_shores import smooth_distance
    sd = np.where(sd > -900.0, smooth_distance(sd * PX) / PX, sd)
    water = sd > 0.0

    # ---- towns: whole blocks; a block is built up if its centre is inside the town and on dry land
    urban = np.zeros((h, w), dtype=np.float32)
    bx = np.floor(X / BLOCK) * BLOCK + BLOCK * 0.5
    by = np.floor(Y / BLOCK) * BLOCK + BLOCK * 0.5
    block_dry = ndimage.map_coordinates(sd, [((y_top - by) * PX).clip(0, h - 1), ((bx + width * 0.5) * PX).clip(0, w - 1)], order=0) < -5.0
    for town in spec.get("towns", []):
        cx, cy = town["center"]
        rx, ry = town["radius"]
        d = np.sqrt(((bx - cx) / rx) ** 2 + ((by - cy) / ry) ** 2)
        urban = np.maximum(urban, np.where((d < 1.0) & block_dry, np.where(d < town.get("core", 0.0), 1.0, 0.5), 0.0))

    # ---- roads: the layout's own, plus a street on every grid line beside a block of a gridded town
    roads = [dict(r) for r in spec.get("roads", [])]
    built = urban > 0.0

    def fill(polygons):
        """The area covered by a list of outlines (points in strip units)."""
        img = Image.new("L", (w, h), 0)
        draw = ImageDraw.Draw(img)
        for poly in polygons:
            if len(poly) >= 3:
                draw.polygon([to_px(p) for p in poly], fill=255)
        return np.array(img) > 127

    # Built-up areas given as outlines (from a real map): suburb, or centre where marked.
    outlines = spec.get("built", [])
    if outlines:
        urban = np.maximum(urban, np.where(fill([o["polygon"] for o in outlines]) & (sd < -1.0), 0.5, 0.0))
        urban = np.maximum(urban, np.where(fill([o["polygon"] for o in outlines if o.get("core")]) & (sd < -1.0), 1.0, 0.0))
        urban = urban.astype(np.float32)
    if spec.get("default_built", 0.0) > 0.0:
        # A city: everything is built up except water and what is mapped as open (parks, woods, fields).
        cover_open = spec.get("cover", {})
        open_land = fill(spec.get("woods_areas", []) + spec.get("farm_areas", []) + cover_open.get("meadow", []) + cover_open.get("orchard", []))
        urban = np.where(open_land, 0.0, np.maximum(urban, np.where(sd < -1.0, float(spec["default_built"]), 0.0))).astype(np.float32)
    def block_built(x, y):
        px = int(((x + width * 0.5) * PX))
        py = int((y_top - y) * PX)
        return 0 <= px < w and 0 <= py < h and built[py, px]
    gx0, gy0 = math.ceil(-width * 0.5 / BLOCK) * BLOCK, math.floor(y_top / BLOCK) * BLOCK
    gx = gx0
    while gx <= width * 0.5:
        run = None
        gy = gy0
        while gy > y_top - length - BLOCK:
            on = block_built(gx - 8.0, gy - 16.0) or block_built(gx + 8.0, gy - 16.0)
            if on and run is None:
                run = gy
            if not on and run is not None:
                roads.append({"type": "street", "points": [[gx, run], [gx, gy]]})
                run = None
            gy -= BLOCK
        gx += BLOCK
    gy = gy0
    while gy > y_top - length - BLOCK:
        run = None
        gx = gx0 - BLOCK
        while gx <= width * 0.5 + BLOCK:
            on = block_built(gx + 16.0, gy - 8.0) or block_built(gx + 16.0, gy + 8.0)
            if on and run is None:
                run = gx
            if not on and run is not None:
                roads.append({"type": "street", "points": [[run, gy], [gx, gy]]})
                run = None
            gx += BLOCK
        gy -= BLOCK

    INF = 1e3
    kinds = ["lane", "rail", "street", "highway"]
    street_x = np.abs(X / BLOCK - np.round(X / BLOCK)) * BLOCK
    street_y = np.abs(Y / BLOCK - np.round(Y / BLOCK)) * BLOCK

    def measure(road_list):
        """For one layer of roads: distance to the nearest centre line, that road's half width and
        kind, and where its centre-line dashes are. Kinds are measured apart so that where a lane
        meets a highway the highway keeps its full width."""
        dist_k = {k: np.full((h, w), INF, dtype=np.float32) for k in kinds}
        along_k = {k: np.zeros((h, w), dtype=np.float32) for k in kinds}
        # True where the nearest point of the nearest road is one of its two ends: the round cap a
        # measured line has there. A bridge must not have one (its deck ends square).
        end_k = {k: np.zeros((h, w), dtype=bool) for k in kinds}
        reach = 20.0                                         # units either side of a road that are measured
        for road in road_list:
            d_img, s_img, e_img = dist_k[road["type"]], along_k[road["type"]], end_k[road["type"]]
            pts = road["points"]
            s0 = 0.0
            for n_seg, (a, b) in enumerate(zip(pts[:-1], pts[1:])):
                ax, ay, bx_, by_ = a[0], a[1], b[0], b[1]
                seg = math.hypot(bx_ - ax, by_ - ay)
                if seg < 1e-6:
                    continue
                c0 = max(0, int((min(ax, bx_) - reach + width * 0.5) * PX))
                c1 = min(w, int((max(ax, bx_) + reach + width * 0.5) * PX) + 1)
                r0 = max(0, int((y_top - max(ay, by_) - reach) * PX))
                r1 = min(h, int((y_top - min(ay, by_) + reach) * PX) + 1)
                if c0 >= c1 or r0 >= r1:
                    s0 += seg
                    continue
                gx_ = X[r0:r1, c0:c1]
                gy_ = Y[r0:r1, c0:c1]
                t_raw = ((gx_ - ax) * (bx_ - ax) + (gy_ - ay) * (by_ - ay)) / (seg * seg)
                t = np.clip(t_raw, 0.0, 1.0)
                beyond = ((t_raw < 0.0) & (n_seg == 0)) | ((t_raw > 1.0) & (n_seg == len(pts) - 2))
                d = np.hypot(gx_ - (ax + (bx_ - ax) * t), gy_ - (ay + (by_ - ay) * t)).astype(np.float32)
                win_d = d_img[r0:r1, c0:c1]
                closer = d < win_d
                win_d[closer] = d[closer]
                s_img[r0:r1, c0:c1][closer] = (s0 + t * seg)[closer]
                e_img[r0:r1, c0:c1][closer] = beyond[closer]
                s0 += seg
        # At each pixel the road that matters is the one whose edge is nearest (or that we are deepest inside).
        best = None
        for k in kinds:
            edge = dist_k[k] - ROAD_WIDTH[k]
            if best is None:
                best, r_dist, s_near, r_end = edge, dist_k[k].copy(), along_k[k].copy(), end_k[k].copy()
                r_half = np.full((h, w), ROAD_WIDTH[k], dtype=np.float32)
                r_kind = np.full((h, w), ROAD_KIND[k], dtype=np.float32)
            else:
                take = edge < best
                best = np.where(take, edge, best)
                r_dist = np.where(take, dist_k[k], r_dist)
                s_near = np.where(take, along_k[k], s_near)
                r_end = np.where(take, end_k[k], r_end)
                r_half = np.where(take, ROAD_WIDTH[k], r_half).astype(np.float32)
                r_kind = np.where(take, ROAD_KIND[k], r_kind).astype(np.float32)
        # A junction is wherever a second road of another kind comes within reach of this one.
        near_other = np.zeros((h, w), dtype=bool)
        for k in kinds:
            for k2 in kinds:
                if k2 != k:
                    near_other |= (dist_k[k] < ROAD_WIDTH[k]) & (dist_k[k2] < ROAD_WIDTH[k2] + 0.5)
        # Streets of a gridded town meet each other at every corner of the grid; those count too.
        if spec.get("towns"):
            near_other |= (dist_k["street"] < ROAD_WIDTH["street"]) & (street_x < 1.5) & (street_y < 1.5)
        to_junction = ndimage.distance_transform_edt(~near_other) / PX if near_other.any() else np.full((h, w), INF)
        r_dash = ((np.mod(s_near, 6.0) < 3.0) & (to_junction > 3.5) & (r_kind > 0.5)).astype(np.float32)   # before the nudge below
        # The kind is nudged by a tenth where the nearest point is a road's end (see the game's shader).
        r_kind = np.where(r_end, np.where(r_kind > 0.9, r_kind - 0.08, r_kind + 0.08), r_kind).astype(np.float32)
        return r_dist, r_half, r_kind, ndimage.gaussian_filter(r_dash, 0.6)

    def packed(layer):
        return np.stack([np.sqrt(np.clip(layer[0] / 16.0, 0.0, 1.0)), np.clip(layer[1] / 8.0, 0.0, 1.0), layer[3], layer[2]], axis=-1)

    # Bridges are a layer of their own, drawn above the rest: what passes underneath is not a junction.
    road_dist, half, kind, dash = measure([r for r in roads if not r.get("bridge")])
    over = measure([r for r in roads if r.get("bridge")])

    # ---- woods and farmland, kept off roads, towns and water
    def field(cell, octaves=3):
        f = np.zeros((h // 4 + 1, w // 4 + 1))
        amp, total = 1.0, 0.0
        for o in range(octaves):
            f += amp * value_noise(f.shape, cell / 4 * PX / (2 ** o), rng)
            total += amp
            amp *= 0.5
        return ndimage.zoom(f / total, 4, order=1)[:h, :w]
    clear = (urban > 0.0) | (sd > -3.0) | (road_dist < half + 3.0)
    if "woods_areas" in spec:
        # Outlines from a real map; only the road itself and its verge are cleared through a wood.
        woods = fill(spec["woods_areas"]) & ~((urban > 0.0) | (sd > -1.0) | (road_dist < half + 1.2))
        farms = fill(spec.get("farm_areas", [])) & ~woods & (urban == 0.0) & (sd < -1.0)
    else:
        woods_f = field(spec.get("woods", {}).get("size", 70.0))
        woods = (woods_f > np.quantile(woods_f, 1.0 - spec.get("woods", {}).get("amount", 0.3))) & ~clear
        farms_f = field(spec.get("farms", {}).get("size", 110.0))
        farms = (farms_f > np.quantile(farms_f, 1.0 - spec.get("farms", {}).get("amount", 0.45))) & ~woods & (urban == 0.0) & (sd < -4.0)
    woods_s = ndimage.gaussian_filter(woods.astype(np.float32), 1.5 * PX / 4)
    farms_s = ndimage.gaussian_filter(farms.astype(np.float32), 0.6)

    ground = np.stack([woods_s, farms_s, urban, np.clip(0.5 + sd / 32.0, 0.0, 1.0)], axis=-1)
    road = packed((road_dist, half, kind, dash))
    base = layout_path[:-5]
    # The far end of the stage is the top row of the image.
    Image.fromarray((ground[::-1] * 255.0 + 0.5).astype(np.uint8), "RGBA").save(base + "_ground.png", optimize=True)
    Image.fromarray((road[::-1] * 255.0 + 0.5).astype(np.uint8), "RGBA").save(base + "_roads.png", optimize=True)
    Image.fromarray((packed(over)[::-1] * 255.0 + 0.5).astype(np.uint8), "RGBA").save(base + "_over.png", optimize=True)
    # Further kinds of ground, each a soft mask: mown or grazed grass, orchards and vineyards, bare
    # ground (quarries, rock, building sites), and paved yards and car parks.
    cover = spec.get("cover", {})
    if cover:
        dry = sd < -0.5
        meadow = fill(cover.get("meadow", [])) & dry & ~woods & ~farms
        orchard = fill(cover.get("orchard", [])) & dry & ~woods & (urban == 0.0)
        bare = fill(cover.get("bare", [])) & dry
        paved = fill(cover.get("paved", [])) & dry
        layers = [ndimage.gaussian_filter(m.astype(np.float32), 0.7) for m in (meadow, orchard, bare, paved)]
        Image.fromarray((np.stack(layers, axis=-1)[::-1] * 255.0 + 0.5).astype(np.uint8), "RGBA").save(base + "_cover.png", optimize=True)
    print("baked", base + "_ground.png", "and _roads.png:", w, "x", h, "pixels,", len(roads), "roads")


if __name__ == "__main__":
    args = sys.argv[1:]
    root = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
    if len(args) == 2 and args[0] == "--design":
        make, rel = DESIGNS[args[1]]
        path = os.path.join(root, rel)
        with open(path, "w", encoding="utf-8", newline="\n") as f:
            json.dump(make(), f, separators=(",", ":"))
            f.write("\n")
        print("designed", os.path.normpath(path))
        bake(path)
    elif len(args) == 1:
        bake(args[0])
    else:
        print(__doc__)
