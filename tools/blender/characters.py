"""Three test characters, each pasted in from its own "source medium".

blender -b -P characters.py            builds every character and their props
blender -b -P characters.py -- pierrot  builds just the ones named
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

import barge_rig
import blobber
import butterfingers
import entity
import goose
import log_guy
import player as P
import ghost
import grok
import home_run
import occasius
import pierrot
import seamus
import sterling
import tratchuar
import wilbur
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


def join(objects, name):
    bpy.ops.object.select_all(action="DESELECT")
    for o in objects:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objects[0]
    bpy.ops.object.join()
    objects[0].name = name
    return objects[0]


def hedgehog_mesh():
    """A modern mascot: smooth, clean and saturated, lit like everything else."""
    blue = glossy("Fur", "1760e8", 0.4, tinted=True)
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

    tube(f, [(0, 0.01, 0.55), (0, 0.01, 0.64), (0, -0.01, 0.76), (0, 0, 0.89), (0, 0, 0.965), (0, 0, 1.02)],
         [0.07, 0.125, 0.135, 0.160, 0.125, 0.060], [hw, hw, {"spine": 1}, cw, cw, cw], blue, 24)
    tube(f, [(0, 0, 0.97), (0, 0, 1.10)], [0.065, 0.065], [cw, hd], blue)
    cone(f, (0, 0.10, 0.66), (0, 0.36, 0.76), 0.055, blue, hw, 14, bend=(0, 0, -0.04))
    furball((0, 0.0, 1.29), (0.275, 0.255, 0.250), blue, hd, 36, 24)
    for s in (1, -1):
        cone(f, (s * 0.14, -0.03, 1.47), (s * 0.23, -0.05, 1.67), 0.090, blue, hd, 16)
        cone(b, (s * 0.150, -0.085, 1.490), (s * 0.212, -0.090, 1.615), 0.047, tan, hd, 16)
    # Three big quills down the middle and two on each side, curving down at the tips.
    for base, tip, radius in (((0, 0.06, 1.46), (0, 0.55, 1.42), 0.135), ((0, 0.12, 1.32), (0, 0.62, 1.19), 0.135),
                              ((0, 0.10, 1.18), (0, 0.45, 0.99), 0.115),
                              ((0.14, 0.08, 1.38), (0.30, 0.46, 1.27), 0.115), ((-0.14, 0.08, 1.38), (-0.30, 0.46, 1.27), 0.115),
                              ((0.13, 0.08, 1.21), (0.26, 0.38, 1.05), 0.095), ((-0.13, 0.08, 1.21), (-0.26, 0.38, 1.05), 0.095)):
        cone(f, base, tip, radius, blue, hd, 20, bend=(0, -0.01, 0.075))
    for s, side in ((1, "L"), (-1, "R")):
        sh, el, wr = P.mirror(P.SHOULDER, s), P.mirror(P.ELBOW, s), P.mirror(P.WRIST, s)
        ua, fa, ha = f"upper_arm.{side}", f"forearm.{side}", f"hand.{side}"
        tube(b, [V((s * 0.07, 0, 0.895)), sh.lerp(el, 0.12), sh.lerp(el, 0.55), el, el.lerp(wr, 0.5), wr],
             [0.050, 0.050, 0.043, 0.042, 0.047, 0.040],
             [cw, {ua: .8, "chest": .2}, {ua: 1}, {ua: .5, fa: .5}, {fa: 1}, {fa: 1}], tan, 20)
        hp, kn, an = P.mirror(P.THIGH, s), P.mirror(P.KNEE, s), P.mirror(P.ANKLE, s)
        th, sn, ft = f"thigh.{side}", f"shin.{side}", f"foot.{side}"
        tube(f, [hp + V((-s * 0.02, 0, 0.04)), hp.lerp(kn, 0.4), kn, kn.lerp(an, 0.5), an],
             [0.085, 0.063, 0.045, 0.046, 0.040],
             [{"hips": .7, th: .3}, {th: 1}, {th: .5, sn: .5}, {sn: 1}, {sn: 1}], blue)

    body = f.make("Hedgehog", smooth=True, sharp_angle=180)
    body = fuse(body, 0.008, 0.25)
    for poly in body.data.polygons:
        poly.use_smooth = True
    colour = body.data.color_attributes.get("Col") or body.data.color_attributes.new("Col", "FLOAT_COLOR", "CORNER")
    for loop, data in zip(body.data.loops, colour.data):
        co = body.data.vertices[loop.vertex_index].co
        v = 1.0 - 0.25 * max(min(co.y * 2.5, 1), 0)
        data.color = (v, v, v, 1)

    # Face.
    ball((0, -0.070, 0.80), (0.108, 0.100, 0.150), tan, {"spine": .6, "chest": .4})
    ball((0, -0.180, 1.180), (0.170, 0.110, 0.095), tan, hd)
    ball((0, -0.305, 1.222), (0.042, 0.036, 0.030), black, hd)
    tube(b, [(0.000, -0.287, 1.142), (0.045, -0.284, 1.138), (0.092, -0.262, 1.160), (0.112, -0.245, 1.182)],
         [0.003, 0.007, 0.006, 0.002], [hd] * 4, black, 8)
    for s in (1, -1):
        ball((s * 0.074, -0.205, 1.320), (0.100, 0.066, 0.112), sclera, hd, 32, 22)
        ball((s * 0.062, -0.268, 1.308), (0.047, 0.016, 0.064), iris, hd)
        ball((s * 0.060, -0.280, 1.302), (0.032, 0.008, 0.045), iris_in, hd)
        ball((s * 0.059, -0.285, 1.306), (0.022, 0.007, 0.034), black, hd)
        ball((s * 0.044, -0.293, 1.332), (0.012, 0.005, 0.015), sclera, hd, 10, 8)
        tube(b, [(s * 0.012, -0.262, 1.428), (s * 0.080, -0.266, 1.450), (s * 0.165, -0.212, 1.440)],
             [0.014, 0.019, 0.007], [hd] * 3, blue, 12)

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
    return join([body, rest], "Hedgehog")


# ---------------------------------------------------------------- stilts guy
def stilts_mesh():
    """A regular guy in the field's own style. The only odd thing is the stilts."""
    mat("Skin", "c98e6c", grain="skin")
    mat("SkinDark", "a9704f", grain="skin")
    mat("TeamPrimary", "55657d", grain="cloth")
    mat("TeamSecondary", "c9c2a8", grain="cloth")
    mat("Pants", "9b978a", grain="cloth")
    ob = P.build_mesh()  # the house-style regular guy
    bpy.data.materials["Face"].name = "StiltsFace"  # the gremlin paints its own
    for v in ob.data.vertices:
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
    HIPS=(0, 0, 0.32), SPINE=(0, 0, 0.42), CHEST=(0, 0, 0.54), NECK=(0, 0, 0.74),
    SHOULDER=(0.31, 0, 0.58), ELBOW=(0.48, 0.015, 0.39), WRIST=(0.64, 0, 0.21),
    THIGH=(0.14, 0, 0.30), KNEE=(0.18, -0.012, 0.20), ANKLE=(0.19, 0, 0.09), TOE=(0.20, -0.15, 0.04))
