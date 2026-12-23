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
    skin = mat("Skin", "d6966b", grain="skin")
    skin_dark = mat("SkinDark", "b87453", grain="skin")
    jersey = mat("TeamPrimary", "b8452f", grain="cloth")
    trim = mat("TeamSecondary", "d6ad52", grain="cloth")
    pants = mat("Pants", "e6dab8", grain="cloth")
    belt = mat("Belt", "4a3120", grain="leather")
    shoe = mat("Shoes", "3b2c24", grain="leather")
    sole = mat("Sole", "a89a7e", grain="leather")
    white = mat("EyeWhite", "f2ecdc")
    dark = mat("Pupil", "22181a")
    hair = mat("Hair", "55321c", grain="wood")
    mouth = mat("Mouth", "7a2430")

    b = Builder()
    # Torso: round belly, broad chest, narrow neck.
    hw = {"hips": 1}
    sw = {"spine": 1}
    cw = {"chest": 1}
    b.loft([
        {"c": (0, 0, 0.50), "r": (0.13, 0.095), "w": hw},
        {"c": (0, 0, 0.56), "r": (0.185, 0.135), "w": hw},
        {"c": (0, 0, 0.665), "r": (0.180, 0.135), "w": hw},
        {"c": (0, -0.004, 0.71), "r": (0.182, 0.140), "w": {"hips": .5, "spine": .5}, "m": belt},
        {"c": (0, -0.008, 0.79), "r": (0.192, 0.150), "w": sw, "m": jersey},
        {"c": (0, -0.004, 0.945), "r": (0.245, 0.145), "w": cw, "m": jersey},
        {"c": (0, 0, 1.020), "r": (0.200, 0.115), "w": cw, "m": jersey},
        {"c": (0, 0, 1.045), "r": (0.092, 0.082), "w": cw, "m": trim},
        {"c": (0, 0, 1.085), "r": (0.082, 0.076), "w": {"head": .7, "chest": .3}, "m": skin},
    ], pants, segments=18, power=0.9)
    # Button placket down the jersey.
    for z, y in ((0.74, -0.148), (0.81, -0.158), (0.88, -0.156), (0.95, -0.146)):
        b.box((0, y, z), (0.022, 0.012, 0.022), trim, sw if z < 0.85 else cw)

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
    pivot = V((0, 0, 1.06))
    for i, w in enumerate(b.weights):
        if w == {"head": 1}:
            b.verts[i] = pivot + (b.verts[i] - pivot) * 0.82
    return b.make("Player")


