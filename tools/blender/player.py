"""Builds the prototype player: mesh, skeleton, animations, bat, ball, glove."""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(__file__))
import bpy
from mathutils import Matrix, Quaternion, Vector

from common import (MODELS, PREVIEWS, Builder, export_glb, mat, reset, shoot, studio)

V = Vector
FPS = 30

# Joint positions (left side is +X; the model faces -Y).
HIPS = V((0, 0, 0.60))
SPINE = V((0, 0, 0.70))
CHEST = V((0, 0, 0.85))
NECK = V((0, 0, 1.03))
SHOULDER = V((0.215, 0, 0.955))
ELBOW = V((0.385, 0.015, 0.775))
WRIST = V((0.545, 0, 0.605))
THIGH = V((0.115, 0, 0.58))
KNEE = V((0.13, -0.012, 0.345))
ANKLE = V((0.14, 0, 0.10))
TOE = V((0.145, -0.17, 0.05))


def mirror(v, side):
    return V((v.x * side, v.y, v.z))


def palm(side):
    d = (mirror(WRIST, side) - mirror(ELBOW, side)).normalized()
    return mirror(WRIST, side) + d * 0.065


# ---------------------------------------------------------------- mesh
def build_mesh():
    skin = mat("Skin", "e8a57a", 0.65)
    skin_dark = mat("SkinDark", "c97d5c", 0.7)
    jersey = mat("TeamPrimary", "d8432f")
    trim = mat("TeamSecondary", "f4d35e")
    pants = mat("Pants", "efe9da")
    belt = mat("Belt", "3a2a22")
    shoe = mat("Shoes", "2b2a33", 0.45)
    sole = mat("Sole", "d9d4c7")
    white = mat("EyeWhite", "fbfbf5", 0.3)
    dark = mat("Pupil", "22181a", 0.2)
    hair = mat("Hair", "4a2a18")
    mouth = mat("Mouth", "7a2430", 0.5)

    b = Builder()
    # Torso: round belly, broad chest, narrow neck.
    hw = {"hips": 1}
    sw = {"spine": 1}
    cw = {"chest": 1}
    b.loft([
        {"c": (0, 0, 0.50), "r": (0.13, 0.10), "w": hw},
        {"c": (0, 0, 0.56), "r": (0.19, 0.15), "w": hw},
        {"c": (0, 0, 0.64), "r": (0.195, 0.160), "w": hw},
        {"c": (0, 0, 0.665), "r": (0.200, 0.166), "w": hw, "m": belt},
        {"c": (0, -0.008, 0.69), "r": (0.205, 0.176), "w": {"hips": .5, "spine": .5}, "m": belt},
        {"c": (0, -0.018, 0.77), "r": (0.222, 0.196), "w": sw, "m": jersey},
        {"c": (0, -0.006, 0.87), "r": (0.230, 0.172), "w": {"spine": .4, "chest": .6}, "m": jersey},
        {"c": (0, 0, 0.955), "r": (0.232, 0.148), "w": cw, "m": jersey},
        {"c": (0, 0, 1.015), "r": (0.165, 0.118), "w": cw, "m": jersey},
        {"c": (0, 0, 1.040), "r": (0.090, 0.082), "w": cw, "m": trim},
        {"c": (0, 0, 1.085), "r": (0.082, 0.076), "w": {"head": .7, "chest": .3}, "m": skin},
    ], pants, segments=18, power=0.9)
    # Button placket down the jersey.
    for z, y in ((0.74, -0.206), (0.81, -0.200), (0.88, -0.179), (0.95, -0.150)):
        b.ball((0, y, z), (0.014, 0.01, 0.014), trim, 8, 6, sw if z < 0.85 else cw)

    for s, side in ((1, "L"), (-1, "R")):
        sh, el, wr = mirror(SHOULDER, s), mirror(ELBOW, s), mirror(WRIST, s)
        ua, fa, ha = f"upper_arm.{side}", f"forearm.{side}", f"hand.{side}"
        d1, d2 = (el - sh).normalized(), (wr - el).normalized()
        # Sleeve then bare arm, with a chunky Popeye-ish forearm.
        b.loft([
            {"c": sh - d1 * 0.10, "r": 0.045, "w": {"chest": .8, ua: .2}},
            {"c": sh - d1 * 0.035, "r": 0.076, "w": {"chest": .4, ua: .6}},
            {"c": sh + d1 * 0.04, "r": 0.083, "w": {ua: 1}},
            {"c": sh + d1 * 0.13, "r": 0.076, "w": {ua: 1}},
            {"c": sh + d1 * 0.145, "r": 0.078, "w": {ua: 1}, "m": trim},
            {"c": sh + d1 * 0.15, "r": 0.052, "w": {ua: 1}, "m": trim},
            {"c": el, "r": 0.050, "w": {ua: .5, fa: .5}, "m": skin},
            {"c": el + d2 * 0.07, "r": 0.068, "w": {fa: 1}, "m": skin},
            {"c": el + d2 * 0.16, "r": 0.056, "w": {fa: 1}, "m": skin},
            {"c": wr - d2 * 0.015, "r": 0.044, "w": {fa: .7, ha: .3}, "m": skin},
            {"c": wr + d2 * 0.02, "r": 0.043, "w": {ha: 1}, "m": skin},
        ], jersey, segments=12)
        # Mitten fist plus thumb.
        rot = d2.to_track_quat("Z", "Y").to_matrix()
        pc = palm(s)
        b.ball(pc, (0.070, 0.078, 0.075), skin, 12, 8, {ha: 1}, rot, power=0.85)
        b.ball(pc + V((-s * 0.035, -0.062, 0.012)), (0.030, 0.034, 0.042), skin, 10, 7, {ha: 1}, rot)

        hp, kn, an = mirror(THIGH, s), mirror(KNEE, s), mirror(ANKLE, s)
        th, sn, ft = f"thigh.{side}", f"shin.{side}", f"foot.{side}"
        # Baggy knickerbockers, striped socks.
        b.loft([
            {"c": hp + V((0, 0, 0.03)), "r": 0.085, "w": {"hips": .6, th: .4}},
            {"c": hp.lerp(kn, 0.35), "r": 0.103, "w": {th: 1}},
            {"c": hp.lerp(kn, 0.85), "r": 0.092, "w": {th: .8, sn: .2}},
            {"c": kn + V((0, 0, -0.01)), "r": 0.078, "w": {th: .5, sn: .5}},
            {"c": kn + V((0, 0, -0.035)), "r": 0.056, "w": {sn: 1}},
            {"c": kn.lerp(an, 0.30), "r": 0.064, "w": {sn: 1}, "m": jersey},
            {"c": kn.lerp(an, 0.45), "r": 0.060, "w": {sn: 1}, "m": trim},
            {"c": kn.lerp(an, 0.60), "r": 0.052, "w": {sn: 1}, "m": jersey},
            {"c": kn.lerp(an, 0.75), "r": 0.047, "w": {sn: 1}, "m": trim},
            {"c": an, "r": 0.043, "w": {sn: .5, ft: .5}, "m": jersey},
        ], pants, segments=12)
        # Oversized cleats with a bulb toe.
        fx = s * 0.142
        b.ball((fx, -0.055, 0.068), (0.088, 0.150, 0.068), shoe, 16, 10, {ft: 1}, power=0.85)
        b.ball((fx, -0.135, 0.070), (0.092, 0.082, 0.070), shoe, 14, 9, {ft: 1})
        b.ball((fx, -0.065, 0.022), (0.096, 0.170, 0.022), sole, 16, 6, {ft: 1}, power=0.8)

    head_mesh(b, skin, skin_dark, white, dark, hair, mouth, jersey, trim)
    return b.make("Player")


