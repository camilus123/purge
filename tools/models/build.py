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


# ---------------------------------------------------------------- the Bloom: grown, not built
def _bloom():
    return {
        "flesh": k.mat("flesh", (0.42, 0.16, 0.36), 0.0, 0.55),
        "dark": k.mat("bdark", (0.16, 0.08, 0.18), 0.1, 0.6),
        "shell": k.mat("shell", (0.2, 0.3, 0.16), 0.35, 0.35),
        "shell2": k.mat("shell2", (0.14, 0.22, 0.12), 0.5, 0.25),
        "bone": k.mat("bone", (0.85, 0.8, 0.7), 0.0, 0.25),
        "green": k.mat("green", (0.55, 1.0, 0.15), 0.0, 0.4, glow=(0.55, 1.0, 0.15), strength=4.5),
        "yellow": k.mat("yellow", (1.0, 0.85, 0.2), 0.0, 0.4, glow=(1.0, 0.8, 0.2), strength=4.5),
        "orange": k.mat("orange", (1.0, 0.6, 0.15), 0.0, 0.4, glow=(1.0, 0.55, 0.15), strength=4.5),
        "pinkeye": k.mat("pinkeye", (1.0, 0.3, 0.5), 0.0, 0.4, glow=(1.0, 0.3, 0.5), strength=4.5),
        "redeye": k.mat("redeye", (1.0, 0.25, 0.1), 0.0, 0.4, glow=(1.0, 0.25, 0.1), strength=4.5),
        "sac": k.mat("sac", (0.55, 0.3, 0.2), 0.0, 0.3, glow=(0.9, 0.5, 0.1), strength=1.2),
        "spore": k.mat("spore", (0.5, 0.42, 0.2), 0.0, 0.3, glow=(0.6, 0.7, 0.1), strength=0.6),
        "brain": k.mat("brain", (0.7, 0.35, 0.45), 0.0, 0.25, glow=(1.0, 0.3, 0.5), strength=1.5),
    }


def _ring(n, r, start=0.0):
    """n points (x, y, angle) on a circle of radius r."""
    out = []
    for i in range(n):
        a = math.radians(start) + 2.0 * math.pi * i / n
        out.append((math.sin(a) * r, math.cos(a) * r, a))
    return out


def skitter():
    """A small crawler: a teardrop body with a glowing head and three pairs of legs."""
    m = _bloom()
    k.loft([(1.75, 0.12, 0.1, 0.12), (1.25, 0.6, 0.42, 0.1), (0.2, 0.92, 0.6, 0.0), (-0.9, 0.62, 0.42, 0.0), (-1.45, 0.15, 0.12, 0.05)],
           m["flesh"], around=12, belly=0.6)
    k.ball((0.0, 1.3, 0.3), (0.45, 0.5, 0.33), m["green"], around=12, rings=8)
    for (y, reach, lean) in ((0.7, 1.7, 0.9), (0.0, 1.9, 0.1), (-0.7, 1.7, -0.8)):
        k.limb([(0.5, y, 0.1), (1.2, y + lean * 0.3, 0.4), (reach, y + lean, -0.2)], [0.16, 0.03], m["dark"], around=6, mirror=True)
    k.limb([(0.25, 1.5, 0.05), (0.5, 2.0, 0.0), (0.2, 2.35, -0.05)], [0.1, 0.02], m["dark"], around=6, mirror=True)
    return k.finish(os.path.join(OUT, "skitter.glb"), face_back=True)


def flit():
    """A flyer: a slim body with a glowing head, two veined membrane wings and a sting."""
    m = _bloom()
    k.loft([(2.1, 0.15, 0.12, 0.1), (1.5, 0.75, 0.55, 0.1), (0.2, 1.1, 0.8, 0.0), (-1.2, 0.75, 0.55, 0.0), (-2.0, 0.3, 0.25, 0.0)],
           m["flesh"], around=12, belly=0.7)
    k.ball((0.0, 1.7, 0.35), (0.6, 0.6, 0.45), m["green"], around=12, rings=8)
    k.plate([(0.6, 0.9), (2.3, 1.5), (3.9, 0.5), (3.7, -0.9), (2.5, -0.7), (1.6, -1.5), (0.6, -0.9)], m["dark"], thick=0.14, z=0.05, edge=0.4, mirror=True)
    for tip in ((3.8, 0.4), (3.6, -0.85), (1.6, -1.45)):
        k.limb([(0.7, 0.2, 0.12), (tip[0] * 0.6, tip[1] * 0.5 + 0.3, 0.2), (tip[0], tip[1], 0.1)], [0.1, 0.02], m["flesh"], around=6, mirror=True)
    k.limb([(0.0, -1.8, 0.0), (0.0, -2.7, 0.15), (0.0, -3.4, -0.1)], [0.32, 0.02], m["dark"], around=8)
    return k.finish(os.path.join(OUT, "flit.glb"), face_back=True)


def thrower():
    """A spore thrower: a swollen body round a glowing sac, with a snout and grasping claws."""
    m = _bloom()
    k.ball((0.0, -0.5, 0.0), (3.2, 3.6, 1.6), m["flesh"], lumps=0.07, seed=3, around=24)
    k.ball((0.0, -1.2, 0.75), (2.0, 2.2, 1.4), m["green"], around=20, rings=10)
    for y in (-2.6, -1.2, 0.2):
        k.limb([(-2.6, y - 0.3, 0.7), (-1.3, y, 2.0), (0.0, y + 0.1, 2.3), (1.3, y, 2.0), (2.6, y - 0.3, 0.7)], [0.22, 0.26, 0.28, 0.26, 0.22], m["dark"], around=6, tip=False)
    k.limb([(0.0, 1.6, 0.0), (0.0, 3.4, 0.1), (0.0, 4.9, 0.0)], [1.5, 1.0, 0.75], m["dark"], around=12, tip=False)
    k.ball((0.0, 4.9, 0.0), (0.5, 0.25, 0.5), m["green"], around=10, rings=6)
    for (x, y, reach) in ((1.6, 2.2, 4.6), (3.0, 1.2, 3.8)):
        k.limb([(x, y, 0.0), (x + 0.5, y + 1.2, 0.3), (x - 0.5, reach, 0.0)], [0.4, 0.03], m["bone"], around=6, mirror=True)
    return k.finish(os.path.join(OUT, "thrower.glb"), face_back=True)


