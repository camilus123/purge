"""Makes a stage map from a real place, using OpenStreetMap data.

A stage is a long straight strip, but a real road corridor bends. This tool follows a named
motorway for the length of the stage, smooths that path into the strip's centre line, and
"unrolls" everything within reach of it: distance along the line becomes distance flown, distance
to the left or right of it becomes position across the strip. Roads, rivers, lakes, built-up
areas, woods and fields come out as the layout file that tools/make_map.py bakes.

Usage:
  python tools/osm_to_map.py frontier1

Each recipe below names the place. Downloads go to build/osm_cache/ and are reused. The data is
(c) OpenStreetMap contributors, under the Open Database License; see assets/CREDITS.md.
Needs numpy, scipy and Pillow (through make_map.py).
"""
import json
import math
import os
import sys
import urllib.parse
import urllib.request

import numpy as np

import make_map

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
CACHE = os.path.join(ROOT, "build", "osm_cache")
SERVERS = ["https://overpass-api.de/api/interpreter", "https://overpass.kumi.systems/api/interpreter",
           "https://overpass.private.coffee/api/interpreter"]

RECIPES = {
    # Stage 1 of Frontier: north-east from Dragomelj along the A1 motorway (Slovenia).
    "frontier1": {
        "layout": "data/levels/frontier/level_01_map.json",
        "motorway_ref": "A1", "bbox": [46.06, 14.52, 46.24, 14.95],
        "start": [46.0965, 14.5905], "heading": [0.35, 1.0],        # lat, lon of the start; rough direction (east, north)
        "metres_per_unit": 7.0, "width": 144.0, "length": 3200.0, "y_top": 160.0, "lead_in": 420.0,
        "credit": "Map data (c) OpenStreetMap contributors (ODbL): the A1 corridor north-east of Dragomelj, Slovenia.",
    },
}

ROAD_KIND = {
    "motorway": "highway", "trunk": "highway",
    "motorway_link": "street", "trunk_link": "street", "primary": "street", "primary_link": "street",
    "secondary": "street", "secondary_link": "street", "tertiary": "street",
    "unclassified": "lane", "residential": "lane", "living_street": "lane",
}


def overpass(query, name):
    os.makedirs(CACHE, exist_ok=True)
    path = os.path.join(CACHE, name + ".json")
    if os.path.exists(path):
        return json.load(open(path, encoding="utf-8"))
    last = None
    for attempt in range(2):
        for server in SERVERS:
            try:
                req = urllib.request.Request(server, data=urllib.parse.urlencode({"data": query}).encode(), headers={"User-Agent": "map-layout-tool/1.0"})
                with urllib.request.urlopen(req, timeout=300) as r:
                    raw = r.read()
                data = json.loads(raw)
                with open(path, "wb") as f:
                    f.write(raw)
                return data
            except Exception as e:      # busy servers are common; try the next one
                last = e
    raise SystemExit("OpenStreetMap download failed: %s" % last)


def heights(lat, lon):
    """Ground height in metres at arrays of latitude and longitude, from SRTM tiles (about 30 m)."""
    import gzip
    out = np.zeros(lat.shape)
    tiles = {}
    for la in range(int(np.floor(lat.min())), int(np.floor(lat.max())) + 1):
        for lo in range(int(np.floor(lon.min())), int(np.floor(lon.max())) + 1):
            name = "%s%02d%s%03d" % ("N" if la >= 0 else "S", abs(la), "E" if lo >= 0 else "W", abs(lo))
            path = os.path.join(CACHE, name + ".hgt.gz")
            if not os.path.exists(path):
                os.makedirs(CACHE, exist_ok=True)
                url = "https://elevation-tiles-prod.s3.amazonaws.com/skadi/%s/%s.hgt.gz" % (name[:3], name)
                req = urllib.request.Request(url, headers={"User-Agent": "map-layout-tool/1.0"})
                with urllib.request.urlopen(req, timeout=300) as r, open(path, "wb") as f:
                    f.write(r.read())
            tiles[(la, lo)] = np.frombuffer(gzip.open(path, "rb").read(), dtype=">i2").reshape(3601, 3601).astype(np.float32)
    from scipy import ndimage
    for (la, lo), grid in tiles.items():
        inside = (np.floor(lat) == la) & (np.floor(lon) == lo)
        if inside.any():
            rows = (la + 1 - lat[inside]) * 3600.0
            cols = (lon[inside] - lo) * 3600.0
            out[inside] = ndimage.map_coordinates(grid, [rows, cols], order=1, mode="nearest")
    return out