def head_mesh(b, skin, skin_dark, white, dark, hair, mouth, jersey, trim):
    w = {"head": 1}
    # A broad head whose whole front is the face: two flat planes meeting at a
    # slight angle, like an N64 character. Rings are (height, half width, front, back).
    rings = ((1.070, 0.095, -0.190, 0.070), (1.125, 0.200, -0.232, 0.175),
             (1.250, 0.248, -0.236, 0.225), (1.400, 0.238, -0.236, 0.230),
             (1.450, 0.165, -0.165, 0.170), (1.480, 0.085, -0.080, 0.100))
    loops = []
    for z, half, front, back in rings:
        ridge = 0.026 * min(half / 0.235, 1)
        sweep = 0.056 * min(half / 0.235, 1)  # outer edges fall back, so the two halves angle apart
        loops.append([b.vert(p, w) for p in (
            (0, front - ridge, z), (half * 0.86, front + sweep, z), (half, front * 0.3, z),
            (half * 0.68, back * 0.92, z), (-half * 0.68, back * 0.92, z),
            (-half, front * 0.3, z), (-half * 0.86, front + sweep, z))])
    face_polys = []
    for i, (low, high) in enumerate(zip(loops, loops[1:])):
        for k in range(7):
            j = (k + 1) % 7
            if i < 3 and k in (0, 6):
                face_polys.append(len(b.faces))
            b.face((low[k], low[j], high[j], high[k]), skin)
    b.face(list(reversed(loops[0])), skin)
    b.face(loops[-1], skin)
    paint_face(b, face_polys)
    for s in (1, -1):
        # Ears.
        b.ball((s * 0.262, 0.012, 1.245), (0.035, 0.055, 0.072), skin, 12, 8, w)
        b.ball((s * 0.290, 0.004, 1.245), (0.012, 0.028, 0.040), skin_dark, 10, 6, w)
        # Sideburns.
        b.ball((s * 0.232, -0.040, 1.300), (0.030, 0.050, 0.085), hair, 10, 7, w)
    # Wedge nose: four flat triangles, the classic low-poly profile.
    top, tip = (0, -0.258, 1.268), (0, -0.325, 1.212)
    left, right, under = (0.045, -0.254, 1.204), (-0.045, -0.254, 1.204), (0, -0.258, 1.192)
    for tri in ((top, tip, left), (top, right, tip), (left, tip, under), (tip, right, under)):
        b.poly(tri, skin_dark, w)
    # Hair around the back.
    b.ball((0, 0.075, 1.290), (0.245, 0.185, 0.175), hair, 20, 12, w)
    # Cap: crown, brim, button.
    crown = [
        {"c": (0, -0.004, 1.388), "r": (0.274, 0.296), "w": w},
        {"c": (0, 0.000, 1.495), "r": (0.252, 0.270), "w": w},
        {"c": (0, 0.012, 1.580), "r": (0.155, 0.158), "w": w},
    ]
    b.loft(crown, jersey, segments=18, power=1.25)
    b.ball((0, 0.020, 1.585), (0.030, 0.030, 0.018), trim, 10, 6, w)
    y0, y1 = -0.268, -0.415
    top = [(-0.215, y0, 1.425), (0.215, y0, 1.425), (0.165, y1, 1.405), (-0.165, y1, 1.405)]
    bot = [(x, y, z - 0.022) for x, y, z in top]
    b.poly(top[::-1], jersey, w)
    b.poly(bot, trim, w)
    for i in range(4):
        j = (i + 1) % 4
        b.poly((top[i], top[j], bot[j], bot[i]), jersey, w)
    # Cap emblem: a four-point sparkle for the "magical" league.
    star = []
    for i in range(8):
        a = math.pi / 2 + i * math.pi / 4
        r = 0.055 if i % 2 == 0 else 0.018
        x, z = r * math.cos(a), 1.492 + r * math.sin(a)
        star.append((x, -0.283 - (1.495 - z) * 0.21 + max(z - 1.495, 0) * 1.3, z))
    b.poly(star, trim, w)


# ---------------------------------------------------------------- face texture
FACE_X, FACE_Z = (-0.225, 0.225), (1.07, 1.415)


def face_image():
    """A 48 x 40 painted face with soft shading, blurred by filtering like N64 art."""
    w, h = 48, 40
    skin, ink = (214, 150, 107), (42, 24, 20)
    px = [[skin] * w for _ in range(h)]  # row 0 is the top

    def mix(a, b, t):
        return tuple(a[i] + (b[i] - a[i]) * t for i in range(3))

    def rect(x0, y0, x1, y1, c, t=1.0, mirrored=False):
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1):
                for xx in ((x, w - 1 - x) if mirrored else (x,)):
                    px[y][xx] = mix(px[y][xx], c, t)

    # Modelling: shaded brow, sides and jaw; a lit nose bridge and cheeks.
    for y in range(h):
        for x in range(w):
            side = (abs(x - 23.5) / 23.5) ** 3
            top = max(0, (12 - y) / 12)
            px[y][x] = mix(px[y][x], (120, 68, 52), min(0.55 * side + 0.45 * top, 0.7))
    rect(22, 13, 25, 24, (236, 178, 130), 0.6)
    rect(9, 24, 15, 28, (190, 100, 76), 0.35, True)
    rect(11, 12, 20, 16, (130, 72, 54), 0.45, True)  # eye sockets
    rect(12, 36, 35, 39, (110, 78, 66), 0.30)  # stubble
    rect(15, 33, 32, 37, (110, 78, 66), 0.20)
    # Brows.
    rect(10, 10, 14, 11, ink, 0.9, True)
    rect(14, 11, 19, 12, ink, 1.0, True)
    rect(18, 12, 21, 13, ink, 0.8, True)
    # Eyes: heavy upper lid, off-white, slate-blue iris.
    rect(13, 16, 20, 20, (236, 228, 208), 1.0, True)
    rect(12, 15, 20, 15, ink, 1.0, True)
    rect(16, 16, 19, 20, (60, 92, 128), 1.0, True)
    rect(17, 17, 18, 19, ink, 1.0, True)
    rect(16, 16, 16, 16, (250, 250, 240))
    rect(31, 16, 31, 16, (250, 250, 240))
    rect(13, 21, 19, 21, (150, 90, 70), 0.6, True)
    # Mustache over a flat, unbothered mouth.
    rect(17, 28, 30, 28, (61, 38, 26))
    rect(15, 29, 32, 29, (61, 38, 26))
    rect(15, 30, 18, 30, (61, 38, 26))
    rect(29, 30, 32, 30, (61, 38, 26))
    rect(17, 31, 30, 31, (96, 36, 34))
    rect(16, 30, 16, 30, (96, 36, 34), 0.7)
    rect(19, 32, 28, 32, (176, 96, 80))
    img = bpy.data.images.new("face", w, h, alpha=True)
    flat = []
    for row in reversed(px):
        for c in row:
            flat.extend([c[0] / 255, c[1] / 255, c[2] / 255, 1.0])
    img.pixels = flat
    img.pack()
    return img