def head_mesh(b, skin, skin_dark, white, dark, hair, mouth, jersey, trim):
    w = {"head": 1}
    # Pear-shaped head: wide jaw, rounder crown.
    b.loft([
        {"c": (0, -0.015, 1.070), "r": (0.085, 0.080), "w": w},
        {"c": (0, -0.022, 1.095), "r": (0.185, 0.165), "w": w},
        {"c": (0, -0.020, 1.150), "r": (0.248, 0.222), "w": w},
        {"c": (0, -0.012, 1.230), "r": (0.262, 0.240), "w": w},
        {"c": (0, -0.004, 1.320), "r": (0.248, 0.238), "w": w},
        {"c": (0, 0.004, 1.400), "r": (0.232, 0.228), "w": w},
        {"c": (0, 0.008, 1.470), "r": (0.185, 0.185), "w": w},
        {"c": (0, 0.010, 1.515), "r": (0.095, 0.095), "w": w},
    ], skin, segments=22)
    for s in (1, -1):
        # Ears.
        b.ball((s * 0.262, 0.012, 1.245), (0.035, 0.055, 0.072), skin, 12, 8, w)
        b.ball((s * 0.290, 0.004, 1.245), (0.012, 0.028, 0.040), skin_dark, 10, 6, w)
        # Eyes: tall whites, big pupils, glint.
        b.ball((s * 0.080, -0.226, 1.295), (0.056, 0.030, 0.074), white, 16, 10, w)
        b.ball((s * 0.070, -0.252, 1.288), (0.029, 0.014, 0.042), dark, 12, 8, w)
        b.ball((s * 0.062, -0.265, 1.306), (0.009, 0.005, 0.012), white, 8, 6, w)
        # Thick determined brows, angled down toward the nose.
        tilt = Matrix.Rotation(math.radians(-13 * s), 3, "Y")
        b.ball((s * 0.090, -0.238, 1.385), (0.068, 0.022, 0.022), hair, 12, 7, w, tilt, power=0.8)
        # Sideburns.
        b.ball((s * 0.232, -0.045, 1.300), (0.030, 0.050, 0.085), hair, 10, 7, w)
    # Potato nose.
    b.ball((0, -0.268, 1.222), (0.062, 0.068, 0.052), skin_dark, 16, 10, w)
    # Lopsided grin with one tooth.
    pts = [(-0.085, -0.228, 1.155), (-0.045, -0.246, 1.138), (0.0, -0.252, 1.134),
           (0.050, -0.244, 1.144), (0.095, -0.222, 1.172)]
    b.loft([{"c": p, "r": r, "w": w} for p, r in zip(pts, (0.006, 0.015, 0.020, 0.016, 0.006))],
           mouth, segments=8)
    b.box((0.022, -0.268, 1.143), (0.030, 0.012, 0.022), white, w)
    # Hair around the back.
    b.ball((0, 0.075, 1.290), (0.245, 0.185, 0.175), hair, 20, 12, w)
    # Cap: crown, brim, button.
    crown = [
        {"c": (0, 0.012, 1.385), "r": (0.262, 0.262), "w": w},
        {"c": (0, 0.012, 1.425), "r": (0.266, 0.268), "w": w},
        {"c": (0, 0.014, 1.500), "r": (0.230, 0.232), "w": w},
        {"c": (0, 0.018, 1.555), "r": (0.160, 0.162), "w": w},
        {"c": (0, 0.022, 1.585), "r": (0.060, 0.060), "w": w},
    ]
    b.loft(crown, jersey, segments=22)
    b.ball((0, 0.022, 1.590), (0.030, 0.030, 0.018), trim, 10, 6, w)
    n = 14
    top, bot = [], []
    for ring, z in ((top, 1.418), (bot, 1.398)):
        outer, inner = [], []
        for i in range(n + 1):
            a = math.radians(-62 + 124 * i / n)
            droop = 0.035 * (math.sin(a) / math.sin(math.radians(62))) ** 2
            reach = 0.135 * max(math.cos(a * 1.25), 0) ** 0.5 + 0.012
            inner.append(b.vert((0.255 * math.sin(a), 0.012 - 0.255 * math.cos(a), z), w))
            outer.append(b.vert(((0.262 + reach * 0.45) * math.sin(a),
                                 0.012 - (0.262 + reach) * math.cos(a), z + 0.02 - droop), w))
        ring.extend((inner, outer))
    for i in range(n):
        b.face((top[0][i], top[1][i], top[1][i + 1], top[0][i + 1]), jersey)
        b.face((bot[0][i], bot[0][i + 1], bot[1][i + 1], bot[1][i]), trim)
        b.face((top[1][i], bot[1][i], bot[1][i + 1], top[1][i + 1]), jersey)
    b.face((top[0][0], bot[0][0], bot[1][0], top[1][0]), jersey)
    b.face((top[0][n], top[1][n], bot[1][n], bot[0][n]), jersey)
    # Cap emblem: a four-point sparkle for the "magical" league.
    star = []
    for i in range(8):
        a = math.pi / 2 + i * math.pi / 4
        r = 0.055 if i % 2 == 0 else 0.018
        x, z = r * math.cos(a), 1.492 + r * math.sin(a)
        star.append((x, -0.232 - (1.52 - z) * 0.14, z))
    b.poly(star, trim, w)


