"""Smooths the water's edge in a map's ground image (<level>_map_ground.png).

The image's alpha is the distance to the shore (0.5 = the shore, 1/32 per unit). It was made
from a mask of whole pixels, so the shore ran in pixel-sized steps and the distance jumped by
a whole pixel across it; quays and banks, which are drawn at a set distance from the shore,
showed the same steps. This closes the jump and rounds the steps off (by about half a unit at
a sharp corner). make_map.py now does the same when it makes a map.

    python tools/smooth_shores.py data/levels/frontier/level_05_map_ground.png [more ...]
"""
import json
import os
import sys

import numpy as np
from PIL import Image
from scipy import ndimage


def smooth_distance(sd_px, sigma=1.6):
    """sd_px: signed distance to the shore in pixels, positive in the water, made as
    (distance inside) - (distance outside) of a pixel mask."""
    even = np.where(sd_px > 0.0, sd_px - 0.5, sd_px + 0.5)
    return ndimage.gaussian_filter(even, sigma, mode="nearest")


def smooth_image(path):
    # Pixels per unit: the map's own "px", or make_map.py's usual 4.
    layout = path.replace("_ground.png", ".json")
    px = float(json.load(open(layout, encoding="utf-8")).get("px", 4)) if os.path.exists(layout) else 4.0
    img = np.array(Image.open(path).convert("RGBA"))
    a = img[..., 3].astype(np.float64)
    if a.min() > 250 or a.max() < 5:
        print("no shore in", path)
        return
    sd_px = (a / 255.0 - 0.5) * 32.0 * px
    # Far from any shore the value is pinned at 0 or 255: leave those alone.
    out = np.clip(0.5 + smooth_distance(sd_px) / px / 32.0, 0.0, 1.0) * 255.0 + 0.5
    img[..., 3] = np.where((a <= 0) | (a >= 255), a, out).astype(np.uint8)
    Image.fromarray(img, "RGBA").save(path, optimize=True)
    print("smoothed", path)


if __name__ == "__main__":
    if len(sys.argv) < 2:
        sys.exit(__doc__)
    for p in sys.argv[1:]:
        smooth_image(p)