def paint_face(b, which):
    """Give the front-facing head polygons a planar-mapped face texture."""
    m = mat("Face", "ffffff", image=face_image())
    if isinstance(which, int):  # every front-facing polygon from this one on
        front = []
        for i in range(which, len(b.faces)):
            pts = [b.verts[v] for v in b.faces[i]]
            if (pts[1] - pts[0]).cross(pts[2] - pts[0]).normalized().y < -0.35:
                front.append(i)
        which = front
    for i in which:
        pts = [b.verts[v] for v in b.faces[i]]
        if True:
            b.face_mats[i] = b._mi(m)
            b.uvs[i] = [((p.x - FACE_X[0]) / (FACE_X[1] - FACE_X[0]),
                         (p.z - FACE_Z[0]) / (FACE_Z[1] - FACE_Z[0])) for p in pts]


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


ROLLS = {}  # bone name -> the direction its Z axis should face, for extra sockets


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
        eb.align_roll(ROLLS.get(name, V((0, 0, 1)) if name == "bat_socket" or name.startswith("pseudopod") or name == "mask" else V((0, -1, 0))))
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


def swing(R, rest_dir, new_dir):
    """R turned the shortest way so that a bone it carries along rest_dir points along new_dir.

    Limbs only ever swing at the joint, never roll. (Rolling them to face the elbow or knee
    pole spun them half a turn, twisting the skin, whenever they passed the pole.)
    """
    return (R @ rest_dir).rotation_difference(new_dir).to_matrix() @ R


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
        for up, low, end, target, pole in (
                (f"upper_arm.{side}", f"forearm.{side}", f"hand.{side}",
                 p[f"hand{side}"], p[f"elbow{side}"]),
                (f"thigh.{side}", f"shin.{side}", f"foot.{side}",
                 p[f"foot{side}"], p[f"knee{side}"])):
            place(up)
            a = (table[low][1] - table[up][1])
            b = (table[end][1] - table[low][1])
            mid, tip = two_bone(H[up], target, a.length, b.length, pole)
            R[up] = swing(R[table[up][0]], a, mid - H[up])
            H[low] = mid
            R[low] = swing(R[up], b, tip - mid)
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
    wood = mat("BatWood", "b98248", grain="wood")
    wrap = mat("BatWrap", "2f3a52", grain="cloth")
    b = Builder()
    b.boxy = 1.0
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
    leather = mat("GloveLeather", "9c5c30", grain="leather")
    lace = mat("GloveLace", "cfa468", grain="leather")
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
    b.ball((0, -0.112, 0.045), (0.070, 0.008, 0.065), mat("GlovePocket", "63331a", grain="leather"), 14, 6)
    return b.make("Glove")


def build_ball():
    hide = mat("BallHide", "ece4cf", grain="skin")
    seam = mat("BallSeam", "a82e27")
    b = Builder()
    b.boxy = 1.0
    r = 0.075
    b.ball((0, 0, 0), (r, r, r), hide, 20, 14)
    # The classic tennis-ball curve, raised slightly above the hide.
    n = 24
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
    floor.loft([{"c": (0, 0, -0.06), "r": 1.3}, {"c": (0, 0, 0), "r": 1.3}], mat("floor", "6f9440", grain="leather"), 48)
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
