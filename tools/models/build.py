"""Builds the game's ship models with Blender and writes them to assets/models/*.glb.

  blender --background --python tools/models/build.py -- [name ...]

With no names it builds every model. tools/models.ps1 runs this for you.
"""
import math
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


# ---------------------------------------------------------------- Frontier: machines of plate and steel

def _frontier():
    return {
        "steel": k.mat("steel", (0.26, 0.28, 0.33), 0.65, 0.4),
        "dark": k.mat("dark", (0.14, 0.15, 0.19), 0.6, 0.5),
        "plate": k.mat("plate", (0.5, 0.13, 0.1), 0.4, 0.5),
        "eye": k.mat("eye", (1.0, 0.2, 0.1), 0.0, 0.4, glow=(1.0, 0.18, 0.05), strength=5.0),
        "amber": k.mat("amber", (1.0, 0.5, 0.15), 0.0, 0.4, glow=(1.0, 0.5, 0.12), strength=5.0),
        "pink": k.mat("pink", (1.0, 0.15, 0.5), 0.0, 0.4, glow=(1.0, 0.1, 0.5), strength=5.0),
        "blue": k.mat("blue", (0.3, 0.75, 1.0), 0.0, 0.4, glow=(0.3, 0.75, 1.0), strength=5.0),
    }


def drone():
    """A small attack drone: a pod with a red eye between two forward-hooked blades."""
    m = _frontier()
    k.loft([(1.9, 0.25, 0.2, 0.0), (1.3, 0.95, 0.6, 0.05), (0.0, 1.25, 0.75, 0.08), (-1.3, 0.95, 0.6, 0.05), (-1.9, 0.5, 0.35, 0.0)],
           m["steel"], around=14, power=2.4, belly=0.7)
    k.ball((0.0, 1.05, 0.5), (0.5, 0.55, 0.36), m["eye"], around=12, rings=8)
    blade = [(1.0, 0.5), (2.0, 0.9), (2.5, 2.3), (3.15, 1.6), (3.1, -1.4), (2.4, -2.2), (1.9, -0.7), (1.0, -0.7)]
    k.plate(blade, m["plate"], thick=0.34, z=0.0, mirror=True)
    k.plate([(2.3, 1.2), (2.85, 1.2), (2.8, -1.2), (2.3, -1.2)], m["dark"], thick=0.08, z=0.2, edge=1.0, bevel=0.0, mirror=True)
    k.tube((2.55, 1.6, -0.05), (2.55, 2.9, -0.05), 0.09, 0.07, m["dark"], around=8, mirror=True)
    k.ball((0.0, -1.8, 0.02), (0.36, 0.22, 0.26), m["amber"], around=10, rings=6)
    return k.finish(os.path.join(OUT, "drone.glb"), face_back=True)


def dart():
    """A fast needle with a delta wing."""
    m = _frontier()
    k.loft([(2.8, 0.03, 0.03, 0.0), (1.6, 0.42, 0.3, 0.02), (0.0, 0.7, 0.45, 0.05), (-1.5, 0.62, 0.4, 0.05), (-2.0, 0.4, 0.28, 0.03)],
           m["steel"], around=12, power=2.5, belly=0.7)
    k.plate([(0.45, 0.9), (2.35, -1.5), (2.3, -2.1), (1.0, -1.75), (0.45, -1.9)], m["plate"], thick=0.22, mirror=True)
    k.ball((0.0, 0.75, 0.36), (0.3, 0.65, 0.2), m["amber"], around=10, rings=6)
    k.plate([(0.0, 0.0), (0.0, -1.2), (0.7, -1.35), (0.75, -1.0)], m["dark"], thick=0.1, at=k.turned(rot_y=-90.0, move=(0.0, -0.8, 0.3)))
    k.ball((0.0, -1.95, 0.03), (0.28, 0.18, 0.2), m["amber"], around=10, rings=6)
    return k.finish(os.path.join(OUT, "dart.glb"), face_back=True)


