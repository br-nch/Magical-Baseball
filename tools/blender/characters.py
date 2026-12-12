"""Three test characters, each pasted in from its own "source medium".

blender -b -P characters.py            builds hedgehog, stilts and gremlin
They share the player's bone names and animation names, so they play the same.
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(__file__))
import bpy
from mathutils import Matrix, Quaternion, Vector, noise
from mathutils.bvhtree import BVHTree

import player as P
from common import MODELS, ROOT, Builder, _linear, _multiply, export_glb, mat, reset

V = Vector
OUT = os.path.join(MODELS, "characters")
STILT = 1.40  # how much taller the stilts make him


def plain(name, hex_color, rough=1.0):
    """A flat material with none of the field's grain or baked light."""
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    rgb = [_linear(int(hex_color[i:i + 2], 16) / 255) for i in (0, 2, 4)]
    bsdf = m.node_tree.nodes["Principled BSDF"]
    bsdf.inputs["Base Color"].default_value = (*rgb, 1)
    bsdf.inputs["Roughness"].default_value = rough
    m.diffuse_color = (*rgb, 1)
    return m


def cone(b, base, tip, radius, m, w, sides=10, bend=(0, 0, 0)):
    base, tip = V(base), V(tip)
    mid = base.lerp(tip, 0.55) + V(bend)
    b.loft([{"c": base, "r": radius, "w": w}, {"c": mid, "r": radius * 0.55, "w": w},
            {"c": tip, "r": 0.004, "w": w}], m, segments=sides)


def ellipsoid_fn(b):
    def ball(c, r, m, w, seg=28, st=18, **kw):
        b.ball(c, r, m, seg, st, w, **kw)
    return ball


def tube(b, points, radii, weights, m, sides=16):
    b.loft([{"c": p, "r": r, "w": w} for p, r, w in zip(points, radii, weights)], m, segments=sides)


# ---------------------------------------------------------------- hedgehog
def glossy(name, hex_color, rough, coat=0.0, tinted=False):
    """A modern PBR material; `tinted` multiplies in per-vertex colour variation."""
    m = plain(name, hex_color, rough)
    tree = m.node_tree
    bsdf = tree.nodes["Principled BSDF"]
    bsdf.inputs["Coat Weight"].default_value = coat
    bsdf.inputs["Coat Roughness"].default_value = 0.05
    if tinted:
        shade = tree.nodes.new("ShaderNodeVertexColor")
        shade.layer_name = "Col"
        colour = tuple(bsdf.inputs["Base Color"].default_value)
        tree.links.new(_multiply(tree, colour, shade.outputs["Color"]), bsdf.inputs["Base Color"])
    return m


def fuse(source, voxel, ratio):
    """Melt overlapping shapes into one skin and carry the bone weights over."""
    ob = source.copy()
    ob.data = source.data.copy()
    bpy.context.collection.objects.link(ob)
    bpy.context.view_layer.objects.active = ob
    ob.vertex_groups.clear()
    for kind, settings in (("REMESH", dict(mode="VOXEL", voxel_size=voxel)),
                           ("SMOOTH", dict(factor=0.6, iterations=6)),
                           ("DECIMATE", dict(ratio=ratio))):
        mod = ob.modifiers.new(kind, kind)
        for k, v in settings.items():
            setattr(mod, k, v)
        bpy.ops.object.modifier_apply(modifier=mod.name)
    src = source.data
    tree = BVHTree.FromPolygons([v.co for v in src.vertices], [list(p.vertices) for p in src.polygons])
    names = [g.name for g in source.vertex_groups]
    groups = {n: ob.vertex_groups.new(name=n) for n in names}
    for v in ob.data.vertices:
        _, _, face, _ = tree.find_nearest(v.co)
        total, sums = 0.0, {}
        for i in src.polygons[face].vertices:
            near = 1 / ((src.vertices[i].co - v.co).length_squared + 1e-5)
            total += near
            for g in src.vertices[i].groups:
                sums[names[g.group]] = sums.get(names[g.group], 0) + g.weight * near
        for n, value in sums.items():
            groups[n].add([v.index], value / total, "REPLACE")
    bpy.data.objects.remove(source)
    return ob


