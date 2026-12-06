"""Builds the game's ship models with Blender and writes them to assets/models/*.glb.

  blender --background --python tools/models/build.py -- [name ...]

With no names it builds every model. tools/models.ps1 runs this for you.
"""
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)

import shipkit as k  # noqa: E402

OUT = os.path.normpath(os.path.join(HERE, "..", "..", "assets", "models"))


def player():
    """The player's fighter: a long fuselage with a raised spine, swept wings carrying a gun pod
    at each tip, twin engines, two canted fins."""
    hull = k.mat("hull", (0.78, 0.82, 0.9), 0.5, 0.35)
    dark = k.mat("dark", (0.16, 0.2, 0.3), 0.6, 0.4)
    paint = k.mat("paint", (0.08, 0.3, 0.75), 0.35, 0.4)
    light = k.mat("light", (0.1, 0.5, 0.9), 0.3, 0.4, glow=(0.2, 0.7, 1.0), strength=2.5)
    glass = k.mat("glass", (0.05, 0.2, 0.3), 0.8, 0.1, glow=(0.2, 0.9, 1.0), strength=1.2)
    burn = k.mat("burn", (1.0, 0.6, 0.2), 0.0, 0.5, glow=(1.0, 0.55, 0.15), strength=6.0)

    # Fuselage, nose first.
    k.loft([(4.3, 0.04, 0.03, 0.0), (3.9, 0.2, 0.14, 0.0), (3.0, 0.42, 0.3, 0.03), (1.8, 0.66, 0.44, 0.08),
            (0.4, 0.86, 0.52, 0.1), (-1.0, 0.92, 0.5, 0.1), (-2.4, 0.8, 0.42, 0.08), (-3.3, 0.6, 0.3, 0.05)],
           hull, power=2.6, belly=0.6, subdiv=2)
    # The spine behind the cockpit and the dark panel along it.
    k.loft([(0.9, 0.05, 0.05, 0.5), (0.3, 0.3, 0.2, 0.52), (-1.6, 0.34, 0.22, 0.5), (-3.0, 0.16, 0.1, 0.4)],
           dark, power=3.0, subdiv=1)
    # Cockpit.
    k.ball((0.0, 1.75, 0.42), (0.34, 1.05, 0.3), glass)
    k.loft([(2.95, 0.1, 0.03, 0.3), (2.6, 0.4, 0.05, 0.33), (0.75, 0.42, 0.05, 0.44), (0.55, 0.2, 0.03, 0.46)],
           dark, power=4.0, subdiv=0, around=12)
    # Wings: swept, thin at the edges, with a painted band and a lit strip near the tip.
    wing = [(0.6, 1.5), (1.3, 0.9), (3.75, -1.25), (3.85, -2.45), (2.7, -2.3), (1.6, -2.75), (0.6, -2.6)]
    k.plate(wing, hull, thick=0.3, z=0.02, mirror=True)
    k.plate([(2.25, -0.35), (2.75, -0.8), (2.75, -2.2), (2.25, -2.15)], paint, thick=0.06, z=0.19, edge=1.0, bevel=0.0, mirror=True)
    k.plate([(1.05, 0.75), (1.35, 0.5), (1.35, -2.5), (1.05, -2.5)], dark, thick=0.06, z=0.2, edge=1.0, bevel=0.0, mirror=True)
    # Strakes running forward from the wing root.
    k.plate([(0.45, 3.1), (0.75, 2.2), (1.25, 1.0), (0.55, 1.0)], hull, thick=0.16, z=0.05, mirror=True)
    # Wingtip gun pods.
    k.loft([(0.2, 0.03, 0.03, 0.0), (-0.1, 0.17, 0.17, 0.0), (-1.9, 0.19, 0.19, 0.0), (-2.4, 0.1, 0.1, 0.0)],
           dark, around=12, subdiv=1, mirror=True, at=k.turned(move=(3.85, -0.75, 0.02)))
    k.tube((3.85, -0.6, 0.02), (3.85, 0.6, 0.02), 0.06, 0.05, dark, around=10, mirror=True)
    k.plate([(3.78, -1.2), (3.92, -1.2), (3.92, -2.6), (3.78, -2.6)], light, thick=0.05, z=0.21, edge=1.0, bevel=0.0, mirror=True)
    # Nose guns under the strakes.
    k.tube((0.62, 1.6, -0.05), (0.62, 3.0, -0.05), 0.07, 0.06, dark, around=10, mirror=True)
    # Air intakes beside the cockpit.
    k.box((0.98, 0.55, 0.22), (0.46, 1.5, 0.4), dark, bevel=0.06, taper=0.75, mirror=True)
    # Engines: two nacelles with a nozzle ring and the fire inside.
    k.loft([(-0.6, 0.3, 0.3, 0.1), (-1.2, 0.5, 0.46, 0.1), (-2.9, 0.5, 0.46, 0.1), (-3.3, 0.42, 0.4, 0.1)],
           hull, around=16, subdiv=1, mirror=True, at=k.turned(move=(0.95, 0.0, 0.0)))
    k.tube((0.95, -3.2, 0.1), (0.95, -3.65, 0.1), 0.46, 0.36, dark, mirror=True, cap=False)
    k.ball((0.95, -3.4, 0.1), (0.33, 0.22, 0.33), burn, mirror=True)
    # Fins: canted outwards.
    fin = [(0.0, 0.2), (0.0, -1.7), (1.05, -2.0), (1.15, -1.45)]
    k.plate(fin, hull, thick=0.12, mirror=True, at=k.turned(rot_y=-68.0, move=(1.0, -1.3, 0.42)))
    k.plate([(0.75, -1.3), (0.75, -1.8), (1.0, -1.85), (1.05, -1.5)], paint, thick=0.14, edge=1.0, bevel=0.0, mirror=True,
            at=k.turned(rot_y=-68.0, move=(1.0, -1.3, 0.42)))
    return k.finish(os.path.join(OUT, "player.glb"))


MODELS = {
    "player": player,
}


def main():
    names = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    os.makedirs(OUT, exist_ok=True)
    for name in (names or list(MODELS)):
        k.reset()
        print("MODEL %s: %d triangles" % (name, MODELS[name]()))


main()