MOUTH = V((0, -0.27, 0.47))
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

    # One big faceted ball: head and body together, with the face painted on the front.
    b.detail, b.boxy = True, 1.0
    first = len(b.faces)
    b.ball((0, 0.0, 0.57), (0.37, 0.34, 0.35), skin, 16, 11, cw)
    saved = P.FACE_X, P.FACE_Z, P.face_image
    P.FACE_X, P.FACE_Z, P.face_image = (-0.29, 0.29), (0.335, 0.865), gremlin_face
    P.paint_face(b, first)
    P.FACE_X, P.FACE_Z, P.face_image = saved
    b.ball((0, -0.205, 0.335), (0.19, 0.11, 0.10), belly, 12, 8, low)
    b.detail, b.boxy = False, 0.55
    cone(b, (0, 0.28, 0.40), (0, 0.50, 0.54), 0.070, deep, cw, bend=(0, 0.02, -0.06))
    for s in (1, -1):
        cone(b, (s * 0.15, 0.0, 0.86), (s * 0.24, 0.01, 1.04), 0.062, horn, cw, 6)
        # Huge floppy ears.
        cone(b, (s * 0.31, 0.02, 0.74), (s * 0.62, 0.04, 0.83), 0.115, skin, cw, 8, bend=(0, 0, 0.035))
        cone(b, (s * 0.34, -0.030, 0.74), (s * 0.55, -0.01, 0.81), 0.065, belly, cw, 6, bend=(0, 0, 0.025))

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
    tube(b, [MOUTH, MOUTH + V((0, -0.025, 0)), MOUTH + V((0, -0.05, 0))], [0.045] * 3, [tw] * 3, pink, 12)
    ball(MOUTH, (0.060, 0.055, 0.048), pink, tip)
    return b.make("Gremlin", smooth=False)