def carapace():
    """A heavy armoured beetle: banded shell, a small soft head with two eyes, three pairs of legs."""
    m = _bloom()
    k.loft([(6.6, 1.4, 0.6, 0.0), (5.0, 3.6, 1.5, 0.0), (0.0, 4.6, 2.0, 0.0), (-5.0, 3.8, 1.7, 0.0), (-7.3, 1.2, 0.6, 0.0)],
           m["shell"], around=20, belly=0.4)
    # Overlapping bands down the back, each a little proud of the one behind.
    for (y, w, h) in ((3.6, 3.9, 1.75), (0.6, 4.3, 2.0), (-2.6, 3.9, 1.85), (-5.4, 2.6, 1.3)):
        k.loft([(y + 1.5, w * 0.93, h * 0.94, 0.0), (y, w * 1.03, h * 1.07, 0.0), (y - 1.3, w * 0.97, h * 1.02, 0.0)], m["shell2"], around=20, belly=0.3, subdiv=0)
    for i in range(7):
        y = 4.6 - i * 1.6
        k.limb([(0.0, y, 1.9), (0.0, y - 0.6, 2.75)], [0.32, 0.02], m["bone"], around=6)
    k.ball((0.0, 6.6, 0.1), (2.0, 1.6, 1.1), m["flesh"], lumps=0.06, seed=2)
    k.ball((0.9, 7.4, 0.6), (0.42, 0.42, 0.38), m["green"], around=10, rings=6, mirror=True)
    k.limb([(1.0, 7.6, 0.0), (1.8, 8.6, 0.0), (0.7, 9.3, -0.1)], [0.35, 0.03], m["bone"], around=6, mirror=True)
    for (y, lean) in ((4.0, 2.2), (0.0, 0.3), (-4.0, -2.0)):
        k.limb([(3.4, y, -0.2), (5.2, y + lean * 0.4, 0.9), (6.4, y + lean, -0.6)], [0.5, 0.35, 0.04], m["dark"], around=6, mirror=True)
    return k.finish(os.path.join(OUT, "carapace.glb"), face_back=True)


def pod():
    """A spore pod: a swollen bulb in a cup of curling sepals, studded with glowing spores."""
    m = _bloom()
    k.ball((0.0, 0.0, 0.0), (3.6, 3.6, 2.6), m["spore"], lumps=0.05, seed=5, around=24)
    for (x, y, a) in _ring(6, 2.2):
        k.ball((x, y, 1.6), (0.9, 0.9, 0.7), m["yellow"], around=10, rings=6)
    k.ball((0.0, 0.0, 2.4), (0.8, 0.8, 0.5), m["yellow"], around=10, rings=6)
    for (x, y, a) in _ring(6, 1.0, 30.0):
        k.limb([(x * 2.2, y * 2.2, -1.6), (x * 4.1, y * 4.1, -0.4), (x * 3.9, y * 3.9, 1.2), (x * 2.9, y * 2.9, 2.0)], [0.75, 0.6, 0.35, 0.03], m["flesh"], around=6)
    return k.finish(os.path.join(OUT, "pod.glb"), face_back=True)


def wall():
    """A living wall across the screen: five swollen growths, each with an eye, on a thorny vine."""
    m = _bloom()
    for i in range(5):
        x = -14.0 + i * 7.0
        k.ball((x, 0.0, 0.0), (4.4, 4.2, 2.4), m["flesh"], lumps=0.08, seed=i + 1, around=24)
        k.ball((x, 0.4, 1.7), (1.4, 1.4, 0.9), m["pinkeye"], around=14, rings=8)
        k.lathe([(2.0, 1.2), (1.9, 1.75), (1.5, 1.95)], m["dark"], around=14, centre=(x, 0.4))
    for (y0, z0, ph) in ((-1.6, -0.4, 0.0), (-0.4, -0.9, 1.6)):
        pts = [(-17.5 + j * 3.5, y0 + math.sin(j * 1.57 + ph) * 1.5, z0) for j in range(11)]
        k.limb(pts, [0.85] * 11, m["dark"], around=8, steps=3, tip=False)
    for j in range(8):
        x = -15.75 + j * 4.5
        k.limb([(x, -2.4, 0.0), (x + 0.4, -4.0, 0.3), (x - 0.3, -5.2, 0.0)], [0.4, 0.03], m["bone"], around=6)
        k.limb([(x + 2.0, 3.2, 0.0), (x + 1.7, 4.6, 0.3), (x + 2.3, 5.4, 0.0)], [0.35, 0.03], m["bone"], around=6)
    return k.finish(os.path.join(OUT, "wall.glb"), face_back=True)


def node():
    """A hive node: a dark knot with a glowing crown, gripping with six roots."""
    m = _bloom()
    k.ball((0.0, 0.0, 0.0), (2.4, 2.4, 1.8), m["dark"], lumps=0.08, seed=4)
    k.ball((0.0, 0.0, 1.2), (1.5, 1.5, 1.2), m["yellow"], around=16, rings=8)
    for (x, y, a) in _ring(6, 1.0):
        sx, sy = math.cos(a), -math.sin(a)
        k.limb([(x * 1.5, y * 1.5, 0.3), (x * 3.0 + sx * 0.5, y * 3.0 + sy * 0.5, 0.7), (x * 4.9, y * 4.9, -0.3)], [0.6, 0.38, 0.03], m["flesh"], around=7)
        k.limb([(x * 1.2, y * 1.2, 1.3), (x * 1.9, y * 1.9, 2.0), (x * 1.3, y * 1.3, 2.5)], [0.22, 0.02], m["bone"], around=6)
    return k.finish(os.path.join(OUT, "node.glb"), face_back=True)


def _sac(r, m):
    """An egg sac of half width r, veined, in a collar of flesh."""
    k.ball((0.0, 0.0, 0.0), (r, r, r * 0.8), m["sac"], lumps=0.04, seed=6, around=24)
    k.ball((0.0, 0.0, r * 0.6), (r * 0.5, r * 0.5, r * 0.4), m["orange"], around=14, rings=8)
    k.lathe([(r * 0.8, -r * 0.7), (r * 1.08, -r * 0.3), (r * 1.04, 0.0), (r * 0.9, 0.12 * r)], m["flesh"], around=20)
    for (x, y, a) in _ring(5, 1.0, 18.0):
        sx, sy = math.cos(a), -math.sin(a)
        k.limb([(x * r * 1.02, y * r * 1.02, 0.0), (x * r * 0.82 + sx * 0.3, y * r * 0.82 + sy * 0.3, r * 0.5), (x * r * 0.45, y * r * 0.45, r * 0.74)],
               [0.07 * r, 0.02 * r], m["dark"], around=6)