def lancer():
    """A long lance of a ship that charges: swept wings, a lit spine, one big engine."""
    m = _frontier()
    k.loft([(3.2, 0.03, 0.03, 0.0), (2.2, 0.3, 0.24, 0.0), (0.4, 0.62, 0.42, 0.04), (-1.3, 0.7, 0.44, 0.05), (-2.1, 0.5, 0.34, 0.03)],
           m["steel"], around=12, power=2.5, belly=0.7)
    k.plate([(0.45, 0.6), (1.2, 0.1), (3.1, -1.9), (2.9, -2.5), (1.5, -1.7), (0.45, -1.9)], m["plate"], thick=0.24, mirror=True)
    k.tube((2.6, -2.2, 0.0), (2.6, -0.5, 0.0), 0.1, 0.07, m["dark"], around=8, mirror=True)
    k.ball((0.0, 0.5, 0.36), (0.26, 0.95, 0.16), m["eye"], around=10, rings=6)
    k.tube((0.0, -1.9, 0.03), (0.0, -2.4, 0.03), 0.48, 0.38, m["dark"], around=12, cap=False)
    k.ball((0.0, -2.2, 0.03), (0.34, 0.2, 0.34), m["amber"], around=10, rings=6)
    return k.finish(os.path.join(OUT, "lancer.glb"), face_back=True)


def gunship():
    """A heavy gunship: armoured hull, a gun in a pod on each side and one in the bow."""
    m = _frontier()
    k.loft([(4.3, 1.2, 0.5, 0.0), (3.4, 2.2, 0.8, 0.0), (0.5, 2.6, 0.85, 0.0), (-2.8, 2.4, 0.8, 0.0), (-4.1, 1.7, 0.6, 0.0)],
           m["steel"], around=16, power=4.0, belly=0.7)
    k.plate([(0.0, 3.0), (1.5, 2.6), (1.8, -0.2), (1.4, -2.2), (0.0, -2.2), (-1.4, -2.2), (-1.8, -0.2), (-1.5, 2.6)],
            m["plate"], thick=0.5, z=0.95, edge=0.5, bevel=0.06)
    k.box((0.0, -1.7, 1.45), (1.8, 2.0, 0.9), m["steel"], bevel=0.1, taper=0.7)
    k.box((0.0, -1.2, 1.55), (1.3, 0.25, 0.3), m["eye"], bevel=0.0)
    # Gun pods.
    k.loft([(4.0, 0.5, 0.5, 0.0), (3.3, 0.95, 0.95, 0.0), (-2.2, 0.95, 0.95, 0.0), (-2.9, 0.6, 0.6, 0.0)],
           m["steel"], around=12, mirror=True, at=k.turned(move=(3.6, 0.3, 0.0)))
    k.box((2.8, 0.4, 0.0), (1.0, 2.6, 0.5), m["dark"], bevel=0.06, mirror=True)
    k.tube((3.6, 4.0, 0.0), (3.6, 5.0, 0.0), 0.28, 0.22, m["dark"], around=10, mirror=True)
    k.ball((3.6, 4.25, 0.0), (0.5, 0.4, 0.5), m["eye"], around=10, rings=6, mirror=True)
    k.ball((0.0, 4.2, 0.2), (0.85, 0.4, 0.45), m["eye"], around=12, rings=6)
    # Engine bar across the stern.
    k.box((0.0, -4.15, 0.0), (3.6, 0.5, 0.7), m["amber"], bevel=0.0)
    k.box((0.0, -3.9, 0.0), (4.0, 0.6, 0.95), m["dark"], bevel=0.06)
    return k.finish(os.path.join(OUT, "gunship.glb"), face_back=True)


