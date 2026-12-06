"""Helpers for building the game's ship models in Blender, from scripts.

Run by tools/models/build.py inside Blender (blender --background --python ...). A model is a
list of parts made with loft(), plate(), tube(), lathe(), limb(), ball() and box(); finish() joins them and
writes a .glb the game loads through data/assets.json.

Blender's axes while building: X to the right, Y forwards (the nose), Z up. The exporter turns
that into the game's: Y up, the nose at -Z. Enemy models are built nose forwards too and turned
round by finish(face_back=True). Sizes are in metres; the player ship is about 7 wide.

Material names matter: the game gives every material that does not glow its own hull surface
(panel lines, wear, rim light), keeping the colour, metal and roughness set here.
"""
import math

import bmesh
import bpy
from mathutils import Matrix, Vector

_parts = []
_mats = {}


def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    _parts.clear()
    _mats.clear()


def _linear(c):
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


def mat(name, color, metallic=0.4, roughness=0.45, glow=None, strength=0.0):
    """A material. `glow` is the colour of its own light and `strength` how bright (0 = none)."""
    if name in _mats:
        return _mats[name]
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    color = [_linear(c) for c in color]            # colours are given as they look on screen
    b.inputs["Base Color"].default_value = (color[0], color[1], color[2], 1.0)
    b.inputs["Metallic"].default_value = metallic
    b.inputs["Roughness"].default_value = roughness
    if glow is not None and strength > 0.0:
        glow = [_linear(c) for c in glow]
        b.inputs["Emission Color"].default_value = (glow[0], glow[1], glow[2], 1.0)
        b.inputs["Emission Strength"].default_value = strength
    _mats[name] = m
    return m


def _add(bm, material, smooth=True, bevel=0.0, subdiv=0, split=40.0, at=None, mirror=False):
    """Turns a bmesh into a finished part (modifiers applied), and its mirror image if asked."""
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new("part")
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new("part", me)
    bpy.context.scene.collection.objects.link(ob)
    me.materials.append(material)
    for p in me.polygons:
        p.use_smooth = smooth
    if bevel > 0.0:
        mod = ob.modifiers.new("bevel", "BEVEL")
        mod.width = bevel
        mod.segments = 2
        mod.limit_method = "ANGLE"
        mod.angle_limit = math.radians(35.0)
    if subdiv > 0:
        mod = ob.modifiers.new("subdiv", "SUBSURF")
        mod.levels = subdiv
        mod.render_levels = subdiv
    if smooth and split > 0.0:
        mod = ob.modifiers.new("split", "EDGE_SPLIT")
        mod.split_angle = math.radians(split)
    if at is not None:
        ob.matrix_world = at
    sides = [ob]
    if mirror:
        other = bpy.data.objects.new("part", me)
        bpy.context.scene.collection.objects.link(other)
        for src in ob.modifiers:
            dst = other.modifiers.new(src.name, src.type)
            for prop in ("width", "segments", "limit_method", "angle_limit", "levels", "render_levels", "split_angle"):
                if hasattr(src, prop):
                    setattr(dst, prop, getattr(src, prop))
        other.matrix_world = Matrix.Scale(-1.0, 4, Vector((1, 0, 0))) @ ob.matrix_world
        sides.append(other)
    _parts.extend(sides)
    return ob


def loft(sections, material, around=20, power=2.0, belly=1.0, subdiv=1, mirror=False, at=None):
    """A body drawn through cross-sections, nose first: each is (y, half width, half height,
    z of its middle). `power` above 2 squares the section off; `belly` below 1 flattens the
    underside."""
    bm = bmesh.new()
    rings = []
    for (y, w, h, zc) in sections:
        ring = []
        for k in range(around):
            a = 2.0 * math.pi * k / around
            c, s = math.cos(a), math.sin(a)
            x = w * math.copysign(abs(c) ** (2.0 / power), c)
            z = h * math.copysign(abs(s) ** (2.0 / power), s)
            if z < 0.0:
                z *= belly
            ring.append(bm.verts.new((x, y, zc + z)))
        rings.append(ring)
    for r0, r1 in zip(rings, rings[1:]):
        for k in range(around):
            n = (k + 1) % around
            bm.faces.new((r0[k], r0[n], r1[n], r1[k]))
    bm.faces.new(rings[0])
    bm.faces.new(list(reversed(rings[-1])))
    return _add(bm, material, subdiv=subdiv, split=0.0 if subdiv > 0 else 40.0, mirror=mirror, at=at)