# ---------------------------------------------------------------- skeleton
# name: (parent, head, tail)
def bone_table():
    t = {
        "root": (None, V((0, 0, 0)), V((0, 0, 0.15))),
        "hips": ("root", HIPS, SPINE),
        "spine": ("hips", SPINE, CHEST),
        "chest": ("spine", CHEST, NECK),
        "head": ("chest", NECK, V((0, 0, 1.45))),
    }
    for s, side in ((1, "L"), (-1, "R")):
        t[f"upper_arm.{side}"] = ("chest", mirror(SHOULDER, s), mirror(ELBOW, s))
        t[f"forearm.{side}"] = (f"upper_arm.{side}", mirror(ELBOW, s), mirror(WRIST, s))
        t[f"hand.{side}"] = (f"forearm.{side}", mirror(WRIST, s), palm(s))
        t[f"thigh.{side}"] = ("hips", mirror(THIGH, s), mirror(KNEE, s))
        t[f"shin.{side}"] = (f"thigh.{side}", mirror(KNEE, s), mirror(ANKLE, s))
        t[f"foot.{side}"] = (f"shin.{side}", mirror(ANKLE, s), mirror(TOE, s))
    # Attachment sockets: the bone's +Y is the held item's length axis.
    t["glove_socket"] = ("hand.L", palm(1), palm(1) + (palm(1) - mirror(WRIST, 1)).normalized() * 0.08)
    t["bat_socket"] = ("hand.R", palm(-1), palm(-1) + V((0, -0.08, 0)))
    return t


