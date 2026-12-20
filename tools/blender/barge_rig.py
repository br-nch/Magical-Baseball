"""Barge, from a supplied OBJ, fitted to the player's skeleton and animations.

The supplied mesh is not edited: it is imported, merged into one object, given
flat materials by part, and skinned to the standard bones. The skeleton's joints
are moved to sit inside the model (see JOINTS), so the shared animations play
on it the way they do on the other characters.

Set BARGE_OBJ to the .obj path, or leave it to default to art/source/barge.obj.
characters.py builds barge.glb from this (blender -b -P characters.py -- barge).
"""
import os

import bpy
import numpy as np
from mathutils import Vector

import player as P
from common import ROOT

V = Vector
SOURCE = os.environ.get("BARGE_OBJ", os.path.join(ROOT, "art", "source", "barge.obj"))

# Joints measured from the model (metres, feet at z = 0, facing -Y).
JOINTS = dict(HIPS=(0, 0, 0.80), SPINE=(0, 0, 0.95), CHEST=(0, 0, 1.12), NECK=(0, 0, 1.40),
              SHOULDER=(0.22, -0.03, 1.29), ELBOW=(0.395, 0.01, 1.10), WRIST=(0.51, 0.10, 0.96),
              THIGH=(0.09, 0, 0.80), KNEE=(0.10, -0.01, 0.47), ANKLE=(0.11, 0, 0.09), TOE=(0.115, -0.14, 0.03))
HEAD_TOP = V((0, 0, 1.78))

COLOURS = {  # flat colours by part
    "BargeSkin": "f6ce30", "BargeHair": "4a78d8", "BargeDress": "3aa04a", "BargeBeads": "d83a3a",
    "BargeEyes": "f4f2ea", "BargeFeatures": "2a1c1c", "BargeShoes": "c03a30",
}
DRESS_TOP, HEM, SHOE = 1.27, 0.27, 0.11


def _flat(name, hex_color):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    rgb = [((c / 255 + 0.055) / 1.055) ** 2.4 if c / 255 > 0.04045 else c / 255 / 12.92
           for c in (int(hex_color[i:i + 2], 16) for i in (0, 2, 4))]
    bsdf = m.node_tree.nodes["Principled BSDF"]
    bsdf.inputs["Base Color"].default_value = (*rgb, 1)
    bsdf.inputs["Roughness"].default_value = 0.9
    m.diffuse_color = (*rgb, 1)
    return m


def _smooth(x):
    x = np.clip(x, 0, 1)
    return x * x * (3 - 2 * x)


def _chain(points, v):
    """Distance from each vertex to a polyline, and how far along it the nearest point is."""
    best = np.full(len(v), 1e9)
    along = np.zeros(len(v))
    run = 0.0
    for a, b in zip(points, points[1:]):
        a, b = np.array(a), np.array(b)
        d = b - a
        length = np.linalg.norm(d)
        t = np.clip(((v - a) @ d) / (length * length), 0, 1)
        dist = np.linalg.norm(v - (a + t[:, None] * d), axis=1)
        closer = dist < best
        best[closer] = dist[closer]
        along[closer] = run + t[closer] * length
        run += length
    return best, along


