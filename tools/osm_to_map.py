"""Makes a stage map from a real place, using OpenStreetMap data.

A stage is a long straight strip, but a real road corridor bends. This tool follows a named
motorway for the length of the stage (or a route given as a list of places, for example along a
river through a city), smooths that path into the strip's centre line, and
"unrolls" everything within reach of it: distance along the line becomes distance flown, distance
to the left or right of it becomes position across the strip. Roads, rivers, lakes, built-up
areas, woods and fields come out as the layout file that tools/make_map.py bakes.

Usage:
  python tools/osm_to_map.py frontier1
  python tools/osm_to_map.py bloom1 --growth [level]    only place the alien growth again (optionally at another level, 0..1)
  python tools/osm_to_map.py pyre1 --hills              only make the map's real hills again (from its relief image)
  python tools/osm_to_map.py all --hills                the same for every map that has a relief image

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
    # Bloom follows the Sava (Slovenia) from its source lake to the capital, a stretch per stage,
    # with more of the growth on each. Stage 1: Lake Bohinj, Bohinjska Bistrica and the gorge below.
    "bloom1": {
        "layout": "data/levels/bloom/level_01_map.json",
        "waypoints": [[46.2800, 13.8360], [46.2785, 13.8860], [46.2745, 13.9550], [46.2930, 14.0200], [46.3150, 14.0600], [46.3450, 14.0650]],
        "smooth": 41, "pieces": True,
        "metres_per_unit": 7.0, "width": 144.0, "length": 2600.0, "y_top": 160.0, "lead_in": 420.0,
        "river_width": 2.4,
        # The alien growth on this stretch: how far it has got (0..1) and the dice it is placed with.
        "growth": {"level": 0.12, "seed": 6},
        "credit": "Map data (c) OpenStreetMap contributors (ODbL): Lake Bohinj and the Sava Bohinjka valley, Slovenia.",
    },
    # Bloom stage 2: out of the gorge at Bohinjska Bela, over Lake Bled with its island and castle,
    # Lesce and Radovljica, and on down the Sava. The growth has reached the towns.
    "bloom2": {
        "layout": "data/levels/bloom/level_02_map.json",
        "waypoints": [[46.3350, 14.0630], [46.3480, 14.0680], [46.3634, 14.0800], [46.3642, 14.0905], [46.3680, 14.1060], [46.3600, 14.1580],
                      [46.3420, 14.1720], [46.3330, 14.1820], [46.3100, 14.2100], [46.2920, 14.2550]],
        "smooth": 31, "pieces": True,
        "metres_per_unit": 7.0, "width": 144.0, "length": 3200.0, "y_top": 160.0, "lead_in": 420.0,
        "river_width": 3.0,
        "growth": {"level": 0.3, "seed": 7, "towns": 0.6},     # "towns": the share of sites that must be on built-up land
        # Found by name; "at" (lat, lon) is where to put one that the map does not name that way.
        "landmarks": [
            {"kind": "island_church", "name": "Cerkev Marijinega vnebovzetja", "also": ["Cerkev Marijinega Vnebovzetja", "Cerkev Matere Bo\u017eje na jezeru"], "at": [46.36226, 14.09030], "clear": 3},
            {"kind": "hill_castle", "name": "Blejski grad", "also": ["Grad Bled", "Bled Castle"], "at": [46.36975, 14.10060], "clear": 6},
        ],
        "credit": "Map data (c) OpenStreetMap contributors (ODbL): Lake Bled, Radovljica and the Sava valley, Slovenia.",
    },
    # Bloom stage 3: Podnart, Kranj on its rock between two rivers, the reservoirs at Trboje and
    # Zbilje, Medvode and on towards Tacen. The spore storm; the growth has about half the land.
    "bloom3": {
        "layout": "data/levels/bloom/level_03_map.json",
        "waypoints": [[46.3000, 14.2400], [46.2920, 14.2550], [46.2680, 14.3000], [46.2500, 14.3350], [46.2355, 14.3570], [46.2150, 14.3650],
                      [46.1850, 14.3900], [46.1620, 14.4120], [46.1410, 14.4120], [46.1250, 14.4400], [46.1170, 14.4620]],
        "smooth": 31, "pieces": True,
        "metres_per_unit": 7.0, "width": 144.0, "length": 4000.0, "y_top": 160.0, "lead_in": 420.0,
        "river_width": 4.0,
        "growth": {"level": 0.5, "seed": 8, "towns": 0.3},
        "landmarks": [
            # (Placed by hand: another church of the same name stands further down the valley and was found instead.)
            {"kind": "town_church", "name": "Kranj parish church", "at": [46.2383, 14.3556], "clear": 3},
        ],
        "credit": "Map data (c) OpenStreetMap contributors (ODbL): the Sava valley from Podnart through Kranj to Medvode, Slovenia.",
    },
    # Bloom stage 5: from Medvode past Tacen and Sentvid into Ljubljana, over the castle, and out
    # east along the Ljubljanica and the Sava. The world is lost: the growth has nearly everything.
    "bloom5": {
        "layout": "data/levels/bloom/level_05_map.json",
        "waypoints": [[46.1410, 14.4120], [46.1250, 14.4400], [46.1170, 14.4620], [46.0970, 14.4650], [46.0720, 14.4850], [46.0560, 14.4980],
                      [46.0489, 14.5085], [46.0520, 14.5450], [46.0500, 14.5750], [46.0620, 14.6150], [46.0850, 14.6500], [46.0930, 14.6800],
                      [46.0950, 14.7300]],
        "smooth": 31, "pieces": True,
        "metres_per_unit": 7.0, "width": 144.0, "length": 4000.0, "y_top": 160.0, "lead_in": 420.0,
        "river_width": 4.0,
        "growth": {"level": 0.85, "seed": 10, "towns": 0.2},
        "landmarks": [
            {"kind": "hill_castle", "name": "Ljubljanski grad", "also": ["Ljubljana Castle"], "at": [46.0489, 14.5085], "clear": 7},
            {"kind": "cathedral_dome", "name": "Stolnica svetega Nikolaja", "also": ["Stolnica sv. Nikolaja", "Ljubljanska stolnica"], "at": [46.0507, 14.5078], "clear": 0},
        ],
        "credit": "Map data (c) OpenStreetMap contributors (ODbL): the Sava valley from Medvode, Ljubljana, and the Sava east of it, Slovenia.",
    },
    # Pyre follows the Aude (France) from its upper gorges down to the walled city of Carcassonne,
    # a stretch per stage, with more rifts, lava and fire on each.
    # Stage 1: the gorges from Usson past Axat to Quillan. A green world, and the first rifts.
    "pyre1": {
        "layout": "data/levels/pyre/level_01_map.json",
        "waypoints": [[42.7450, 2.1050], [42.7750, 2.1800], [42.8050, 2.2350], [42.8320, 2.2120], [42.8750, 2.1820], [42.9000, 2.1950]],
        "smooth": 31, "pieces": True,
        "metres_per_unit": 7.0, "width": 144.0, "length": 2600.0, "y_top": 160.0, "lead_in": 420.0,
        "river_width": 2.4,
        "growth": {"kind": "fire", "level": 0.12, "seed": 11},
        "credit": "Map data (c) OpenStreetMap contributors (ODbL): the upper Aude valley, France.",
    },
    # Stage 2: Quillan, Esperaza, Couiza, Alet-les-Bains and Limoux. Forests burn; the river runs with lava.
    "pyre2": {
        "layout": "data/levels/pyre/level_02_map.json",
        "waypoints": [[42.8530, 2.1970], [42.8750, 2.1820], [42.9180, 2.2050], [42.9330, 2.2180], [42.9420, 2.2530], [42.9960, 2.2560],
                      [43.0550, 2.2180], [43.0850, 2.2500], [43.1130, 2.2920]],
        "smooth": 31, "pieces": True,
        "metres_per_unit": 7.0, "width": 144.0, "length": 3800.0, "y_top": 160.0, "lead_in": 420.0,
        "river_width": 3.0,
        "growth": {"kind": "fire", "level": 0.45, "seed": 12},
        "credit": "Map data (c) OpenStreetMap contributors (ODbL): the Aude valley from Quillan to Limoux, France.",
    },
    # Stage 3: below Limoux to Carcassonne, whose walled city is the Iron Citadel, and on east.
    "pyre3": {
        "layout": "data/levels/pyre/level_03_map.json",
        "waypoints": [[43.0850, 2.2550], [43.1130, 2.2920], [43.1470, 2.2900], [43.2065, 2.3640], [43.2100, 2.4420], [43.2030, 2.5400],
                      [43.2260, 2.6250]],
        "smooth": 31, "pieces": True, "px": 3,
        "metres_per_unit": 7.0, "width": 144.0, "length": 4600.0, "y_top": 160.0, "lead_in": 420.0,
        "river_width": 3.5,
        "growth": {"kind": "fire", "level": 0.6, "seed": 13},
        # The walled city, placed by hand: its middle, a point towards its northern end, and its size.
        "landmarks": [
            {"kind": "walled_city", "name": "La Cite de Carcassonne (placed by hand)", "at": [43.2062, 2.3643], "toward": [43.2085, 2.3652], "size_m": [520.0, 260.0], "clear": 0},
        ],
        "credit": "Map data (c) OpenStreetMap contributors (ODbL): the Aude valley from Limoux to Carcassonne and beyond, France.",
    },
    # Stage 5 of Frontier: London from the east, up the Thames. The route is laid out by hand
    # (lat, lon): across the Greenwich Peninsula and the Isle of Dogs, which the river loops round,
    # then along the river itself from Limehouse to Hammersmith.
    "frontier5": {
        "layout": "data/levels/frontier/level_05_map.json",
        "waypoints": [[51.5035, 0.0120], [51.5032, 0.0032], [51.5049, -0.0195], [51.5068, -0.0370], [51.5035, -0.0570],
                      [51.5055, -0.0754], [51.5079, -0.0877], [51.5096, -0.1044], [51.5086, -0.1168], [51.5008, -0.1218],
                      [51.4945, -0.1235], [51.4875, -0.1265], [51.4845, -0.1445], [51.4823, -0.1667], [51.4810, -0.1725],
                      [51.4650, -0.1880], [51.4668, -0.2130], [51.4882, -0.2302], [51.4870, -0.2470], [51.4728, -0.2535],
                      [51.4731, -0.2694], [51.4870, -0.2876], [51.4622, -0.3170]],
        # The stage starts this far before the first place, straight back along the first leg (over
        # the Royal Docks), so that the boss arrives as Westminster comes into view.
        "lead_m": 3000.0,
        "smooth": 25,
        "metres_per_unit": 6.0, "width": 144.0, "length": 4600.0, "y_top": 160.0, "lead_in": 420.0,
        "river_width": 20.0,
        "pieces": True, "px": 3, "default_built": 1.0,                # a city: land with nothing else mapped on it is built up, not grass                 # half the width given to the centre line of a river, where its banks are not mapped as an area
        "house_grow": 1.15, "height_scale": 1.2, "tall_from": 9.0, "tall_squeeze": 0.3, "height_cap": 24.0,
        "satellite": False, "relief": False,
        # Famous places, found by their name on the map and replaced by the game's own models.
        # "clear" is how far round the middle (in units; -1 = its own size) mapped buildings are left out.
        "landmarks": [
            {"kind": "dome_arena", "name": "The O2", "clear": -1},
            {"kind": "tower_pyramid", "name": "One Canada Square", "clear": 6},
            {"kind": "castle_keep", "name": "White Tower", "clear": 4},
            {"kind": "tower_bridge", "name": "Tower Bridge", "clear": 8},
            {"kind": "glass_spire", "name": "The Shard", "clear": 7},
            {"kind": "cathedral_dome", "name": "St Paul's Cathedral", "also": ["St. Paul's Cathedral", "St Paul\u2019s Cathedral"], "clear": 0},
            {"kind": "big_wheel", "name": "London Eye", "clear": 0},
            {"kind": "clock_tower", "name": "Elizabeth Tower", "clear": 0},
            {"kind": "power_station", "name": "Battersea Power Station", "clear": -1},
        ],
        "credit": "Map data (c) OpenStreetMap contributors (ODbL): the Thames through London, from the Greenwich Peninsula to Hammersmith.",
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
    for attempt in range(3):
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


def stitch(pieces):
    """Joins the pieces of an outline end to end. A large lake or wood is mapped as several lines
    that together make its shore; filled one by one they would each be cut off straight across."""
    left = [list(p) for p in pieces if len(p) >= 2]
    rings = []
    while left:
        ring = left.pop(0)
        grew = True
        while grew and (ring[0]["lat"], ring[0]["lon"]) != (ring[-1]["lat"], ring[-1]["lon"]):
            grew = False
            for i, other in enumerate(left):
                ends = ((other[0]["lat"], other[0]["lon"]), (other[-1]["lat"], other[-1]["lon"]))
                tail = (ring[-1]["lat"], ring[-1]["lon"])
                head = (ring[0]["lat"], ring[0]["lon"])
                if ends[0] == tail:
                    ring = ring + other[1:]
                elif ends[1] == tail:
                    ring = ring + other[::-1][1:]
                elif ends[1] == head:
                    ring = other[:-1] + ring
                elif ends[0] == head:
                    ring = other[::-1][:-1] + ring
                else:
                    continue
                left.pop(i)
                grew = True
                break
        rings.append(ring)
    return rings


def grow_on_map(rc, path_out, ground_img, gap_img, PX):
    """Places the alien growth on a finished map: sites (lobed patches of tissue) and the tendrils
    each sends out. Tendrils wander, keep out of water and creep along any road they come near.
    `level` (0..1) sets how many sites there are, how big, and how far the tendrils reach.
    With "kind": "fire" the same is done for a burning world: the sites are rifts (long cracks in
    the ground, full of lava) and the tendrils are lava flows, which run downhill by the map's
    real slopes instead of following roads. The files have the same layout either way.
    Writes <map>_growth.json (for the 3D tendrils and pods) and <map>_growth.png:
      red   = sites, as a distance to the edge (0.5 = edge, 1/32 per unit, more is further in)
      green = tendrils, likewise (0.5 = edge, 1/8 per unit)
      blue  = how sick the land round the growth is (0..1)"""
    from PIL import Image, ImageDraw
    from scipy import ndimage
    spec = rc.get("growth")
    growth_base = path_out[:-5] + "_growth"
    if not spec:
        for ext in (".json", ".png"):
            if os.path.exists(growth_base + ext):
                os.remove(growth_base + ext)
        return
    level = float(spec["level"])
    fire = spec.get("kind", "growth") == "fire"
    rng = np.random.default_rng(int(spec.get("seed", 1)))
    # The real slope of the ground (for lava): rise per unit across and along, one sample a unit.
    slope = None
    if fire and os.path.exists(path_out[:-5] + "_relief.png"):
        slope = np.asarray(Image.open(path_out[:-5] + "_relief.png"), dtype=np.float32)[::-1, :, :2] / 255.0 - 0.5
    ih, iw = gap_img.shape
    half_w = rc["width"] * 0.5
    y_far = rc["y_top"] - rc["length"]

    def at(img, x, y):
        col = int(np.clip((x + half_w) * PX, 0, iw - 1))
        row = int(np.clip((rc["y_top"] - y) * PX, 0, ih - 1))
        return float(img[row, col])

    water = ground_img[..., 3]
    sites = []
    wanted = int(rc["length"] / 1000.0 * (3.0 + 25.0 * level))
    for attempt in range(8000):
        if len(sites) >= wanted:
            break
        x = rng.uniform(-half_w + 6.0, half_w - 6.0)
        y = rng.uniform(y_far + 40.0, rc["y_top"] - 150.0)
        if at(water, x, y) > 0.42:
            continue
        if rng.random() < float(spec.get("towns", 0.0)) and at(ground_img[..., 2], x, y) < 0.25:
            continue
        r = rng.uniform(6.0, 10.0) + 60.0 * level * rng.uniform(0.5, 1.2)
        if level < 0.4 and any(math.hypot(x - q[0], y - q[1]) < (r + q[2]) * 1.3 for q in sites):
            continue                                       # early on the sites stand apart
        if fire:
            # A rift: a long crack, a string of overlapping rounds along a line that wanders.
            turn = rng.uniform(0.0, math.pi)
            wide = 1.6 + r * 0.16
            lobes = []
            for sign in (-1.0, 1.0):
                cx, cy, ca = x, y, turn + (0.0 if sign > 0.0 else math.pi)
                for k in range(int(r * 1.3 / max(wide * 0.8, 0.5))):
                    ca += rng.normal(0.0, 0.16)
                    cx += math.cos(ca) * wide * 0.8
                    cy += math.sin(ca) * wide * 0.8
                    taper = 1.0 - k / max(r * 1.3 / (wide * 0.8), 1.0)
                    lobes.append((cx, cy, wide * (0.45 + 0.65 * taper) * rng.uniform(0.8, 1.2)))
            lobes.append((x, y, wide * 1.15))
        else:
            lobes = [(x, y, r * 0.7)] + [(x + rng.normal(0.0, r * 0.35), y + rng.normal(0.0, r * 0.35), r * rng.uniform(0.45, 0.75))
                                         for _ in range(int(rng.integers(3, 6)))]
        sites.append((x, y, r, lobes))

    tendrils = []

    def creep(x, y, ang, length, w0, depth):
        pts = [(x, y, w0)]
        gone, blocked = 0.0, 0
        while gone < length and blocked < 6:
            ang += rng.normal(0.0, 0.22)
            if fire and slope is not None and abs(x) < half_w and y_far < y < rc["y_top"]:
                # Lava runs downhill.
                col_ = int(np.clip(x + half_w, 0, slope.shape[1] - 1))
                row_ = int(np.clip(rc["y_top"] - y, 0, slope.shape[0] - 1))
                sx, sy = float(slope[row_, col_, 0]), float(slope[row_, col_, 1])
                steep = math.hypot(sx, sy)
                if steep > 0.006:
                    want = math.atan2(-sy, -sx)
                    ang += math.atan2(math.sin(want - ang), math.cos(want - ang)) * min(0.25 + steep * 6.0, 0.7)
            elif abs(x) < half_w and y_far < y < rc["y_top"]:
                gap = at(gap_img, x, y)
                if gap < 9.0:
                    gx = at(gap_img, x + 0.5, y) - at(gap_img, x - 0.5, y)
                    gy = at(gap_img, x, y + 0.5) - at(gap_img, x, y - 0.5)
                    gl = math.hypot(gx, gy)
                    if gl > 1e-4:
                        nx, ny = gx / gl, gy / gl                      # away from the road
                        tx, ty = -ny, nx                                # along it, the way we are already heading
                        if tx * math.cos(ang) + ty * math.sin(ang) < 0.0:
                            tx, ty = -tx, -ty
                        pull = min(max(gap - 0.3, 0.0) / 6.0, 0.6)
                        want = math.atan2(ty - ny * pull, tx - nx * pull)
                        ang += (math.atan2(math.sin(want - ang), math.cos(want - ang))) * 0.35
            nx_, ny_ = x + math.cos(ang) * 2.0, y + math.sin(ang) * 2.0
            if abs(nx_) > half_w + 10.0:
                break
            if fire and at(water, nx_, ny_) > 0.47:
                # Lava that reaches water runs into it and stops there.
                pts.append((nx_, ny_, max(w0 * 0.4, 0.3)))
                break
            if at(water, nx_, ny_) > 0.47 and abs(nx_) < half_w and y_far < ny_ < rc["y_top"]:
                ang += float(rng.choice([-1.0, 1.0])) * 0.9
                blocked += 1
                continue
            x, y = nx_, ny_
            gone += 2.0
            w = w0 * max(1.0 - gone / length, 0.0) * 0.9 + 0.12
            pts.append((x, y, w))
            # (Where the growth has nearly everything, tendrils branch once, not twice: the land is
            # already crowded and a second generation only costs frame rate.)
            if depth < (1 if level > 0.7 else 2) and gone < length * 0.75 and rng.random() < 0.035 * (1.0 + 2.0 * level):
                creep(x, y, ang + float(rng.choice([-1.0, 1.0])) * rng.uniform(0.5, 1.1), (length - gone) * rng.uniform(0.4, 0.7), w * 0.7, depth + 1)
        if len(pts) >= 3:
            tendrils.append(pts)

    for x, y, r, lobes in sites:
        if fire:
            # A few flows from each rift, starting somewhere along it, wider and longer than a tendril.
            for k in range(1 + int(3.0 * level) + int(rng.integers(0, 2))):
                lx, ly, lr = lobes[int(rng.integers(0, len(lobes)))]
                creep(lx, ly, rng.uniform(0.0, math.tau), r * (3.0 + 7.0 * level) * rng.uniform(0.7, 1.4), (1.0 + 1.5 * level) * rng.uniform(0.8, 1.25), 1)
            continue
        n = 3 + int(6.0 * level) + int(rng.integers(0, 3))
        turn = rng.uniform(0.0, math.tau)
        for k in range(n):
            a = turn + math.tau * k / n + rng.normal(0.0, 0.3)
            creep(x + math.cos(a) * r * 0.55, y + math.sin(a) * r * 0.55, a, r * (1.6 + 4.0 * level) * rng.uniform(0.6, 1.4) + r * 0.45,
                  (0.55 + 1.3 * level) * rng.uniform(0.8, 1.2) + r * 0.02, 0)

    def px(x, y):
        return ((x + half_w) * PX, (rc["y_top"] - y) * PX)

    site_mask = Image.new("L", (iw, ih), 0)
    draw = ImageDraw.Draw(site_mask)
    for x, y, r, lobes in sites:
        for lx, ly, lr in lobes:
            cx, cy = px(lx, ly)
            draw.ellipse([cx - lr * PX, cy - lr * PX, cx + lr * PX, cy + lr * PX], fill=255)
    site_in = ndimage.gaussian_filter(np.asarray(site_mask, dtype=np.float32) / 255.0, (0.5 if fire else 1.2) * PX) > 0.5      # lobes melt into each other
    vine_mask = Image.new("L", (iw, ih), 0)
    draw = ImageDraw.Draw(vine_mask)
    for pts in tendrils:
        for (x0, y0, w0), (x1, y1, w1) in zip(pts[:-1], pts[1:]):
            draw.line([px(x0, y0), px(x1, y1)], fill=255, width=max(1, int(round((w0 + w1) * PX))))
            cx, cy = px(x1, y1)
            draw.ellipse([cx - w1 * PX, cy - w1 * PX, cx + w1 * PX, cy + w1 * PX], fill=255)
    vine_in = np.asarray(vine_mask) > 127

    def signed(mask):
        if not mask.any():
            return np.full(mask.shape, -64.0, dtype=np.float32)
        return ((ndimage.distance_transform_edt(mask) - ndimage.distance_transform_edt(~mask)) / PX).astype(np.float32)

    # (Fire scorches further than the growth sickens.)
    sick = np.clip(ndimage.gaussian_filter((site_in | vine_in).astype(np.float32), (9.0 if fire else 5.0) * PX) * (3.0 if fire else 2.2), 0.0, 1.0)
    out = np.stack([np.clip(0.5 + signed(site_in) / 32.0, 0.0, 1.0), np.clip(0.5 + signed(vine_in) / 8.0, 0.0, 1.0), sick, np.ones_like(sick)], axis=-1)
    Image.fromarray((out[::-1] * 255.0 + 0.5).astype(np.uint8), "RGBA").save(growth_base + ".png", optimize=True)
    with open(growth_base + ".json", "w", encoding="utf-8", newline="\n") as f:
        json.dump({"_comment": "The alien growth on this map, made by tools/osm_to_map.py. Sites: x, y, radius. Tendrils: x, y, half width, repeated along each.",
                   "kind": "fire" if fire else "growth", "level": level, "sites": [[round(x, 2), round(y, 2), round(r, 2)] for x, y, r, _ in sites],
                   "tendrils": [[round(float(v), 2) for pt in pts for v in pt] for pts in tendrils]}, f, separators=(",", ":"))
        f.write("\n")
    print("growth: %d sites, %d tendrils, %.0f%% of the land" % (len(sites), len(tendrils), 100.0 * (site_in | vine_in).mean()))


def main(recipe_name):
    rc = RECIPES[recipe_name]
    lat0, lon0 = rc["waypoints"][0] if "waypoints" in rc else rc["start"]
    kx = 111320.0 * math.cos(math.radians(lat0))
    ky = 110540.0

    def metres(lat, lon):
        return ((lon - lon0) * kx, (lat - lat0) * ky)

    if "waypoints" in rc:
        # ---- a route laid out by hand
        way = np.array([metres(p[0], p[1]) for p in rc["waypoints"]])
        first = (way[1] - way[0]) / np.linalg.norm(way[1] - way[0])
        if rc.get("lead_m", 0.0) > 0.0:
            way = np.concatenate([[way[0] - first * rc["lead_m"]], way])
        path = np.concatenate([[way[0] - first * rc["lead_in"] * rc["metres_per_unit"]], way])
    else:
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
    win = int(rc.get("smooth", 81))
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
    def corridor_query(where):
        return "[out:json][timeout:240];(" \
            'way["highway"~"^(motorway|trunk|primary|secondary|tertiary|unclassified|residential|living_street|motorway_link|trunk_link|primary_link|secondary_link)$"]%s;' \
            'way["railway"="rail"]%s;' \
            'way["waterway"~"^(river|stream|canal)$"]%s;' \
            'way["natural"~"^(water|wood|scrub|heath|grassland|bare_rock|scree|sand|shingle)$"]%s;' \
            'way["landuse"~"^(forest|residential|industrial|commercial|retail|farmland|meadow|orchard|vineyard|quarry|cemetery|allotments|grass|recreation_ground|village_green|construction|brownfield|landfill)$"]%s;' \
            'way["leisure"~"^(park|pitch|golf_course|garden)$"]%s;' \
            'way["amenity"="parking"]%s;' \
            'relation["natural"~"^(water|wood|scrub)$"]%s;' \
            'relation["landuse"~"^(forest|residential|industrial|commercial|retail|farmland|meadow|quarry)$"]%s;' \
            ");out geom;" % ((where,) * 9)

    if rc.get("pieces"):
        # A city is too much for one request: ask for a stretch at a time and put them together.
        stops_ = ["%.5f,%.5f" % (lat0 + p[1] / ky, lon0 + p[0] / kx) for p in sample]
        lead_stops = int(round(rc.get("lead_m", 0.0) / 1000.0))      # a stop every kilometre; the lead's come first
        jobs = [("%s_corridor_v4_%02d" % (recipe_name, part), stops_[lead_stops:][i:i + 3]) for part, i in enumerate(range(0, len(stops_) - lead_stops - 1, 2))]
        jobs += [("%s_corridor_v4_lead_%02d" % (recipe_name, part), stops_[:lead_stops + 1][i:i + 3]) for part, i in enumerate(range(0, lead_stops, 2))]
        data, got = {"elements": []}, set()
        for part, (job_name, job_stops) in enumerate(jobs):
            where = "(around:%d,%s)" % (int(half_reach + 300), ",".join(job_stops))
            for el in overpass(corridor_query(where), job_name)["elements"]:
                if (el["type"], el["id"]) not in got:
                    got.add((el["type"], el["id"]))
                    data["elements"].append(el)
            print("corridor piece", part, "-", len(data["elements"]), "things so far", flush=True)
    else:
        data = overpass(corridor_query(around), recipe_name + "_corridor_v3")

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
    islands = []
    cover = {"meadow": [], "orchard": [], "bare": [], "paved": []}
    lanes_seen = 0
    for el in data["elements"]:
        tags = el.get("tags", {})
        rings = []
        if el["type"] == "way":
            rings = [el["geometry"]]
        elif el["type"] == "relation":
            rings = stitch([m["geometry"] for m in el.get("members", []) if m.get("role") in ("outer", "") and "geometry" in m])
        if el["type"] == "relation" and tags.get("natural") == "water":
            # The holes in a lake are its islands.
            for hole in stitch([m["geometry"] for m in el.get("members", []) if m.get("role") == "inner" and "geometry" in m]):
                shore = to_strip(hole, 0.5) if len(hole) >= 4 else None
                if shore is not None and len(shore) >= 3:
                    islands.append(shore)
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
            elif el["type"] == "way" and tags.get("waterway") in ("river", "stream", "canal"):
                line_pts = to_strip(geom)
                if line_pts is not None:
                    hw = {"river": float(rc.get("river_width", 2.0)), "canal": 0.5, "stream": 0.35}[tags["waterway"]]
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
        "sea": water, "islands": islands, "rivers": rivers, "towns": [], "built": built, "roads": roads,
        "woods_areas": woods, "farm_areas": farms, "cover": cover,
    }
    PX = int(rc.get("px", 4))            # pixels per unit in the baked images
    if PX != 4:
        layout["px"] = PX
    if "default_built" in rc:
        layout["default_built"] = rc["default_built"]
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
    if rc.get("relief", True):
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
        if rc.get("hills", True):
            bake_hills(os.path.join(ROOT, rc["layout"]), high)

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
    road_img = np.asarray(Image.open(path_out[:-5] + "_roads.png"), dtype=np.float32)[::-1] / 255.0
    if rc.get("satellite", True):
      seen, tiles = satellite(lat0 + my / ky, lon0 + mx / kx)
      masks = np.asarray(Image.open(path_out[:-5] + "_ground.png"), dtype=np.float32)[::-1] / 255.0     # start of the stage first
      masks = masks.reshape(gh, PX, gw, PX, 4).mean(axis=(1, 3))
      kinds_of_ground = [masks[..., 0] > 0.5, (masks[..., 1] > 0.5) & (masks[..., 0] <= 0.5), masks[..., 2] > 0.25]
      kinds_of_ground.append(~(kinds_of_ground[0] | kinds_of_ground[1] | kinds_of_ground[2]))
      ratio = np.ones_like(seen)
      for kind_mask in kinds_of_ground:
          if kind_mask.sum() > 50:
              ratio[kind_mask] = seen[kind_mask] / np.maximum(seen[kind_mask].mean(axis=0), 0.02)
      ratio[masks[..., 3] > 0.5] = 1.0                    # water keeps its own look
      # Roads and roofs are bright in the photograph and would leave pale fringes on the ground beside
      # them. Those pixels are thrown away and filled in from the open ground around them.
      road_gap = (road_img[..., 0] ** 2 * 16.0 - road_img[..., 1] * 8.0).reshape(gh, PX, gw, PX).min(axis=(1, 3))
      usable = ((road_gap > 2.0) & (masks[..., 2] < 0.25)).astype(np.float32)
      spread = ndimage.gaussian_filter(usable, 2.5)
      filled = np.stack([ndimage.gaussian_filter(ratio[..., c] * usable, 2.5) / np.maximum(spread, 1e-3) for c in range(3)], axis=-1)
      ratio = np.where((usable > 0.5)[..., None], ratio, np.where((spread > 0.02)[..., None], filled, 1.0))
      ratio = ndimage.gaussian_filter(ratio, [0.6, 0.6, 0.0])
      Image.fromarray((np.clip(ratio[::-1] * 0.5, 0.0, 1.0) * 255.0 + 0.5).astype(np.uint8), "RGB").save(path_out[:-5] + "_colour.png", optimize=True)
      print("satellite colour: %d tiles of Sentinel-2 cloudless 2016" % tiles)

    # ---- real buildings: every mapped footprint in reach, fitted to the game's map
    from PIL import ImageDraw
    # Buildings only where they can be seen, and asked for a stretch at a time: a city's worth in
    # one request is more than the servers will answer.
    stops = ["%.5f,%.5f" % (lat0 + p[1] / ky, lon0 + p[0] / kx) for p in axis[::20]]
    bdata = {"elements": []}
    seen_ids = set()
    lead_stops = int(round(rc.get("lead_m", 0.0) / 1000.0))
    jobs = [("%s_buildings_v2_%02d" % (recipe_name, part), stops[lead_stops:][i:i + 4]) for part, i in enumerate(range(0, len(stops) - lead_stops - 1, 3))]
    jobs += [("%s_buildings_v2_lead_%02d" % (recipe_name, part), stops[:lead_stops + 1][i:i + 4]) for part, i in enumerate(range(0, lead_stops, 3))]
    for job_name, job_stops in jobs:
        near = "(around:%d,%s)" % (int(rc["width"] * 0.5 * scale + 110.0), ",".join(job_stops))
        bq = '[out:json][timeout:300];(way["building"]%s;relation["building"]%s;);out geom;' % (near, near)
        for el in overpass(bq, job_name)["elements"]:
            if (el["type"], el["id"]) not in seen_ids:
                seen_ids.add((el["type"], el["id"]))
                bdata["elements"].append(el)
    ground_img = np.asarray(Image.open(path_out[:-5] + "_ground.png"), dtype=np.float32)[::-1] / 255.0
    gap_img = road_img[..., 0] ** 2 * 16.0 - road_img[..., 1] * 8.0          # distance to the edge of the nearest road, in units
    ih, iw = gap_img.shape

    def at(img, x, y):
        col = int(np.clip((x + rc["width"] * 0.5) * PX, 0, iw - 1))
        row = int(np.clip((rc["y_top"] - y) * PX, 0, ih - 1))
        return img[row, col]

    def tight_box(pts):
        """The box that fits some points most tightly: (area, long direction, half the short side, middle, half the long side)."""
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
                best = (size[0] * size[1], e if size[0] >= size[1] else np.array([-e[1], e[0]]), min(size) * 0.5, mid, max(size) * 0.5)
        return best

    # ---- landmarks: where each named place is, how it lies and how big it is
    landmarks, keep_clear = [], []
    if rc.get("landmarks"):
        # Asked for by exact name inside the box round the route (a search by pattern over a city
        # is too slow for the servers).
        lats = [lat0 + p[1] / ky for p in axis]
        lons = [lon0 + p[0] / kx for p in axis]
        box = "(%.4f,%.4f,%.4f,%.4f)" % (min(lats) - 0.01, min(lons) - 0.015, max(lats) + 0.01, max(lons) + 0.015)
        wanted = [n for m in rc["landmarks"] for n in [m["name"]] + m.get("also", [])]
        lq = "[out:json][timeout:120];(%s);out geom;" % "".join('nwr["name"="%s"]%s;' % (n, box) for n in wanted)
        ldata = overpass(lq, recipe_name + "_landmarks_v2")
        for mark in rc["landmarks"]:
            best = None
            for el in ldata["elements"]:
                if el.get("tags", {}).get("name", "") not in [mark["name"]] + mark.get("also", []):
                    continue
                if el["type"] == "node":
                    geo = [el]
                elif el["type"] == "way":
                    geo = el["geometry"]
                else:
                    geo = [p for m in el.get("members", []) if "geometry" in m for p in m["geometry"]]
                if not geo:
                    continue
                uv, _ = unroll(np.array([metres(p["lat"], p["lon"]) for p in geo]))
                box = tight_box(uv) if len(uv) >= 3 else None
                found = (box[0], box[1], box[4], box[2], box[3]) if box else (0.0, np.array([1.0, 0.0]), 0.0, 0.0, uv.mean(axis=0))
                if best is None or found[0] > best[0]:
                    best = found
            if best is None and "at" in mark:
                uv, _ = unroll(np.array([metres(mark["at"][0], mark["at"][1])]))
                lie = np.array([1.0, 0.0])
                if "toward" in mark:
                    # A second place gives the direction its long side lies in.
                    far_uv, _ = unroll(np.array([metres(mark["toward"][0], mark["toward"][1])]))
                    lie = (far_uv[0] - uv[0]) / max(float(np.linalg.norm(far_uv[0] - uv[0])), 1e-6)
                size = mark.get("size_m", [0.0, 0.0])
                best = (0.0, lie, size[0] * 0.5 / scale, size[1] * 0.5 / scale, uv[0])
                print("landmark placed by hand (no such name on the map):", mark["name"])
            if best is None:
                print("landmark not found on the map:", mark["name"])
                continue
            _, along_dir, half_long, half_short, mid = best
            if abs(mid[0]) > rc["width"] * 0.5 + 8.0 or not (rc["y_top"] - rc["length"] < mid[1] < rc["y_top"]):
                print("landmark outside the strip: %s (x %.0f, y %.0f)" % (mark["name"], mid[0], mid[1]))
                continue
            landmarks.append({"kind": mark["kind"], "name": mark["name"], "x": round(float(mid[0]), 2), "y": round(float(mid[1]), 2),
                              "angle": round(math.atan2(float(along_dir[1]), float(along_dir[0])), 3),
                              "length": round(float(half_long) * 2.0, 2), "width": round(float(half_short) * 2.0, 2)})
            reach_ = float(mark.get("clear", 0))
            if reach_ < 0.0:
                reach_ = float(half_long) * 1.05
            if reach_ > 0.0:
                keep_clear.append((float(mid[0]), float(mid[1]), reach_))
            print("landmark: %s at x %.0f, y %.0f, %.0f by %.0f units" % (mark["name"], mid[0], mid[1], half_long * 2.0, half_short * 2.0))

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
        grow = float(np.interp(math.log(area), [math.log(3.0), math.log(60.0)], [float(rc.get("house_grow", 1.4)), 1.0]))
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
        if any(math.hypot(mid[0] - kx_, mid[1] - ky_) < kr_ for kx_, ky_, kr_ in keep_clear):
            continue                                       # a landmark's own model stands here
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
        try:
            tagged = float(str(tags.get("height", "")).replace("m", "").strip())
        except ValueError:
            tagged = 0.0
        if tagged > 2.0:
            metres_high = tagged
            flat_roof = flat_roof or tagged > 14.0
        elif levels > 0.0:
            metres_high = 3.0 * levels + (0.0 if flat_roof else 1.0)
            flat_roof = flat_roof or levels > 4.0
        elif kind_tag == "apartments":
            metres_high = rng.uniform(11.0, 16.0)
        elif kind_tag in ("church", "chapel", "cathedral"):
            metres_high = 14.0
        elif flat_roof:
            metres_high = rng.uniform(6.5, 10.5)
        else:
            metres_high = rng.uniform(5.5, 8.0)
        high = min(metres_high, 400.0) / scale * float(rc.get("height_scale", 1.35))
        # Tall buildings are squeezed so that none reaches the height the ships fly at.
        tall = float(rc.get("tall_from", 7.7))
        if high > tall:
            high = min(tall + (high - tall) * float(rc.get("tall_squeeze", 0.0)), float(rc.get("height_cap", tall)))
        angle = math.atan2(float(ridge[1]), float(ridge[0]))
        out_b.append([1 if flat_roof else 0, round(high, 2), round(angle, 3), round(cx, 2), round(cy, 2), round(float(half_short), 2)]
                     + [round(float(v), 2) for p in pts for v in p])
    out_b.sort(key=lambda bld: -bld[4])                    # in the order they are flown over
    with open(path_out[:-5] + "_buildings.json", "w", encoding="utf-8", newline="\n") as f:
        json.dump({"_comment": "Building footprints from OpenStreetMap, fitted to this map by tools/osm_to_map.py. " + rc["credit"]
                   + " Each: flat roof (1) or pitched (0), height, ridge angle, centre x, centre y, half the short side, then the corners x, y in order.",
                   "landmarks": landmarks, "buildings": out_b}, f, separators=(",", ":"))
        f.write("\n")
    # Where the roofs are, a little enlarged, so the game can keep trees off them.
    roofs = Image.new("L", (iw, ih), 0)
    draw = ImageDraw.Draw(roofs)
    for bld in out_b:
        c = bld[6:]
        draw.polygon([((c[i] + rc["width"] * 0.5) * PX, (rc["y_top"] - c[i + 1]) * PX) for i in range(0, len(c), 2)], fill=255, outline=255)
    roofs = ndimage.maximum_filter(np.asarray(roofs), 5)
    Image.fromarray(np.ascontiguousarray(roofs[::-1]), "L").save(path_out[:-5] + "_roofs.png", optimize=True)
    grow_on_map(rc, path_out, ground_img, gap_img, PX)
    print("buildings: %d kept of %d mapped (%d moved off a road, %d left out for standing on one)" % (len(out_b), len(rings), moved, dropped_road))


HILL_FULL_M = 350.0     # ground this far above the valley floor (or more) gets the full height
HILL_POWER = 0.7        # below 1 lifts the low slopes and squeezes the heights, so everything stays under the ships


def bake_hills(path_out, high):
    """The map's real hills, as the game raises them: `high` is the height in metres under every
    unit of the strip (row 0 at the start of the stage). The game flies level, so what is kept is
    the height above the valley floor at each point along the way, squeezed to 0..1; the game
    decides how many units that stands for. Written as <map>_hills.png, far end on top."""
    from PIL import Image
    from scipy import ndimage
    floor = ndimage.gaussian_filter1d(ndimage.minimum_filter1d(high.min(axis=1), 81, mode="nearest"), 40.0, mode="nearest")
    above = np.maximum(high - floor[:, None], 0.0)
    top = float(np.percentile(above, 98.0))
    rise = np.clip(above / max(top, 1.0), 0.0, 1.0) ** HILL_POWER
    rise *= min(1.0, (top / HILL_FULL_M) ** 0.5)          # gentle country does not stand as tall as a gorge
    rise = ndimage.gaussian_filter(rise, 3.0, mode="nearest")
    # Water lies level: the ground comes down to nothing at every lake and river, over a dozen units.
    if os.path.exists(path_out[:-5] + "_ground.png"):
        Image.MAX_IMAGE_PIXELS = None
        wet = np.asarray(Image.open(path_out[:-5] + "_ground.png").getchannel("A").resize((high.shape[1], high.shape[0]), Image.BILINEAR))[::-1] > 127
        if wet.any():
            dry = np.clip((ndimage.distance_transform_edt(~wet) - 1.0) / 12.0, 0.0, 1.0)
            rise *= dry * dry * (3.0 - 2.0 * dry)
    Image.fromarray((rise[::-1] * 255.0 + 0.5).astype(np.uint8), "L").save(path_out[:-5] + "_hills.png", optimize=True)
    print("hills: up to %d m above the valley floor (98%% of the ground is below %d m)" % (above.max(), top))


def rehill(recipe_name):
    """Makes the hills again for a map that is already built, from the heights kept in its relief image."""
    from PIL import Image
    rc = RECIPES[recipe_name]
    path_out = os.path.join(ROOT, rc["layout"])
    span = json.load(open(path_out, encoding="utf-8"))["heights"]
    blue = np.asarray(Image.open(path_out[:-5] + "_relief.png"), dtype=np.float32)[::-1, :, 2] / 255.0
    bake_hills(path_out, span["lowest_m"] + blue * (span["highest_m"] - span["lowest_m"]))


def regrow(recipe_name, level=None):
    """Places the growth again on a map that is already built, without making the map again.
    `level` tries a different amount of growth than the recipe's."""
    from PIL import Image
    Image.MAX_IMAGE_PIXELS = None
    rc = dict(RECIPES[recipe_name])
    if level is not None:
        rc["growth"] = dict(rc.get("growth", {"seed": 1}), level=level)
    path_out = os.path.join(ROOT, rc["layout"])
    ground_img = np.asarray(Image.open(path_out[:-5] + "_ground.png"), dtype=np.float32)[::-1] / 255.0
    road_img = np.asarray(Image.open(path_out[:-5] + "_roads.png"), dtype=np.float32)[::-1] / 255.0
    grow_on_map(rc, path_out, ground_img, road_img[..., 0] ** 2 * 16.0 - road_img[..., 1] * 8.0, int(rc.get("px", 4)))


if __name__ == "__main__":
    if len(sys.argv) >= 3 and sys.argv[1] in RECIPES and sys.argv[2] == "--growth":
        regrow(sys.argv[1], float(sys.argv[3]) if len(sys.argv) > 3 else None)
    elif len(sys.argv) == 3 and sys.argv[1] == "all" and sys.argv[2] == "--hills":
        for name in RECIPES:
            if os.path.exists(os.path.join(ROOT, RECIPES[name]["layout"])[:-5] + "_relief.png"):
                print(name, end=": ")
                rehill(name)
    elif len(sys.argv) == 3 and sys.argv[1] in RECIPES and sys.argv[2] == "--hills":
        rehill(sys.argv[1])
    elif len(sys.argv) != 2 or sys.argv[1] not in RECIPES:
        print(__doc__)
        print("Recipes:", ", ".join(RECIPES))
    else:
        main(sys.argv[1])