def brood_sac():
    """One of the brood mother's egg sacs."""
    m = _bloom()
    _sac(3.2, m)
    return k.finish(os.path.join(OUT, "brood_sac.glb"), face_back=True)


def root_eye():
    """One of the root mind's eyes: a pale ball in a fleshy lid, looking forwards."""
    m = _bloom()
    k.ball((0.0, 0.0, 0.0), (3.0, 3.0, 2.2), m["bone"], around=24)
    k.ball((0.0, 0.6, 1.5), (1.7, 1.7, 1.0), m["redeye"], around=18, rings=8)
    k.ball((0.0, 0.8, 2.1), (0.7, 0.7, 0.5), m["dark"], around=12, rings=6)
    k.lathe([(2.6, -1.9), (3.5, -1.0), (3.5, 0.2), (3.0, 0.8), (2.6, 0.7)], m["flesh"], around=20)
    for (x, y, a) in _ring(7, 1.0, 12.0):
        k.limb([(x * 3.3, y * 3.3, 0.5), (x * 3.9, y * 3.9, 1.2), (x * 3.4, y * 3.4, 1.9)], [0.3, 0.02], m["dark"], around=6)
    return k.finish(os.path.join(OUT, "root_eye.glb"), face_back=True)


def root_tendril():
    """One of the root mind's tendrils: a knot of flesh with a thorned arm reaching forwards to a glowing tip."""
    m = _bloom()
    k.ball((0.0, 0.0, 0.0), (3.0, 3.0, 1.8), m["flesh"], lumps=0.08, seed=7, around=24)
    arm = [(0.0, 0.6, 0.9), (0.9, 2.6, 1.6), (-0.6, 4.6, 2.2), (0.3, 6.4, 2.6), (0.0, 7.4, 2.6)]
    k.limb(arm, [1.6, 1.3, 0.95, 0.6, 0.4], m["dark"], around=10, tip=False)
    k.ball((0.0, 7.5, 2.6), (0.65, 0.65, 0.65), m["green"], around=12, rings=8)
    for i, (x, y, z) in enumerate(arm[1:4]):
        side = 1.0 if i % 2 == 0 else -1.0
        k.limb([(x + side * 0.8, y, z), (x + side * 2.0, y + 0.5, z + 0.4), (x + side * 2.5, y + 1.3, z + 0.2)], [0.35, 0.02], m["bone"], around=6)
    for (x, y, a) in _ring(5, 1.0, 110.0):
        k.limb([(x * 2.2, y * 2.2, 0.0), (x * 3.6, y * 3.6, 0.3), (x * 4.4, y * 4.4, -0.5)], [0.6, 0.03], m["flesh"], around=6)
    return k.finish(os.path.join(OUT, "root_tendril.glb"), face_back=True)


def brood_mother():
    """The Bloom's first boss: a vast egg layer. A swollen body, an armoured head with jaws, and
    veined membranes out to the four egg sacs, which sit in cups where the level data puts them:
    (13, -3) and (8, 8) either side."""
    m = _bloom()
    k.ball((0.0, 0.0, 0.0), (9.0, 9.0, 3.4), m["flesh"], lumps=0.05, seed=8, around=32, rings=16)
    k.ball((0.0, -8.0, 0.4), (6.0, 6.0, 2.6), m["dark"], lumps=0.07, seed=9, around=24)
    k.loft([(13.6, 1.0, 0.5, 0.2), (12.0, 3.4, 1.6, 0.4), (9.0, 4.6, 2.2, 0.4), (5.6, 3.8, 1.8, 0.3)], m["shell"], around=16, belly=0.5)
    k.ball((1.6, 12.2, 1.5), (0.9, 0.9, 0.7), m["green"], around=12, rings=8, mirror=True)
    k.limb([(2.0, 12.6, 0.0), (3.6, 14.6, 0.2), (1.2, 16.2, -0.2)], [0.8, 0.5, 0.04], m["bone"], around=8, mirror=True)
    # Membranes and their veins.
    k.plate([(5.0, 4.0), (12.0, 2.6), (18.0, -1.0), (17.5, -5.5), (12.0, -7.2), (5.0, -6.0)], m["dark"], thick=0.9, z=-0.2, edge=0.3, bevel=0.0, mirror=True)
    k.plate([(3.0, 11.0), (9.0, 12.2), (12.2, 9.0), (11.5, 5.0), (4.0, 3.6)], m["dark"], thick=0.8, z=-0.2, edge=0.3, bevel=0.0, mirror=True)
    for (x, y, r) in ((13.0, -3.0, 3.9), (8.0, 8.0, 3.9)):
        k.lathe([(r - 0.9, -1.1), (r, -0.5), (r, 0.3), (r - 0.5, 0.6), (r - 0.9, 0.3)], m["flesh"], around=20, centre=(x, y), mirror=True)
        k.limb([(x * 0.45, y * 0.45, 1.6), (x * 0.75, y * 0.75 + 0.6, 1.0), (x * 0.95, y * 0.95, 0.5)], [1.1, 0.8, 0.6], m["flesh"], around=8, mirror=True, tip=False)
    for tip in ((17.6, -1.2), (17.2, -5.2), (12.0, -7.0)):
        k.limb([(6.0, -1.0, 0.5), (tip[0] * 0.65, tip[1] * 0.6, 0.55), (tip[0], tip[1], 0.1)], [0.5, 0.05], m["flesh"], around=6, mirror=True)
    # Glowing sacs along the spine, and the legs.
    for i in range(7):
        y = -6.0 + i * 2.0
        k.ball((0.0, y, 3.4 - abs(y) * 0.08), (1.0, 0.8, 0.7), m["orange"], around=12, rings=8)
    for (y, lean) in ((5.0, 3.5), (-6.0, -3.0), (-10.5, -4.5)):
        x0 = 6.5 if y > -8.0 else 4.0
        k.limb([(x0, y, 0.0), (x0 + 4.5, y + lean * 0.4, 1.6), (x0 + 7.0, y + lean, -0.8)], [1.1, 0.8, 0.05], m["dark"], around=8, mirror=True)
    return k.finish(os.path.join(OUT, "brood_mother.glb"), face_back=True)