def build_armature():
    arm = bpy.data.armatures.new("Armature")
    ob = bpy.data.objects.new("Armature", arm)
    bpy.context.collection.objects.link(ob)
    bpy.context.view_layer.objects.active = ob
    bpy.ops.object.mode_set(mode="EDIT")
    for name, (parent, head, tail) in bone_table().items():
        eb = arm.edit_bones.new(name)
        eb.head, eb.tail = head, tail
        if parent:
            eb.parent = arm.edit_bones[parent]
        eb.align_roll(V((0, 0, 1)) if name == "bat_socket" else V((0, -1, 0)))
    bpy.ops.object.mode_set(mode="OBJECT")
    return ob


# ---------------------------------------------------------------- posing
def frame(direction, hint):
    y = direction.normalized()
    x = hint - y * hint.dot(y)
    if x.length < 1e-4:
        x = y.orthogonal()
    x.normalize()
    return Matrix((x, y, x.cross(y))).transposed()


def delta(rest_dir, rest_hint, new_dir, new_hint):
    return frame(new_dir, new_hint) @ frame(rest_dir, rest_hint).inverted()


def two_bone(start, target, a, b, pole):
    d = target - start
    dist = min(max(d.length, abs(a - b) + 1e-3), a + b - 1e-3)
    d.normalize()
    cos = (a * a + dist * dist - b * b) / (2 * a * dist)
    side = pole - d * pole.dot(d)
    side.normalize()
    mid = start + (d * cos + side * math.sqrt(max(1 - cos * cos, 0))) * a
    return mid, start + d * dist


def rot(yaw=0, lean=0, roll=0):
    """yaw: turn toward the character's left; lean: tip forward; roll: tip left."""
    return (Matrix.Rotation(math.radians(yaw), 3, "Z")
            @ Matrix.Rotation(math.radians(lean), 3, "X")
            @ Matrix.Rotation(math.radians(roll), 3, "Y"))


def neutral():
    p = dict(off=V((0, 0, 0)), hips=V((0, 0, 0)), chest=V((0, 0, 0)), head=V((0, 0, 0)))
    for s, side in ((1, "L"), (-1, "R")):
        p[f"hand{side}"] = V((s * 0.40, -0.04, 0.60))
        p[f"elbow{side}"] = V((s * 0.6, 1.0, 0))
        p[f"fist{side}"] = V((s * 0.3, -0.1, -1))
        p[f"grip{side}"] = V((0, -1, 0.1))
        p[f"foot{side}"] = V((s * 0.14, 0, 0.10))
        p[f"toe{side}"] = V((s * 8, 0, 0))  # (yaw, pitch, -)
        p[f"knee{side}"] = V((s * 0.15, -1, 0))
    return p


def pose(**changes):
    p = neutral()
    for k, v in changes.items():
        p[k] = V(v)
    return p


def mix(a, b, t):
    return {k: a[k].lerp(b[k], t) for k in a}


def solve(p, table):
    """Armature-space rotation delta and head position for every bone."""
    R = {"root": Matrix.Identity(3)}
    H = {"root": V((0, 0, 0))}

    def place(name):
        parent = table[name][0]
        H[name] = H[parent] + R[parent] @ (table[name][1] - table[parent][1])

    R["hips"] = rot(*p["hips"])
    H["hips"] = HIPS + p["off"]
    place("spine")
    R["spine"] = rot(*p["hips"]).to_quaternion().slerp(rot(*p["chest"]).to_quaternion(), 0.5).to_matrix()
    place("chest")
    R["chest"] = rot(*p["chest"])
    place("head")
    R["head"] = rot(*p["head"])

    for side in ("L", "R"):
        for up, low, end, target, pole, rest_pole in (
                (f"upper_arm.{side}", f"forearm.{side}", f"hand.{side}",
                 p[f"hand{side}"], p[f"elbow{side}"], V((0, 1, 0))),
                (f"thigh.{side}", f"shin.{side}", f"foot.{side}",
                 p[f"foot{side}"], p[f"knee{side}"], V((0, -1, 0)))):
            place(up)
            a = (table[low][1] - table[up][1])
            b = (table[end][1] - table[low][1])
            mid, tip = two_bone(H[up], target, a.length, b.length, pole)
            R[up] = delta(a, rest_pole, mid - H[up], pole)
            H[low] = mid
            R[low] = delta(b, rest_pole, tip - mid, pole)
            H[end] = tip
        hand = f"hand.{side}"
        rest_dir = table[hand][2] - table[hand][1]
        grip = p[f"grip{side}"].normalized()
        fist = p[f"fist{side}"]
        fist = (fist - grip * fist.dot(grip)).normalized()
        rest_fist = rest_dir - V((0, -1, 0)) * rest_dir.dot(V((0, -1, 0)))
        # The grip (item axis) is exact; the knuckles follow as closely as they can.
        R[hand] = delta(V((0, -1, 0)), rest_fist, grip, fist)
        foot = f"foot.{side}"
        yaw, pitch, _ = p[f"toe{side}"]
        R[foot] = rot(yaw, pitch)
    place("glove_socket")
    R["glove_socket"] = R["hand.L"]
    place("bat_socket")
    R["bat_socket"] = R["hand.R"]
    return R, H


