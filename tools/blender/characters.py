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

import player as P
from common import MODELS, ROOT, Builder, _linear, export_glb, mat, reset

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
def hedgehog_mesh():
    """Bootleg 2000s mascot platformer: glossy, saturated, much too clean."""
    blue = plain("Fur", "0a63ff", 0.22)
    tan = plain("Muzzle", "ffc489", 0.3)
    white = plain("Glove", "ffffff", 0.18)
    iris = plain("Iris", "12d63c", 0.1)
    black = plain("Black", "0a0a10", 0.08)
    red = plain("Sneaker", "f51220", 0.15)
    gold = plain("Buckle", "ffd400", 0.15)
    b = Builder()
    b.detail, b.boxy = True, 1.0
    ball = ellipsoid_fn(b)
    hw, cw, hd = {"hips": 1}, {"chest": 1}, {"head": 1}

    tube(b, [(0, 0, 0.53), (0, 0, 0.62), (0, -0.01, 0.74), (0, 0, 0.90), (0, 0, 1.00)],
         [0.07, 0.135, 0.145, 0.165, 0.07], [hw, hw, {"spine": 1}, cw, cw], blue, 28)
    ball((0, -0.095, 0.81), (0.11, 0.085, 0.14), tan, {"spine": .6, "chest": .4})
    tube(b, [(0, 0, 0.98), (0, 0, 1.08)], [0.055, 0.055], [cw, hd], blue)
    cone(b, (0, 0.11, 0.66), (0, 0.33, 0.73), 0.05, blue, hw)

    # Head, eye mask, muzzle and a smug grin.
    ball((0, 0, 1.27), (0.26, 0.24, 0.235), blue, hd, 32, 22)
    for s in (1, -1):
        ball((s * 0.072, -0.200, 1.305), (0.092, 0.055, 0.115), white, hd)
        ball((s * 0.052, -0.252, 1.295), (0.036, 0.016, 0.062), iris, hd)
        ball((s * 0.048, -0.265, 1.290), (0.019, 0.008, 0.036), black, hd)
        ball((s * 0.038, -0.272, 1.312), (0.008, 0.004, 0.012), white, hd, 10, 8)
        # Brow ridge, lower on one side.
        tilt = Matrix.Rotation(math.radians(-22 * s), 3, "Y")
        ball((s * 0.085, -0.225, 1.405 + 0.012 * s), (0.095, 0.045, 0.030), blue, hd, rot=tilt)
        cone(b, (s * 0.15, -0.02, 1.43), (s * 0.27, -0.01, 1.66), 0.085, blue, hd)
        cone(b, (s * 0.155, -0.055, 1.445), (s * 0.245, -0.050, 1.60), 0.052, tan, hd)
    ball((0, -0.185, 1.165), (0.155, 0.095, 0.085), tan, hd)
    ball((0, -0.292, 1.212), (0.038, 0.034, 0.028), black, hd)
    tube(b, [(-0.075, -0.262, 1.150), (-0.010, -0.279, 1.128), (0.060, -0.272, 1.140),
             (0.112, -0.240, 1.180)], [0.004, 0.011, 0.011, 0.004], [hd] * 4, black, 8)
    # Quills: three swept-back rows. More than the real one, which is the point.
    for z, spread, length, count in ((1.44, 0.10, 0.36, 3), (1.32, 0.17, 0.42, 4), (1.19, 0.13, 0.34, 3)):
        for i in range(count):
            x = -spread + 2 * spread * i / (count - 1)
            cone(b, (x, 0.13, z), (x * 2.0, 0.13 + length, z - 0.04), 0.095, blue, hd,
                 bend=(0, 0, 0.055))

    for s, side in ((1, "L"), (-1, "R")):
        sh, el, wr = P.mirror(P.SHOULDER, s), P.mirror(P.ELBOW, s), P.mirror(P.WRIST, s)
        ua, fa, ha = f"upper_arm.{side}", f"forearm.{side}", f"hand.{side}"
        tube(b, [sh * 0.85 + V((0, 0, 0.14)), sh, el, wr], [0.045, 0.040, 0.034, 0.034],
             [cw, {ua: 1}, {ua: .5, fa: .5}, {fa: 1}], blue)
        d = (wr - el).normalized()
        tube(b, [wr - d * 0.035, wr + d * 0.02], [0.062, 0.075], [{fa: .5, ha: .5}, {ha: 1}], white, 24)
        pc = P.palm(s) + d * 0.02
        ball(pc, (0.098, 0.100, 0.100), white, {ha: 1})
        ball(pc + V((-s * 0.04, -0.09, 0.02)), (0.036, 0.040, 0.052), white, {ha: 1})

        hp, kn, an = P.mirror(P.THIGH, s), P.mirror(P.KNEE, s), P.mirror(P.ANKLE, s)
        th, sn, ft = f"thigh.{side}", f"shin.{side}", f"foot.{side}"
        tube(b, [hp, kn, an], [0.055, 0.040, 0.038], [{"hips": .5, th: .5}, {th: .5, sn: .5}, {sn: 1}], blue)
        tube(b, [an + V((0, 0, 0.01)), an + V((0, 0, 0.075))], [0.062, 0.068],
             [{ft: .5, sn: .5}, {sn: 1}], white, 24)
        x = s * 0.145
        ball((x, -0.075, 0.075), (0.108, 0.205, 0.078), red, {ft: 1}, 28, 16, power=0.9)
        ball((x, -0.075, 0.020), (0.112, 0.210, 0.024), white, {ft: 1}, 28, 8, power=0.85)
        ball((x, -0.085, 0.130), (0.100, 0.034, 0.030), gold, {ft: 1})
        ball((x + s * 0.095, -0.085, 0.100), (0.018, 0.040, 0.040), gold, {ft: 1})
    ob = b.make("Hedgehog", smooth=True, sharp_angle=60)
    return ob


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
    HIPS=(0, 0, 0.42), SPINE=(0, 0, 0.52), CHEST=(0, 0, 0.66), NECK=(0, 0, 0.90),
    SHOULDER=(0.31, 0, 0.70), ELBOW=(0.47, 0.015, 0.52), WRIST=(0.60, 0, 0.34),
    THIGH=(0.16, 0, 0.40), KNEE=(0.19, -0.012, 0.25), ANKLE=(0.20, 0, 0.10), TOE=(0.22, -0.17, 0.05))