# ---------------------------------------------------------------- rigs
# Lower, narrower shoulders than the player's, so the arms leave the body cleanly.
HEDGEHOG_JOINTS = dict(SHOULDER=(0.155, 0, 0.895), ELBOW=(0.315, 0.015, 0.725), WRIST=(0.485, 0, 0.560))


def table_for(kind):
    joints = {"gremlin": GREMLIN_JOINTS, "hedgehog": HEDGEHOG_JOINTS, "triple_t": log_guy.JOINTS,
              "entity": entity.JOINTS,
              "butterfingers": butterfingers.JOINTS, "occasius": occasius.JOINTS,
              "barge": barge_rig.JOINTS,
              "goose": goose.JOINTS, "grok": grok.JOINTS, "blobber": blobber.JOINTS}.get(kind, {})
    saved = {k: getattr(P, k) for k in joints}
    for k, v in joints.items():
        setattr(P, k, V(v))
    table = P.bone_table()
    if kind == "gremlin":
        table["head"] = ("chest", V((0, 0, 0.74)), V((0, 0, 0.92)))
        table["tongue"] = ("chest", MOUTH, MOUTH + V((0, -0.05, 0)))
        table["tongue_tip"] = ("chest", MOUTH, MOUTH + V((0, -0.05, 0)))
    if kind == "entity":
        table["head"] = ("chest", V(entity.JOINTS["NECK"]), entity.HEAD_TOP)
    if kind == "barge":
        table["head"] = ("chest", V(barge_rig.JOINTS["NECK"]), barge_rig.HEAD_TOP)
    if kind == "butterfingers":
        table["head"] = ("chest", V(butterfingers.JOINTS["NECK"]), butterfingers.HEAD_TOP)
    if kind == "goose":
        table["head"] = ("chest", V(goose.JOINTS["NECK"]), goose.HEAD_TOP)
        table["jaw"] = ("head", *goose.JAW)
    if kind == "sterling":
        sterling.add_sockets(table)
    if kind == "wilbur":  # he bats one-handed, with his human hand
        palm = P.palm(1)
        table["bat_socket"] = ("hand.L", palm, palm + V((0, -0.08, 0)))
    if kind == "blobber":
        table = blobber.extra_bones(table)
    if kind == "grok":  # she bats with her only hand, the left
        table["bat_socket"] = ("hand.L", P.palm(1), P.palm(1) + V((0, -0.08, 0)))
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
    if kind == "entity":
        return entity.retarget(p)
    if kind == "blobber":
        return blobber.retarget(p)
    if kind == "butterfingers":
        return entity.retarget(p, butterfingers.SHOULDERS, (1.2, 1.4, 1.35, 1.6), 1.5, 1.6)
    if kind == "barge":  # her shoulders sit higher than the player's: carry the hands up with them
        p = {k: v.copy() for k, v in p.items()}
        lift = barge_rig.JOINTS["SHOULDER"][2] - entity.PLAYER_SHOULDERS.z
        for side in ("L", "R"):
            for k in (f"hand{side}", f"elbow{side}"):
                p[k].z += lift
        return p
    if kind == "goose":
        return goose.retarget(p)
    p = {k: v.copy() for k, v in p.items()}
    if kind == "gremlin":
        for side in ("L", "R"):
            h, f = p[f"hand{side}"], p[f"foot{side}"]
            if h.y < 0.1:
                h.y -= 0.22 * max(1 - (h.x / 0.55) ** 2, 0)
            h.x *= 1.15
            h.z -= 0.36
            f.x *= 1.3
    if kind == "tratchuar":  # hold things out past the beard
        for side in ("L", "R"):
            if p[f"hand{side}"].y < 0.1:
                p[f"hand{side}"].y -= 0.07
        if p["gripR"].y < -0.9 and abs(p["gripR"].x) < 0.1:  # hands at rest: hold the wand upright
            p["gripR"], p["fistR"] = V((-0.30, -0.40, 0.87)), V((0, -1, 0))
    if kind == "occasius":  # keep arms and legs clear of all that plate
        for s, side in ((1, "L"), (-1, "R")):
            h = p[f"hand{side}"]
            if h.y < 0.1:
                h.y -= 0.15 * max(1 - (h.x / 0.60) ** 2, 0.25)
            h.x *= 1.08
            p[f"elbow{side}"].x += s * 0.5
            p[f"foot{side}"].x *= 1.15
    if kind == "triple_t":  # keep the hands outside the trunk
        for side in ("L", "R"):
            h = p[f"hand{side}"]
            if h.y < 0.1:
                h.y -= 0.11 * max(1 - (h.x / 0.40) ** 2, 0)
            p[f"foot{side}"].x *= 0.85
    if kind == "home_run":  # hold things out past the belly
        for side in ("L", "R"):
            h = p[f"hand{side}"]
            if h.y < 0.1:
                h.y -= (0.30 if h.z < 1.1 else 0.13) * max(1 - (h.x / 0.5) ** 2, 0.35)
            h.x *= 1.06
            p[f"elbow{side}"].x += (1 if side == "L" else -1) * 0.6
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
    if kind in ("wilbur", "grok"):
        R["bat_socket"] = R["hand.L"]
    if kind == "stilts":  # solve() measures hips from the player's height
        for side in ("L", "R"):
            yaw = p[f"toe{side}"][0]
            H[f"stilt.{side}"] = H[f"foot.{side}"]
            R[f"stilt.{side}"] = P.rot(yaw)
    for bone, (parent, head, _) in table.items():  # extra bones ride on their parent
        if bone not in R:
            R[bone] = R[parent]
            H[bone] = H[parent] + R[parent] @ (head - table[parent][1])
    if kind == "gremlin":
        for bone in ("tongue", "tongue_tip"):
            R[bone] = R["chest"]
            H[bone] = H["chest"] + R["chest"] @ (table[bone][1] - table["chest"][1])
    if kind == "goose":
        goose.jaw_pose(R, H, table, name, at)
    if kind == "sterling":  # the platter and the ball on it go wherever the right hand goes
        R["platter_socket"] = R["platter_ball"] = R["hand.R"]
    out = tongue_amount(at) if name == "tongue" else 0
    shown = 1.0 if out > 0 else 0.02  # tucked away to a speck the rest of the time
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
            pb.scale = (shown, 1 + 23 * out if out > 0 else shown, shown)  # bone Y runs along the tongue
            pb.keyframe_insert("scale", frame=at)
        if bone == "pseudopod":
            pb.scale = blobber.pod_scale(name)
            pb.keyframe_insert("scale", frame=at)
        if bone == "tongue_tip":
            pb.location = rest.inverted() @ V((0, -0.05 * (1 + 23 * out), 0))
            pb.keyframe_insert("location", frame=at)
            pb.scale = (shown, shown, shown)
            pb.keyframe_insert("scale", frame=at)