def add_fur(ob, material, count, length):
    """Thousands of small tufts swept back and down, for a soft broken outline."""
    me = ob.data
    rnd = random.Random(7)
    me.calc_loop_triangles()
    tris = list(me.loop_triangles)
    areas = [t.area for t in tris]
    names = [g.name for g in ob.vertex_groups]
    b = Builder()
    tints = []
    for t in rnd.choices(tris, weights=areas, k=count):
        u, v = rnd.random(), rnd.random()
        if u + v > 1:
            u, v = 1 - u, 1 - v
        a, c, d = (me.vertices[i].co for i in t.vertices)
        at = a + (c - a) * u + (d - a) * v
        n = t.normal
        if at.z > 1.04 and at.y < -0.12 and abs(at.x) < 0.19:
            continue  # leave the face clean
        flow = V((0, 0.8, -0.45))
        flow = (flow - n * flow.dot(n)).normalized()
        side = n.cross(flow).normalized() * length * 0.16
        tip = at + flow * length * rnd.uniform(0.6, 1.3) + n * length * 0.38
        weights = {names[g.group]: g.weight for g in me.vertices[t.vertices[0]].groups}
        ids = [b.vert(at + side, weights), b.vert(at - side, weights),
               b.vert(at + n * length * 0.14, weights), b.vert(tip, weights)]
        for f in ((0, 2, 3), (2, 1, 3), (1, 0, 3)):
            b.face([ids[i] for i in f], material)
        tints.append(rnd.uniform(0.75, 1.0))
    fur = b.make("Tufts", smooth=True, sharp_angle=180)
    colours = fur.data.color_attributes["Col"].data
    for i, poly in enumerate(fur.data.polygons):
        base = tints[i // 3]
        for loop, vi in zip(poly.loop_indices, poly.vertices):
            lit = base * (1.45 if vi % 4 == 3 else 0.85)  # pale tips, dark roots
            colours[loop].color = (lit, lit, lit, 1)
    return fur


def join(objects, name):
    bpy.ops.object.select_all(action="DESELECT")
    for o in objects:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objects[0]
    bpy.ops.object.join()
    objects[0].name = name
    return objects[0]


def hedgehog_mesh():
    """A modern AAA-style mascot: dense smooth fur, glossy eyes, clear-coated shoes."""
    blue = glossy("Fur", "1550d8", 0.55, tinted=True)
    tan = glossy("Muzzle", "e8ad7e", 0.5)
    white = glossy("Glove", "eeeef2", 0.45)
    sclera = glossy("Sclera", "f6f7fb", 0.12, coat=1.0)
    iris = glossy("Iris", "17a83c", 0.08, coat=1.0)
    iris_in = glossy("IrisInner", "8cf06a", 0.08, coat=1.0)
    black = glossy("Black", "07070c", 0.05, coat=1.0)
    red = glossy("Sneaker", "c40d1b", 0.28, coat=0.6)
    rubber = glossy("Sole", "e9e6e0", 0.7)
    gold = glossy("Buckle", "f0b62a", 0.2)
    gold.node_tree.nodes["Principled BSDF"].inputs["Metallic"].default_value = 1.0
    f, b = Builder(), Builder()
    for builder in (f, b):
        builder.detail, builder.boxy = True, 1.0
    ball, furball = ellipsoid_fn(b), ellipsoid_fn(f)
    hw, cw, hd = {"hips": 1}, {"chest": 1}, {"head": 1}

    tube(f, [(0, 0.01, 0.55), (0, 0.01, 0.64), (0, -0.01, 0.76), (0, 0, 0.90), (0, 0, 1.01)],
         [0.07, 0.125, 0.135, 0.165, 0.07], [hw, hw, {"spine": 1}, cw, cw], blue, 24)
    tube(f, [(0, 0, 0.97), (0, 0, 1.10)], [0.065, 0.065], [cw, hd], blue)
    cone(f, (0, 0.10, 0.66), (0, 0.36, 0.76), 0.055, blue, hw, 14, bend=(0, 0, -0.04))
    furball((0, 0.01, 1.27), (0.245, 0.225, 0.22), blue, hd, 32, 22)
    for s in (1, -1):
        cone(f, (s * 0.13, -0.02, 1.42), (s * 0.24, -0.02, 1.64), 0.085, blue, hd, 14)
        cone(b, (s * 0.142, -0.075, 1.445), (s * 0.215, -0.065, 1.585), 0.045, tan, hd, 14)
        # Heavy brow, part of the fur.
        furball((s * 0.085, -0.190, 1.385 + 0.008 * s), (0.105, 0.060, 0.036), blue, hd,
                rot=Matrix.Rotation(math.radians(-17 * s), 3, "Y"))
    for z, spread, length, count, drop in ((1.45, 0.09, 0.40, 3, 0.02), (1.33, 0.16, 0.48, 4, 0.08),
                                           (1.19, 0.14, 0.40, 3, 0.11)):
        for i in range(count):
            x = -spread + 2 * spread * i / (count - 1)
            cone(f, (x, 0.11, z), (x * 1.7, 0.11 + length, z - drop), 0.11, blue, hd, 16,
                 bend=(0, 0, 0.085))
    for s, side in ((1, "L"), (-1, "R")):
        sh, el, wr = P.mirror(P.SHOULDER, s), P.mirror(P.ELBOW, s), P.mirror(P.WRIST, s)
        ua, fa, ha = f"upper_arm.{side}", f"forearm.{side}", f"hand.{side}"
        tube(f, [V((s * 0.12, 0, 0.93)), sh, sh.lerp(el, 0.5), el, el.lerp(wr, 0.5), wr],
             [0.065, 0.050, 0.043, 0.038, 0.040, 0.034],
             [cw, {ua: .8, "chest": .2}, {ua: 1}, {ua: .5, fa: .5}, {fa: 1}, {fa: 1}], blue)
        hp, kn, an = P.mirror(P.THIGH, s), P.mirror(P.KNEE, s), P.mirror(P.ANKLE, s)
        th, sn, ft = f"thigh.{side}", f"shin.{side}", f"foot.{side}"
        tube(f, [hp + V((-s * 0.02, 0, 0.04)), hp.lerp(kn, 0.4), kn, kn.lerp(an, 0.5), an],
             [0.085, 0.063, 0.045, 0.046, 0.040],
             [{"hips": .7, th: .3}, {th: 1}, {th: .5, sn: .5}, {sn: 1}, {sn: 1}], blue)

    body = f.make("Hedgehog", smooth=True, sharp_angle=180)
    body = fuse(body, 0.010, 0.3)
    for poly in body.data.polygons:
        poly.use_smooth = True
    colour = body.data.color_attributes.get("Col") or body.data.color_attributes.new("Col", "FLOAT_COLOR", "CORNER")
    for loop, data in zip(body.data.loops, colour.data):
        co = body.data.vertices[loop.vertex_index].co
        v = 0.9 + 0.35 * noise.noise(co * 14) - 0.2 * max(min(co.y * 2.5, 1), 0)
        data.color = (v, v, v, 1)
    fur = add_fur(body, blue, 7000, 0.045)

    # Face.
    ball((0, -0.070, 0.80), (0.108, 0.100, 0.150), tan, {"spine": .6, "chest": .4})
    ball((0, -0.170, 1.170), (0.160, 0.105, 0.090), tan, hd)
    ball((0, -0.283, 1.212), (0.040, 0.034, 0.029), black, hd)
    tube(b, [(-0.075, -0.258, 1.148), (-0.010, -0.275, 1.124), (0.062, -0.268, 1.136),
             (0.115, -0.232, 1.180)], [0.003, 0.009, 0.009, 0.003], [hd] * 4, black, 8)
    for s in (1, -1):
        ball((s * 0.076, -0.180, 1.298), (0.088, 0.062, 0.100), sclera, hd)
        ball((s * 0.062, -0.238, 1.292), (0.043, 0.016, 0.056), iris, hd)
        ball((s * 0.060, -0.249, 1.284), (0.030, 0.008, 0.038), iris_in, hd)
        ball((s * 0.059, -0.254, 1.290), (0.020, 0.007, 0.030), black, hd)
        ball((s * 0.046, -0.262, 1.314), (0.010, 0.004, 0.012), sclera, hd, 10, 8)

    for s, side in ((1, "L"), (-1, "R")):
        el, wr = P.mirror(P.ELBOW, s), P.mirror(P.WRIST, s)
        fa, ha = f"forearm.{side}", f"hand.{side}"
        ft, sn = f"foot.{side}", f"shin.{side}"
        d = (wr - el).normalized()
        across = d.orthogonal().normalized()
        # Cuffed glove with real fingers.
        tube(b, [wr - d * 0.045, wr - d * 0.02, wr + d * 0.015], [0.052, 0.068, 0.046],
             [{fa: .6, ha: .4}, {ha: 1}, {ha: 1}], white, 24)
        pc = P.palm(s)
        ball(pc, (0.070, 0.074, 0.072), white, {ha: 1})
        for k, y in enumerate((-0.050, -0.012, 0.028)):
            root = pc + V((s * 0.02, y, -0.02))
            tube(b, [root, root + d * 0.055, root + d * 0.085 + V((-s * 0.025, -0.008, 0))],
                 [0.028, 0.026, 0.020], [{ha: 1}] * 3, white, 12)
        tube(b, [pc + V((-s * 0.02, -0.05, 0.02)), pc + V((-s * 0.055, -0.092, 0.005)),
                 pc + V((-s * 0.062, -0.105, -0.035))], [0.032, 0.028, 0.020], [{ha: 1}] * 3, white, 12)
        # Sock cuff and a performance sneaker.
        an = P.mirror(P.ANKLE, s)
        tube(b, [an + V((0, 0, 0.02)), an + V((0, 0, 0.05)), an + V((0, 0, 0.085))], [0.060, 0.070, 0.052],
             [{ft: .7, sn: .3}, {ft: .3, sn: .7}, {sn: 1}], white, 24)
        x = s * 0.145
        ball((x, -0.035, 0.080), (0.088, 0.130, 0.072), red, {ft: 1}, 28, 16)
        ball((x, -0.150, 0.066), (0.094, 0.100, 0.058), red, {ft: 1}, 28, 16)
        ball((x, -0.085, 0.030), (0.102, 0.190, 0.030), rubber, {ft: 1}, 32, 10, power=0.85)
        ball((x, -0.085, 0.012), (0.096, 0.182, 0.013), black, {ft: 1}, 32, 8, power=0.85)
        tube(b, [(x - 0.088, -0.07, 0.085), (x - 0.055, -0.078, 0.140), (x, -0.082, 0.156),
                 (x + 0.055, -0.078, 0.140), (x + 0.088, -0.07, 0.085)], [0.017] * 5, [{ft: 1}] * 5, rubber, 12)
        ball((x + s * 0.095, -0.072, 0.092), (0.016, 0.030, 0.030), gold, {ft: 1})
    rest = b.make("HedgehogParts", smooth=True, sharp_angle=70)
    return join([body, fur, rest], "Hedgehog")


# ---------------------------------------------------------------- stilts guy
def stilts_mesh():
    """A regular guy in the field's own style. The only odd thing is the stilts."""
    mat("Skin", "c98e6c", grain="skin")
    mat("SkinDark", "a9704f", grain="skin")
    mat("TeamPrimary", "55657d", grain="cloth")
    mat("TeamSecondary", "c9c2a8", grain="cloth")
    mat("Pants", "9b978a", grain="cloth")
    original = P.face_image

    def mustached():
        img = original()
        w, h = img.size
        px = list(img.pixels)
        for row, x0, x1 in ((28, 17, 30), (29, 15, 32), (30, 15, 18), (30, 29, 32)):
            for x in range(x0, x1 + 1):
                i = ((h - 1 - row) * w + x) * 4
                px[i:i + 3] = [0.24, 0.15, 0.10]
        img.pixels = px
        img.pack()
        return img

    P.face_image = mustached
    ob = P.build_mesh()
    P.face_image = original
    bpy.data.materials["Face"].name = "StiltsFace"  # the gremlin paints its own
    # Grown-up proportions, then lifted onto the stilts.
    head = ob.vertex_groups["head"].index
    pivot = V((0, 0, 1.06))
    for v in ob.data.vertices:
        if len(v.groups) == 1 and v.groups[0].group == head:
            v.co = pivot + (v.co - pivot) * 0.86
        v.co.z += STILT

    wood = mat("StiltWood", "9a7146", grain="wood")
    strap = mat("Strap", "4a3120", grain="leather")
    b = Builder()
    for s, side in ((1, "L"), (-1, "R")):
        w = {f"stilt.{side}": 1}
        x = s * 0.142
        b.box((x, -0.03, STILT - 0.015), (0.17, 0.27, 0.04), wood, w)
        b.box((x, 0.01, STILT / 2), (0.075, 0.085, STILT), wood, w)
        b.box((x, -0.01, 0.025), (0.13, 0.16, 0.05), strap, w)
        # Diagonal brace and two leather straps over the shoe.
        b.box((x, -0.02, STILT - 0.17), (0.04, 0.045, 0.34), wood, w,
              Matrix.Rotation(math.radians(-22), 3, "X"))
        for y in (-0.09, 0.02):
            b.box((x, y, STILT + 0.13), (0.195, 0.035, 0.022), strap, {f"foot.{side}": 1})
    stilts = b.make("Stilts", smooth=False)
    bpy.ops.object.select_all(action="DESELECT")
    stilts.select_set(True)
    ob.select_set(True)
    bpy.context.view_layer.objects.active = ob
    bpy.ops.object.join()
    ob.name = "StiltsGuy"
    return ob


# ---------------------------------------------------------------- gremlin
GREMLIN_JOINTS = dict(
    HIPS=(0, 0, 0.34), SPINE=(0, 0, 0.42), CHEST=(0, 0, 0.52), NECK=(0, 0, 0.66),
    SHOULDER=(0.22, 0, 0.60), ELBOW=(0.34, 0.015, 0.44), WRIST=(0.45, 0, 0.28),
    THIGH=(0.14, 0, 0.32), KNEE=(0.19, -0.012, 0.20), ANKLE=(0.20, 0, 0.08), TOE=(0.21, -0.15, 0.04))
MOUTH = V((0, -0.19, 0.775))
PURPLE = "8a5bb0"


def gremlin_face():
    """Big shiny eyes, a tiny grin and one fang, painted like the other faces."""
    w, h = 48, 40
    rnd = random.Random(3)
    base = tuple(int(PURPLE[i:i + 2], 16) for i in (0, 2, 4))
    px = [[base] * w for _ in range(h)]

    def paint(x, y, c, t=1.0):
        if 0 <= x < w and 0 <= y < h:
            px[y][x] = tuple(px[y][x][i] + (c[i] - px[y][x][i]) * t for i in range(3))

    def oval(cx, cy, rx, ry, c, t=1.0):
        for y in range(h):
            for x in range(w):
                if ((x - cx) / rx) ** 2 + ((y - cy) / ry) ** 2 <= 1:
                    paint(x, y, c, t)

    for y in range(h):
        for x in range(w):
            paint(x, y, (60, 34, 96), 0.45 * (abs(x - 23.5) / 23.5) ** 3)
            paint(x, y, (255, 235, 255) if rnd.random() > .5 else (40, 20, 60), 0.05)
    oval(23.5, 29, 13, 8, (188, 150, 205), 0.55)  # pale muzzle
    for cx in (13, 34):
        oval(cx, 17, 8.5, 9.5, (50, 24, 70))
        oval(cx, 17.5, 7.2, 8.2, (250, 244, 225))
        oval(cx + (1 if cx < 24 else -1), 18, 5.4, 6.6, (240, 170, 40))
        oval(cx + (1 if cx < 24 else -1), 18.5, 3.6, 4.8, (30, 16, 34))
        oval(cx - 1.5, 15, 1.8, 1.8, (255, 255, 255))
        oval(cx + 2.5, 21, 0.9, 0.9, (255, 255, 255))
        oval(cx + (-6 if cx < 24 else 6), 28, 4, 2.4, (225, 110, 150), 0.55)  # blush
    for x in range(17, 31):
        y = 30 + round(2.5 * (1 - ((x - 23.5) / 6.5) ** 2))
        paint(x, y, (52, 18, 50))
        paint(x, y + 1, (52, 18, 50), 0.6)
    for x, y in ((27, 33), (28, 33), (27, 34)):
        paint(x, y, (250, 244, 225))
    img = bpy.data.images.new("gremlin_face", w, h, alpha=True)
    flat = []
    for row in reversed(px):
        for c in row:
            flat.extend([c[0] / 255, c[1] / 255, c[2] / 255, 1.0])
    img.pixels = flat
    img.pack()
    return img


def gremlin_mesh():
    """The house style: faceted, painted and baked, like everyone ordinary."""
    skin = mat("GremlinSkin", PURPLE, grain="skin")
    belly = mat("GremlinBelly", "c3a3d0", grain="skin")
    deep = mat("GremlinDark", "5b3782", grain="skin")
    horn = mat("GremlinHorn", "e8d6a8", grain="wood")
    pink = mat("GremlinTongue", "d9628c", grain="skin")
    b = Builder()
    ball = ellipsoid_fn(b)
    cw, hw, hd = {"chest": 1}, {"hips": 1}, {"head": 1}
    low = {"spine": .6, "hips": .4}

    # Round little body.
    b.loft([{"c": (0, 0.01, 0.22), "r": (0.10, 0.09), "w": hw},
            {"c": (0, 0.01, 0.30), "r": (0.21, 0.18), "w": hw},
            {"c": (0, 0.0, 0.44), "r": (0.235, 0.21), "w": low},
            {"c": (0, 0.0, 0.58), "r": (0.205, 0.175), "w": cw},
            {"c": (0, 0.0, 0.70), "r": (0.10, 0.09), "w": {"chest": .5, "head": .5}}],
           skin, segments=18)
    ball((0, -0.125, 0.42), (0.165, 0.115, 0.165), belly, low)
    cone(b, (0, 0.17, 0.32), (0, 0.40, 0.47), 0.065, deep, hw, bend=(0, 0.02, -0.06))

    # Oversized head with a painted face.
    first = len(b.faces)
    b.loft([{"c": (0, -0.02, 0.690), "r": (0.09, 0.09), "w": hd},
            {"c": (0, -0.02, 0.750), "r": (0.245, 0.215), "w": hd},
            {"c": (0, -0.01, 0.860), "r": (0.285, 0.240), "w": hd},
            {"c": (0, 0.00, 0.990), "r": (0.250, 0.220), "w": hd},
            {"c": (0, 0.01, 1.075), "r": (0.130, 0.120), "w": hd}], skin, segments=18, power=1.25)
    saved = P.FACE_X, P.FACE_Z, P.face_image
    P.FACE_X, P.FACE_Z, P.face_image = (-0.225, 0.225), (0.700, 1.065), gremlin_face
    P.paint_face(b, first)
    P.FACE_X, P.FACE_Z, P.face_image = saved
    for s in (1, -1):
        cone(b, (s * 0.12, 0.0, 1.035), (s * 0.20, 0.01, 1.185), 0.055, horn, hd, 6)
        # Huge floppy ears.
        cone(b, (s * 0.245, 0.01, 0.935), (s * 0.52, 0.03, 0.985), 0.105, skin, hd, 8, bend=(0, 0, 0.035))
        cone(b, (s * 0.270, -0.035, 0.935), (s * 0.46, -0.01, 0.970), 0.060, belly, hd, 6, bend=(0, 0, 0.025))

    joints = {k: V(v) for k, v in GREMLIN_JOINTS.items()}
    for s, side in ((1, "L"), (-1, "R")):
        sh, el, wr = (P.mirror(joints[k], s) for k in ("SHOULDER", "ELBOW", "WRIST"))
        ua, fa, ha = f"upper_arm.{side}", f"forearm.{side}", f"hand.{side}"
        tube(b, [sh - (el - sh) * 0.35, sh, el, wr], [0.070, 0.072, 0.052, 0.050],
             [cw, {ua: 1}, {ua: .5, fa: .5}, {fa: .5, ha: .5}], skin, 12)
        d = (wr - el).normalized()
        pc = wr + d * 0.06
        ball(pc, (0.085, 0.092, 0.080), deep, {ha: 1})
        for dx in (-0.048, 0.0, 0.048):
            ball(pc + d * 0.075 + V((dx, -0.035, 0)), (0.028, 0.040, 0.034), deep, {ha: 1})

        hp, kn, an = (P.mirror(joints[k], s) for k in ("THIGH", "KNEE", "ANKLE"))
        th, sn, ft = f"thigh.{side}", f"shin.{side}", f"foot.{side}"
        tube(b, [hp, kn, an], [0.105, 0.070, 0.052], [{"hips": .5, th: .5}, {th: .5, sn: .5}, {sn: .5, ft: .5}],
             skin, 12)
        x = s * 0.205
        ball((x, -0.06, 0.045), (0.095, 0.145, 0.050), deep, {ft: 1})

    # The tongue starts inside the mouth; its bone stretches it out.
    tw, tip = {"tongue": 1}, {"tongue_tip": 1}
    tube(b, [MOUTH, MOUTH + V((0, -0.025, 0)), MOUTH + V((0, -0.05, 0))], [0.040] * 3, [tw] * 3, pink, 12)
    ball(MOUTH + V((0, 0.035, 0)), (0.050, 0.050, 0.040), pink, tip)
    return b.make("Gremlin", smooth=False)


# ---------------------------------------------------------------- rigs
def table_for(kind):
    saved = {k: getattr(P, k) for k in GREMLIN_JOINTS}
    if kind == "gremlin":
        for k, v in GREMLIN_JOINTS.items():
            setattr(P, k, V(v))
    table = P.bone_table()
    if kind == "gremlin":
        table["head"] = ("chest", V((0, 0, 0.66)), V((0, 0, 1.0)))
        table["tongue"] = ("head", MOUTH, MOUTH + V((0, -0.05, 0)))
        table["tongue_tip"] = ("head", MOUTH, MOUTH + V((0, -0.05, 0)))
    if kind == "stilts":
        up = V((0, 0, STILT))
        table = {n: (p, h + up if n != "root" else h, t + up if n != "root" else t)
                 for n, (p, h, t) in table.items()}
        for s, side in ((1, "L"), (-1, "R")):
            ankle = table[f"foot.{side}"][1]
            table[f"stilt.{side}"] = (f"foot.{side}", ankle, ankle - V((0, 0, 0.3)))
    return table, saved


def retarget(kind, p):
    """Move the player's hand and foot targets to suit a different body."""
    p = {k: v.copy() for k, v in p.items()}
    if kind == "gremlin":
        for side in ("L", "R"):
            h, f = p[f"hand{side}"], p[f"foot{side}"]
            h.x *= 1.05
            h.y -= 0.14
            h.z -= 0.34
            f.x *= 1.3
    if kind == "stilts":
        for side in ("L", "R"):
            p[f"hand{side}"].z += STILT
            p[f"foot{side}"].z += STILT
        p["off"].z += STILT
    return p


def tongue_amount(frame):
    """Catch: lash out by frame 8, hold, reel in by 18."""
    keys = ((0, 0), (4, 0), (8, 1), (11, 1), (18, 0), (32, 0))
    for (f0, a), (f1, c) in zip(keys, keys[1:]):
        if f0 <= frame <= f1:
            return a + (c - a) * (frame - f0) / (f1 - f0)
    return 0


def key(arm, kind, table, p, at, name):
    R, H = P.solve(p, table)
    if kind == "stilts":  # solve() measures hips from the player's height
        for side in ("L", "R"):
            yaw = p[f"toe{side}"][0]
            H[f"stilt.{side}"] = H[f"foot.{side}"]
            R[f"stilt.{side}"] = P.rot(yaw)
    if kind == "gremlin":
        for bone in ("tongue", "tongue_tip"):
            R[bone] = R["head"]
            H[bone] = H["head"] + R["head"] @ (table[bone][1] - table["head"][1])
    out = tongue_amount(at) if kind == "gremlin" and name == "catch" else 0
    for bone, (parent, head, _) in table.items():
        pb = arm.pose.bones[bone]
        pb.rotation_mode = "QUATERNION"
        rest = arm.data.bones[bone].matrix_local.to_3x3()
        pr = R[parent] if parent else Matrix.Identity(3)
        q = (rest.inverted() @ (pr.inverted() @ R[bone]) @ rest).to_quaternion()
        prev = pb.get("_q")
        if prev and q.dot(Quaternion(prev)) < 0:
            q.negate()
        pb["_q"] = list(q)
        pb.rotation_quaternion = q
        pb.keyframe_insert("rotation_quaternion", frame=at)
        if bone == "hips":
            pb.location = rest.inverted() @ (H["hips"] - head)
            pb.keyframe_insert("location", frame=at)
        if bone == "tongue":
            pb.scale = (1, 1 + 23 * out, 1)  # bone Y runs along the tongue
            pb.keyframe_insert("scale", frame=at)
        if bone == "tongue_tip":
            pb.location = rest.inverted() @ V((0, -0.05 * 23 * out, 0))
            pb.keyframe_insert("location", frame=at)


def hips_fix(kind, table, p):
    """solve() roots the hips at the player's hip height; correct for other bodies."""
    if kind == "gremlin":
        p["off"] = p["off"] + (table["hips"][1] - P.HIPS)
    return p


def all_fours():
    """The gremlin's own idle, run and catch: down on his hands like a puppy."""
    def down(**kw):
        args = dict(off=(0, 0.16, -0.01), hips=(0, 68, 0), chest=(0, 72, 0), head=(0, -4, 0),
                    handL=(0.23, -0.27, 0.11), handR=(-0.23, -0.27, 0.11),
                    fistL=(0.2, -1, -0.2), fistR=(-0.2, -1, -0.2), gripL=(1, 0, 0), gripR=(-1, 0, 0),
                    elbowL=(1, 0.6, 0), elbowR=(-1, 0.6, 0),
                    footL=(0.25, 0.22, 0.08), footR=(-0.25, 0.22, 0.08),
                    kneeL=(0.7, -1, 0), kneeR=(-0.7, -1, 0))
        args.update(kw)
        return P.pose(**args)

    rest = down()
    pant = down(off=(0, 0.16, -0.035), head=(0, 3, 0))

    def trot(s):
        return down(off=(0, 0.16, 0.02), hips=(-6 * s, 68, 0),
                    handL=(0.21, -0.27 - 0.13 * s, 0.11), handR=(-0.21, -0.27 + 0.13 * s, 0.11),
                    footL=(0.23, 0.22 + 0.14 * s, 0.09), footR=(-0.23, 0.22 - 0.14 * s, 0.09))

    def hop(s):
        return down(off=(0, 0.16, 0.08), head=(0, -10, 0),
                    handL=(0.21, -0.27, 0.11 if s > 0 else 0.24), handR=(-0.21, -0.27, 0.24 if s > 0 else 0.11),
                    footL=(0.23, 0.22, 0.20 if s > 0 else 0.09), footR=(-0.23, 0.22, 0.09 if s > 0 else 0.20))

    crouch = down(off=(0, 0.21, -0.05), head=(0, -12, 0))
    lunge = down(off=(0, 0.08, 0.02), head=(0, -2, 0))
    return {"idle": [(0, rest), (20, pant), (40, rest)],
            "run": [(0, trot(1)), (4, hop(1)), (8, trot(-1)), (12, hop(-1)), (16, trot(1))],
            "catch": [(0, rest), (5, crouch), (8, lunge), (12, lunge), (20, rest), (32, rest)]}


def animate(arm, kind, table):
    arm.animation_data_create()
    made = {}
    clips = P.animations()
    fours = all_fours() if kind == "gremlin" else {}
    clips.update(fours)
    for name, keys in clips.items():
        action = bpy.data.actions.new(name)
        arm.animation_data.action = action
        for pb in arm.pose.bones:
            if "_q" in pb:
                del pb["_q"]
        looping = name in ("idle", "run", "bat_idle")
        end = keys[-1][0]
        for f in range(end + 1):
            g = f
            for (f0, a), (f1, c) in zip(keys, keys[1:]):
                if f0 <= g <= f1:
                    break
            t = (g - f0) / (f1 - f0)
            if name != "run" and (looping or f1 - f0 > 5):
                t = t * t * (3 - 2 * t)
            p = P.mix(a, c, t)
            if name not in fours:
                p = retarget(kind, p)
            p = hips_fix(kind, table, p)
            key(arm, kind, table, p, f, name)
        made[name] = (action, end)
    arm.animation_data.action = None
    for name, (action, _) in made.items():
        track = arm.animation_data.nla_tracks.new()
        track.name = name
        strip = track.strips.new(name, 0, action)
        strip.name = name
        track.mute = True
    return made


def build(kind):
    """Returns (armature, mesh, animations) in the current scene."""
    mesh = {"hedgehog": hedgehog_mesh, "stilts": stilts_mesh, "gremlin": gremlin_mesh}[kind]()
    table, saved = table_for(kind)
    original = P.bone_table
    P.bone_table = lambda: table
    arm = P.build_armature()
    P.bone_table = original
    for k, v in saved.items():
        setattr(P, k, v)
    mesh.parent = arm
    mesh.modifiers.new("skin", "ARMATURE").object = arm
    made = animate(arm, kind, table)
    return arm, mesh, made


def main():
    for kind in ("hedgehog", "stilts", "gremlin"):
        reset()
        bpy.context.scene.render.fps = P.FPS
        arm, mesh, _ = build(kind)
        for track in arm.animation_data.nla_tracks:
            track.mute = False
        for pb in arm.pose.bones:
            pb.matrix_basis.identity()
        export_glb(os.path.join(OUT, f"{kind}.glb"), [arm, mesh], animations=True)
        print("BUILT", kind)


if __name__ == "__main__":
    main()