def root_mind():
    """The Bloom's heart: a mound of flesh under a glowing brain, with thick roots out to the
    tendrils at (22, 0) and (15, -9) and stalks for the eyes at (9, 9) and (0, 13)."""
    m = _bloom()
    k.ball((0.0, 0.0, 0.0), (11.0, 11.0, 4.5), m["flesh"], lumps=0.05, seed=10, around=32, rings=16)
    k.ball((0.0, 0.0, 3.0), (6.5, 6.5, 3.0), m["brain"], lumps=0.05, seed=11, around=28, rings=14)
    k.limb([(0.0, 6.4, 3.2), (0.0, 3.4, 5.6), (0.0, 0.0, 6.15), (0.0, -3.4, 5.6), (0.0, -6.4, 3.2)], [0.5] * 5, m["flesh"], around=6, tip=False)
    for x in (2.6, 4.8):
        s = 1.0 - (x / 6.5) ** 2
        k.limb([(x, 6.0 * s, 3.4), (x * 1.05, 3.0 * s, 3.0 + 2.9 * s), (x, 0.0, 3.0 + 3.1 * s), (x * 1.05, -3.0 * s, 3.0 + 2.9 * s), (x, -6.0 * s, 3.4)],
               [0.4] * 5, m["flesh"], around=6, mirror=True, tip=False)
    k.ball((0.0, -9.0, 0.4), (7.0, 7.0, 3.0), m["dark"], lumps=0.07, seed=12, around=24)
    k.ball((0.0, 10.0, 0.2), (6.0, 6.0, 2.4), m["dark"], lumps=0.07, seed=13, around=24)
    # Roots out to the tendrils, each ending in a socket.
    for (x, y, bend) in ((22.0, 0.0, 2.5), (15.0, -9.0, -2.0)):
        k.limb([(x * 0.3, y * 0.3, 0.6), (x * 0.62, y * 0.62 + bend, 0.3), (x, y, -0.2)], [4.2, 3.2, 2.6], m["shell"], around=12, mirror=True, tip=False)
        k.lathe([(3.0, -1.2), (3.9, -0.5), (3.9, 0.3), (3.3, 0.7), (2.9, 0.4)], m["shell2"], around=20, centre=(x, y), mirror=True)
        k.limb([(x * 0.55, y * 0.55 - bend, 0.0), (x * 0.9, y * 0.9 - bend * 2.2, 0.4), (x * 1.12, y * 1.12 - bend * 3.2, -0.8)], [1.2, 0.7, 0.05], m["shell"], around=7, mirror=True)
    k.lathe([(3.0, -1.0), (3.9, -0.4), (3.9, 0.4), (3.3, 0.8), (2.9, 0.5)], m["flesh"], around=20, centre=(9.0, 9.0), mirror=True)
    k.lathe([(3.0, -1.0), (3.9, -0.4), (3.9, 0.4), (3.3, 0.8), (2.9, 0.5)], m["flesh"], around=20, centre=(0.0, 13.0))
    for (x, y, a) in _ring(10, 8.6):
        k.ball((x, y, 2.4), (0.9, 0.9, 0.7), m["green"], around=12, rings=8)
    for (x, y, a) in _ring(9, 1.0, 20.0):
        if abs(x) > 0.3 and y < 0.6:
            k.limb([(x * 9.0, y * 9.0, -0.5), (x * 13.0, y * 13.0 - 1.5, 0.6), (x * 16.0, y * 16.0 - 4.0, -1.0)], [1.3, 0.8, 0.05], m["dark"], around=7)
    return k.finish(os.path.join(OUT, "root_mind.glb"), face_back=True)


# ---------------------------------------------------------------- the Pyre: black iron, horns and fire
def _pyre():
    return {
        "iron": k.mat("iron", (0.1, 0.09, 0.1), 0.75, 0.4),
        "rust": k.mat("rust", (0.3, 0.1, 0.07), 0.5, 0.55),
        "hide": k.mat("hide", (0.45, 0.12, 0.1), 0.0, 0.6),
        "horn": k.mat("horn", (0.78, 0.72, 0.6), 0.1, 0.48),
        "fire": k.mat("fire", (1.0, 0.4, 0.05), 0.0, 0.4, glow=(1.0, 0.4, 0.05), strength=5.5),
        "flame": k.mat("flame", (1.0, 0.75, 0.25), 0.0, 0.4, glow=(1.0, 0.75, 0.25), strength=5.5),
        "rift": k.mat("rift", (0.85, 0.25, 1.0), 0.0, 0.4, glow=(0.85, 0.25, 1.0), strength=5.5),
        "riftcore": k.mat("riftcore", (1.0, 0.7, 1.0), 0.0, 0.4, glow=(1.0, 0.7, 1.0), strength=5.5),
        "cold": k.mat("cold", (0.3, 1.0, 1.0), 0.0, 0.4, glow=(0.3, 1.0, 1.0), strength=5.5),
    }


def _horn(m, base, tip, r, curl=0.25, lift=0.6, mirror=False):
    """A horn from base to tip, bowing sideways by `curl` of its length and rising by `lift`."""
    bx, by, bz = base
    tx, ty, tz = tip
    dx, dy = tx - bx, ty - by
    mid = (bx + dx * 0.5 - dy * curl, by + dy * 0.5 + dx * curl, (bz + tz) * 0.5 + lift)
    k.limb([base, mid, tip], [r, r * 0.6, 0.02], m["horn"], around=8, mirror=mirror)


def ember():
    """A thrown ember: a ball of fire in an iron cage, trailing flame."""
    m = _pyre()
    k.ball((0.0, 0.1, 0.0), (1.25, 1.6, 0.95), m["fire"], around=16, rings=10)
    k.limb([(0.0, -1.0, 0.0), (0.25, -2.2, 0.1), (-0.1, -3.3, 0.0)], [0.8, 0.45, 0.02], m["flame"], around=8)
    for y in (-0.5, 0.5):
        k.limb([(-1.3, y, -0.1), (-0.8, y, 0.85), (0.0, y, 1.08), (0.8, y, 0.85), (1.3, y, -0.1)], [0.13] * 5, m["iron"], around=6, tip=False)
    k.limb([(0.0, 1.75, -0.1), (0.0, 1.0, 0.85), (0.0, 0.0, 1.1), (0.0, -1.0, 0.8), (0.0, -1.5, -0.1)], [0.13] * 5, m["iron"], around=6, tip=False)
    k.ball((0.0, 1.35, 0.2), (0.6, 0.5, 0.45), m["iron"], around=10, rings=6)
    return k.finish(os.path.join(OUT, "ember.glb"), face_back=True)