def hips_fix(kind, table, p):
    """solve() roots the hips at the player's hip height; correct for other bodies."""
    if kind in ("gremlin", "triple_t", "entity", "butterfingers", "goose", "barge", "blobber"):
        p["off"] = p["off"] + (table["hips"][1] - P.HIPS)
    return p


def animate(arm, kind, table):
    arm.animation_data_create()
    made = {}
    clips = P.animations()
    if kind == "gremlin":
        clips["tongue"] = clips["catch"]
    if kind == "tratchuar":
        clips.update(tratchuar.clips())
    if kind in ("occasius", "home_run"):  # the catchers' squat
        clips.update(occasius.clips())
    if kind == "grok":
        clips.update(grok.clips())
    if kind == "goose":
        clips.update(goose.clips())
    if kind == "sterling":
        clips.update(sterling.clips())
    if kind == "wilbur":
        clips.update(wilbur.clips(clips))
    for name, keys in clips.items():
        action = bpy.data.actions.new(name)
        arm.animation_data.action = action
        for pb in arm.pose.bones:
            if "_q" in pb:
                del pb["_q"]
        looping = name in ("idle", "run", "bat_idle", "crouch", "carry")
        end = keys[-1][0]
        for f in range(end + 1):
            g = f
            for (f0, a), (f1, c) in zip(keys, keys[1:]):
                if f0 <= g <= f1:
                    break
            t = (g - f0) / (f1 - f0)
            if name not in ("run", "carry") and (looping or f1 - f0 > 5):
                t = t * t * (3 - 2 * t)
            p = P.mix(a, c, t)
            p = retarget(kind, p)
            if kind == "grok":
                p = grok.retarget(p, name)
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
    table, saved = table_for(kind)  # the mesh is built around the same joints
    mesh = {"hedgehog": hedgehog_mesh, "stilts": stilts_mesh, "gremlin": gremlin_mesh,
            "triple_t": log_guy.mesh,
            "entity": entity.mesh,
            "butterfingers": butterfingers.mesh,
            "tratchuar": tratchuar.mesh,
            "seamus": seamus.mesh, "occasius": occasius.mesh, "ghost": ghost.mesh, "home_run": home_run.mesh,
            "goose": goose.mesh,
            "sterling": sterling.mesh,
            "wilbur": wilbur.mesh,
            "pierrot": pierrot.mesh,
            "barge": barge_rig.mesh,
            "grok": grok.mesh,
            "blobber": blobber.mesh}[kind]()
    original = P.bone_table
    P.bone_table = lambda: table
    P.ROLLS = sterling.rolls() if kind == "sterling" else {}
    arm = P.build_armature()
    P.bone_table = original
    P.ROLLS = {}
    for k, v in saved.items():
        setattr(P, k, v)
    mesh.parent = arm
    mesh.modifiers.new("skin", "ARMATURE").object = arm
    made = animate(arm, kind, table)
    return arm, mesh, made