def apply(arm_ob, p, table, at):
    R, H = solve(p, table)
    for name, (parent, head, _) in table.items():
        pb = arm_ob.pose.bones[name]
        pb.rotation_mode = "QUATERNION"
        rest = arm_ob.data.bones[name].matrix_local.to_3x3()
        pr = R[parent] if parent else Matrix.Identity(3)
        q = (rest.inverted() @ (pr.inverted() @ R[name]) @ rest).to_quaternion()
        prev = pb.get("_q")
        if prev and q.dot(Quaternion(prev)) < 0:
            q.negate()
        pb["_q"] = list(q)
        pb.rotation_quaternion = q
        pb.keyframe_insert("rotation_quaternion", frame=at)
        if name == "hips":
            pb.location = rest.inverted() @ (H["hips"] - head)
            pb.keyframe_insert("location", frame=at)


# ---------------------------------------------------------------- animations
def animations():
    """name -> list of (frame, pose). Frames at 30 fps."""
    ready = pose(off=(0, 0, -0.035), chest=(0, 6, 0),
                 handL=(0.36, -0.14, 0.66), handR=(-0.36, -0.14, 0.66),
                 footL=(0.19, 0, 0.10), footR=(-0.19, 0, 0.10))
    breathe = mix(ready, ready, 0)
    breathe["off"] = V((0, 0, -0.06))
    breathe["chest"] = V((0, 9, 0))
    breathe["handL"] += V((0.015, 0, -0.02))
    breathe["handR"] += V((-0.015, 0, -0.02))
    idle = [(0, ready), (20, breathe), (40, ready)]

    def stride(s):
        """s = +1: left foot forward."""
        return pose(off=(0, 0, -0.03), hips=(-9 * s, 14, 0), chest=(14 * s, 18, 0), head=(0, 4, 0),
                    footL=(0.11, -0.27 * s, 0.12 if s > 0 else 0.24),
                    footR=(-0.11, 0.27 * s, 0.24 if s > 0 else 0.12),
                    toeL=(0, -10 if s > 0 else 35, 0), toeR=(0, 35 if s > 0 else -10, 0),
                    handL=(0.31, 0.27 * s - 0.07, 0.80 - 0.10 * s),
                    handR=(-0.31, -0.27 * s - 0.07, 0.80 + 0.10 * s),
                    fistL=(0, -0.6 * -s, -0.5), fistR=(0, -0.6 * s, -0.5))

    def passing(s):
        """Mid-stride: the foot named by s swings through, raised."""
        return pose(off=(0, 0, 0.04), hips=(0, 14, 0), chest=(0, 18, 0), head=(0, 4, 0),
                    footL=(0.11, -0.02, 0.33 if s > 0 else 0.10),
                    footR=(-0.11, -0.02, 0.10 if s > 0 else 0.33),
                    handL=(0.33, -0.06, 0.70), handR=(-0.33, -0.06, 0.70))

    run = [(0, stride(1)), (4, passing(-1)), (8, stride(-1)), (12, passing(1)), (16, stride(1))]

    # Batting: the pitcher is on the character's left (+X); the face turns to look at them.
    def bat(hands, bat_dir, **kw):
        h = V(hands)
        d = V(bat_dir).normalized()
        args = dict(handR=h + d * 0.035, handL=h - d * 0.040, gripR=d, gripL=d,
                    fistR=(0.6, -0.8, 0), fistL=(-0.6, -0.8, 0),
                    footL=(0.25, -0.02, 0.10), footR=(-0.25, 0.0, 0.10),
                    toeL=(14, 0, 0), toeR=(-10, 0, 0))
        args.update(kw)
        return pose(**args)

    stance = bat((-0.19, -0.24, 0.88), (-0.45, 0.20, 0.87), off=(-0.02, 0, -0.07),
                 hips=(-8, 6, 0), chest=(-22, 8, 0), head=(48, 4, 0),
                 elbowL=(0.2, -0.4, -1), elbowR=(-1, 0.4, -0.5))
    waggle = bat((-0.19, -0.23, 0.90), (-0.25, 0.14, 0.96), off=(-0.02, 0, -0.085),
                 hips=(-8, 6, 0), chest=(-25, 9, 0), head=(50, 4, 0),
                 elbowL=(0.2, -0.4, -1), elbowR=(-1, 0.4, -0.5))
    bat_idle = [(0, stance), (14, waggle), (28, stance)]

    load = bat((-0.23, -0.17, 0.93), (-0.30, 0.45, 0.85), off=(-0.05, 0, -0.09),
               hips=(-20, 5, 0), chest=(-40, 6, 0), head=(55, 3, 0),
               footL=(0.26, -0.03, 0.17), elbowL=(0.2, -0.5, -1), elbowR=(-1, 0.5, -0.3))
    drive = bat((-0.17, -0.34, 0.80), (-0.95, -0.25, 0.15), off=(0.04, 0, -0.09),
                hips=(14, 6, 0), chest=(-6, 10, 0), head=(30, 10, 0),
                footL=(0.30, -0.03, 0.10), toeR=(30, 30, 0), footR=(-0.23, 0, 0.13),
                elbowL=(0.4, -0.3, -1), elbowR=(-0.6, 0.2, -1))
    contact = bat((0.02, -0.42, 0.76), (-0.05, -1.0, -0.04), off=(0.05, 0, -0.09),
                  hips=(35, 6, 0), chest=(20, 14, 0), head=(12, 16, 0),
                  footL=(0.30, -0.03, 0.10), toeR=(55, 40, 0), footR=(-0.20, -0.02, 0.14),
                  elbowL=(1, 0.2, -0.6), elbowR=(-0.4, -0.2, -1))
    extend = bat((0.24, -0.33, 0.84), (0.93, -0.35, 0.10), off=(0.05, 0, -0.06),
                 hips=(55, 4, 0), chest=(48, 6, 0), head=(5, 8, 0),
                 footL=(0.30, -0.03, 0.10), toeR=(75, 50, 0), footR=(-0.17, -0.05, 0.16),
                 elbowL=(1, 0.3, -0.5), elbowR=(0, -0.6, -1))
    finish = bat((0.26, -0.13, 1.00), (0.15, 0.95, 0.20), off=(0.04, 0, -0.04),
                 hips=(70, 0, 0), chest=(72, -4, 0), head=(20, 0, 0),
                 footL=(0.29, -0.03, 0.10), toeR=(85, 55, 0), footR=(-0.14, -0.07, 0.17),
                 elbowL=(1, 0.6, -0.2), elbowR=(0.2, -1, -0.4))
    swing = [(0, stance), (5, load), (7, drive), (9, contact), (11, extend), (15, finish), (24, finish)]

    # Pitch: overhand, right-handed, throwing toward the facing direction (-Y).
    set_pos = pose(off=(0, 0, -0.03), chest=(0, 4, 0),
                   handL=(0.06, -0.27, 0.86), handR=(-0.02, -0.27, 0.86),
                   fistL=(-1, -0.2, 0), fistR=(1, -0.2, 0),
                   footL=(0.15, 0, 0.10), footR=(-0.15, 0, 0.10))
    kick = pose(off=(-0.03, 0.02, -0.02), hips=(-55, -4, 0), chest=(-60, -6, 0), head=(-6, 2, 0),
                handL=(-0.14, -0.20, 0.92), handR=(-0.20, -0.17, 0.90),
                footL=(0.02, -0.24, 0.45), kneeL=(0, -1, 0.3), toeL=(-50, 20, 0),
                footR=(-0.13, 0, 0.10), toeR=(-55, 0, 0), kneeR=(-0.8, -0.6, 0))
    cock = pose(off=(0, -0.10, -0.12), hips=(-20, 4, 0), chest=(-45, -12, 0), head=(-2, 6, 0),
                handR=(-0.45, 0.28, 1.08), elbowR=(-1, 0.5, -0.4), fistR=(0, 0.2, 1), gripR=(-1, 0, 0),
                handL=(0.20, -0.52, 0.98), elbowL=(1, 0, -0.5),
                footL=(0.12, -0.42, 0.11), footR=(-0.15, 0.10, 0.10), toeR=(-60, 10, 0))
    release = pose(off=(0.02, -0.22, -0.13), hips=(20, 16, 0), chest=(32, 28, 0), head=(-6, 4, 0),
                   handR=(-0.40, -0.55, 1.08), elbowR=(-1, 0.2, 0.3), fistR=(0, -1, 0.2), gripR=(-1, 0, 0),
                   handL=(0.34, -0.14, 0.66),
                   footL=(0.13, -0.43, 0.10), footR=(-0.18, 0.12, 0.20), toeR=(-10, 55, 0))
    follow = pose(off=(0.04, -0.27, -0.15), hips=(35, 26, 0), chest=(48, 48, 0), head=(-18, -6, 0),
                  handR=(0.16, -0.62, 0.40), elbowR=(-1, -0.2, 0), fistR=(0.3, -0.3, -1),
                  handL=(0.32, -0.02, 0.56),
                  footL=(0.13, -0.43, 0.10), footR=(-0.22, -0.02, 0.34), toeR=(0, 60, 0))
    pitch = [(0, set_pos), (10, kick), (18, kick), (25, cock), (29, release), (34, follow), (48, follow)]

    # Quick fielder's throw.
    gather = pose(off=(0, 0, -0.07), hips=(-35, 4, 0), chest=(-50, -4, 0), head=(-4, 4, 0),
                  handR=(-0.43, 0.27, 1.02), elbowR=(-1, 0.4, -0.5), gripR=(-1, 0, 0), fistR=(0, 0, 1),
                  handL=(0.22, -0.46, 0.93), footL=(0.17, -0.25, 0.10), footR=(-0.18, 0.10, 0.10),
                  toeR=(-55, 0, 0))
    snap = pose(off=(0, -0.12, -0.09), hips=(20, 12, 0), chest=(30, 22, 0), head=(-6, 6, 0),
                handR=(-0.36, -0.55, 0.98), elbowR=(-1, 0.1, 0.2), gripR=(-1, 0, 0), fistR=(0, -1, -0.2),
                handL=(0.34, -0.08, 0.68), footL=(0.17, -0.27, 0.10), footR=(-0.18, 0.08, 0.17),
                toeR=(-10, 40, 0))
    throw = [(0, ready), (6, gather), (10, snap), (14, snap), (24, ready)]

    # Catch: glove (left hand) snaps up in front, then pulls in.
    reach = pose(off=(0, 0, -0.05), chest=(-6, -4, 0), head=(0, -8, 0),
                 handL=(0.20, -0.46, 1.04), fistL=(0.1, -0.1, 1), gripL=(0, -1, 0), elbowL=(1, 0, -1),
                 handR=(-0.05, -0.34, 0.92), footL=(0.20, -0.08, 0.10), footR=(-0.20, 0.08, 0.10))
    pull = pose(off=(0, 0.02, -0.09), chest=(-4, 10, 0), head=(0, 8, 0),
                handL=(0.08, -0.26, 0.82), fistL=(-0.5, -0.2, 1), gripL=(0.3, -1, 0.1), elbowL=(1, 0.4, -0.6),
                handR=(-0.05, -0.27, 0.80), footL=(0.20, -0.08, 0.10), footR=(-0.20, 0.08, 0.10))
    catch = [(0, ready), (6, reach), (10, reach), (15, pull), (24, pull), (32, ready)]

    return {"idle": idle, "run": run, "bat_idle": bat_idle, "swing": swing,
            "pitch": pitch, "throw": throw, "catch": catch}