def imp():
    """A small winged fiend: a lean body, an iron furnace on its back, two horns and ragged wings."""
    m = _pyre()
    k.loft([(2.0, 0.2, 0.18, 0.1), (1.4, 0.8, 0.55, 0.1), (0.2, 1.2, 0.8, 0.0), (-1.2, 0.9, 0.65, 0.0), (-1.9, 0.5, 0.4, 0.0)],
           m["hide"], around=12, belly=0.7)
    k.box((0.0, -1.2, 0.55), (1.5, 1.5, 0.9), m["iron"], bevel=0.1, taper=0.8)
    k.tube((0.5, -1.8, 0.4), (0.5, -2.5, 0.4), 0.42, 0.36, m["iron"], around=10, mirror=True)
    k.ball((0.5, -2.5, 0.4), (0.3, 0.2, 0.3), m["fire"], around=8, rings=6, mirror=True)
    _horn(m, (0.55, 1.5, 0.3), (1.35, 2.9, 0.5), 0.3, curl=-0.2, lift=0.3, mirror=True)
    k.plate([(0.6, 0.8), (2.0, 1.2), (2.9, 0.5), (2.3, 0.1), (2.7, -0.7), (1.9, -0.5), (1.6, -1.3), (1.0, -0.6), (0.6, -0.8)], m["rust"], thick=0.14, z=0.1, edge=0.4, mirror=True)
    for tip in ((2.85, 0.5), (2.65, -0.7), (1.6, -1.25)):
        k.limb([(0.7, 0.4, 0.2), (tip[0] * 0.6, tip[1] * 0.5 + 0.4, 0.28), (tip[0], tip[1], 0.12)], [0.11, 0.02], m["iron"], around=6, mirror=True)
    k.ball((0.35, 1.75, 0.3), (0.16, 0.16, 0.14), m["flame"], around=8, rings=6, mirror=True)
    return k.finish(os.path.join(OUT, "imp.glb"), face_back=True)


def reaver():
    """A raider: an iron hull with a ram bow, two engine pods on outriggers and a pair of great horns."""
    m = _pyre()
    k.loft([(4.9, 0.5, 0.3, 0.0), (3.6, 2.0, 0.75, 0.0), (0.0, 2.5, 0.85, 0.0), (-3.4, 2.5, 0.85, 0.0), (-4.0, 2.0, 0.7, 0.0)],
           m["iron"], around=16, power=4.5, belly=0.7, subdiv=0)
    k.plate([(0.0, 3.4), (1.5, 2.4), (1.6, -2.2), (1.0, -3.0), (-1.0, -3.0), (-1.6, -2.2), (-1.5, 2.4)], m["rust"], thick=0.7, z=0.9, edge=0.5, bevel=0.06)
    k.ball((0.0, 2.2, 1.2), (0.9, 0.75, 0.5), m["fire"], around=12, rings=8)
    k.box((3.0, 0.5, 0.0), (2.2, 1.6, 0.5), m["iron"], bevel=0.08, mirror=True)
    k.loft([(3.6, 0.3, 0.3, 0.0), (2.8, 1.0, 0.95, 0.0), (-2.0, 1.0, 0.95, 0.0), (-2.6, 0.75, 0.7, 0.0)], m["iron"], around=12, power=3.0,
           subdiv=0, mirror=True, at=k.turned(move=(4.0, 0.5, 0.0)))
    k.ball((4.0, -2.1, 0.0), (0.6, 0.3, 0.55), m["flame"], around=10, rings=6, mirror=True)
    for y in (2.0, 0.4, -1.2):
        k.box((4.0, y + 0.5, 0.95), (1.5, 0.35, 0.25), m["rust"], bevel=0.04, mirror=True)
    _horn(m, (1.7, 3.4, 0.5), (3.0, 6.6, 0.6), 0.65, curl=-0.2, lift=0.5, mirror=True)
    k.box((0.0, -4.1, 0.0), (3.6, 0.4, 0.8), m["flame"], bevel=0.0)
    return k.finish(os.path.join(OUT, "reaver.glb"), face_back=True)


def pyre_turret():
    """A gun emplacement: an eight-sided iron drum, a short wide bore and a horn either side."""
    m = _pyre()
    k.lathe([(2.9, -0.7), (3.3, -0.3), (3.3, 0.3), (2.8, 0.6), (2.2, 0.6)], m["iron"], around=8, bevel=0.06)
    k.lathe([(2.3, 0.5), (2.2, 1.3), (1.8, 1.65), (0.0, 1.65)], m["rust"], around=16, bevel=0.05)
    k.tube((0.0, 0.6, 1.3), (0.0, 3.7, 1.3), 0.95, 0.75, m["iron"], around=12)
    k.tube((0.0, 2.9, 1.3), (0.0, 3.3, 1.3), 1.05, 1.05, m["rust"], around=12)
    k.ball((0.0, 3.7, 1.3), (0.6, 0.3, 0.6), m["fire"], around=10, rings=6)
    _horn(m, (2.0, -0.6, 0.6), (3.6, -2.6, 1.2), 0.5, curl=0.25, lift=0.5, mirror=True)
    for (x, y, a) in _ring(8, 2.75, 22.5):
        k.ball((x, y, 0.6), (0.2, 0.2, 0.14), m["rust"], around=8, rings=4)
    return k.finish(os.path.join(OUT, "pyre_turret.glb"), face_back=True)