MOUTH = V((0, -0.30, 0.66))


def gremlin_mesh():
    """Stop-motion clay: lumpy, matte, thumb-pressed."""
    clay = plain("Clay", "7d9b2e")
    belly = plain("ClayBelly", "c3b45a")
    dark = plain("ClayMouth", "3c1420")
    pink = plain("ClayTongue", "d9567a", 0.6)
    white = plain("ClayEye", "f1e8c8", 0.7)
    black = plain("ClayPupil", "17120f", 0.6)
    purple = plain("ClayHorn", "6d3f86")
    b = Builder()
    b.detail, b.boxy = True, 1.0
    ball = ellipsoid_fn(b)
    cw, hw = {"chest": 1}, {"hips": 1}
    low = {"spine": .6, "hips": .4}

    ball((0, 0.01, 0.56), (0.35, 0.31, 0.25), clay, low, 26, 18)
    ball((0, 0.0, 0.76), (0.33, 0.30, 0.31), clay, cw, 26, 18)
    ball((0, -0.155, 0.50), (0.23, 0.175, 0.17), belly, low)
    # A wide mouth with three mismatched teeth.
    ball((0, -0.270, 0.665), (0.215, 0.050, 0.070), dark, cw)
    for x, z, size, up in ((-0.12, 0.715, 0.045, -1), (0.03, 0.725, 0.060, -1), (0.13, 0.615, 0.040, 1)):
        cone(b, (x, -0.305, z), (x + 0.008, -0.325, z + up * size), 0.028, white, cw, 6)
    # One big eye, one small.
    for x, z, r in ((0.125, 0.90, 0.105), (-0.115, 0.875, 0.068)):
        ball((x, -0.215, z), (r, r * 0.75, r), white, cw)
        ball((x * 0.92, -0.215 - r * 0.73, z - r * 0.08), (r * 0.36, r * 0.16, r * 0.40), black, cw, 14, 10)
    ball((0.12, -0.245, 1.015), (0.135, 0.050, 0.035), clay, cw, rot=Matrix.Rotation(math.radians(14), 3, "Y"))
    for s in (1, -1):
        cone(b, (s * 0.15, 0.0, 1.00), (s * 0.26, 0.02, 1.19 + 0.03 * s), 0.065, purple, cw, 10,
             bend=(s * 0.02, 0, 0.02))
        # Floppy ears.
        ball((s * 0.355, 0.02, 0.86), (0.110, 0.035, 0.065), clay, cw,
             rot=Matrix.Rotation(math.radians(28 * s), 3, "Y"))

    joints = {k: V(v) for k, v in GREMLIN_JOINTS.items()}
    for s, side in ((1, "L"), (-1, "R")):
        sh, el, wr = (P.mirror(joints[k], s) for k in ("SHOULDER", "ELBOW", "WRIST"))
        ua, fa, ha = f"upper_arm.{side}", f"forearm.{side}", f"hand.{side}"
        tube(b, [sh - (el - sh) * 0.3, sh, el, wr], [0.075, 0.080, 0.055, 0.050],
             [cw, {ua: 1}, {ua: .5, fa: .5}, {fa: .5, ha: .5}], clay)
        d = (wr - el).normalized()
        pc = wr + d * 0.065
        ball(pc, (0.092, 0.095, 0.090), clay, {ha: 1})
        for dx in (-0.055, 0.0, 0.055):
            ball(pc + d * 0.085 + V((dx, -0.02, 0)), (0.030, 0.034, 0.048), clay, {ha: 1}, 12, 10)

        hp, kn, an = (P.mirror(joints[k], s) for k in ("THIGH", "KNEE", "ANKLE"))
        th, sn, ft = f"thigh.{side}", f"shin.{side}", f"foot.{side}"
        tube(b, [hp, kn, an], [0.11, 0.075, 0.060], [{"hips": .5, th: .5}, {th: .5, sn: .5}, {sn: .5, ft: .5}], clay)
        x = s * 0.215
        ball((x, -0.07, 0.055), (0.115, 0.165, 0.058), clay, {ft: 1})
        for dx in (-0.065, 0.0, 0.065):
            ball((x + dx, -0.215, 0.045), (0.036, 0.050, 0.038), purple, {ft: 1}, 10, 8)

    # Thumb the clay: push every vertex in or out by smooth noise.
    for i, v in enumerate(b.verts):
        lump = noise.noise(v * 9.0) * 0.016 + noise.noise(v * 23.0) * 0.005
        outward = (v - V((0, 0, 0.66))).normalized()
        b.verts[i] = v + outward * lump

    # The tongue starts curled inside the mouth; its bone stretches it out.
    tw, tip = {"tongue": 1}, {"tongue_tip": 1}
    tube(b, [MOUTH + V((0, 0.02, 0)), MOUTH + V((0, -0.015, 0)), MOUTH + V((0, -0.05, 0))],
         [0.038, 0.036, 0.034], [tw] * 3, pink, 12)
    ball(MOUTH + V((0, -0.01, 0)), (0.055, 0.050, 0.045), pink, tip, 16, 12)
    return b.make("Gremlin", smooth=True, sharp_angle=75)