def _weights(v, part):
    """name -> weight array, for every vertex of one part."""
    n = len(v)
    z, x = v[:, 2], v[:, 0]
    side = np.where(x >= 0, 1.0, 0.0)
    W = {}

    def add(bone, w):
        W[bone] = W.get(bone, 0) + w

    if part != "body":  # head, hair, eyes, features
        head = _smooth((z - 1.36) / 0.08) if part == "head" else np.ones(n)
        add("head", head)
        add("chest", 1 - head)
        return W

    t = P.bone_table()
    head = lambda name: np.array(t[name][1])
    # Torso, from the hips up to the neck.
    hips = 1 - _smooth((z - 0.84) / 0.10)
    chest = _smooth((z - 1.00) / 0.10)
    spine = 1 - hips - chest
    head_w = _smooth((z - 1.40) / 0.08)
    torso = {"hips": hips, "spine": spine, "chest": chest * (1 - head_w), "head": head_w}
    # Dress and legs: hips down to the thigh, shin and foot.
    knee, ankle = P.KNEE.z, P.ANKLE.z
    lower = z < 0.80
    th = np.where(lower, _smooth((0.64 - z) / 0.17), 0.0)
    th = np.where(z < knee, 1 - _smooth((knee - z) / 0.20), th)
    sh = np.where(z < knee, _smooth((knee - z) / 0.20), 0.0)
    ft = _smooth((ankle + 0.05 - z) / 0.06)
    for bone, w in torso.items():
        torso[bone] = w * np.where(lower, 1 - th - sh, 1.0)
    for s, sd in (("L", side), ("R", 1 - side)):
        add(f"thigh.{s}", th * sd * np.where(lower, 1, 0))
        add(f"shin.{s}", sh * sd * (1 - ft))
        add(f"foot.{s}", sh * sd * ft)
    for bone, w in torso.items():
        add(bone, w)
    # Arms: blend the torso out where a vertex lies along an arm.
    for s, sign in (("L", 1), ("R", -1)):
        pts = [P.mirror(V(t[f"upper_arm.{s}"][1]), 1), V(t[f"forearm.{s}"][1]), V(t[f"hand.{s}"][1]),
               V(t[f"hand.{s}"][2])]
        pts = [np.array(p) for p in pts]
        dist, along = _chain(pts, v)
        near = (x * sign > 0.15) & (z > 0.80)
        a = np.where(near, _smooth((0.072 - dist) / 0.014), 0.0)
        outside = np.clip(0.22 + (z - 1.2) * 0.6, 0.22, 0.28)  # beyond the torso's silhouette it is arm
        a = np.maximum(a, np.where(z > 0.80, _smooth((x * sign - outside) / 0.03), 0.0))
        l1 = np.linalg.norm(pts[1] - pts[0])
        l2 = np.linalg.norm(pts[2] - pts[1])
        fore = _smooth((along - (l1 - 0.05)) / 0.10)
        hand = _smooth((along - (l1 + l2 - 0.04)) / 0.08)
        shoulder = _smooth(along / 0.20)  # the top of the arm still moves with the chest
        for bone in list(W):
            W[bone] = W[bone] * (1 - a)
        add(f"upper_arm.{s}", a * (1 - fore) * shoulder)
        add("chest", a * (1 - fore) * (1 - shoulder))
        add(f"forearm.{s}", a * fore * (1 - hand))
        add(f"hand.{s}", a * hand)
    return W


def mesh():
    bpy.ops.wm.obj_import(filepath=SOURCE)
    parts = {o.name: o for o in bpy.data.objects if o.type == "MESH"}
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    mats = {k: _flat(k, c) for k, c in COLOURS.items()}
    kinds = {"Object": ("hair", "BargeHair"), "Object_1": ("eye", "BargeEyes"), "Object_2": ("eye", "BargeEyes"),
             "Object_7": ("body", "BargeSkin"), "Object_8": ("head", "BargeSkin"),
             "Object_9": ("face", "BargeFeatures")}
    for name, ob in parts.items():
        part, base = kinds[name]
        me = ob.data
        me.materials.clear()
        for m in mats.values():
            me.materials.append(m)
        names = list(mats)
        v = np.array([list(p.co) for p in me.vertices])
        W = _weights(v, "body" if part == "body" else "head" if part == "head" else "other")
        for poly in me.polygons:
            c = np.mean([v[i] for i in poly.vertices], axis=0)
            m = base
            if part == "body":
                if c[2] >= 1.385:
                    m = "BargeBeads"
                elif c[2] < SHOE:
                    m = "BargeShoes"
                elif HEM <= c[2] < DRESS_TOP and abs(c[0]) < (0.27 if c[2] < 1.1 else 0.20):
                    m = "BargeDress"
            poly.material_index = names.index(m)
        for bone, w in W.items():  # vertex groups merge by name when the parts are joined
            vg = ob.vertex_groups.new(name=bone)
            for i in np.nonzero(w > 0.002)[0]:
                vg.add([int(i)], float(w[i]), "REPLACE")
    bpy.ops.object.select_all(action="DESELECT")
    for ob in parts.values():
        ob.select_set(True)
    bpy.context.view_layer.objects.active = parts["Object_7"]
    bpy.ops.object.join()
    body = parts["Object_7"]
    body.name = "Barge"
    bpy.ops.object.shade_smooth()
    return body