def hulk():
    """A war hulk: a slab of iron with armoured sponsons, smoking stacks and a burning eye."""
    m = _pyre()
    k.loft([(6.1, 3.2, 1.1, 0.0), (5.0, 4.5, 1.5, 0.0), (0.0, 4.5, 1.5, 0.0), (-5.2, 4.5, 1.5, 0.0), (-6.0, 3.6, 1.2, 0.0)],
           m["iron"], around=16, power=6.0, belly=0.8, subdiv=0)
    k.plate([(0.0, 3.6), (2.6, 3.0), (3.0, -3.6), (2.0, -4.6), (-2.0, -4.6), (-3.0, -3.6), (-2.6, 3.0)], m["rust"], thick=1.3, z=1.9, edge=0.55, bevel=0.1)
    k.ball((0.0, 2.6, 2.5), (1.5, 1.1, 0.8), m["fire"], around=14, rings=8)
    k.box((5.6, 0.0, 0.2), (3.0, 3.4, 2.0), m["iron"], bevel=0.2, mirror=True, taper=0.85)
    k.box((5.9, 0.0, 1.25), (1.8, 2.2, 0.3), m["rust"], bevel=0.06, mirror=True)
    k.box((2.4, 6.1, 0.5), (1.0, 0.5, 0.6), m["flame"], bevel=0.0, mirror=True)
    _horn(m, (3.2, 5.4, 0.6), (4.9, 8.2, 0.8), 0.6, curl=-0.2, lift=0.5, mirror=True)
    for y in (-3.0, -4.4):
        k.tube((1.7, y, 1.4), (1.7, y, 3.2), 0.6, 0.5, m["iron"], around=10, mirror=True)
        k.ball((1.7, y, 3.2), (0.38, 0.38, 0.2), m["fire"], around=8, rings=4, mirror=True)
    for x in (-3.4, -1.7, 0.0, 1.7, 3.4):
        k.box((x, -6.05, 0.0), (0.9, 0.4, 1.6), m["rust"], bevel=0.05)
    return k.finish(os.path.join(OUT, "hulk.glb"), face_back=True)


def caller():
    """A summoner: an iron ring round a pool of the rift, a heart beating in the middle, five horns curling in."""
    m = _pyre()
    k.lathe([(3.0, -0.3), (3.7, -0.1), (3.7, 0.35), (3.2, 0.6), (2.7, 0.45)], m["iron"], around=20, bevel=0.05)
    k.lathe([(2.8, 0.2), (2.8, 0.42), (0.0, 0.5)], m["rift"], around=20)
    k.ball((0.0, 0.0, 0.5), (1.5, 1.5, 1.15), m["hide"], lumps=0.08, seed=3, around=16)
    for (x, y, a) in _ring(5, 1.0):
        k.limb([(x * 3.4, y * 3.4, 0.4), (x * 3.9, y * 3.9, 1.9), (x * 2.5, y * 2.5, 2.9)], [0.5, 0.33, 0.02], m["horn"], around=8)
        k.limb([(x * 1.2, y * 1.2, 0.6), (x * 2.2, y * 2.2, 0.75), (x * 3.0, y * 3.0, 0.5)], [0.2, 0.08], m["hide"], around=6, tip=False)
    return k.finish(os.path.join(OUT, "caller.glb"), face_back=True)


def engine():
    """A siege engine: two toothed iron drums with fire in their hubs, joined by a heavy chain."""
    m = _pyre()
    for (x, y, a) in _ring(12, 4.7):
        k.box((0.0, 0.0, 0.0), (1.2, 0.9, 1.4), m["iron"], bevel=0.08, mirror=True, at=k.turned(rot_z=-math.degrees(a), move=(9.0 + x, y, 0.0)))
    k.lathe([(4.2, -1.0), (4.7, -0.6), (4.7, 0.6), (4.3, 1.0), (2.9, 1.0)], m["iron"], around=24, centre=(9.0, 0.0), bevel=0.06, mirror=True)
    k.lathe([(3.0, 0.9), (2.9, 1.8), (2.4, 2.2), (1.5, 2.2)], m["rust"], around=8, centre=(9.0, 0.0), bevel=0.06, mirror=True)
    k.ball((9.0, 0.0, 2.2), (1.5, 1.5, 0.9), m["fire"], around=14, rings=8, mirror=True)
    k.tube((-6.0, 0.0, -0.2), (6.0, 0.0, -0.2), 0.45, 0.45, m["iron"], around=8)
    for i in range(7):
        k.box((0.0, 0.0, 0.0), (1.5, 1.0, 0.7), m["rust"], bevel=0.12, at=k.turned(rot_z=35.0 if i % 2 == 0 else -35.0, move=(-6.0 + i * 2.0, 0.0, 0.2)))
    return k.finish(os.path.join(OUT, "engine.glb"), face_back=True)


def gate_brazier():
    """One of the gatekeeper's braziers: an iron bowl of fire held by four claws."""
    m = _pyre()
    k.lathe([(2.0, -0.9), (2.3, -0.5), (3.0, 0.5), (3.1, 0.9), (2.6, 0.9), (2.4, 0.5)], m["iron"], around=16, bevel=0.05)
    k.ball((0.0, 0.0, 1.2), (2.3, 2.3, 1.6), m["fire"], around=18, rings=10)
    k.ball((0.0, 0.0, 2.3), (1.2, 1.2, 1.0), m["flame"], around=12, rings=8)
    for (x, y, a) in _ring(4, 1.0, 45.0):
        k.limb([(x * 3.0, y * 3.0, 0.4), (x * 3.3, y * 3.3, 2.0), (x * 2.0, y * 2.0, 2.9)], [0.45, 0.3, 0.02], m["iron"], around=6)
    return k.finish(os.path.join(OUT, "gate_brazier.glb"), face_back=True)