def plate(outline, material, thick=0.15, z=0.0, bevel=0.04, edge=0.35, mirror=False, at=None):
    """A flat piece (a wing, a fin, armour) from its outline seen from above, as (x, y) points.
    `edge` thins it towards the outline (1 = full thickness everywhere), like a wing section."""
    bm = bmesh.new()
    cx = sum(p[0] for p in outline) / len(outline)
    cy = sum(p[1] for p in outline) / len(outline)
    inner = [(cx + (p[0] - cx) * 0.72, cy + (p[1] - cy) * 0.72) for p in outline]
    n = len(outline)
    top_o = [bm.verts.new((p[0], p[1], z + thick * 0.5 * edge)) for p in outline]
    bot_o = [bm.verts.new((p[0], p[1], z - thick * 0.5 * edge)) for p in outline]
    top_i = [bm.verts.new((p[0], p[1], z + thick * 0.5)) for p in inner]
    bot_i = [bm.verts.new((p[0], p[1], z - thick * 0.5)) for p in inner]
    for k in range(n):
        j = (k + 1) % n
        bm.faces.new((top_o[k], top_o[j], top_i[j], top_i[k]))
        bm.faces.new((bot_o[j], bot_o[k], bot_i[k], bot_i[j]))
        bm.faces.new((bot_o[k], bot_o[j], top_o[j], top_o[k]))
    bm.faces.new(top_i)
    bm.faces.new(list(reversed(bot_i)))
    return _add(bm, material, smooth=True, bevel=bevel, split=30.0, mirror=mirror, at=at)


def tube(start, end, r0, r1, material, around=16, mirror=False, cap=True, at=None):
    """A round bar or nozzle from one point to another, of radius r0 at the start and r1 at the end."""
    bm = bmesh.new()
    a, b = Vector(start), Vector(end)
    axis = (b - a).normalized()
    side = axis.cross(Vector((0, 0, 1)))
    if side.length < 1e-4:
        side = axis.cross(Vector((1, 0, 0)))
    side.normalize()
    up = side.cross(axis)
    rings = []
    for (p, r) in ((a, r0), (b, r1)):
        rings.append([bm.verts.new(p + (side * math.cos(2 * math.pi * k / around) + up * math.sin(2 * math.pi * k / around)) * r)
                      for k in range(around)])
    for k in range(around):
        j = (k + 1) % around
        bm.faces.new((rings[0][k], rings[0][j], rings[1][j], rings[1][k]))
    if cap:
        bm.faces.new(rings[0])
        bm.faces.new(list(reversed(rings[1])))
    return _add(bm, material, split=50.0, mirror=mirror, at=at)


def lathe(profile, material, around=24, centre=(0.0, 0.0), bevel=0.0, at=None, mirror=False):
    """A turned shape standing upright (a drum, a dome, a dish): `profile` is its outline from
    the bottom up as (radius, z) points. A radius of 0 closes it to a point."""
    bm = bmesh.new()
    rings = []
    for (r, z) in profile:
        if r <= 1e-5:
            rings.append([bm.verts.new((centre[0], centre[1], z))])
        else:
            rings.append([bm.verts.new((centre[0] + r * math.cos(2 * math.pi * k / around), centre[1] + r * math.sin(2 * math.pi * k / around), z))
                          for k in range(around)])
    for r0, r1 in zip(rings, rings[1:]):
        for k in range(around):
            j = (k + 1) % around
            if len(r0) == 1 and len(r1) == 1:
                continue
            if len(r0) == 1:
                bm.faces.new((r0[0], r1[j], r1[k]))
            elif len(r1) == 1:
                bm.faces.new((r0[k], r0[j], r1[0]))
            else:
                bm.faces.new((r0[k], r0[j], r1[j], r1[k]))
    if len(rings[0]) > 1:
        bm.faces.new(list(reversed(rings[0])))
    if len(rings[-1]) > 1:
        bm.faces.new(rings[-1])
    return _add(bm, material, bevel=bevel, split=35.0, at=at, mirror=mirror)


def ball(centre, size, material, mirror=False, rings=12, around=20, at=None, lumps=0.0, seed=1):
    """A ball stretched to `size` (half widths along x, y and z). `lumps` makes it uneven, like
    something grown (0.1 is plenty); `seed` picks which way."""
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=around, v_segments=rings, radius=1.0)
    if lumps > 0.0:
        dirs = [Vector((math.sin(seed * 12.9 + i * 2.4), math.sin(seed * 7.3 + i * 4.1), math.sin(seed * 3.7 + i * 1.3))) for i in range(4)]
        for v in bm.verts:
            n = sum(math.sin(v.co.dot(d) * (2.6 + i * 1.1) + seed + i) for i, d in enumerate(dirs)) / 4.0
            v.co *= 1.0 + lumps * n
    bmesh.ops.scale(bm, vec=Vector(size), verts=bm.verts)
    bmesh.ops.translate(bm, vec=Vector(centre), verts=bm.verts)
    return _add(bm, material, split=0.0, mirror=mirror, at=at)