def sower():
    """A minelayer: a blunt hull with a wide tailplane and three mine racks at the stern."""
    m = _frontier()
    k.loft([(3.2, 1.3, 0.4, 0.0), (2.4, 2.1, 0.62, 0.0), (0.0, 2.35, 0.65, 0.0), (-2.5, 2.2, 0.62, 0.0), (-3.1, 1.6, 0.45, 0.0)],
           m["steel"], around=16, power=3.6, belly=0.7)
    k.plate([(0.0, -0.3), (2.2, -0.5), (3.3, -1.0), (3.3, -2.4), (2.2, -2.5), (0.0, -2.3), (-2.2, -2.5), (-3.3, -2.4), (-3.3, -1.0), (-2.2, -0.5)],
            m["plate"], thick=0.5, z=0.1, edge=0.4)
    k.lathe([(1.0, 0.5), (1.0, 0.8), (0.75, 1.15), (0.0, 1.3)], m["dark"], around=14, centre=(0.0, 1.2))
    k.box((0.0, 2.4, 0.55), (1.6, 0.25, 0.25), m["eye"], bevel=0.0)
    for x in (-1.5, 0.0, 1.5):
        k.tube((x, -2.6, -0.1), (x, -3.3, -0.1), 0.62, 0.62, m["dark"], around=12, cap=False)
        k.ball((x, -3.05, -0.1), (0.5, 0.5, 0.5), m["amber"], around=10, rings=6)
    return k.finish(os.path.join(OUT, "sower.glb"), face_back=True)


def _turret(name, s):
    """A gun turret: a ring base, an armoured drum, two barrels, a sensor."""
    m = _frontier()
    k.lathe([(3.0 * s, -0.5), (3.0 * s, 0.1), (2.6 * s, 0.5), (2.0 * s, 0.5)], m["dark"], around=20)
    k.lathe([(2.0 * s, 0.3), (2.0 * s, 1.1), (1.7 * s, 1.5), (0.0, 1.55)], m["plate"], around=8)
    k.box((0.0, 1.0 * s, 1.0), (2.0 * s, 1.6 * s, 0.7), m["steel"], bevel=0.06, taper=0.8)
    for x in (-0.6 * s, 0.6 * s):
        k.tube((x, 1.4 * s, 1.05), (x, 3.7 * s, 1.05), 0.3 * s, 0.26 * s, m["steel"], around=10)
        k.tube((x, 3.3 * s, 1.05), (x, 3.75 * s, 1.05), 0.38 * s, 0.38 * s, m["dark"], around=10)
    k.ball((0.0, -0.4 * s, 1.55), (0.5 * s, 0.5 * s, 0.32), m["eye"], around=10, rings=6)
    return k.finish(os.path.join(OUT, name + ".glb"), face_back=True)


def turret():
    return _turret("turret", 1.0)


def big_turret():
    return _turret("big_turret", 1.15)


def emitter():
    """A beam emitter: a dome with a glowing lens, held by four posts."""
    m = _frontier()
    k.lathe([(3.2, -0.5), (3.2, 0.1), (2.8, 0.5), (2.0, 0.5)], m["dark"], around=20)
    k.lathe([(1.9, 0.4), (1.9, 1.0), (1.6, 1.7), (1.0, 2.1), (0.0, 2.2)], m["steel"], around=16)
    k.ball((0.0, 0.7, 1.6), (0.95, 0.95, 0.7), m["pink"], around=12, rings=8)
    for a in (45.0, 135.0, 225.0, 315.0):
        k.box((0.0, 2.6, 0.8), (0.55, 0.55, 1.5), m["plate"], bevel=0.06, at=k.turned(rot_z=a))
    return k.finish(os.path.join(OUT, "emitter.glb"), face_back=True)


def sentry():
    """A gun platform: a wide armoured disc with six guns round its rim."""
    m = _frontier()
    k.lathe([(4.4, -0.7), (5.2, -0.3), (5.2, 0.3), (4.6, 0.7), (3.2, 0.7)], m["steel"], around=24)
    k.lathe([(3.2, 0.5), (3.2, 1.2), (2.6, 1.7), (1.4, 1.7)], m["plate"], around=6)
    k.lathe([(1.35, 1.6), (1.2, 2.2), (0.7, 2.55), (0.0, 2.6)], m["pink"], around=14)
    for i in range(6):
        a = 60.0 * i
        k.box((0.0, 5.3, 0.0), (1.0, 2.2, 0.8), m["steel"], bevel=0.08, taper=0.7, at=k.turned(rot_z=a))
        k.tube((0.0, 6.0, 0.0), (0.0, 7.0, 0.0), 0.22, 0.18, m["dark"], around=8, at=k.turned(rot_z=a))
        k.ball((0.0, 6.4, 0.25), (0.34, 0.34, 0.3), m["pink"], around=8, rings=5, at=k.turned(rot_z=a))
        k.box((0.0, 3.9, 0.72), (0.5, 1.4, 0.12), m["dark"], bevel=0.0, at=k.turned(rot_z=a + 30.0))
    return k.finish(os.path.join(OUT, "sentry.glb"), face_back=True)


