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
        'way["natural"~"^(water|wood)$"]%s;' \
        'way["landuse"~"^(forest|residential|industrial|commercial|retail|farmland|meadow|orchard)$"]%s;' \
        'relation["natural"~"^(water|wood)$"]%s;' \
        'relation["landuse"~"^(forest|residential|industrial|commercial|retail|farmland|meadow)$"]%s;' \
        ");out geom;" % ((around,) * 7)
    data = overpass(q, recipe_name + "_corridor_v2")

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
                poly = to_strip(geom, 2.0)
                if poly is None or len(poly) < 3:
                    continue
                use = tags.get("landuse", tags.get("natural", ""))
                if use == "water":
                    water.append(poly)
                elif use in ("forest", "wood"):
                    woods.append(poly)
                elif use in ("farmland", "orchard"):       # meadows stay as open grass
                    farms.append(poly)
                elif use in ("residential", "industrial", "commercial", "retail"):
                    built.append({"polygon": poly, "core": use != "residential"})

    layout = {
        "_comment": "Made by tools/osm_to_map.py from OpenStreetMap data. " + rc["credit"] + " x runs across the strip, y from y_top (start) down.",
        "width": rc["width"], "length": rc["length"], "y_top": rc["y_top"], "seed": 7,
        "source": rc["credit"],
        "sea": water, "rivers": rivers, "towns": [], "built": built, "roads": roads,
        "woods_areas": woods, "farm_areas": farms,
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
    print("wrote", os.path.normpath(path_out), "-", len(roads), "roads,", len(rivers), "waterways,", len(water), "lakes,",
          len(built), "built-up areas,", len(woods), "woods,", len(farms), "fields")
    make_map.bake(path_out)


if __name__ == "__main__":
    if len(sys.argv) != 2 or sys.argv[1] not in RECIPES:
        print(__doc__)
        print("Recipes:", ", ".join(RECIPES))
    else:
        main(sys.argv[1])