def animate(arm_ob):
    table = bone_table()
    arm_ob.animation_data_create()
    made = {}
    for name, keys in animations().items():
        action = bpy.data.actions.new(name)
        arm_ob.animation_data.action = action
        for pb in arm_ob.pose.bones:
            if "_q" in pb:
                del pb["_q"]
        looping = name in ("idle", "run", "bat_idle")
        for (f0, a), (f1, b) in zip(keys, keys[1:]):
            for f in range(f0, f1):
                t = (f - f0) / (f1 - f0)
                if name == "run":
                    pass
                elif looping or f1 - f0 > 5:
                    t = t * t * (3 - 2 * t)
                apply(arm_ob, mix(a, b, t), table, f)
        apply(arm_ob, keys[-1][1], table, keys[-1][0])
        made[name] = (action, keys[-1][0])
    arm_ob.animation_data.action = None
    for name, (action, _) in made.items():
        track = arm_ob.animation_data.nla_tracks.new()
        track.name = name
        strip = track.strips.new(name, 0, action)
        strip.name = name
        track.mute = True
    return made


def play(arm_ob, made, name, at):
    arm_ob.animation_data.action = made[name][0]
    bpy.context.scene.frame_set(at)
    bpy.context.view_layer.update()


# ---------------------------------------------------------------- props
def build_bat():
    wood = mat("BatWood", "c8904f", 0.45)
    wrap = mat("BatWrap", "31405c", 0.7)
    b = Builder()
    # Origin is between the hands; length runs along +Z.
    b.loft([
        {"c": (0, 0, -0.115), "r": 0.036},
        {"c": (0, 0, -0.095), "r": 0.040},
        {"c": (0, 0, -0.085), "r": 0.023, "m": wrap},
        {"c": (0, 0, 0.13), "r": 0.024, "m": wrap},
        {"c": (0, 0, 0.27), "r": 0.036, "m": wood},
        {"c": (0, 0, 0.45), "r": 0.060, "m": wood},
        {"c": (0, 0, 0.62), "r": 0.066, "m": wood},
        {"c": (0, 0, 0.66), "r": 0.050, "m": wood},
        {"c": (0, 0, 0.673), "r": 0.022, "m": wood},
    ], wood, segments=14)
    return b.make("Bat")