def tender():
    """A shield tender: a drum with a shield dome and four arms carrying projectors."""
    m = _frontier()
    k.lathe([(2.6, -0.65), (2.9, -0.3), (2.9, 0.3), (2.4, 0.65), (1.6, 0.65)], m["steel"], around=20)
    k.lathe([(1.5, 0.6), (1.45, 1.2), (1.0, 1.8), (0.0, 2.0)], m["blue"], around=16)
    for a in (0.0, 90.0, 180.0, 270.0):
        k.plate([(-0.38, 2.4), (0.38, 2.4), (0.22, 3.7), (-0.22, 3.7)], m["plate"], thick=0.28, edge=0.6, at=k.turned(rot_z=a))
        k.lathe([(0.55, -0.3), (0.65, 0.0), (0.55, 0.3), (0.0, 0.4)], m["dark"], around=10, at=k.turned(rot_z=a, move=(0.0, 0.0, 0.0)), centre=(0.0, 3.8))
        k.ball((0.0, 3.8, 0.4), (0.4, 0.4, 0.34), m["blue"], around=8, rings=5, at=k.turned(rot_z=a))
    return k.finish(os.path.join(OUT, "tender.glb"), face_back=True)


def carrier():
    """A drone carrier: a broad hull with two lit launch bays in the bow, a wide wing and an offset tower."""
    m = _frontier()
    k.loft([(6.2, 3.6, 0.7, 0.0), (5.2, 4.4, 0.92, 0.0), (0.0, 4.6, 0.95, 0.0), (-5.0, 4.3, 0.9, 0.0), (-6.1, 3.2, 0.65, 0.0)],
           m["steel"], around=16, power=5.0, belly=0.7)
    k.plate([(0.0, 0.6), (4.4, 0.4), (5.8, -0.6), (5.8, -4.2), (4.4, -4.6), (0.0, -4.4), (-4.4, -4.6), (-5.8, -4.2), (-5.8, -0.6), (-4.4, 0.4)],
            m["plate"], thick=0.6, z=0.25, edge=0.4, bevel=0.06)
    # Flight deck markings and the tower.
    k.box((-1.6, 1.5, 0.96), (0.25, 7.0, 0.06), m["dark"], bevel=0.0)
    k.box((1.6, 1.5, 0.96), (0.25, 7.0, 0.06), m["dark"], bevel=0.0)
    k.box((2.4, -2.6, 1.5), (2.8, 3.0, 1.4), m["dark"], bevel=0.12, taper=0.8)
    k.box((2.4, -1.5, 1.9), (2.0, 0.2, 0.3), m["eye"], bevel=0.0)
    k.tube((3.2, -3.4, 2.2), (3.2, -3.4, 3.4), 0.08, 0.05, m["steel"], around=6)
    # Launch bays.
    for x in (-2.4, 2.4):
        k.box((x, 6.05, 0.0), (2.9, 0.7, 1.25), m["dark"], bevel=0.08)
        k.box((x, 6.3, 0.0), (2.4, 0.4, 0.85), m["amber"], bevel=0.0)
    # Side nacelles and the engines.
    k.loft([(1.6, 0.6, 0.6, 0.0), (1.0, 1.1, 1.0, 0.0), (-3.2, 1.1, 1.0, 0.0), (-3.7, 0.8, 0.75, 0.0)],
           m["dark"], around=12, mirror=True, at=k.turned(move=(5.6, 0.0, 0.0)))
    k.ball((5.6, -3.6, 0.0), (0.6, 0.3, 0.55), m["amber"], around=10, rings=6, mirror=True)
    k.box((0.0, -6.15, 0.0), (6.0, 0.5, 0.9), m["amber"], bevel=0.0)
    k.box((0.0, -5.9, 0.0), (6.6, 0.6, 1.2), m["dark"], bevel=0.08)
    return k.finish(os.path.join(OUT, "carrier.glb"), face_back=True)