def gatekeeper():
    """The Pyre's first boss, a gate of the furnace city: a curtain wall with a burning, toothed
    mouth, two towers and a keep behind. The braziers stand where the level data puts them: on the
    towers at (20, 3) and on the keep at (10, -6)."""
    m = _pyre()
    k.box((0.0, 1.0, 0.0), (40.0, 7.0, 3.0), m["iron"], bevel=0.2)
    for i in range(9):
        x = -16.0 + i * 4.0
        if abs(x) > 5.0:
            k.box((x, 4.2, 1.9), (1.8, 1.4, 1.2), m["iron"], bevel=0.1)
            k.box((x, -2.2, 1.9), (1.8, 1.4, 1.2), m["iron"], bevel=0.1)
    # The mouth: fire behind a ring of teeth, under a rust lintel.
    k.lathe([(6.4, 0.6), (6.6, 1.9), (5.6, 2.3), (5.0, 1.7)], m["rust"], around=8, centre=(0.0, 1.0), bevel=0.1)
    k.ball((0.0, 1.0, 1.4), (5.0, 5.0, 1.6), m["fire"], around=24, rings=10)
    k.ball((0.0, 1.4, 2.3), (2.2, 2.0, 1.1), m["flame"], around=14, rings=8)
    for (x, y, a) in _ring(10, 1.0, 18.0):
        k.limb([(x * 5.4, 1.0 + y * 5.4, 2.0), (x * 4.2, 1.0 + y * 4.2, 2.9), (x * 2.9, 1.0 + y * 2.9, 2.6)], [0.6, 0.4, 0.02], m["horn"], around=6)
    k.box((0.0, 7.0, -0.1), (11.0, 5.0, 2.4), m["rust"], bevel=0.2, taper=0.8)
    for x in (-3.6, -1.2, 1.2, 3.6):
        k.box((x, 9.6, 0.2), (0.8, 0.4, 2.0), m["iron"], bevel=0.05)
    # The towers, each with a well for its brazier, and the keep.
    k.lathe([(6.0, -2.0), (6.5, -1.2), (6.5, 1.6), (5.8, 2.3), (4.0, 2.3), (4.0, 1.0), (0.0, 1.0)], m["iron"], around=8, centre=(20.0, 3.0), bevel=0.12, mirror=True)
    for (x, y, a) in _ring(8, 5.2, 22.5):
        k.box((20.0 + x, 3.0 + y, 2.7), (1.2, 1.2, 0.9), m["rust"], bevel=0.08, mirror=True)
    _horn(m, (22.0, 8.6, 0.8), (25.5, 15.0, 1.0), 1.3, curl=-0.2, lift=1.0, mirror=True)
    _horn(m, (25.5, 1.0, 0.8), (30.0, -4.0, 1.0), 1.0, curl=0.25, lift=0.8, mirror=True)
    k.box((0.0, -6.0, 0.0), (26.0, 8.0, 2.2), m["rust"], bevel=0.25)
    k.lathe([(3.9, 0.9), (4.1, 1.5), (3.5, 1.7), (3.3, 1.1)], m["iron"], around=8, centre=(10.0, -6.0), bevel=0.06, mirror=True)
    k.box((0.0, -6.0, 1.5), (9.0, 5.0, 1.2), m["iron"], bevel=0.15)
    for y in (-7.4, -4.6):
        k.tube((1.8, y, 2.0), (1.8, y, 3.6), 0.7, 0.55, m["iron"], around=10, mirror=True)
        k.ball((1.8, y, 3.6), (0.42, 0.42, 0.2), m["fire"], around=8, rings=4, mirror=True)
    return k.finish(os.path.join(OUT, "gatekeeper.glb"), face_back=True)


def king_horn():
    """One of the Furnace King's horns: a great curved horn on an iron socket, a rift light at its root."""
    m = _pyre()
    k.lathe([(2.8, -0.7), (3.2, -0.3), (3.2, 0.3), (2.7, 0.7), (1.9, 0.7)], m["iron"], around=8, bevel=0.06)
    k.limb([(0.0, 0.4, 0.5), (0.0, -1.6, 2.4), (0.5, -4.2, 3.2), (0.0, -6.0, 2.8)], [1.9, 1.5, 0.9, 0.02], m["horn"], around=12)
    for (y, z, r) in ((-0.5, 1.45, 1.85), (-1.8, 2.5, 1.5), (-3.0, 3.0, 1.2)):
        k.limb([(-r, y, z - 0.3), (0.0, y + 0.1, z + r * 0.75), (r, y, z - 0.3)], [0.14] * 3, m["iron"], around=6, tip=False)
    k.ball((0.0, 1.7, 0.8), (0.9, 0.9, 0.7), m["rift"], around=12, rings=8)
    return k.finish(os.path.join(OUT, "king_horn.glb"), face_back=True)


def king_fist():
    """One of the Furnace King's fists: an iron gauntlet with a cold fire set in the back of the hand."""
    m = _pyre()
    k.loft([(3.1, 2.7, 1.5, 0.0), (2.4, 3.0, 1.7, 0.0), (-2.4, 3.0, 1.7, 0.0), (-3.2, 2.4, 1.4, 0.0)], m["iron"], around=16, power=5.0, subdiv=0)
    k.plate([(0.0, 2.6), (2.2, 2.0), (2.3, -2.2), (-2.3, -2.2), (-2.2, 2.0)], m["rust"], thick=0.9, z=1.9, edge=0.5, bevel=0.08)
    k.ball((0.0, 0.5, 2.4), (1.4, 1.4, 0.8), m["cold"], around=14, rings=8)
    for i in range(4):
        x = -2.1 + i * 1.4
        k.box((x, 4.0, 0.1), (1.15, 2.2, 1.7), m["iron"], bevel=0.15, taper=0.8)
        k.limb([(x, 2.9, 1.0), (x, 3.3, 1.9), (x, 4.0, 2.2)], [0.42, 0.02], m["horn"], around=6)
    k.box((3.3, 1.2, -0.2), (1.2, 2.6, 1.5), m["iron"], bevel=0.15, mirror=False)
    return k.finish(os.path.join(OUT, "king_fist.glb"), face_back=True)


def king_rift():
    """The rift on the Furnace King's back: an iron ring round a tear of violet light, clawed shut."""
    m = _pyre()
    k.lathe([(3.1, -0.4), (3.7, -0.2), (3.7, 0.3), (3.2, 0.55), (2.8, 0.4)], m["iron"], around=20, bevel=0.05)
    k.lathe([(2.9, 0.1), (2.9, 0.6), (0.0, 0.8)], m["rift"], around=20)
    k.ball((0.0, 0.0, 1.0), (1.4, 1.4, 1.0), m["riftcore"], around=14, rings=8)
    for (x, y, a) in _ring(6, 1.0, 30.0):
        k.limb([(x * 3.4, y * 3.4, 0.3), (x * 3.5, y * 3.5, 1.7), (x * 2.0, y * 2.0, 2.3)], [0.45, 0.3, 0.02], m["iron"], around=6)
    return k.finish(os.path.join(OUT, "king_rift.glb"), face_back=True)