def build_glove():
    leather = mat("GloveLeather", "a4582a", 0.6)
    lace = mat("GloveLace", "e3b778", 0.6)
    b = Builder()
    # Worn on the left fist: fingers point along +Z, the pocket faces -Y.
    b.ball((0, -0.062, 0.035), (0.135, 0.052, 0.120), leather, 18, 10, power=0.8)
    b.ball((0, 0.0, -0.01), (0.090, 0.092, 0.092), leather, 14, 9)
    for i, (x, top) in enumerate(((-0.072, 0.215), (-0.022, 0.240), (0.030, 0.232), (0.080, 0.195))):
        b.loft([{"c": (x * 0.9, -0.062, 0.06), "r": 0.030},
                {"c": (x * 1.1, -0.066, top - 0.05), "r": 0.031},
                {"c": (x * 1.15, -0.082, top), "r": 0.024},
                {"c": (x * 1.15, -0.090, top + 0.012), "r": 0.010}], leather, segments=10)
    # Thumb and the laced web between thumb and first finger.
    b.loft([{"c": (-0.09, -0.065, -0.03), "r": 0.040}, {"c": (-0.155, -0.075, 0.045), "r": 0.036},
            {"c": (-0.175, -0.090, 0.125), "r": 0.024}, {"c": (-0.170, -0.095, 0.145), "r": 0.010}],
           leather, segments=10)
    for z0, z1 in ((0.075, 0.105), (0.115, 0.160)):
        b.loft([{"c": (-0.170, -0.088, z0), "r": 0.011}, {"c": (-0.080, -0.075, z1), "r": 0.011}],
               lace, segments=6)
    b.ball((0, -0.112, 0.045), (0.070, 0.008, 0.065), mat("GlovePocket", "7d3f1e", 0.7), 14, 6)
    return b.make("Glove")