def bastion():
    """The first boss, a flying fortress: an eight-sided citadel round a glowing core, on a frame
    that carries four gun platforms. The platforms sit where the level data puts the turrets
    (x 11 either side, 5 behind and 6 ahead of the middle); keep them there."""
    m = _frontier()
    k.lathe([(8.6, -1.1), (9.6, -0.5), (9.6, 0.5), (8.7, 1.0), (6.4, 1.0)], m["steel"], around=32, bevel=0.08)
    k.lathe([(6.6, 0.9), (6.2, 1.7), (5.2, 2.5), (3.3, 2.5), (3.1, 1.9)], m["plate"], around=8, bevel=0.08)
    k.ball((0.0, 0.0, 2.2), (2.9, 2.9, 1.5), m["eye"], around=24, rings=10)
    k.lathe([(3.5, 2.5), (3.5, 2.75), (3.1, 2.75)], m["dark"], around=24)
    # The frame: two cross beams, two side beams and braces in to the citadel.
    for y in (-5.0, 6.0):
        k.box((0.0, y, -0.25), (24.0, 2.4, 1.0), m["dark"], bevel=0.15)
        k.box((0.0, y, 0.3), (21.0, 0.7, 0.3), m["steel"], bevel=0.05)
    k.box((11.0, 0.5, -0.25), (2.4, 12.0, 1.0), m["dark"], bevel=0.15, mirror=True)
    for (x, y) in ((11.0, -5.0), (11.0, 6.0)):
        k.lathe([(3.0, -0.9), (3.3, -0.5), (3.3, 0.25), (2.8, 0.55), (0.0, 0.55)], m["steel"], around=8, centre=(x, y), bevel=0.06, mirror=True)
        k.lathe([(2.3, 0.55), (2.3, 0.75), (1.9, 0.75), (1.9, 0.55)], m["plate"], around=16, centre=(x, y), mirror=True)
        k.tube((x - 1.5, y * 0.85, 0.2), (5.6, y * 0.55, 0.9), 0.45, 0.55, m["steel"], around=8, mirror=True)
    k.box((12.9, 0.5, 0.0), (0.8, 5.0, 1.3), m["plate"], bevel=0.1, mirror=True)
    # Vents on the drum and the ring of lights.
    for a in range(8):
        ang = math.radians(a * 45.0 + 22.5)
        k.ball((math.sin(ang) * 7.6, math.cos(ang) * 7.6, 1.0), (0.45, 0.45, 0.4), m["amber"], around=10, rings=6)
        ang = math.radians(a * 45.0)
        k.box((0.0, 0.0, 1.05), (1.6, 0.9, 0.16), m["dark"], bevel=0.03, at=k.turned(rot_z=-math.degrees(ang), move=(math.sin(ang) * 7.6, math.cos(ang) * 7.6, 0.0)))
    return k.finish(os.path.join(OUT, "bastion.glb"), face_back=True)