def satellite(lat, lon, zoom=14):
    """True colour (0..1) at arrays of latitude and longitude, from the Sentinel-2 cloudless 2016
    mosaic by EOX (CC BY 4.0), about 7 m per pixel at this zoom."""
    import io
    from PIL import Image
    from scipy import ndimage
    n = 2 ** zoom
    tx = (lon + 180.0) / 360.0 * n
    ty = (1.0 - np.arcsinh(np.tan(np.radians(lat))) / np.pi) / 2.0 * n
    x0, x1 = int(np.floor(tx.min())), int(np.floor(tx.max()))
    y0, y1 = int(np.floor(ty.min())), int(np.floor(ty.max()))
    needed = set(zip(np.floor(tx).astype(int).ravel().tolist(), np.floor(ty).astype(int).ravel().tolist()))
    mosaic = np.zeros(((y1 - y0 + 1) * 256, (x1 - x0 + 1) * 256, 3), dtype=np.float32)
    folder = os.path.join(CACHE, "s2cloudless_2016")
    os.makedirs(folder, exist_ok=True)
    for (x, y) in sorted(needed):
        path = os.path.join(folder, "%d_%d_%d.jpg" % (zoom, x, y))
        if not os.path.exists(path):
            url = "https://tiles.maps.eox.at/wmts/1.0.0/s2cloudless_3857/default/g/%d/%d/%d.jpg" % (zoom, y, x)
            req = urllib.request.Request(url, headers={"User-Agent": "map-layout-tool/1.0"})
            with urllib.request.urlopen(req, timeout=120) as r, open(path, "wb") as f:
                f.write(r.read())
        tile = np.asarray(Image.open(path).convert("RGB"), dtype=np.float32) / 255.0
        mosaic[(y - y0) * 256:(y - y0 + 1) * 256, (x - x0) * 256:(x - x0 + 1) * 256] = tile
    rows = (ty - y0) * 256.0 - 0.5
    cols = (tx - x0) * 256.0 - 0.5
    return np.stack([ndimage.map_coordinates(mosaic[:, :, c], [rows, cols], order=1, mode="nearest") for c in range(3)], axis=-1), len(needed)