# ---------------------------------------------------------------- rigs
def table_for(kind):
    saved = {k: getattr(P, k) for k in GREMLIN_JOINTS}
    if kind == "gremlin":
        for k, v in GREMLIN_JOINTS.items():
            setattr(P, k, V(v))
    table = P.bone_table()
    if kind == "gremlin":
        table["head"] = ("chest", V((0, 0, 0.90)), V((0, 0, 1.15)))
        table["tongue"] = ("chest", MOUTH, MOUTH + V((0, -0.05, 0)))
        table["tongue_tip"] = ("chest", MOUTH, MOUTH + V((0, -0.05, 0)))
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
            h.x *= 1.2
            h.y = h.y * 1.1 - 0.16
            h.z -= 0.22
            f.x *= 1.35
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
            R[bone] = R["chest"]
            H[bone] = H["chest"] + R["chest"] @ (table[bone][1] - table["chest"][1])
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


def animate(arm, kind, table):
    arm.animation_data_create()
    made = {}
    stepped = kind == "gremlin"  # clay moves on threes
    for name, keys in P.animations().items():
        action = bpy.data.actions.new(name)
        arm.animation_data.action = action
        for pb in arm.pose.bones:
            if "_q" in pb:
                del pb["_q"]
        looping = name in ("idle", "run", "bat_idle")
        end = keys[-1][0]
        for f in range(end + 1):
            g = f
            if stepped and name != "run":
                g = max([f - f % 3] + [k for k, _ in keys if k <= f])
            for (f0, a), (f1, c) in zip(keys, keys[1:]):
                if f0 <= g <= f1:
                    break
            t = (g - f0) / (f1 - f0)
            if name != "run" and (looping or f1 - f0 > 5):
                t = t * t * (3 - 2 * t)
            p = hips_fix(kind, table, retarget(kind, P.mix(a, c, t)))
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