def build_ball():
    hide = mat("BallHide", "f7f3e8", 0.5)
    seam = mat("BallSeam", "c4302b", 0.6)
    b = Builder()
    r = 0.075
    b.ball((0, 0, 0), (r, r, r), hide, 20, 14)
    # The classic tennis-ball curve, raised slightly above the hide.
    n = 64
    pts = []
    for i in range(n + 3):
        t = 2 * math.pi * i / n
        p = V((math.cos(t) + 0.45 * math.cos(3 * t), math.sin(t) - 0.45 * math.sin(3 * t),
               1.34 * math.sin(2 * t)))
        pts.append(p.normalized() * r * 1.01)
    b.loft([{"c": p, "r": 0.006} for p in pts], seam, segments=6, cap_start=False, cap_end=False)
    return b.make("Ball")


SOCKET_FIX = Matrix.Rotation(math.radians(-90), 4, "X")


def attach_preview(prop, arm_ob, bone):
    """Show a prop on a socket the way Godot's BoneAttachment3D will."""
    prop.matrix_world = arm_ob.matrix_world @ arm_ob.pose.bones[bone].matrix @ SOCKET_FIX


def main():
    reset()
    bpy.context.scene.render.fps = FPS
    mesh = build_mesh()
    arm = build_armature()
    mesh.parent = arm
    mod = mesh.modifiers.new("skin", "ARMATURE")
    mod.object = arm
    bat, glove, ball = build_bat(), build_glove(), build_ball()
    made = animate(arm)

    for track in arm.animation_data.nla_tracks:
        track.mute = False
    arm.animation_data.action = None
    for pb in arm.pose.bones:
        pb.matrix_basis.identity()
    export_glb(os.path.join(MODELS, "player.glb"), [arm, mesh], animations=True)
    for prop, fname in ((bat, "bat.glb"), (glove, "glove.glb"), (ball, "ball.glb")):
        export_glb(os.path.join(MODELS, fname), [prop])
    for track in arm.animation_data.nla_tracks:
        track.mute = True

    if "--no-render" in sys.argv:
        return
    cam = studio((700, 800))
    floor = Builder()
    floor.loft([{"c": (0, 0, -0.06), "r": 1.3}, {"c": (0, 0, 0), "r": 1.3}], mat("floor", "6fae4c"), 48)
    floor.make("Floor", smooth=False)

    shots = [("idle", 0, "glove"), ("run", 0, "glove"), ("bat_idle", 0, "bat"), ("swing", 5, "bat"),
             ("swing", 9, "bat"), ("swing", 15, "bat"), ("pitch", 14, "glove"), ("pitch", 25, "glove"),
             ("pitch", 29, "glove"), ("throw", 6, "glove"), ("catch", 8, "glove"), ("run", 4, "glove")]
    for name, f, gear in shots:
        play(arm, made, name, f)
        bat.hide_render = gear != "bat"
        glove.hide_render = gear != "glove"
        attach_preview(bat, arm, "bat_socket")
        attach_preview(glove, arm, "glove_socket")
        ball.hide_render = True
        shoot(cam, (1.9, -3.9, 1.6), (0, -0.05, 0.82),
              os.path.join(PREVIEWS, "poses", f"{name}_{f:02d}.png"), lens=62)

    # Turnaround of the rest of the character.
    play(arm, made, "idle", 0)
    bat.hide_render = True
    glove.hide_render = False
    attach_preview(glove, arm, "glove_socket")
    for label, ang in (("front", 0), ("quarter", 35), ("side", 90), ("back", 180)):
        a = math.radians(ang)
        shoot(cam, (4.2 * math.sin(a), -4.2 * math.cos(a), 1.35), (0, 0, 0.82),
              os.path.join(PREVIEWS, "turn", f"{label}.png"), lens=65)


if __name__ == "__main__":
    main()