def main(recipe_name):
    rc = RECIPES[recipe_name]
    lat0, lon0 = rc["start"]
    kx = 111320.0 * math.cos(math.radians(lat0))
    ky = 110540.0

    def metres(lat, lon):
        return ((lon - lon0) * kx, (lat - lat0) * ky)

    # ---- the motorway, as one path from the start
    b = rc["bbox"]
    mw = overpass('[out:json][timeout:120];way["highway"="motorway"]["ref"="%s"](%f,%f,%f,%f);out geom;' % (rc["motorway_ref"], b[0], b[1], b[2], b[3]), recipe_name + "_motorway")
    pts = np.array([metres(p["lat"], p["lon"]) for w in mw["elements"] for p in w["geometry"]])
    pos = np.array([0.0, 0.0])
    pos = pts[np.argmin(np.hypot(*(pts - pos).T))]
    heading = np.array(rc["heading"], dtype=float)
    heading /= np.linalg.norm(heading)
    need = (rc["length"] + 200.0) * rc["metres_per_unit"]
    path = [pos - heading * rc["lead_in"] * rc["metres_per_unit"], pos]
    travelled = 0.0
    while travelled < need:
        rel = pts - pos
        dist = np.hypot(rel[:, 0], rel[:, 1])
        ahead = (rel @ heading) / np.maximum(dist, 1e-6)
        ok = (dist > 150.0) & (dist < 450.0) & (ahead > 0.6)
        if not ok.any():
            # The motorway has left the downloaded area (or ends): carry straight on.
            pos = pos + heading * 300.0
        else:
            i = np.argmax(np.where(ok, dist * ahead, -1.0))
            step = pts[i] - pos
            heading = heading * 0.5 + step / np.linalg.norm(step) * 0.5
            heading /= np.linalg.norm(heading)
            pos = pts[i]
        travelled += 300.0
        path.append(pos)
    path = np.array(path)
    # Smooth it well: the strip's centre line should sway gently, so the motorway still wanders
    # from side to side on the map instead of being ruled straight down the middle.
    seg = np.hypot(*np.diff(path, axis=0).T)
    s = np.concatenate([[0.0], np.cumsum(seg)])
    even = np.arange(0.0, s[-1], 50.0)
    axis = np.stack([np.interp(even, s, path[:, 0]), np.interp(even, s, path[:, 1])], axis=1)
    win = 81
    kernel = np.hanning(win)
    kernel /= kernel.sum()
    padded = np.concatenate([axis[:1] + (axis[:1] - axis[1:2]) * np.arange(win // 2, 0, -1)[:, None], axis,
                             axis[-1:] + (axis[-1:] - axis[-2:-1]) * np.arange(1, win // 2 + 1)[:, None]])
    axis = np.stack([np.convolve(padded[:, 0], kernel, mode="valid"), np.convolve(padded[:, 1], kernel, mode="valid")], axis=1)
    aseg = np.hypot(*np.diff(axis, axis=0).T)
    a_s = np.concatenate([[0.0], np.cumsum(aseg)])
    a_dir = np.diff(axis, axis=0) / aseg[:, None]

    scale = rc["metres_per_unit"]
    half_reach = rc["width"] * 0.5 * scale + 250.0

    def unroll(xy):
        """Metres -> strip units (x across, y along; y decreases as the ship flies on)."""
        xy = np.asarray(xy, dtype=float)
        d = xy[:, None, :] - axis[None, :-1, :]
        t = np.clip(np.einsum("nmk,mk->nm", d, a_dir) / aseg[None, :], 0.0, 1.0)
        near = axis[None, :-1, :] + a_dir[None, :, :] * (t * aseg[None, :])[:, :, None]
        dist = np.hypot(*(xy[:, None, :] - near).transpose(2, 0, 1))
        j = np.argmin(dist, axis=1)
        idx = np.arange(len(xy))
        along = a_s[j] + t[idx, j] * aseg[j]
        side = (xy[idx, 0] - near[idx, j, 0]) * a_dir[j, 1] - (xy[idx, 1] - near[idx, j, 1]) * a_dir[j, 0]
        return np.stack([side / scale, rc["y_top"] + rc["lead_in"] - along / scale], axis=1), dist[idx, j]

    # ---- everything near the centre line
    sample = axis[::20]
    line = ",".join("%.5f,%.5f" % (lat0 + p[1] / ky, lon0 + p[0] / kx) for p in sample)
    around = "(around:%d,%s)" % (int(half_reach + 300), line)
    q = "[out:json][timeout:240];(" \
        'way["highway"~"^(motorway|trunk|primary|secondary|tertiary|unclassified|residential|living_street|motorway_link|trunk_link|primary_link|secondary_link)$"]%s;' \
        'way["railway"="rail"]%s;' \
        'way["waterway"~"^(river|stream|canal)$"]%s;' \
        'way["natural"~"^(water|wood|scrub|heath|grassland|bare_rock|scree|sand|shingle)$"]%s;' \
        'way["landuse"~"^(forest|residential|industrial|commercial|retail|farmland|meadow|orchard|vineyard|quarry|cemetery|allotments|grass|recreation_ground|village_green|construction|brownfield|landfill)$"]%s;' \
        'way["leisure"~"^(park|pitch|golf_course|garden)$"]%s;' \
        'way["amenity"="parking"]%s;' \
        'relation["natural"~"^(water|wood|scrub)$"]%s;' \
        'relation["landuse"~"^(forest|residential|industrial|commercial|retail|farmland|meadow|quarry)$"]%s;' \
        ");out geom;" % ((around,) * 9)
    data = overpass(q, recipe_name + "_corridor_v3")

    def to_strip(geometry, simplify=1.2):
        """A way's points in strip units, dropping it if it is entirely out of reach."""
        xy = np.array([metres(p["lat"], p["lon"]) for p in geometry])
        uv, dist = unroll(xy)
        if dist.min() > half_reach:
            return None
        out = [uv[0]]
        for p in uv[1:-1]:
            if math.hypot(p[0] - out[-1][0], p[1] - out[-1][1]) >= simplify:
                out.append(p)
        out.append(uv[-1])
        return [[round(float(p[0]), 2), round(float(p[1]), 2)] for p in out]

    roads, rivers, water, built, woods, farms = [], [], [], [], [], []
    cover = {"meadow": [], "orchard": [], "bare": [], "paved": []}
    lanes_seen = 0
    for el in data["elements"]:
        tags = el.get("tags", {})
        rings = []
        if el["type"] == "way":
            rings = [el["geometry"]]
        elif el["type"] == "relation":
            rings = [m["geometry"] for m in el.get("members", []) if m.get("role") in ("outer", "") and "geometry" in m]
        for geom in rings:
            if len(geom) < 2:
                continue
            if el["type"] == "way" and tags.get("tunnel", "no") not in ("no", "culvert") and ("highway" in tags or "railway" in tags):
                continue                                   # underground: not seen from the air
            # A bridge is drawn above whatever it crosses, with no junction.
            bridge = tags.get("bridge", "no") != "no"
            if el["type"] == "way" and tags.get("railway") == "rail":
                line_pts = to_strip(geom)
                if line_pts is not None:
                    roads.append({"type": "rail", "points": line_pts, **({"bridge": True} if bridge else {})})
            elif el["type"] == "way" and "highway" in tags:
                kind = ROAD_KIND.get(tags["highway"])
                if kind is None:
                    continue
                if tags["highway"] in ("motorway", "trunk"):
                    # A motorway is mapped as two carriageways side by side. Keep the one that runs
                    # our way; the map's highway is wide enough to stand for both.
                    line_pts = to_strip(geom)
                    if line_pts is None or line_pts[-1][1] > line_pts[0][1]:
                        continue
                    roads.append({"type": kind, "points": line_pts, **({"bridge": True} if bridge else {})})
                    continue
                line_pts = to_strip(geom)
                if line_pts is not None:
                    roads.append({"type": kind, "points": line_pts, **({"bridge": True} if bridge else {})})
            elif el["type"] == "way" and "waterway" in tags:
                line_pts = to_strip(geom)
                if line_pts is not None:
                    hw = {"river": 2.0, "canal": 0.5, "stream": 0.35}[tags["waterway"]]
                    rivers.append({"points": line_pts, "half_width": [hw] * len(line_pts)})
            else:
                use = tags.get("landuse", tags.get("natural", tags.get("leisure", tags.get("amenity", ""))))
                # Small shapes keep their corners: a car park thinned like a wood turns into a wedge.
                poly = to_strip(geom, 0.25 if use == "parking" else 2.0)
                if poly is None or len(poly) < 3:
                    continue
                if use == "water":
                    water.append(poly)
                elif use in ("meadow", "grass", "grassland", "heath", "park", "pitch", "golf_course", "garden", "cemetery",
                             "recreation_ground", "village_green", "allotments"):
                    cover["meadow"].append(poly)             # open grass that is mown or grazed
                elif use in ("vineyard",):
                    cover["orchard"].append(poly)
                elif use in ("quarry", "bare_rock", "scree", "sand", "shingle", "construction", "brownfield", "landfill"):
                    cover["bare"].append(poly)
                elif use == "parking":
                    cover["paved"].append(poly)
                elif use in ("forest", "wood", "scrub"):
                    woods.append(poly)
                elif use == "orchard":
                    cover["orchard"].append(poly)
                elif use == "farmland":
                    farms.append(poly)
                elif use in ("residential", "industrial", "commercial", "retail"):
                    built.append({"polygon": poly, "core": use != "residential"})

    layout = {
        "_comment": "Made by tools/osm_to_map.py from OpenStreetMap data. " + rc["credit"] + " x runs across the strip, y from y_top (start) down.",
        "width": rc["width"], "length": rc["length"], "y_top": rc["y_top"], "seed": 7,
        "source": rc["credit"],
        "sea": water, "rivers": rivers, "towns": [], "built": built, "roads": roads,
        "woods_areas": woods, "farm_areas": farms, "cover": cover,
    }
    # ---- real terrain: the height under every point of the strip, kept as slopes for shading
    from PIL import Image
    from scipy import ndimage
    gw, gh = int(rc["width"]), int(rc["length"])                 # one sample per unit
    gx = (np.arange(gw) + 0.5) - rc["width"] * 0.5
    gy = rc["y_top"] - (np.arange(gh) + 0.5)                     # row 0 at the start of the stage
    along = (rc["y_top"] + rc["lead_in"] - gy) * scale
    ax_x = np.interp(along, a_s, axis[:, 0])
    ax_y = np.interp(along, a_s, axis[:, 1])
    j = np.clip(np.searchsorted(a_s, along) - 1, 0, len(a_dir) - 1)
    nx, ny = a_dir[j, 1], -a_dir[j, 0]                           # to the right of the direction of flight
    mx = ax_x[:, None] + nx[:, None] * gx[None, :] * scale
    my = ax_y[:, None] + ny[:, None] * gx[None, :] * scale
    high = ndimage.gaussian_filter(heights(lat0 + my / ky, lon0 + mx / kx), 1.5)
    # Slope across the strip and along it (towards the start), as a rise per unit of distance.
    slope_x = np.gradient(high, axis=1) / scale
    slope_y = -np.gradient(high, axis=0) / scale                 # rows run away from the start; y runs towards it
    relief = np.stack([np.clip(0.5 + slope_x, 0.0, 1.0), np.clip(0.5 + slope_y, 0.0, 1.0),
                       (high - high.min()) / max(high.max() - high.min(), 1.0)], axis=-1)
    relief_path = os.path.join(ROOT, rc["layout"][:-5] + "_relief.png")
    Image.fromarray((relief[::-1] * 255.0 + 0.5).astype(np.uint8), "RGB").save(relief_path, optimize=True)   # far end on top
    layout["heights"] = {"lowest_m": round(float(high.min())), "highest_m": round(float(high.max())), "source": "SRTM, 1 arc second"}
    print("terrain: %d to %d m above sea level" % (high.min(), high.max()))

    path_out = os.path.join(ROOT, rc["layout"])
    with open(path_out, "w", encoding="utf-8", newline="\n") as f:
        json.dump(layout, f, separators=(",", ":"))
        f.write("\n")
    cover_note = ", ".join("%d %s" % (len(v), k) for k, v in cover.items())
    print("ground kinds:", cover_note)
    print("wrote", os.path.normpath(path_out), "-", len(roads), "roads,", len(rivers), "waterways,", len(water), "lakes,",
          len(built), "built-up areas,", len(woods), "woods,", len(farms), "fields")
    make_map.bake(path_out)

    # ---- real colour: what the satellite saw, relative to the average for that kind of ground
    # (woods, fields, open grass, built-up). The game multiplies its own colours by this, so a pale
    # field is pale and a dark wood dark, while each stage's palette stays what it was tuned to be.
    Image.MAX_IMAGE_PIXELS = None
    seen, tiles = satellite(lat0 + my / ky, lon0 + mx / kx)
    masks = np.asarray(Image.open(path_out[:-5] + "_ground.png"), dtype=np.float32)[::-1] / 255.0     # start of the stage first
    masks = masks.reshape(gh, 4, gw, 4, 4).mean(axis=(1, 3))
    kinds_of_ground = [masks[..., 0] > 0.5, (masks[..., 1] > 0.5) & (masks[..., 0] <= 0.5), masks[..., 2] > 0.25]
    kinds_of_ground.append(~(kinds_of_ground[0] | kinds_of_ground[1] | kinds_of_ground[2]))
    ratio = np.ones_like(seen)
    for kind_mask in kinds_of_ground:
        if kind_mask.sum() > 50:
            ratio[kind_mask] = seen[kind_mask] / np.maximum(seen[kind_mask].mean(axis=0), 0.02)
    ratio[masks[..., 3] > 0.5] = 1.0                    # water keeps its own look
    # Roads and roofs are bright in the photograph and would leave pale fringes on the ground beside
    # them. Those pixels are thrown away and filled in from the open ground around them.
    road_img = np.asarray(Image.open(path_out[:-5] + "_roads.png"), dtype=np.float32)[::-1] / 255.0
    road_gap = (road_img[..., 0] ** 2 * 16.0 - road_img[..., 1] * 8.0).reshape(gh, 4, gw, 4).min(axis=(1, 3))
    usable = ((road_gap > 2.0) & (masks[..., 2] < 0.25)).astype(np.float32)
    spread = ndimage.gaussian_filter(usable, 2.5)
    filled = np.stack([ndimage.gaussian_filter(ratio[..., c] * usable, 2.5) / np.maximum(spread, 1e-3) for c in range(3)], axis=-1)
    ratio = np.where((usable > 0.5)[..., None], ratio, np.where((spread > 0.02)[..., None], filled, 1.0))
    ratio = ndimage.gaussian_filter(ratio, [0.6, 0.6, 0.0])
    Image.fromarray((np.clip(ratio[::-1] * 0.5, 0.0, 1.0) * 255.0 + 0.5).astype(np.uint8), "RGB").save(path_out[:-5] + "_colour.png", optimize=True)
    print("satellite colour: %d tiles of Sentinel-2 cloudless 2016" % tiles)

    # ---- real buildings: every mapped footprint in reach, fitted to the game's map
    from PIL import ImageDraw
    bq = '[out:json][timeout:300];(way["building"]%s;relation["building"]%s;);out geom;' % (around, around)
    bdata = overpass(bq, recipe_name + "_buildings_v1")
    PX = 4
    ground_img = np.asarray(Image.open(path_out[:-5] + "_ground.png"), dtype=np.float32)[::-1] / 255.0
    gap_img = road_img[..., 0] ** 2 * 16.0 - road_img[..., 1] * 8.0          # distance to the edge of the nearest road, in units
    ih, iw = gap_img.shape

    def at(img, x, y):
        col = int(np.clip((x + rc["width"] * 0.5) * PX, 0, iw - 1))
        row = int(np.clip((rc["y_top"] - y) * PX, 0, ih - 1))
        return img[row, col]

    rings = []
    for el in bdata["elements"]:
        tags = el.get("tags", {})
        if el["type"] == "way":
            geoms = [el["geometry"]]
        else:
            geoms = [m["geometry"] for m in el.get("members", []) if m.get("role") in ("outer", "") and "geometry" in m]
        for geom in geoms:
            if len(geom) >= 4:
                rings.append((tags, np.array([metres(p["lat"], p["lon"]) for p in geom[:-1]])))
    # Unroll all the corners together, in batches (the sum is too large for one go).
    every = np.concatenate([r[1] for r in rings]) if rings else np.zeros((0, 2))
    flat, far = [], []
    for i in range(0, len(every), 4000):
        uv, dist = unroll(every[i:i + 4000])
        flat.append(uv)
        far.append(dist)
    flat = np.concatenate(flat) if flat else every
    far = np.concatenate(far) if far else np.zeros(0)
    rng = np.random.default_rng(11)
    out_b, n0, dropped_road, moved = [], 0, 0, 0
    half_w = rc["width"] * 0.5
    for tags, ring in rings:
        pts = flat[n0:n0 + len(ring)]
        reach = far[n0:n0 + len(ring)].min()
        n0 += len(ring)
        if reach > half_reach or len(pts) < 3:
            continue
        # Thin out corners closer together than a quarter of a unit.
        keep = [pts[0]]
        for p in pts[1:]:
            if math.hypot(p[0] - keep[-1][0], p[1] - keep[-1][1]) >= 0.25:
                keep.append(p)
        if len(keep) > 3 and math.hypot(keep[0][0] - keep[-1][0], keep[0][1] - keep[-1][1]) < 0.25:
            keep.pop()
        pts = np.array(keep)
        if len(pts) < 3:
            continue
        nxt = np.roll(pts, -1, axis=0)
        signed = 0.5 * float(np.sum(pts[:, 0] * nxt[:, 1] - nxt[:, 0] * pts[:, 1]))
        area = abs(signed)
        if area < 0.55:                                    # sheds and kiosks (under about 27 square metres)
            continue
        if signed < 0.0:
            pts = pts[::-1]
        centre = pts.mean(axis=0)
        if abs(centre[0]) > half_w + 14.0 or centre[1] > rc["y_top"] + 20.0 or centre[1] < rc["y_top"] - rc["length"] - 20.0:
            continue
        # Houses are drawn larger than life so they are not specks; big sheds and halls keep their size.
        grow = float(np.interp(math.log(area), [math.log(3.0), math.log(60.0)], [1.4, 1.0]))
        pts = centre + (pts - centre) * grow
        # The box that fits it most tightly: its long direction is the roof's ridge.
        best = None
        for a, b in zip(pts, np.roll(pts, -1, axis=0)):
            e = b - a
            ln = math.hypot(e[0], e[1])
            if ln < 1e-6:
                continue
            e = e / ln
            u = pts @ e
            v = pts @ np.array([-e[1], e[0]])
            size = (u.max() - u.min(), v.max() - v.min())
            if best is None or size[0] * size[1] < best[0]:
                mid = e * (u.max() + u.min()) * 0.5 + np.array([-e[1], e[0]]) * (v.max() + v.min()) * 0.5
                best = (size[0] * size[1], e if size[0] >= size[1] else np.array([-e[1], e[0]]), min(size) * 0.5, mid)
        if best is None:
            continue
        _, ridge, half_short, mid = best
        if half_short < 0.3:                               # a wall or a canopy, not a building
            continue
        # The game's roads are wider than the real ones, so a house beside a road is moved off it.
        # One still on a road after that, or standing in water, is left out.
        room = min(half_short, 1.6) + 0.15
        cx, cy = float(mid[0]), float(mid[1])
        inside = abs(cx) < half_w and rc["y_top"] - rc["length"] < cy < rc["y_top"]
        if inside:
            gap = at(gap_img, cx, cy)
            if gap < room:
                gx_ = at(gap_img, cx + 0.5, cy) - at(gap_img, cx - 0.5, cy)
                gy_ = at(gap_img, cx, cy + 0.5) - at(gap_img, cx, cy - 0.5)
                gl = math.hypot(gx_, gy_)
                if gl > 1e-4:
                    push = min(room - gap + 0.1, 3.0)
                    shift = np.array([gx_ / gl * push, gy_ / gl * push])
                    pts = pts + shift
                    mid = mid + shift
                    cx, cy = float(mid[0]), float(mid[1])
                    moved += 1
                if at(gap_img, cx, cy) < room * 0.7:
                    dropped_road += 1
                    continue
            if at(ground_img[..., 3], cx, cy) > 0.45:
                continue
        kind_tag = tags.get("building", "yes")
        flat_roof = area * grow * grow > 14.0 or kind_tag in ("industrial", "warehouse", "retail", "commercial", "supermarket", "hangar",
                "apartments", "office", "school", "hospital", "roof", "garages", "service", "kindergarten", "sports_hall")
        try:
            levels = float(str(tags.get("building:levels", "")).split(";")[0])
        except ValueError:
            levels = 0.0
        if levels > 0.0:
            metres_high = 3.0 * levels + (0.0 if flat_roof else 1.0)
        elif kind_tag == "apartments":
            metres_high = rng.uniform(11.0, 16.0)
        elif kind_tag in ("church", "chapel", "cathedral"):
            metres_high = 14.0
        elif flat_roof:
            metres_high = rng.uniform(6.5, 10.5)
        else:
            metres_high = rng.uniform(5.5, 8.0)
        high = min(metres_high, 40.0) / scale * 1.35
        angle = math.atan2(float(ridge[1]), float(ridge[0]))
        out_b.append([1 if flat_roof else 0, round(high, 2), round(angle, 3), round(cx, 2), round(cy, 2), round(float(half_short), 2)]
                     + [round(float(v), 2) for p in pts for v in p])
    out_b.sort(key=lambda bld: -bld[4])                    # in the order they are flown over
    with open(path_out[:-5] + "_buildings.json", "w", encoding="utf-8", newline="\n") as f:
        json.dump({"_comment": "Building footprints from OpenStreetMap, fitted to this map by tools/osm_to_map.py. " + rc["credit"]
                   + " Each: flat roof (1) or pitched (0), height, ridge angle, centre x, centre y, half the short side, then the corners x, y in order.",
                   "buildings": out_b}, f, separators=(",", ":"))
        f.write("\n")
    # Where the roofs are, a little enlarged, so the game can keep trees off them.
    roofs = Image.new("L", (iw, ih), 0)
    draw = ImageDraw.Draw(roofs)
    for bld in out_b:
        c = bld[6:]
        draw.polygon([((c[i] + rc["width"] * 0.5) * PX, (rc["y_top"] - c[i + 1]) * PX) for i in range(0, len(c), 2)], fill=255, outline=255)
    roofs = ndimage.maximum_filter(np.asarray(roofs), 5)
    Image.fromarray(np.ascontiguousarray(roofs[::-1]), "L").save(path_out[:-5] + "_roofs.png", optimize=True)
    print("buildings: %d kept of %d mapped (%d moved off a road, %d left out for standing on one)" % (len(out_b), len(rings), moved, dropped_road))


if __name__ == "__main__":
    if len(sys.argv) != 2 or sys.argv[1] not in RECIPES:
        print(__doc__)
        print("Recipes:", ", ".join(RECIPES))
    else:
        main(sys.argv[1])
