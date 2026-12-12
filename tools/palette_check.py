"""Checks the colour-blind palette in data/assets.json by measurement.

For red-weak (protan), green-weak (deutan) and blue-weak (tritan) sight it works out how each
shot colour looks (Machado, Oliveira and Fernandes 2009, full severity) and prints how far apart
the nearest pair of each two groups is, as a colour difference (CIE Lab; about 2 is just
noticeable, 20 and more is plainly different). The groups: the player's shots, enemy shots,
ground hazards (pools and fire patches).

    python tools/palette_check.py            the "colorblind" palette
    python tools/palette_check.py default    the normal colours, for comparison
"""
import json
import os
import sys

import numpy as np

SIGHT = {
    "red-weak": [[0.152286, 1.052583, -0.204868], [0.114503, 0.786281, 0.099216], [-0.003882, -0.048116, 1.051998]],
    "green-weak": [[0.367322, 0.860646, -0.227968], [0.280085, 0.672501, 0.047413], [-0.011820, 0.042940, 0.968881]],
    "blue-weak": [[1.255528, -0.076749, -0.178779], [-0.078411, 0.930809, 0.147602], [0.004733, 0.691367, 0.303900]],
}
ENEMY = ("proj.enemy", "proj.bloom", "proj.pyre")


def lab(c):
    c = np.clip(np.array(c, float), 0.0, 1.0)
    m = np.array([[0.4124, 0.3576, 0.1805], [0.2126, 0.7152, 0.0722], [0.0193, 0.1192, 0.9505]])
    x = m @ c / np.array([0.9505, 1.0, 1.089])
    f = np.where(x > 0.008856, np.cbrt(x), 7.787 * x + 16.0 / 116.0)
    return np.array([116.0 * f[1] - 16.0, 500.0 * (f[0] - f[1]), 200.0 * (f[1] - f[2])])


def main():
    root = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
    data = json.load(open(os.path.join(root, "data", "assets.json"), encoding="utf-8"))
    name = sys.argv[1] if len(sys.argv) > 1 else "colorblind"
    swap = data["palettes"].get(name, {}).get("sprites", {})
    groups = {"player": [], "enemy": [], "hazard": []}
    for key, sprite in data["sprites"].items():
        if not key.startswith("proj.") or "color" not in sprite:
            continue
        colour = swap.get(key, {}).get("color", sprite["color"])[:3]
        if sprite.get("mode") == "pool":
            groups["hazard"].append((key, colour))
        elif key.startswith(ENEMY):
            groups["enemy"].append((key, colour))
        else:
            groups["player"].append((key, colour))
    worst = 1e9
    for a, b in (("player", "enemy"), ("player", "hazard"), ("enemy", "hazard")):
        for sight, matrix in SIGHT.items():
            seen = lambda c: lab(np.array(matrix) @ np.array(c, float))
            gap, ka, kb = min((float(np.linalg.norm(seen(ca) - seen(cb))), ka, kb) for ka, ca in groups[a] for kb, cb in groups[b])
            worst = min(worst, gap)
            print("%-6s against %-6s  %-10s  nearest pair %5.1f apart  (%s, %s)" % (a, b, sight, gap, ka, kb))
    print("palette '%s': the nearest pair of all is %.1f apart" % (name, worst))


if __name__ == "__main__":
    main()