def furnace_king():
    """The last boss: a giant of iron with a furnace for a chest. He faces down the screen: a
    crowned head at the front, shoulders and arms out to the fists at (22, 4), and a back that
    carries the horns at (8, -12) and the rift at (0, -16)."""
    m = _pyre()
    # Chest: an iron barrel, a rust breastplate, the furnace behind a grate.
    k.loft([(10.0, 8.5, 2.6, 0.0), (8.0, 10.0, 3.0, 0.0), (0.0, 10.4, 3.1, 0.0), (-8.0, 10.0, 3.0, 0.0), (-10.0, 8.5, 2.6, 0.0)],
           m["iron"], around=20, power=5.0, belly=0.8, subdiv=0)
    k.plate([(0.0, 8.0), (6.0, 6.6), (7.2, 0.0), (6.4, -5.6), (0.0, -7.2), (-6.4, -5.6), (-7.2, 0.0), (-6.0, 6.6)], m["rust"], thick=1.8, z=3.2, edge=0.5, bevel=0.15)
    k.lathe([(5.6, 3.6), (5.8, 4.5), (5.0, 4.8), (4.7, 4.0)], m["iron"], around=8, centre=(0.0, 2.0), bevel=0.1)
    k.ball((0.0, 2.0, 3.9), (4.8, 4.8, 1.6), m["fire"], around=24, rings=10)
    k.ball((0.0, 2.0, 4.6), (2.4, 2.4, 1.2), m["flame"], around=14, rings=8)
    for i in range(5):
        x = -3.6 + i * 1.8
        half = math.sqrt(max(4.9 ** 2 - x * x, 0.1))
        k.box((x, 2.0, 5.1 - abs(x) * 0.12), (0.7, half * 2.0, 0.6), m["iron"], bevel=0.08)
    # Head: a skull of iron with burning eyes, a jaw and a crown of horns.
    k.loft([(17.2, 2.4, 1.6, 0.6), (15.6, 4.0, 2.6, 1.0), (12.0, 4.6, 2.9, 1.0), (8.6, 4.0, 2.4, 0.8)], m["iron"], around=16, power=3.5, belly=0.7, subdiv=0)
    k.ball((2.2, 14.6, 3.5), (1.1, 0.9, 0.7), m["flame"], around=12, rings=8, mirror=True)
    k.box((0.0, 16.8, 1.0), (4.4, 1.6, 1.0), m["rust"], bevel=0.12, taper=0.8)
    for i in range(5):
        x = -1.6 + i * 0.8
        k.limb([(x, 17.3, 1.4), (x, 17.9, 0.9), (x, 18.5, 1.0)], [0.25, 0.02], m["horn"], around=6)
    _horn(m, (3.6, 12.0, 2.6), (7.6, 17.6, 3.6), 1.1, curl=-0.3, lift=1.6, mirror=True)
    _horn(m, (2.0, 11.0, 3.4), (3.4, 14.6, 5.6), 0.7, curl=-0.2, lift=0.8, mirror=True)
    k.limb([(0.0, 10.6, 3.6), (0.0, 12.6, 5.0), (0.0, 15.6, 5.4)], [0.8, 0.5, 0.02], m["horn"], around=8)
    # Shoulders, arms and wrists.
    k.ball((14.0, 2.0, 0.6), (6.4, 5.2, 3.2), m["iron"], around=20, rings=10, mirror=True)
    k.plate([(10.0, 6.4), (18.0, 6.0), (20.5, 2.0), (18.0, -2.4), (10.0, -2.6)], m["rust"], thick=1.2, z=3.3, edge=0.5, bevel=0.12, mirror=True)
    for (x, y) in ((12.0, 4.6), (15.5, 4.8), (18.2, 2.6)):
        k.limb([(x, y, 3.4), (x + 0.6, y + 0.4, 4.8), (x + 1.6, y + 1.2, 5.6)], [0.65, 0.02], m["horn"], around=6, mirror=True)
    k.loft([(4.2, 2.6, 1.3, 0.0), (2.0, 3.2, 1.6, 0.0), (-2.6, 3.4, 1.7, 0.0)], m["rust"], around=14, power=4.0, subdiv=0, mirror=True,
           at=k.turned(rot_z=-12.0, move=(21.0, 3.2, 0.0)))
    k.lathe([(3.8, -1.0), (4.2, -0.4), (4.2, 0.4), (3.6, 0.9), (3.2, 0.6)], m["iron"], around=8, centre=(22.0, 4.0), bevel=0.08, mirror=True)
    # Back: the slab that carries the horns, the stacks and the seat of the rift.
    k.box((0.0, -12.0, 0.2), (22.0, 8.0, 3.6), m["iron"], bevel=0.3)
    k.lathe([(3.6, 1.6), (3.9, 2.4), (3.3, 2.7), (3.0, 2.1)], m["rust"], around=8, centre=(8.0, -12.0), bevel=0.08, mirror=True)
    for (x, y) in ((3.2, -9.6), (12.6, -9.8), (12.8, -14.0)):
        k.tube((x, y, 1.8), (x, y, 4.6), 1.0, 0.8, m["iron"], around=10, mirror=True)
        k.ball((x, y, 4.6), (0.62, 0.62, 0.25), m["fire"], around=8, rings=4, mirror=True)
    k.box((0.0, -17.0, 0.3), (9.0, 6.0, 2.6), m["rust"], bevel=0.25, taper=1.0)
    k.lathe([(4.0, 1.4), (4.3, 2.0), (3.8, 2.3), (3.5, 1.7)], m["iron"], around=8, centre=(0.0, -16.0), bevel=0.08)
    return k.finish(os.path.join(OUT, "furnace_king.glb"), face_back=True)


MODELS = {
    "player": player,
    "drone": drone, "dart": dart, "lancer": lancer, "gunship": gunship, "sower": sower,
    "turret": turret, "big_turret": big_turret, "emitter": emitter, "sentry": sentry,
    "tender": tender, "carrier": carrier, "bastion": bastion, "halberd": halberd,
    "skitter": skitter, "flit": flit, "thrower": thrower, "carapace": carapace, "pod": pod, "wall": wall,
    "node": node, "brood_sac": brood_sac, "root_eye": root_eye, "root_tendril": root_tendril,
    "brood_mother": brood_mother, "root_mind": root_mind,
    "ember": ember, "imp": imp, "reaver": reaver, "pyre_turret": pyre_turret, "hulk": hulk, "caller": caller,
    "engine": engine, "gate_brazier": gate_brazier, "gatekeeper": gatekeeper, "king_horn": king_horn,
    "king_fist": king_fist, "king_rift": king_rift, "furnace_king": furnace_king,
}


def main():
    names = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    os.makedirs(OUT, exist_ok=True)
    for name in (names or list(MODELS)):
        k.reset()
        print("MODEL %s: %d triangles" % (name, MODELS[name]()))


main()