KINDS = ("hedgehog", "stilts", "gremlin", "triple_t", "entity", "butterfingers", "tratchuar", "seamus", "occasius",
         "ghost", "goose", "sterling", "wilbur", "home_run", "pierrot", "barge", "grok", "blobber")


def main():
    only = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []  # blender -b -P characters.py -- pierrot
    for kind in KINDS:
        if only and kind not in only:
            continue
        reset()
        bpy.context.scene.render.fps = P.FPS
        arm, mesh, _ = build(kind)
        for track in arm.animation_data.nla_tracks:
            track.mute = False
        for pb in arm.pose.bones:
            pb.matrix_basis.identity()
        export_glb(os.path.join(OUT, f"{kind}.glb"), [arm, mesh], animations=True)
        print("BUILT", kind)
    if only:
        return
    reset()
    export_glb(os.path.join(OUT, "triple_t_bat.glb"), [log_guy.club()])
    reset()
    export_glb(os.path.join(OUT, "tratchuar_wand.glb"), [tratchuar.wand()])
    reset()
    export_glb(os.path.join(OUT, "ghost_bat.glb"), [ghost.bat()])
    reset()
    export_glb(os.path.join(OUT, "ghost_glove.glb"), [ghost.glove()])
    reset()
    export_glb(os.path.join(OUT, "goose_glove.glb"), [goose.glove()])
    reset()
    export_glb(os.path.join(OUT, "sterling_platter.glb"), [sterling.platter()])
    reset()
    export_glb(os.path.join(OUT, "sterling_glove.glb"), [sterling.glove()])


if __name__ == "__main__":
    main()