def halberd():
    """The Frontier's capital ship: a long armoured hull with a wedge bow, three pairs of wings
    carrying the guns and the beam emitters, a bridge tower aft and a reactor dome amidships.
    Gun platforms sit where the level data puts them: (22, 2), (13, -8) and the emitters (14, 9)."""
    m = _frontier()
    k.loft([(19.5, 0.25, 0.3, -0.3), (16.5, 3.2, 0.9, -0.1), (12.0, 6.6, 1.5, 0.0), (2.0, 7.0, 1.6, 0.0),
            (-11.0, 7.0, 1.6, 0.0), (-14.6, 5.8, 1.35, 0.0)], m["steel"], around=20, power=4.5, belly=0.75, subdiv=0)
    # Raised armour along the spine, the bridge and the reactor dome.
    k.plate([(0.0, 12.5), (3.6, 9.5), (4.2, 4.5), (4.2, -11.0), (-4.2, -11.0), (-4.2, 4.5), (-3.6, 9.5)], m["plate"], thick=1.5, z=1.6, edge=0.55, bevel=0.1)
    k.box((0.0, -8.0, 3.3), (4.2, 5.2, 2.2), m["dark"], bevel=0.2, taper=0.75)
    k.box((0.0, -5.6, 3.7), (2.8, 0.25, 0.5), m["eye"], bevel=0.0)
    k.box((0.0, -9.5, 4.6), (2.2, 1.6, 0.7), m["steel"], bevel=0.1)
    k.tube((1.2, -10.2, 4.6), (1.2, -10.2, 6.6), 0.1, 0.05, m["steel"], around=6, mirror=True)
    k.lathe([(3.0, 2.2), (3.0, 2.6), (2.6, 2.6)], m["dark"], around=24, centre=(0.0, 2.0))
    k.ball((0.0, 2.0, 2.6), (2.5, 2.5, 1.5), m["eye"], around=24, rings=10)
    for i in range(6):
        k.box((-3.0 + i * 1.2, 6.6, 2.38), (0.6, 0.6, 0.2), m["amber"], bevel=0.0)
    # Wings: the main pair amidships, a shorter pair aft and a swept pair by the bow.
    k.plate([(5.5, 6.2), (19.0, 5.6), (26.2, 3.6), (26.2, -1.6), (19.0, -2.2), (5.5, -1.8)], m["dark"], thick=1.5, z=-0.2, edge=0.5, bevel=0.1, mirror=True)
    k.plate([(5.5, -4.6), (14.0, -5.0), (17.2, -6.6), (17.2, -10.6), (5.5, -11.2)], m["dark"], thick=1.5, z=-0.2, edge=0.5, bevel=0.1, mirror=True)
    k.plate([(5.0, 12.2), (13.0, 11.6), (18.2, 10.2), (18.2, 7.4), (5.0, 6.6)], m["dark"], thick=1.3, z=-0.2, edge=0.5, bevel=0.1, mirror=True)
    for (x, y, r) in ((22.0, 2.0, 2.9), (13.0, -8.0, 2.9), (14.0, 9.0, 2.5)):
        k.lathe([(r, -0.6), (r + 0.25, -0.2), (r + 0.25, 0.5), (r - 0.4, 0.8), (0.0, 0.8)], m["steel"], around=8, centre=(x, y), bevel=0.06, mirror=True)
    # Ribs along the main wing and the armoured tip pods.
    for x in (9.0, 13.0, 17.0):
        k.box((x, 2.0, 0.55), (0.5, 6.6, 0.3), m["steel"], bevel=0.06, mirror=True)
    k.loft([(8.6, 0.5, 0.5, 0.0), (6.5, 1.5, 1.05, 0.0), (-2.5, 1.5, 1.05, 0.0), (-4.4, 1.0, 0.8, 0.0)], m["plate"], around=12, power=3.5,
           subdiv=0, mirror=True, at=k.turned(move=(25.6, 0.0, 0.1)))
    k.ball((25.6, -4.35, 0.1), (0.75, 0.3, 0.6), m["amber"], around=10, rings=6, mirror=True)
    k.tube((25.6, 8.4, 0.1), (25.6, 11.4, 0.1), 0.16, 0.1, m["steel"], around=8, mirror=True)
    # Engines at the stern.
    for x in (0.0, 4.4):
        k.tube((x, -12.5, 0.0), (x, -16.2, 0.0), 1.9, 1.6, m["dark"], around=16, mirror=x > 0.0)
        k.ball((x, -16.2, 0.0), (1.35, 0.35, 1.35), m["amber"], around=14, rings=6, mirror=x > 0.0)
    return k.finish(os.path.join(OUT, "halberd.glb"), face_back=True)


MODELS = {
    "player": player,
    "drone": drone, "dart": dart, "lancer": lancer, "gunship": gunship, "sower": sower,
    "turret": turret, "big_turret": big_turret, "emitter": emitter, "sentry": sentry,
    "tender": tender, "carrier": carrier, "bastion": bastion, "halberd": halberd,
}


def main():
    names = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    os.makedirs(OUT, exist_ok=True)
    for name in (names or list(MODELS)):
        k.reset()
        print("MODEL %s: %d triangles" % (name, MODELS[name]()))


main()