def limb(points, radii, material, around=8, steps=4, mirror=False, at=None, tip=True):
    """A bending, tapering limb (a leg, a horn, a root, a vein) drawn smoothly through `points`.
    `radii` gives its thickness at each point, or just at the two ends. `tip` closes the far end
    to a point when its radius is small."""
    pts = [Vector(q) for q in points]
    if len(radii) != len(pts):
        radii = [radii[0] + (radii[-1] - radii[0]) * i / (len(pts) - 1) for i in range(len(pts))]
    path, rads = [], []
    for i in range(len(pts) - 1):
        p0, p1, p2, p3 = pts[max(i - 1, 0)], pts[i], pts[i + 1], pts[min(i + 2, len(pts) - 1)]
        for j in range(steps):
            t = j / steps
            path.append(0.5 * ((2 * p1) + (p2 - p0) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t * t + (3 * p1 - p0 - 3 * p2 + p3) * t ** 3))
            rads.append(radii[i] + (radii[i + 1] - radii[i]) * t)
    path.append(pts[-1])
    rads.append(radii[-1])
    bm = bmesh.new()
    side = None
    rings = []
    for i, q in enumerate(path):
        axis = (path[min(i + 1, len(path) - 1)] - path[max(i - 1, 0)]).normalized()
        if side is None:
            side = axis.cross(Vector((0, 0, 1)))
            if side.length < 1e-4:
                side = axis.cross(Vector((1, 0, 0)))
        side = (side - axis * side.dot(axis)).normalized()
        up = side.cross(axis)
        if i == len(path) - 1 and tip and rads[i] < 0.08:
            rings.append([bm.verts.new(q)])
        else:
            rings.append([bm.verts.new(q + (side * math.cos(2 * math.pi * n / around) + up * math.sin(2 * math.pi * n / around)) * rads[i])
                          for n in range(around)])
    for r0, r1 in zip(rings, rings[1:]):
        for n in range(around):
            j = (n + 1) % around
            if len(r1) == 1:
                bm.faces.new((r0[n], r0[j], r1[0]))
            else:
                bm.faces.new((r0[n], r0[j], r1[j], r1[n]))
    bm.faces.new(rings[0])
    if len(rings[-1]) > 1:
        bm.faces.new(list(reversed(rings[-1])))
    return _add(bm, material, split=0.0, mirror=mirror, at=at)


def box(centre, size, material, bevel=0.04, mirror=False, at=None, taper=1.0):
    """A block; `taper` below 1 narrows its front (+y) end."""
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    for v in bm.verts:
        v.co = Vector((v.co.x * size[0], v.co.y * size[1], v.co.z * size[2]))
        if v.co.y > 0.0:
            v.co.x *= taper
            v.co.z *= taper
    bmesh.ops.translate(bm, vec=Vector(centre), verts=bm.verts)
    return _add(bm, material, smooth=True, bevel=bevel, split=30.0, mirror=mirror, at=at)


def turned(rot_x=0.0, rot_y=0.0, rot_z=0.0, move=(0.0, 0.0, 0.0)):
    """A placing for `at=`: turned by these angles in degrees, then moved."""
    return (Matrix.Translation(Vector(move)) @ Matrix.Rotation(math.radians(rot_z), 4, "Z")
            @ Matrix.Rotation(math.radians(rot_y), 4, "Y") @ Matrix.Rotation(math.radians(rot_x), 4, "X"))


def finish(path, face_back=False):
    """Joins the parts into one object and writes it as a .glb. Returns its triangle count."""
    dg = bpy.context.evaluated_depsgraph_get()
    out = bmesh.new()
    slots = []
    for ob in _parts:
        me = bpy.data.meshes.new_from_object(ob.evaluated_get(dg))
        me.transform(ob.matrix_world)
        if ob.matrix_world.determinant() < 0.0:
            me.flip_normals()
        m = ob.data.materials[0]
        if m not in slots:
            slots.append(m)
        tmp = bmesh.new()
        tmp.from_mesh(me)
        for f in tmp.faces:
            f.material_index = slots.index(m)
        tmp.to_mesh(me)
        tmp.free()
        out.from_mesh(me)
        bpy.data.meshes.remove(me)
    if face_back:
        bmesh.ops.rotate(out, cent=(0, 0, 0), matrix=Matrix.Rotation(math.pi, 3, "Z"), verts=out.verts)
    bmesh.ops.triangulate(out, faces=out.faces)
    whole = bpy.data.meshes.new("model")
    out.to_mesh(whole)
    count = len(out.faces)
    out.free()
    for m in slots:
        whole.materials.append(m)
    for ob in list(_parts):
        bpy.data.objects.remove(ob)
    _parts.clear()
    model = bpy.data.objects.new("model", whole)
    bpy.context.scene.collection.objects.link(model)
    for o in bpy.context.scene.objects:
        o.select_set(o == model)
    bpy.context.view_layer.objects.active = model
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True, export_yup=True, export_apply=True)
    return count
